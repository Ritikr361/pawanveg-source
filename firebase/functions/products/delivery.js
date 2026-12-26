// firebase-functions v6 mein purana (v1) andaz ab '/v1' se aata hai.
// Isse neeche ka saara code jaisa tha waisa hi chalta rahega.
const functions = require('firebase-functions/v1');
const admin = require("firebase-admin");
const firestore = admin.firestore();

/**
 * Driver ke full-screen alert par dikhane ke liye order ki detail.
 *
 * FCM ke data mein sirf string ja sakti hai, isliye sab kuch String() mein.
 * Chhota rakha hai — FCM ke message ki apni seema hoti hai (4 KB).
 *
 * (Yahi kaam orderNotifications.js dukaan ke liye karta hai. Dono jagah
 *  alag-alag rakha hai taaki ek file ka badlaav doosri ko na tode.)
 */
function orderDetailsForAlert(order, orderId) {
    const a = (order && order.author) || {};
    const customerName = `${a.firstName || ''} ${a.lastName || ''}`.trim();

    const products = Array.isArray(order && order.products) ? order.products : [];
    const itemsSummary = products.length === 0
        ? ''
        : products.slice(0, 4)
            .map(p => `${p.quantity || 1} x ${p.name || 'item'}`)
            .join(', ') + (products.length > 4 ? ` +${products.length - 4} aur` : '');

    // Driver ke liye dukaan ka naam sabse kaam ka hai — usi ko pickup karna hai
    const vendorTitle = (order && order.vendor && order.vendor.title) || '';

    // Order par totalAmount jama hota hai. Purane order mein na ho to khaali
    // chhod do — andaza lagana galat rakam dikha sakta hai.
    const amount = (order && order.totalAmount != null) ? `Rs ${order.totalAmount}` : '';

    return {
        customerName: String(customerName || 'Grahak'),
        itemsSummary: String(itemsSummary),
        amount: String(amount),
        paymentMethod: String((order && order.payment_method) || ''),
        vendorTitle: String(vendorTitle),
    };
}

