const functions = require('firebase-functions');
const admin = require('firebase-admin');

const firestore = admin.firestore();

/*
 * driverRequestSweeper - har minute chalta hai.
 *
 * KYUN ZAROORI HAI
 *
 * Dispatch ek waqt mein sirf EK driver ko order bhejta hai aur order ko
 * 'Driver Pending' kar deta hai. "Agar us driver ne itne second mein accept
 * nahi kiya to agla dhoondho" wala kaam pehle setTimeout se likha tha - par
 * Cloud Function apna kaam khatam karte hi band ho jaata hai, isliye wo
 * callback lagbhag kabhi chalta hi nahi tha.
 *
 * Nateeja: pehla driver notification andekha kar de to order HAMESHA ke liye
 * 'Driver Pending' par pada rehta tha. Na kisi doosre driver ko jaata, na
 * cancel hota, aur panel par koi error bhi nahi dikhta tha.
 *
 * Ab dispatch order par deadline likh deta hai (pendingDriverId +
 * driverRequestDeadline), aur ye function har minute dekhta hai ki kis order
 * ki deadline nikal gayi. Aise order ko wo:
 *   1. us driver ko rejectedByDrivers me daal deta hai (taaki wahi driver
 *      dobara na chuna jaye),
 *   2. us driver ki orderRequestData se order hata deta hai,
 *   3. status wapas 'Order Accepted' kar deta hai - jisse dispatch dobara
 *      chalta hai aur AGLA driver dhoondha jaata hai.
 *
 * SURAKSHA
 * - Sirf un order ko chhua jaata hai jinpar hamari nayi deadline likhi hai.
 *   Purane atke hue order (jo is fix se pehle ke hain) jaan-boojh kar chhode
 *   jaate hain - unke baare me alag se faisla lena hai.
 * - Ek baar me 50 se zyada order nahi.
 * - Loop nahi banta: ye function sirf 'Driver Pending' wale order dekhta hai,
 *   aur koi driver na mile to dispatch status 'Order Accepted' hi chhod deta
 *   hai, 'Driver Pending' nahi.
 */
