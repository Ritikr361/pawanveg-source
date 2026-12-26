/* eslint-disable no-loop-func */
/* eslint-disable promise/no-nesting */
const functions = require('firebase-functions'); // [web:96]
const admin = require('firebase-admin'); // [web:96]
const firestore = admin.firestore(); // [web:96]

/*
** Dispatch orders to vendors and drivers
*/
exports.dispatch = functions.firestore
  .document('restaurant_orders/{orderID}')
  .onWrite(async (change, context) => { // [web:96]
    const orderData = change.after.data(); // [web:96]
    const beforeData = change.before.data(); // [web:96]

    // Early exit on only orderAutoCancelAt updates
    if (beforeData && orderData) { // [web:96]
      const keysChanged = Object.keys(orderData).filter(
        (key) => JSON.stringify(orderData[key]) !== JSON.stringify(beforeData[key])
      ); // [web:96]
      // 20 Aug 2026: pehle sirf `orderAutoCancelAt` ko bekaar maana jaata tha.
      // Ab `isPosOrder` bhi shaamil hai.
      //
      // Wajah: panel ki order list us field ke bina order dikhati hi nahi thi
      // (6,151 mein se 2,138 chhupe hue the). Purane order par wo mohar lagani
      // padi - aur us likhne se dispatch DOBARA nahi chalna chahiye, warna
      // 'Order Accepted' wale purane order par phir se driver dhoondha jayega
      // aur logon ke phone par purane order ki ghanti bajegi.
      //
      // 26 Oct 2026: `dobaraBhejoAt` bhi — ise dispatch khud likhta hai jab
      // sab driver reject kar dein (neeche `!found` mein dekho).
      const BEKAAR_KE_FIELD = ['orderAutoCancelAt', 'isPosOrder', 'dobaraBhejoAt']; // [web:96]
      const sirfBekaarBadle =
        keysChanged.length > 0 &&
        keysChanged.every(function (k) { return BEKAAR_KE_FIELD.indexOf(k) !== -1; }); // [web:96]
      if (sirfBekaarBadle) {
        console.log('Sirf ' + keysChanged.join(', ') + ' badla hai - dispatch nahi chalayenge.'); // [web:96]
        return null; // [web:96]
      }
    }

    if (!orderData) {
      console.log('No order data'); // [web:96]
      return null; // [web:96]
    }

    if (orderData.status === 'Order Cancelled') {
      console.log('Order #' + change.after.ref.id + ' was cancelled.'); // [web:96]
      return null; // [web:96]
    }

    if (orderData.status === 'Order Placed') {
      console.log(
        'Order #' + change.after.ref.id + ' was sent to vendor for approval.'
      ); // [web:96]
      return null; // [web:96]
    }

    if (orderData.takeAway === true) {
      console.log(
        'Order #' +
          change.after.ref.id +
          ' was sent as takeAway to vendor for approval.'
      ); // [web:96]
      return null; // [web:96]
    }

    // =====================================================
    //  26 Oct 2026 — REJECT DABANE PAR AGLA DRIVER 1-2 MINUTE BAAD MILTA THA
    //
    //  Driver app (HomeScreenMultipleOrderController.rejectOrder) mein
    //  `status = Driver Rejected` wali line COMMENT hai. Wo sirf apna naam
    //  rejectedByDrivers mein jodta hai, status 'Driver Pending' hi rehta
    //  hai — isliye yahan kuch nahi chalta tha. Agla driver tab milta jab
    //  60 sec ki deadline nikalti aur sweeper (har minute) order kholta.
    //  Logs (25-26 Oct): har order mein agla driver 60-120 sec baad.
    //
    //  AB: 'Driver Pending' par rejectedByDrivers badh gayi (aur driver ne
    //  accept nahi kiya) = driver ne mana kiya. Turant agla dhoondho.
    //  Server par theek kiya taaki naye APK ka intezaar na ho.
    // =====================================================
    const pehleRejected = beforeData && Array.isArray(beforeData.rejectedByDrivers) ? beforeData.rejectedByDrivers.length : 0;
    const abRejected = Array.isArray(orderData.rejectedByDrivers) ? orderData.rejectedByDrivers.length : 0;
    const driverNeManaKiya =
      orderData.status === 'Driver Pending' && abRejected > pehleRejected && !orderData.driverID;

    if (orderData.status === 'Order Accepted' || orderData.status === 'Driver Rejected' || driverNeManaKiya) {
      console.log('Finding a driver for order #' + change.after.ref.id); // [web:96]

      const rejectedByDrivers = Array.isArray(orderData.rejectedByDrivers)
        ? orderData.rejectedByDrivers
        : []; // [web:96]

      const orderId = change.after.ref.id; // [web:96]
      const driverNearByData = await getDriverNearByData(); // [web:96]

      let minimumDepositToRideAccept = 0; // [web:96]
      let orderAcceptRejectDuration = 0; // [web:96]
      let orderAutoCancelDuration = 0; // [web:96]
      let kDistanceRadiusForDispatch = 50; // kilometers by default // [web:96]
      let singleOrderReceive = false; // [web:96]

      let zone_id = null; // [web:96]
      if (
        orderData.address &&
        orderData.address.location &&
        orderData.address.location.longitude !== undefined &&
        orderData.address.location.latitude !== undefined
      ) {
        zone_id = await getUserZoneId(
          orderData.address.location.longitude,
          orderData.address.location.latitude
        ); // [web:96]
        console.log('Zone id by address', zone_id); // [web:96]
      }

      if (driverNearByData !== undefined && driverNearByData !== null) {
        if (driverNearByData.minimumDepositToRideAccept !== undefined) {
          minimumDepositToRideAccept = parseInt(driverNearByData.minimumDepositToRideAccept, 10); // [web:96]
        }
        if (driverNearByData.driverOrderAcceptRejectDuration !== undefined) {
          orderAcceptRejectDuration = parseInt(driverNearByData.driverOrderAcceptRejectDuration, 10); // [web:96]
        }
        if (driverNearByData.orderAutoCancelDuration !== undefined) {
          orderAutoCancelDuration = parseInt(driverNearByData.orderAutoCancelDuration, 10); // [web:96]
        }
        if (driverNearByData.driverRadios !== undefined) {
          kDistanceRadiusForDispatch = parseInt(driverNearByData.driverRadios, 10); // [web:96]
        }
        if (driverNearByData.distanceType !== undefined) {
          if (driverNearByData.distanceType === 'miles') {
            kDistanceRadiusForDispatch = parseInt(
              Number(driverNearByData.driverRadios) * 1.60934,
              10
            ); // [web:96]
          }
        }
        if (driverNearByData.singleOrderReceive !== undefined) {
          singleOrderReceive = Boolean(driverNearByData.singleOrderReceive); // [web:96]
        }
      }

      console.log('minimumDepositToRideAccept', minimumDepositToRideAccept); // [web:96]
      console.log('orderAcceptRejectDuration', orderAcceptRejectDuration); // [web:96]

      try {
        const snapshot = await firestore
          .collection('users') // [web:96]
          // Firestore requires '==' as the operator; disable the ESLint eqeqeq rule on these lines only. // [web:78]
          // eslint-disable-next-line eqeqeq
          .where('role', '==', 'driver') // [web:96]
          // eslint-disable-next-line eqeqeq
          .where('isActive', '==', true) // [web:96]
          .where('wallet_amount', '>=', minimumDepositToRideAccept) // [web:96]
          .get(); // [web:96]

        // =====================================================
        //  26 Oct 2026 — ORDER SABSE PAAS WALE DRIVER KO
        //
        //  PEHLE: radius (settings mein 30 km) ke andar jo PEHLA driver list
        //  mein mil jaata, order usi ko chala jaata — chahe wo 20 km door ho
        //  aur koi doosra dukaan ke bagal mein khada ho.
        //
        //  AB: saare driver dekhte hain, aur jo dukaan se sabse kam doori
        //  (metre tak) par hai, order usi ko. Wo reject kare ya time nikle
        //  to agla sabse paas wala.
        //
        //  Jo driver pehle se order le jaa raha hai, wo bhi chuna jaata hai
        //  (Sachin ka faisla, 26 Oct) — paas hai to ek saath le jaayega.
        // =====================================================
        // =====================================================
        //  7 Nov 2026 — KUCH DER KE LIYE SIRF EK DRIVER (Sachin ka faisla)
        //
        //  settings/DriverNearBy mein `sirfYehDriver` (driver ki uid) aur
        //  `sirfYehDriverTak` (timestamp) ho, aur abhi us waqt se pehle ka
        //  samay ho, to order SIRF usi driver ko jaata hai. Waqt nikalte hi
        //  apne aap purana tarika (sabse paas wala). Band karna ho to
        //  dono field mita do.
        // =====================================================
        let sirfYehDriver = null;
        if (driverNearByData && driverNearByData.sirfYehDriver && driverNearByData.sirfYehDriverTak) {
          const tak = driverNearByData.sirfYehDriverTak;
          const takMs = typeof tak.toMillis === 'function' ? tak.toMillis() : Date.parse(tak);
          if (takMs && Date.now() < takMs) {
            sirfYehDriver = String(driverNearByData.sirfYehDriver);
            console.log('Sirf ek driver chalu: ' + sirfYehDriver + ' (tak ' + new Date(takMs).toISOString() + ')');
          }
        }

        let found = false; // [web:96]
        let sabsePaas = null; // { driver, distance }
        for (const doc of snapshot.docs) {
          const driver = doc.data(); // [web:96]
          driver.id = doc.id; // ensure id is available // [web:96]

          if (sirfYehDriver !== null && driver.id !== sirfYehDriver) {
            continue;
          }

          // Skip drivers locked to a vendor
          if (Object.prototype.hasOwnProperty.call(driver, 'vendorID') && driver.vendorID !== null && driver.vendorID !== '') {
            continue; // [web:96]
          }

          if (
            Object.prototype.hasOwnProperty.call(driver, 'fcmToken') &&
            driver.fcmToken !== null &&
            driver.fcmToken !== ''
          ) {
            if (
              Object.prototype.hasOwnProperty.call(driver, 'zoneId') &&
              zone_id !== null &&
              driver.zoneId !== zone_id
            ) {
              console.log(
                'Could not find an available driver in the zone #' +
                  zone_id +
                  ' for order #' +
                  change.after.ref.id
              ); // [web:96]
              continue; // [web:96]
            }

            if (driver.location && rejectedByDrivers.indexOf(driver.id) === -1) {
              const vendor = orderData.vendor; // [web:96]
              if (vendor) {
                const distance = distanceRadius(
                  driver.location.latitude,
                  driver.location.longitude,
                  vendor.latitude,
                  vendor.longitude
                ); // [web:96]
                console.log('Driver ' + (driver.email || driver.id) + ' dukaan se ' + Math.round(distance * 1000) + ' metre'); // [web:96]

                if (distance < kDistanceRadiusForDispatch && (sabsePaas === null || distance < sabsePaas.distance)) {
                  sabsePaas = { driver: driver, distance: distance };
                }
              }
            }
          }
        }

        if (sabsePaas !== null) {
          const driver = sabsePaas.driver;
          const distance = sabsePaas.distance;
          found = true; // [web:96]

          // Notify driver
          const time =
            Math.floor(orderAcceptRejectDuration / 60) +
            ':' +
            (orderAcceptRejectDuration % 60 ? orderAcceptRejectDuration % 60 : '00'); // [web:96]
          // =====================================================
          //  21 Aug 2026 — DRIVER KO APNI AWAAZ SUNAI HI NAHI DETI THI
          //
          //  Pehle yahan `notification:` bheja jaata tha. Aisa message
          //  aane par ANDROID KHUD notification bana deta hai aur app
          //  ka apna code CHALTA HI NAHI. Nateeja:
          //    - apni ringtone (new_order.mp3) kabhi bajti hi nahi thi
          //    - "Naya Order" wala channel istemal hi nahi hota tha
          //    - awaaz ek baar bhi nahi, aam 'ting' bajti thi
          //
          //  AB `data:` bhejte hain. Isse app ka background handler
          //  jagta hai aur WAHI notification banata hai — apni ringtone
          //  ke saath, aur FLAG_INSISTENT ke saath (awaaz tab tak bajti
          //  rahegi jab tak driver dekh na le).
          //
          //  `type: 'new_order_driver'` — driver app isi naam se
          //  pehchanta hai ki ye naya order hai
          //  (notification_service.dart -> _isOrderNotification).
          //
          //  priority high + ttl 5 min: order ka alert 10 minute baad
          //  pahunchne se koi fayda nahi.
          // =====================================================
          const message = {
            token: driver.fcmToken,
            data: {
              type: 'new_order_driver',
              orderId: String(orderId || ''),
              status: String((orderData && orderData.status) || ''),
              title: 'Naya order aaya hai',
              body: 'Order accept karne ke liye ' + time + ' minute hain',
            },
            android: {
              priority: 'high',
              ttl: 5 * 60 * 1000,
            },
            apns: {
              headers: { 'apns-priority': '10' },
              payload: {
                aps: {
                  alert: {
                    title: 'Naya order aaya hai',
                    body: 'Order accept karne ke liye ' + time + ' minute hain',
                  },
                  sound: 'default',
                  'content-available': 1,
                },
              },
            },
          }; // [web:96]

          try {
            const response = await admin.messaging().send(message); // [web:96]
            console.log('Notification Success:', response); // [web:96]
          } catch (error) {
            console.log('Notification Error:', error); // [web:96]
          }

          // ---------------------------------------------------------
          // Order ko 'Driver Pending' karo, AUR jawab ki deadline likho.
          //
          // Yahan pehle setTimeout laga tha: "itne second baad dekho,
          // driver ne accept nahi kiya to agla dhoondho". Par Cloud
          // Function apna kaam khatam karte hi band ho jaata hai, isliye
          // wo callback lagbhag kabhi chalta hi nahi tha. Nateeja: pehla
          // driver notification andekha kar de to order HAMESHA ke liye
          // 'Driver Pending' par pada rehta tha - na kisi doosre driver
          // ko jaata, na cancel hota, aur panel par koi error bhi nahi.
          //
          // Ab order par deadline likh di jaati hai, aur har minute
          // chalne wala driverRequestSweeper deadline nikalne par use
          // agle driver ke liye khol deta hai.
          // ---------------------------------------------------------
          try {
            const deadlineSeconds = orderAcceptRejectDuration > 0 ? orderAcceptRejectDuration : 60;
            await change.after.ref.set(
              {
                status: 'Driver Pending',
                pendingDriverId: driver.id,
                driverRequestedAt: admin.firestore.Timestamp.now(),
                driverRequestDeadline: admin.firestore.Timestamp.fromMillis(
                  Date.now() + deadlineSeconds * 1000
                ),
              },
              { merge: true }
            ); // [web:96]
          } catch (error) {
            console.log(error); // [web:96]
          }

          // Assign order to driver (multiple orders logic)
          try {
            let orderRequestData = []; // [web:96]
            if (Array.isArray(driver.orderRequestData)) {
              if (singleOrderReceive === false) {
                if (driver.orderRequestData.length === 0) {
                  orderRequestData.push(orderId); // [web:96]
                } else {
                  if (driver.orderRequestData.indexOf(orderId) === -1) {
                    driver.orderRequestData.push(orderId); // [web:96]
                  }
                  orderRequestData = driver.orderRequestData; // [web:96]
                }
              } else {
                orderRequestData.push(orderId); // [web:96]
              }
            } else {
              orderRequestData.push(orderId); // [web:96]
            }

            await firestore.collection('users').doc(driver.id).update({
              orderRequestData: orderRequestData,
            }); // [web:96]
          } catch (error) {
            console.log(error); // [web:96]
          }

          console.log(
            'Order sent to driver #' +
              driver.id +
              ' for order #' +
              change.after.ref.id +
              ' with distance at ' +
              distance
          ); // [web:96]
        }

        if (!found) {
          const currentTime = new Date(); // [web:96]
          const futureTime = new Date(currentTime.getTime() + orderAutoCancelDuration * 60 * 1000); // [web:96]
          const firebaseTimestamp = admin.firestore.Timestamp.fromDate(futureTime); // [web:96]
          // =====================================================
          //  26 Oct 2026 — SAB NE REJECT KIYA TO ORDER ATAK JAATA THA
          //
          //  rejectedByDrivers kabhi khaali nahi hoti thi. Sab driver mana
          //  kar dein to yahan koi nahi bachta, aur order 'Order Accepted' /
          //  'Driver Rejected' par chupchaap pada rehta — kisi ko dobara
          //  nahi dikhta.
          //
          //  AB: thodi der baad (DOBARA_MINUTE) sweeper list khaali karke
          //  order phir se sabse paas wale driver ko bhejta hai. Zyada se
          //  zyada DOBARA_KITNI_BAAR — warna mana karne wale driver ki ghanti
          //  bina ruke bajti rahegi. Purana driver app poora order
          //  dobara likh kar `dobaraBhejaGinti` mita sakta hai, isliye order
          //  ki umar (DOBARA_UMAR_MINUTE) ki hadd bhi hai.
          // =====================================================
          const DOBARA_MINUTE = 3;
          const DOBARA_KITNI_BAAR = 5;
          const DOBARA_UMAR_MINUTE = 45;
          const likhna = { orderAutoCancelAt: firebaseTimestamp };
          // Reject ke baad status 'Driver Pending' hi pada hai par ab koi
          // driver poochha hi nahi gaya — 'Order Accepted' karo, taaki sweeper
          // aur autoChase ise khula order samjhein.
          if (orderData.status === 'Driver Pending') likhna.status = 'Order Accepted';
          const ginti = Number(orderData.dobaraBhejaGinti || 0);
          const banaKab = orderData.createdAt && typeof orderData.createdAt.toMillis === 'function'
            ? orderData.createdAt.toMillis() : 0;
          const taaza = banaKab > 0 && Date.now() - banaKab < DOBARA_UMAR_MINUTE * 60 * 1000;
          if (rejectedByDrivers.length > 0 && ginti < DOBARA_KITNI_BAAR && taaza) {
            likhna.dobaraBhejoAt = admin.firestore.Timestamp.fromMillis(Date.now() + DOBARA_MINUTE * 60 * 1000);
            console.log('Order #' + orderId + ': sab ne mana kiya, ' + DOBARA_MINUTE + ' minute baad dobara (' + (ginti + 1) + '/' + DOBARA_KITNI_BAAR + ')');
          }
          await firestore.collection('restaurant_orders').doc(orderId).update(likhna); // [web:96]
          console.log('Could not find an available driver for order #' + change.after.ref.id); // [web:96]
        }
      } catch (error) {
        console.log(error); // [web:96]
      }

      return null; // [web:96]
    }

    if (orderData.status === 'Driver Accepted') {
      try {
        await change.after.ref.set({ status: 'Order Shipped' }, { merge: true }); // [web:96]
        console.log('Order #' + change.after.ref.id + ' was shipped'); // [web:96]
      } catch (error) {
        console.log(error); // [web:96]
      }
      return null; // [web:96]
    }

    return null; // [web:96]
  });