/*
** Dispatch orders to vendors and drivers
*/
// Function usi region mein hona chahiye jismein Firestore hai (asia-south1 = Mumbai),
// warna Firebase ise banane hi nahi deta.
exports.dispatch = functions
.region('asia-south1')
.firestore
.document("restaurant_orders/{orderID}")
.onWrite(async (change, context) => {

    const orderData = change.after.data();
    const beforeData = change.before.data();
    if (beforeData && orderData) {
        const keysChanged = Object.keys(orderData).filter(
            key => JSON.stringify(orderData[key]) !== JSON.stringify(beforeData[key])
        );

        // If only orderAutoCancelAt changed, return early
        if (keysChanged.length === 1 && keysChanged.includes('orderAutoCancelAt')) {
            console.log("orderAutoCancelAt update detected, skipping dispatch logic.");
            return null;
        }
    }
    if (!orderData) {
        console.log("No order data");
        return;
    }

    if (orderData.status === "Order Cancelled") {
        console.log("Order #" + change.after.ref.id + " was cancelled.")
        return null
    }

    if (orderData.status === "Order Placed") {
        // this is a new order, so we need to send it to the vendor for approval
        console.log("Order #" + change.after.ref.id + " was sent to vendor for approval.")
        return null
    }

    if (orderData.takeAway === true) {
        // this is a new order, so we need to send it to the vendor for approval
        console.log("Order #" + change.after.ref.id + " was sent as takeAway to vendor for approval.")
        return null
    }

   if (orderData.status === "Order Accepted" || orderData.status === "Driver Rejected") {
        // the vendor accepted the order, so we need to find an available driver
        console.log("Finding a driver for order #" + change.after.ref.id)

        const rejectedByDrivers = orderData.rejectedByDrivers ? orderData.rejectedByDrivers : []

        var orderId = change.after.ref.id;
        var driverNearByData = await getDriverNearByData();
        var minimumDepositToRideAccept = 0;
        var orderAcceptRejectDuration = 0;
        var orderAutoCancelDuration = 0;
        var kDistanceRadiusForDispatch = 50;
        var singleOrderReceive = false;
       
        
        // --------------------------------------------------------------------
        //  Order ke pate se zone nikalo
        //
        //  PEHLE YAHAN SEEDHA `orderData.address.location.longitude` likha tha.
        //  Agar kisi order par `address` ya `address.location` hai hi nahi
        //  (aadha likha hua order, purana order, ya panel/POS se bana order),
        //  to yahin TypeError aa jaata tha aur POORA dispatch function mar
        //  jaata tha.
        //
        //  Uska nateeja: us order ko koi driver KABHI nahi milta, aur kahin
        //  koi error bhi nahi dikhta - order bas "Order Accepted" par pada
        //  reh jaata. Sirf Cloud Function ke log mein dikhta, jise koi roz
        //  nahi dekhta.
        //
        //  Ab zone na mil paye to bhi kaam rukta nahi: zone_id null rehta hai
        //  aur neeche ki jaanch (`zone_id !== null`) us haalat mein zone ko
        //  andekha kar deti hai - yaani driver phir bhi dhoondha jaata hai.
        //  Order milna zone se zyada zaroori hai.
        // --------------------------------------------------------------------
        var zone_id = null;
        var orderLocation = orderData.address && orderData.address.location;
        if (orderLocation && orderLocation.longitude != null && orderLocation.latitude != null) {
            try {
                zone_id = await getUserZoneId(orderLocation.longitude, orderLocation.latitude);
                console.log('Zone id by address', zone_id);
            } catch (e) {
                console.log('Zone nahi nikal paye, bina zone ke aage badh rahe hain:', e.message);
            }
        } else {
            console.log('Order #' + orderId + ' par pata/location nahi hai - bina zone ke driver dhoondh rahe hain');
        }
        
        if(driverNearByData !== undefined){
            if(driverNearByData.minimumDepositToRideAccept !== undefined){
                minimumDepositToRideAccept = parseInt(driverNearByData.minimumDepositToRideAccept);
            }
            if(driverNearByData.driverOrderAcceptRejectDuration !== undefined){
                 orderAcceptRejectDuration = parseInt(driverNearByData.driverOrderAcceptRejectDuration);
            }
            if(driverNearByData.orderAutoCancelDuration !== undefined){
                 orderAutoCancelDuration = parseInt(driverNearByData.orderAutoCancelDuration);
            }
            if(driverNearByData.driverRadios !== undefined){
                 kDistanceRadiusForDispatch = parseInt(driverNearByData.driverRadios);
            }
            if(driverNearByData.distanceType !== undefined){
               
                if(driverNearByData.distanceType==='miles'){
                    kDistanceRadiusForDispatch = parseInt(driverNearByData.driverRadios * 1.60934);
                }
                 
            }

            if(driverNearByData.singleOrderReceive !== undefined){
                 singleOrderReceive = driverNearByData.singleOrderReceive;
            }
        }

        console.log('minimumDepositToRideAccept',minimumDepositToRideAccept);
        console.log('orderAcceptRejectDuration',orderAcceptRejectDuration);

        // change.after.ref.set({ status: "Pending Driver" }, {merge: true})
        return firestore
            .collection("users")
            .where('role', '==', "driver")
            .where('isActive', '==', true)
            .where('wallet_amount', '>=', minimumDepositToRideAccept)
            .get()
            .then(snapshot => {
                var found = false
                // 4 Oct 2026: saare likhne/bhejne ka intezaar karke hi function
                // khatam hota hai. Pehle ye bina await chhode jaate the —
                // function lautte hi Google container rok sakta hai, to
                // "Driver Pending", driver ka offer ya notification adhoora
                // reh jaata (order atak jaata, driver ko khabar nahi).
                const kaam = [];
               for (const doc of snapshot.docs) {  
                    if (!found) {
                        // We simply assign the first available driver who's within a reasonable distance from the vendor and who did not reject the order and who is not delivering already
                        const driver = doc.data();
                         if (driver.hasOwnProperty('vendorID') && driver.vendorID !== null && driver.vendorID !== '') {
                            continue
                        }
                        if(driver.hasOwnProperty('fcmToken') && driver.fcmToken !==null && driver.fcmToken !== ''){
                            console.log(driver)

                            // ----------------------------------------------------------
                            //  Ye driver order wale zone ka nahi hai — AGLA driver dekho
                            //
                            //  PEHLE YAHAN `return null` THA. Matlab list ka pehla hi
                            //  driver agar dusre zone ka nikla, to poora loop wahin
                            //  khatam ho jaata tha aur BAAKI KOI DRIVER DEKHA HI NAHI
                            //  JAATA — chahe unme se koi sahi zone mein hi khada ho.
                            //  Order kisi tak pahunchta hi nahi tha, aur kahin koi
                            //  error bhi nahi dikhta tha.
                            //
                            //  `continue` hona chahiye tha — ye ek driver chhodo,
                            //  agle par jao. Neeche loop ke baad pehle se hi
                            //  "koi driver nahi mila" wala intezaam hai.
                            // ----------------------------------------------------------
                            if (driver.hasOwnProperty('zoneId') && zone_id !== null && driver.zoneId !== zone_id) {
                                console.log("Driver #" + driver.id + " zone #" + driver.zoneId + " ka hai, order zone #" + zone_id + " ka — agla driver dekh rahe hain")
                                continue
                            }

                            if (driver.location && rejectedByDrivers.indexOf(driver.id) === -1) {
                                const vendor = orderData.vendor
                                if (vendor) {
                                    const distance = distanceRadius(driver.location.latitude, driver.location.longitude, vendor.latitude, vendor.longitude)
                                    console.log("Driver (" + driver.email + " Location: ")
                                    console.log(driver.location)
                                    console.log("Vendor Location: lat " + vendor.latitude + " long" + vendor.longitude)
                                    console.log(distance)
                                    if (distance < kDistanceRadiusForDispatch) {

                                        // Skip driver if single order is enabled and driver already has an order
                                        if (singleOrderReceive === true) {
                                            const hasPendingOrder = Array.isArray(driver.orderRequestData) && driver.orderRequestData.length > 0;
                                            const hasAcceptedOrder = Array.isArray(driver.inProgressOrderID) && driver.inProgressOrderID.length > 0;
                                            if (hasPendingOrder || hasAcceptedOrder) {
                                                // Driver busy → order stays queued
                                                console.log("Driver busy, skipping (queued):", driver.id);
                                                continue; // ✅ correct
                                            }
                                        }
                                        
                                        found = true

                                        //set data for notification
                                        var time = Math.floor(orderAcceptRejectDuration / 60) + ":" + (orderAcceptRejectDuration % 60 ? orderAcceptRejectDuration % 60 : '00');

                                        // ----------------------------------------------------------
                                        //  DATA-ONLY message (notification payload jaan-boojh kar nahi)
                                        //
                                        //  PEHLE KYA THA: yahan sirf `notification` bheja jaata tha.
                                        //  Aise message par Android KHUD notification bana deta hai
                                        //  aur app ka apna code CHALTA HI NAHI. Isliye driver app ka
                                        //  tez-awaaz wala channel, ghanti aur poori-screen wala alert
                                        //  kabhi lagta hi nahi tha — bas ek chup-chaap sa notification
                                        //  aata tha jo aaram se chhoot jaata tha.
                                        //
                                        //  AB: data-only + high priority. Isse app ka background
                                        //  handler jagta hai aur wahi notification banata hai — apni
                                        //  ringtone, lagataar bajne wali ghanti aur poori screen ke
                                        //  saath. (restaurant wale orderNotifications.js jaisa hi.)
                                        //
                                        //  ttl: order ka alert 10 minute baad pahunchne se koi fayda
                                        //  nahi, isliye 5 minute.
                                        // ----------------------------------------------------------
                                        const dTitle = 'Naya order aaya hai';
                                        const dBody = 'Order accept karne ke liye ' + time + ' minute hain';

                                        const driverOrderDetails = orderDetailsForAlert(orderData, orderId);

                                        var message = {
                                            token: driver.fcmToken,
                                            data: Object.assign({
                                                type: 'new_order_driver',
                                                orderId: String(orderId),
                                                title: dTitle,
                                                body: dBody,
                                            }, driverOrderDetails),
                                            android: {
                                                priority: 'high',
                                                ttl: 5 * 60 * 1000,
                                            },
                                            // iPhone par data-only message app ko nahi jagata, isliye
                                            // wahan notification payload bhejna hi padta hai.
                                            apns: {
                                                headers: { 'apns-priority': '10' },
                                                payload: {
                                                    aps: {
                                                        alert: { title: dTitle, body: dBody },
                                                        sound: 'default',
                                                        'content-available': 1,
                                                    },
                                                },
                                            },
                                        };
                                        //send notification to driver
                                        kaam.push(admin.messaging().send(message).then((response) => {
                                            console.log('Notification Success:',response);
                                            return null
                                        }).catch((error) => {
                                            console.log('Notification Error:',error);
                                        }));

                                        // ----------------------------------------------------------
                                        //  Order ab is driver ke paas hai — aur uske jawab ki DEADLINE
                                        //  bhi order par likh dete hain.
                                        //
                                        //  PEHLE KYA THA: yahan setTimeout() lagaya gaya tha jo
                                        //  orderAcceptRejectDuration second baad dobara check karta ki
                                        //  driver ne accept kiya ya nahi.
                                        //
                                        //  Dikkat: Cloud Function mein setTimeout CHALTA HI NAHI.
                                        //  Function return hote hi Google container ko rok deta hai,
                                        //  aur timer kabhi fire nahi hota. Matlab "driver ne time par
                                        //  jawab nahi diya to agla dhoondho" wala kaam KABHI hota hi
                                        //  nahi tha.
                                        //
                                        //  Uska nateeja do tarah se bura tha:
                                        //    1. Order "Driver Pending" par hamesha ke liye atak jaata
                                        //       tha — grahak intezaar karta reh jaata.
                                        //    2. Us driver ka orderRequestData kabhi khaali nahi hota
                                        //       tha. `singleOrderReceive: true` ke saath iska matlab
                                        //       hai ki us driver ko AAGE KE SAARE ORDER milne band ho
                                        //       jaate the — chup-chaap, bina kisi error ke.
                                        //
                                        //  AB: sirf deadline likh dete hain. Neeche isi file mein
                                        //  `driverRequestSweeper` har minute chalta hai aur deadline
                                        //  nikal chuke order utha kar agla driver dhoondhta hai.
                                        //  Wo function apne aap chalta hai, isliye bharosemand hai.
                                        // ----------------------------------------------------------
                                        var pendingUpdate = {
                                            status: "Driver Pending",
                                            driverRequestedTo: driver.id,
                                        };
                                        if (orderAcceptRejectDuration > 0) {
                                            pendingUpdate.driverRequestDeadlineAt =
                                                admin.firestore.Timestamp.fromMillis(
                                                    Date.now() + orderAcceptRejectDuration * 1000);
                                        }
                                        kaam.push(change.after.ref.set(pendingUpdate, { merge: true })
                                        .catch(error => {
                                            console.log(error)
                                        }))
                                        // We changed the ordering method to assign multiple orders to single driver
                                        // We send the order to the driver, by appending orderRequestData to the driver's user model in the users table
                                        var orderRequestData = [];
                                        if(driver.orderRequestData !== undefined){
                                            if(singleOrderReceive === false){
                                                if(driver.orderRequestData.length === 0){
                                                    orderRequestData.push(orderId);
                                                }else{
                                                    if(driver.orderRequestData.indexOf(orderId) === -1) {
                                                        driver.orderRequestData.push(orderId);
                                                    }
                                                    orderRequestData = driver.orderRequestData;
                                                }
                                            }else{
                                                orderRequestData.push(orderId);
                                            }
                                        }else{
                                            orderRequestData.push(orderId);
                                        }
                                        kaam.push(firestore.collection('users').doc(driver.id).update({
                                            orderRequestData: orderRequestData,
                                        }).catch(error => {
                                            console.log('orderRequestData nahi likha:', error)
                                        }));

                                        console.log("Order sent to driver #" + driver.id + " for order #" + change.after.ref.id + " with distance at " + distance)
                                    }
                                }
                            }
                        }
                    }
                }
                if (!found) {
                    // We did not find an available driver
                    const currentTime = new Date();
                    const futureTime = new Date(currentTime.getTime() + orderAutoCancelDuration * 60 * 1000);
                    const firebaseTimestamp = admin.firestore.Timestamp.fromDate(futureTime);
                    kaam.push(firestore.collection('restaurant_orders').doc(orderId).update({orderAutoCancelAt: firebaseTimestamp})
                        .catch(error => console.log('orderAutoCancelAt nahi likha:', error)))
                    console.log("Could not find an available driver for order #" + change.after.ref.id)
                }
                return Promise.all(kaam).then(() => null)
            })
            .catch(error => {
                console.log(error)
            })
    }

    if (orderData.status === "Driver Accepted") {
        // Vendor accepted, driver accepted, so we update the delivery status
        return change.after.ref.set({ status: "Order Shipped" }, {merge: true}).then(() => {
            console.log("Order #" + change.after.ref.id + " was shipped")
            return null
        })
    }
    return null
});