exports.driverRequestSweeper = functions.pubsub
  .schedule('every 1 minutes')
  .onRun(async () => {
    const nowMillis = Date.now();
    const MAX_PER_RUN = 50;

    // ========================================================================
    //  BEKAAR KA KHARCHA (21 Aug 2026 mein theek kiya)
    //
    //  PEHLE: har minute SAARE 'Driver Pending' order kheenche jaate the — bina
    //  kisi limit ke. Unme se zyadatar purane order the jinpar `driverRequestDeadline`
    //  hai hi nahi; unhe neeche `skippedOld` karke chhod diya jaata tha — PAR
    //  PADHA to jaa hi chuka tha. Har minute. Din bhar. Har mahine hazaaron
    //  bekaar read, jinka paisa lagta hai.
    //
    //  AB: seedha wahi order maangte hain jinki deadline nikal chuki hai.
    //  Firestore aise document apne aap chhod deta hai jinme wo field HAI HI NAHI —
    //  yaani purane order khud-ba-khud bahar. Ye ek hi field wali shart hai,
    //  isliye koi naya composite index banane ki zaroorat nahi.
    //
    //  `status` ki jaanch neeche code mein hoti hai (query mein daalte to naya
    //  index chahiye hota).
    // ========================================================================
    let snapshot;
    try {
      snapshot = await firestore
        .collection('restaurant_orders')
        .where('driverRequestDeadline', '<=', admin.firestore.Timestamp.now())
        .orderBy('driverRequestDeadline', 'asc')
        .limit(MAX_PER_RUN * 2)
        .get();
    } catch (error) {
      console.log('sweeper: order padhne me dikkat:', error);
      return null;
    }

    let checked = 0;
    let reopened = 0;
    let skippedOld = 0;

    for (const doc of snapshot.docs) {
      if (reopened >= MAX_PER_RUN) break;

      const order = doc.data();
      const deadline = order.driverRequestDeadline;

      // Pehle ye shart query mein thi. Ab query sirf deadline par hai (taaki
      // naya index na banana pade), isliye status ki jaanch yahan.
      if (order.status !== 'Driver Pending') {
        skippedOld++;
        continue;
      }

      // Purane order jinpar deadline hai hi nahi - inhe chhod do.
      if (!deadline || typeof deadline.toMillis !== 'function') {
        skippedOld++;
        continue;
      }

      checked++;
      if (deadline.toMillis() > nowMillis) continue; // abhi waqt bacha hai

      // Order ko agle driver ke liye khol do - isse dispatch dobara chalta hai.
      if (await reopenOrder(doc, order, 'samay par jawab nahi diya')) reopened++;
    }

    // ========================================================================
    //  DOOSRA PASS — "deadline hi mita di gayi" wale order (21 Aug 2026 shaam)
    //
    //  ASLI DIKKAT: purana driver app (`updateDriverOrder()`) app khulte hi
    //  pichhle 3 ghante ke SAARE order uthakar unpar POORA document dobara
    //  likh deta hai. Us app ke order ke dhaanche me `pendingDriverId` aur
    //  `driverRequestDeadline` hain hi nahi — isliye wo MIT JAATE hain,
    //  jabki `status` 'Driver Pending' hi pada rehta hai.
    //
    //  Nateeja: upar wali query (jo deadline par tiki hai) us order ko kabhi
    //  dekh hi nahi paati. Order hamesha ke liye atak jaata hai — na agle
    //  driver ko jaata, na cancel hota, na panel par koi error.
    //
    //  Saabit (21 Aug): order 6d18740c ko sweeper ne 14:42:03 par khola, aur
    //  usi order par `triggerDelivery = 14:42:24` likha mila — yaani khulne ke
    //  21 second baad kisi purane app ne aakar deadline mita di.
    //
    //  ISLIYE: yahan seedha `createdAt` se taaza order maangte hain aur jo
    //  'Driver Pending' par bina deadline ke pade hain, unhe khol dete hain.
    //
    //  ⚠️ SIRF TAAZA ORDER. Us waqt 142 order is haalat me the, jinme 130
    //  saat din se purane the. Bina samay ki seema ke ye function un sab ki
    //  ghanti driver ke phone par baja deta — isliye seema zaroori hai.
    //
    //  Loop nahi banta: har chakkar me driver `rejectedByDrivers` me jud jaata
    //  hai, aur jab koi driver bachta hi nahi to dispatch status 'Order
    //  Accepted' chhod deta hai — jise ye pass dekhta hi nahi (sirf 'Driver
    //  Pending' dekhta hai).
    // ========================================================================
    const TAAZA_GHANTE = 3;
    const cutoff = admin.firestore.Timestamp.fromMillis(nowMillis - TAAZA_GHANTE * 60 * 60 * 1000);

    let bina = 0;
    try {
      const recent = await firestore
        .collection('restaurant_orders')
        .where('createdAt', '>=', cutoff)
        .orderBy('createdAt', 'asc')
        .limit(200)
        .get();

      for (const doc of recent.docs) {
        if (reopened >= MAX_PER_RUN) break;
        const order = doc.data();
        if (order.status !== 'Driver Pending') continue;
        if (order.driverRequestDeadline) continue; // pehla pass ise sambhal lega
        if (order.driverID) continue;              // driver mil chuka hai
        bina++;
        if (await reopenOrder(doc, order, 'deadline mita di gayi thi')) reopened++;
      }
    } catch (error) {
      console.log('sweeper: taaza order padhne me dikkat:', error);
    }

    // ========================================================================
    //  TEESRA PASS — "sab driver ne mana kar diya" wale order (26 Oct 2026)
    //
    //  Dispatch ko koi driver na bache (sab rejectedByDrivers mein) to wo
    //  order par `dobaraBhejoAt` likh deta hai. Waqt aane par yahan list
    //  khaali karke status 'Order Accepted' karte hain — rejectedByDrivers
    //  badalne se dispatch dobara chalta hai aur sabse paas wale ko bhejta hai.
    //
    //  Ek hi field par query, isliye naya index nahi chahiye.
    // ========================================================================
    let dobara = 0;
    try {
      const sabNeMana = await firestore
        .collection('restaurant_orders')
        .where('dobaraBhejoAt', '<=', admin.firestore.Timestamp.now())
        .limit(MAX_PER_RUN)
        .get();

      for (const doc of sabNeMana.docs) {
        const order = doc.data();
        const abBhiKhula =
          (order.status === 'Order Accepted' || order.status === 'Driver Rejected') && !order.driverID;
        try {
          if (!abBhiKhula) {
            // Order aage badh gaya ya cancel ho gaya — bas nishaan hatao
            await doc.ref.update({ dobaraBhejoAt: admin.firestore.FieldValue.delete() });
            continue;
          }
          await doc.ref.update({
            status: 'Order Accepted',
            rejectedByDrivers: [],
            dobaraBhejoAt: admin.firestore.FieldValue.delete(),
            dobaraBhejaGinti: admin.firestore.FieldValue.increment(1),
          });
          dobara++;
          console.log('sweeper: order ' + doc.id + ' sab ne mana kiya tha, dobara sab driver ke liye khola');
        } catch (error) {
          console.log('sweeper: order ' + doc.id + ' dobara kholne me dikkat:', error);
        }
      }
    } catch (error) {
      console.log('sweeper: sab-ne-mana wale order padhne me dikkat:', error);
    }

    console.log(
      'sweeper: ' + dobara + " 'sab ne mana' wale order dobara khole"
    );
    console.log(
      'sweeper: ' + snapshot.size + " order 'Driver Pending' par the, " +
      checked + ' par deadline thi, ' + bina + ' ki deadline mit chuki thi, ' +
      reopened + ' khole gaye, ' + skippedOld + ' purane (deadline ke bina) chhode gaye'
    );
    return null;
  });

