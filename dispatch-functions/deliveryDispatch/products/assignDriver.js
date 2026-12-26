const functions = require('firebase-functions');
const admin = require('firebase-admin');

const firestore = admin.firestore();

/*
 * assignOrderToDriver — panel se kisi order ko chune hue delivery man ko dena,
 * aur galat aadmi ne le liya ho to badal dena.
 *
 * 21 August 2026. Sachin: "order ko assign karne ka, aur agar galti se kisi
 * galat delivery man ne order le liya hai to uska assign change karke kisi aur
 * delivery man ko assign karne ka."
 *
 * NAYA APK KYUN NAHI CHAHIYE
 * -------------------------
 * Driver app apna order in do jagah se uthata hai (home_controller.dart):
 *   - `users/<driver>.inProgressOrderID`  -> chalu order
 *   - `users/<driver>.orderRequestData`   -> jo order abhi poocha ja raha hai
 * Aur order par `driverID` likha hota hai. Jab driver khud accept karta hai to
 * app bilkul yahi teen cheezein likhta hai. Ye function wahi karta hai — bas
 * server se. Isliye phone par laga hua app waise ka waisa chalta rehta hai.
 *
 * KAUN BULA SAKTA HAI
 * -------------------
 * Sirf panel ka SERVER, `x-admin-secret` header ke saath. Wahi tarika jo
 * `deleteUser` ke liye pehle se hai — secret browser tak kabhi nahi jaata,
 * aur panel apna login pehle jaanchta hai. Secret
 * `cloud-functions/deliveryDispatch/.env` me hai (git se bahar).
 *
 * STATUS KE SAATH CHHED-CHHAD NAHI
 * --------------------------------
 * Order agar pehle hi raaste me hai ('Order Shipped' / 'In Transit') to uska
 * status waisa hi rehta hai — sirf driver badalta hai. Status sirf tab
 * 'Driver Accepted' kiya jaata hai jab order abhi kisi driver ka hua hi nahi
 * ('Order Accepted' / 'Driver Pending' / 'Driver Rejected'). Us haalat me
 * deliveryDispatch use apne aap 'Order Shipped' kar dega — theek waise hi
 * jaise driver khud accept karta.
 *
 * PURANA DRIVER `rejectedByDrivers` ME DAALA JAATA HAI
 * ---------------------------------------------------
 * Warna auto-dispatch wahi order thodi der baad usi aadmi ko wapas de sakta hai.
 */

const KHATAM = ['Order Completed', 'Order Cancelled', 'Order Rejected'];
const ABHI_KISI_KA_NAHI = ['Order Accepted', 'Driver Pending', 'Driver Rejected'];

function jawab(res, code, body) {
  res.status(code).json(body);
  return null;
}

/** Panel ka server hi bula raha hai ya koi aur — constant-time jaanch. */
function panelKaCall(req) {
  const expected = process.env.ADMIN_API_SECRET || process.env.ADMIN_DELETE_SECRET;
  if (!expected) return false;
  const provided = req.headers && req.headers['x-admin-secret'];
  if (!provided) return false;
  const a = Buffer.from(String(provided));
  const b = Buffer.from(String(expected));
  if (a.length !== b.length) return false;
  return require('crypto').timingSafeEqual(a, b);
}

/** Kisi bhi haalat me ek saaf array lautao (purane data me string/null bhi mila hai). */
function listBanao(value) {
  if (Array.isArray(value)) return value.slice();
  if (value === null || value === undefined || value === '') return [];
  return [value];
}

/** Driver ki list se ek order id hatao. Kuch badla to true. */
async function driverSeHatao(driverId, orderId) {
  if (!driverId) return false;
  try {
    const snap = await firestore.collection('users').doc(driverId).get();
    if (!snap.exists) return false;
    const u = snap.data();

    const req = listBanao(u.orderRequestData).filter((x) => String(x) !== String(orderId));
    const prog = listBanao(u.inProgressOrderID).filter((x) => String(x) !== String(orderId));

    await firestore.collection('users').doc(driverId).update({
      orderRequestData: req,
      inProgressOrderID: prog,
    });
    return true;
  } catch (error) {
    console.log('assignOrderToDriver: purane driver ' + driverId + ' ki list saaf nahi hui:', error);
    return false;
  }
}

/** Ek notification bhejo. Fail ho to sirf log — assign phir bhi ho chuka hai. */
async function bhejo(token, type, title, body, orderId) {
  if (!token) return;
  try {
    await admin.messaging().send({
      token: token,
      // Data-only — taaki app ka apna code chale aur apni ghanti bajaye.
      // (Kyun zaroori hai, uski poori kahani delivery.js me likhi hai.)
      data: {
        type: String(type),
        orderId: String(orderId),
        title: String(title),
        body: String(body),
      },
      android: { priority: 'high', ttl: 5 * 60 * 1000 },
      apns: {
        headers: { 'apns-priority': '10' },
        payload: { aps: { alert: { title: title, body: body }, sound: 'default', 'content-available': 1 } },
      },
    });
  } catch (error) {
    console.log('assignOrderToDriver: notification nahi gaya (' + type + '):', error.message);
  }
}