const distanceRadius = (lat1, lon1, lat2, lon2) => {
  if (lat1 === lat2 && lon1 === lon2) {
    return 0; // [web:96]
  } else {
    let radlat1 = (Math.PI * lat1) / 180; // [web:96]
    let radlat2 = (Math.PI * lat2) / 180; // [web:96]
    let theta = lon1 - lon2; // [web:96]
    let radtheta = (Math.PI * theta) / 180; // [web:96]
    let dist =
      Math.sin(radlat1) * Math.sin(radlat2) +
      Math.cos(radlat1) * Math.cos(radlat2) * Math.cos(radtheta); // [web:96]
    if (dist > 1) {
      dist = 1; // [web:96]
    }
    dist = Math.acos(dist); // [web:96]
    dist = (dist * 180) / Math.PI; // [web:96]
    dist = dist * 60 * 1.1515; // [web:96]
    dist = dist * 1.60934; // Convert to kilometers // [web:96]
    return dist; // [web:96]
  }
};

async function getDriverNearByData() {
  const snapshot = await firestore.collection('settings').doc('DriverNearBy').get(); // [web:96]
  return snapshot.data() || null; // [web:96]
}

async function getUserZoneId(address_lng, address_lat) {
  let zone_id = null; // [web:96]
  const zone_list = []; // [web:96]
  const snapshots = await firestore.collection('zone').where('publish', '==', true).get(); // [web:96]
  if (snapshots.docs.length > 0) {
    snapshots.docs.forEach((snapshot) => {
      const zone_data = snapshot.data(); // [web:96]
      zone_data.id = snapshot.id; // [web:96]
      zone_list.push(zone_data); // [web:96]
    }); // [web:96]
  }
  if (zone_list.length > 0) {
    for (let i = 0; i < zone_list.length; i++) {
      const zone = zone_list[i]; // [web:96]
      const vertices_x = []; // [web:96]
      const vertices_y = []; // [web:96]
      for (let j = 0; j < zone.area.length; j++) {
        const geopoint = zone.area[j]; // [web:96]
        vertices_x.push(geopoint.longitude); // [web:96]
        vertices_y.push(geopoint.latitude); // [web:96]
      }
      const points_polygon = vertices_x.length - 1; // [web:96]
      if (
        is_in_polygon(points_polygon, vertices_x, vertices_y, address_lng, address_lat)
      ) {
        zone_id = zone.id; // [web:96]
        console.log('Matched zone id by address', zone_id); // [web:96]
        break; // [web:96]
      }
    }
  }
  return zone_id; // [web:96]
}

// Ray casting algorithm for point-in-polygon (converted to JS identifiers)
function is_in_polygon(points_polygon, vertices_x, vertices_y, longitude_x, latitude_y) {
  let c = false; // [web:96]
  for (let i = 0, j = points_polygon; i < points_polygon; j = i++) {
    const point = i; // [web:96]
    const yi = vertices_y[point]; // [web:96]
    const yj = vertices_y[j]; // [web:96]
    const xi = vertices_x[point]; // [web:96]
    const xj = vertices_x[j]; // [web:96]
    const intersects =
      yi > latitude_y !== yj > latitude_y &&
      longitude_x < ((xj - xi) * (latitude_y - yi)) / (yj - yi) + xi; // [web:96]
    if (intersects) c = !c; // [web:96]
  }
  return c; // [web:96]
}