/*
 * Ek order ko agle driver ke liye khol deta hai:
 *   1. maujuda driver ko rejectedByDrivers me daalta hai (dobara na chuna jaye)
 *   2. us driver ki orderRequestData se order hata deta hai
 *   3. status wapas 'Order Accepted' karta hai - isse dispatch dobara chalta hai
 *
 * true lautata hai agar order khul gaya.
 */
async function reopenOrder(doc, order, wajah) {
  const driverId = order.pendingDriverId;
  const rejected = Array.isArray(order.rejectedByDrivers) ? order.rejectedByDrivers.slice() : [];
  if (driverId && rejected.indexOf(driverId) === -1) {
    rejected.push(driverId);
  }

  // Us driver ke phone se order hata do.
  if (driverId) {
    try {
      const driverDoc = await firestore.collection('users').doc(driverId).get();
      const driverData = driverDoc.data();
      if (driverData && Array.isArray(driverData.orderRequestData)) {
        await firestore
          .collection('users')
          .doc(driverId)
          .update({
            orderRequestData: driverData.orderRequestData.filter((oid) => oid !== doc.id),
          });
      }
    } catch (error) {
      console.log('sweeper: driver ' + driverId + ' ki list saaf nahi hui:', error);
    }
  }

  try {
    await doc.ref.set(
      {
        status: 'Order Accepted',
        rejectedByDrivers: rejected,
        pendingDriverId: admin.firestore.FieldValue.delete(),
        driverRequestDeadline: admin.firestore.FieldValue.delete(),
      },
      { merge: true }
    );
    console.log(
      'sweeper: order ' + doc.id + ' (' + wajah + ') agle driver ke liye khola gaya, purana driver ' + (driverId || '-')
    );
    return true;
  } catch (error) {
    console.log('sweeper: order ' + doc.id + ' kholne me dikkat:', error);
    return false;
  }
}