exports.assignOrderToDriver = functions.https.onRequest(async (req, res) => {
  if (req.method !== 'POST') {
    return jawab(res, 405, { success: false, error: 'POST hi chalega.' });
  }
  if (!panelKaCall(req)) {
    console.log('assignOrderToDriver: galat ya gayab secret - mana kar diya.');
    return jawab(res, 403, { success: false, error: 'Ijaazat nahi hai.' });
  }

  const body = req.body || {};
  const orderId = body.orderId ? String(body.orderId) : '';
  const driverId = body.driverId ? String(body.driverId) : '';

  if (!orderId || !driverId) {
    return jawab(res, 422, { success: false, error: 'orderId aur driverId dono chahiye.' });
  }

  // ---- Order ----
  const orderRef = firestore.collection('restaurant_orders').doc(orderId);
  const orderSnap = await orderRef.get();
  if (!orderSnap.exists) {
    return jawab(res, 404, { success: false, error: 'Ye order mila hi nahi.' });
  }
  const order = orderSnap.data();

  if (KHATAM.indexOf(order.status) !== -1) {
    return jawab(res, 409, {
      success: false,
      error: 'Ye order "' + order.status + '" ho chuka hai, ab delivery man nahi badal sakte.',
    });
  }
  if (order.takeAway === true) {
    return jawab(res, 409, { success: false, error: 'Ye takeaway order hai, ismein delivery man hota hi nahi.' });
  }

  // ---- Naya driver ----
  const driverSnap = await firestore.collection('users').doc(driverId).get();
  if (!driverSnap.exists) {
    return jawab(res, 404, { success: false, error: 'Ye delivery man mila hi nahi.' });
  }
  const driver = driverSnap.data();
  if (driver.role !== 'driver') {
    return jawab(res, 422, { success: false, error: 'Ye aadmi delivery man hai hi nahi.' });
  }

  const puranaDriverId = order.driverID || order.pendingDriverId || null;
  if (puranaDriverId && String(puranaDriverId) === driverId) {
    return jawab(res, 200, {
      success: true,
      badla: false,
      message: 'Ye order pehle se hi isi delivery man ka hai.',
    });
  }

  // ---- Purane driver ke phone se hatao ----
  if (puranaDriverId) {
    await driverSeHatao(String(puranaDriverId), orderId);
  }

  // ---- Naye driver ke phone par daalo (wahi jo app accept par karta hai) ----
  const req2 = listBanao(driver.orderRequestData).filter((x) => String(x) !== orderId);
  const prog2 = listBanao(driver.inProgressOrderID).filter((x) => String(x) !== orderId);
  prog2.push(orderId);
  await firestore.collection('users').doc(driverId).update({
    orderRequestData: req2,
    inProgressOrderID: prog2,
  });

  // ---- Order par likho ----
  const rejected = listBanao(order.rejectedByDrivers);
  if (puranaDriverId && rejected.indexOf(puranaDriverId) === -1) {
    rejected.push(puranaDriverId);
  }

  const naya = {
    driverID: driverId,
    driver: driver,
    rejectedByDrivers: rejected,
    pendingDriverId: admin.firestore.FieldValue.delete(),
    driverRequestDeadline: admin.firestore.FieldValue.delete(),
    assignedByAdminAt: admin.firestore.Timestamp.now(),
  };

  // Raaste me pade order ka status chhedna nahi — sirf driver badalna hai.
  if (ABHI_KISI_KA_NAHI.indexOf(order.status) !== -1) {
    naya.status = 'Driver Accepted';
  }

  await orderRef.set(naya, { merge: true });

  const naam = ((driver.firstName || '') + ' ' + (driver.lastName || '')).trim() || driverId;
  console.log(
    'assignOrderToDriver: order ' + orderId + ' ab ' + naam + ' (' + driverId + ') ka hai' +
    (puranaDriverId ? ', pehle ' + puranaDriverId + ' ka tha' : '') +
    ', status ' + (naya.status || order.status)
  );

  // ---- Notification ----
  // Naye driver ko order wale channel par (ghanti bajti rahegi).
  await bhejo(
    driver.fcmToken,
    'new_order_driver',
    'Aapko ek order diya gaya hai',
    'Office se ye order aapke naam kar diya gaya hai',
    orderId
  );

  // Purane driver ko saada notification — taaki wo aage na jaye.
  if (puranaDriverId) {
    try {
      const p = await firestore.collection('users').doc(String(puranaDriverId)).get();
      if (p.exists) {
        await bhejo(
          p.data().fcmToken,
          'order_reassigned',
          'Order aapse hata diya gaya',
          'Ye order ab kisi aur delivery man ko de diya gaya hai',
          orderId
        );
      }
    } catch (error) {
      console.log('assignOrderToDriver: purane driver ko khabar nahi ja payi:', error.message);
    }
  }

  return jawab(res, 200, {
    success: true,
    badla: true,
    driverId: driverId,
    driverName: naam,
    puranaDriverId: puranaDriverId,
    status: naya.status || order.status,
  });
});