const distanceRadius = (lat1, lon1, lat2, lon2) => {
	if ((lat1 === lat2) && (lon1 === lon2)) {
		return 0;
	}
	else {
		var radlat1 = Math.PI * lat1/180;
		var radlat2 = Math.PI * lat2/180;
		var theta = lon1-lon2;
		var radtheta = Math.PI * theta/180;
		var dist = Math.sin(radlat1) * Math.sin(radlat2) + Math.cos(radlat1) * Math.cos(radlat2) * Math.cos(radtheta);
		if (dist > 1) {
			dist = 1;
		}
		dist = Math.acos(dist);
		dist = dist * 180/Math.PI;
		dist = dist * 60 * 1.1515;
        dist = dist * 1.60934; // Convert to kilometers
        
		return dist;
	}
}

async function getDriverNearByData(){
    var snapshot =  await firestore.collection("settings").doc('DriverNearBy').get();
    return snapshot.data();
}

async function getUserZoneId(address_lng,address_lat){
    var zone_id = null;
    var zone_list = [];
    var snapshots = await firestore.collection('zone').where("publish","==",true).get();
    if(snapshots.docs.length > 0){
        snapshots.docs.forEach((snapshot) => {
            var zone_data = snapshot.data();
            zone_list.push(zone_data);
        });   
    }
    if(zone_list.length > 0){
        for (i = 0; i < zone_list.length; i++) {
            var zone = zone_list[i];
            var vertices_x = [];
            var vertices_y = [];
            for (j = 0; j < zone.area.length; j++) {
                var geopoint = zone.area[j];
                vertices_x.push(geopoint.longitude);
                vertices_y.push(geopoint.latitude);
            }
            var points_polygon = (vertices_x.length)-1; 
            if(is_in_polygon(points_polygon, vertices_x, vertices_y, address_lng, address_lat)){
                zone_id = zone.id;
                console.log("Matched zone id by address",zone_id);
                break; 
            }
        }
    }
    return zone_id;
}

function is_in_polygon($points_polygon, $vertices_x, $vertices_y, $longitude_x, $latitude_y){
    $i = $j = $c = $point = 0;
    for ($i = 0, $j = $points_polygon ; $i < $points_polygon; $j = $i++) {
        $point = $i;
        if( $point === $points_polygon )
            $point = 0;
        if ( (($vertices_y[$point]  >  $latitude_y !== ($vertices_y[$j] > $latitude_y)) && ($longitude_x < ($vertices_x[$j] - $vertices_x[$point]) * ($latitude_y - $vertices_y[$point]) / ($vertices_y[$j] - $vertices_y[$point]) + $vertices_x[$point]) ) )
            $c = !$c;
    }
    return $c;
}
// ============================================================================
//  driverRequestSweeper — "driver ne time par jawab nahi diya" wala kaam
// ----------------------------------------------------------------------------
//  YE KYUN BANA:
//  Pehle ye kaam dispatch ke andar setTimeout() se hota tha. Cloud Function
//  mein setTimeout chalta hi nahi — function return hote hi container rok
//  diya jaata hai aur timer kabhi fire nahi hota.
//
//  Isliye:
//    - order "Driver Pending" par hamesha ke liye atak jaata tha
//    - us driver ka orderRequestData kabhi khaali nahi hota tha, aur
//      `singleOrderReceive: true` ke saath use AAGE KE SAARE ORDER milne
//      band ho jaate the — chup-chaap, bina kisi error ke
//
//  AB: dispatch order par `driverRequestDeadlineAt` likh deta hai, aur ye
//  function har minute chal kar dekhta hai ki kis order ki deadline nikal
//  gayi. Jiski nikal gayi:
//    1. us driver ko `rejectedByDrivers` mein daal do (taaki dobara usi ko
//       na bheja jaye)
//    2. us driver ke `orderRequestData` se order ki id hata do (taaki wo
//       "busy" na atka rahe)
//    3. order ka status wapas "Order Accepted" kar do — isse deliveryDispatch
//       apne aap chalta hai aur AGLA driver dhoondhta hai
//
//  Har minute chalta hai. Settings mein jawab ka waqt 5 minute hai, isliye
//  ek minute ki der se koi farak nahi padta.
// ============================================================================
exports.driverRequestSweeper = functions
    .region('asia-south1')
    .pubsub
    .schedule('every 1 minutes')
    .timeZone('Asia/Kolkata')
    .onRun(async (context) => {
        const now = admin.firestore.Timestamp.now();

        // Sirf deadline wale order dekho.
        //
        // Dhyan: yahan status par filter jaan-boojh kar NAHI lagaya. Do field
        // par ek saath filter lagane se Firestore ko ek "composite index"
        // chahiye hota hai, jo alag se banana padta. Ek hi field par index
        // apne aap ban jaata hai. Status neeche code mein check kar lete hain.
        const snap = await firestore.collection('restaurant_orders')
            .where('driverRequestDeadlineAt', '<=', now)
            .orderBy('driverRequestDeadlineAt', 'asc')
            .limit(50)
            .get();

        if (snap.empty) {
            console.log('koi order deadline paar nahi kar raha');
            return null;
        }

        console.log(`${snap.size} order dekhne hain`);

        for (const doc of snap.docs) {
            const order = doc.data();
            const orderId = doc.id;

            // Order aage badh chuka hai (driver ne accept/reject kar diya, ya
            // cancel ho gaya) — bas deadline ka nishaan hata do taaki ye
            // baar-baar list mein na aaye.
            if (order.status !== 'Driver Pending') {
                await doc.ref.update({
                    driverRequestDeadlineAt: admin.firestore.FieldValue.delete(),
                    driverRequestedTo: admin.firestore.FieldValue.delete(),
                });
                continue;
            }

            const driverId = order.driverRequestedTo;
            console.log(`Order #${orderId}: driver ${driverId || '(pata nahi)'} ne time par jawab nahi diya — agla driver dhoondh rahe hain`);

            try {
                // 1. Driver ko rejected list mein daalo
                const rejected = Array.isArray(order.rejectedByDrivers) ? order.rejectedByDrivers.slice() : [];
                if (driverId && rejected.indexOf(driverId) === -1) {
                    rejected.push(driverId);
                }

                // 2. Driver ke orderRequestData se ye order hatao
                if (driverId) {
                    const uRef = firestore.collection('users').doc(String(driverId));
                    const uSnap = await uRef.get();
                    if (uSnap.exists) {
                        const reqs = uSnap.data().orderRequestData;
                        if (Array.isArray(reqs) && reqs.indexOf(orderId) !== -1) {
                            await uRef.update({
                                orderRequestData: reqs.filter(x => x !== orderId),
                            });
                        }
                    }
                }

                // 3. Status wapas "Order Accepted" — isse dispatch dobara chalta
                //    hai aur agla driver dhoondha jaata hai. Deadline ka nishaan
                //    hata dete hain; naya driver milte hi dispatch naya likh dega.
                await doc.ref.update({
                    status: 'Order Accepted',
                    rejectedByDrivers: rejected,
                    driverRequestDeadlineAt: admin.firestore.FieldValue.delete(),
                    driverRequestedTo: admin.firestore.FieldValue.delete(),
                });
            } catch (e) {
                // Ek order par gadbad ho to baaki ruk na jayein
                console.log(`Order #${orderId} theek nahi kar paye:`, e.message);
            }
        }

        return null;
    });
