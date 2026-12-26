// ============================================================================
//  Driver ke alert ka ASLI raste se test — deliveryDispatch ke through
// ----------------------------------------------------------------------------
//  test-driver-alert.js seedha FCM bhejta hai (sirf app ka hissa parkhta hai).
//  Ye alag hai: ye ek naqli order banata hai jiska status "Order Accepted" hai,
//  jisse Cloud Function `deliveryDispatch` sach mein chalta hai aur wahi push
//  bhejta hai jo asli order par jaata hai.
//
//  Yaani ye poori zanjeer parkhta hai: Firestore -> Cloud Function -> FCM ->
//  driver app -> poori screen.
//
//  Dhaancha sahi rahe isliye naqli order ASLI order ki nakal banta hai.
//
//  Chalane ka tarika:
//    $env:NODE_PATH="D:\Pawanveg Food With Claude\firebase\functions\node_modules"
//    node "D:\Pawanveg Food With Claude\firebase\tools\test-driver-dispatch.js" 1
//
//  Dhyan: dispatch order ka status "Driver Pending" kar deta hai aur driver ke
//  paas asli accept/reject aata hai. Test order aakhir mein khud mit jaata hai.
// ============================================================================
// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const KEY = process.env.SA_KEY ||
  'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
admin.initializeApp({ credential: admin.credential.cert(require(KEY)) });
const db = admin.firestore();

const VENDOR_ID = process.env.VENDOR_ID || 'OOqKgILSpbX04pZ4KlN1';
const WAIT_SEC = Number(process.env.WAIT_SEC || 45);
const TEST_ID = 'zz_test_dispatch_' + (process.argv[2] || '1');

(async () => {
  const prevSnap = await db.collection('restaurant_orders')
    .where('vendorID', '==', VENDOR_ID)
    .orderBy('createdAt', 'desc').limit(1).get();
  if (prevSnap.empty) throw new Error('is dukaan ka koi purana order nahi mila');

  const sample = prevSnap.docs[0];
  console.log('nakal is order ki:', sample.id);

  const order = Object.assign({}, sample.data(), {
    id: TEST_ID,
    // "Order Accepted" = dukaan ne accept kar liya -> ab driver dhoondho
    status: 'Order Accepted',
    createdAt: admin.firestore.Timestamp.now(),
    driverID: null,
    rejectedByDrivers: [],
    takeAway: false,
    _isTestDoc: true,
  });

  console.log('test order bana raha hoon:', TEST_ID, '(status: Order Accepted)');
  await db.collection('restaurant_orders').doc(TEST_ID).set(order);
  console.log('ban gaya — deliveryDispatch chalna chahiye aur driver ko push jaana chahiye.');

  console.log(`${WAIT_SEC} second ruk raha hoon...`);
  await new Promise(r => setTimeout(r, WAIT_SEC * 1000));

  const after = await db.collection('restaurant_orders').doc(TEST_ID).get();
  if (after.exists) {
    const a = after.data();
    console.log('\nab order ka status :', JSON.stringify(a.status));
    console.log('driverID           :', a.driverID || '(koi nahi)');
  }

  await db.collection('restaurant_orders').doc(TEST_ID).delete();
  console.log('test order mita diya.');

  // -------------------------------------------------------------------------
  //  ZAROORI: driver ke record se bhi is test ki id hatao
  //
  //  settings/DriverNearBy mein `singleOrderReceive: true` hai. Matlab
  //  deliveryDispatch us driver ko SKIP kar deta hai jiske orderRequestData
  //  mein pehle se koi order pada ho.
  //
  //  Sirf order document mita dena kaafi NAHI hai — driver ke andar id reh
  //  jaati hai aur wo hamesha ke liye "busy" ho jaata hai. Uske baad use
  //  koi naya order milta hi nahi, aur kahin koi error bhi nahi dikhta.
  //  (Ek baar aisa ho chuka hai, isliye ye yahan likha hai.)
  // -------------------------------------------------------------------------
  const drivers = await db.collection('users').where('role', '==', 'driver').get();
  for (const d of drivers.docs) {
    const reqs = Array.isArray(d.data().orderRequestData) ? d.data().orderRequestData : [];
    if (!reqs.includes(TEST_ID)) continue;
    await d.ref.update({ orderRequestData: reqs.filter(x => x !== TEST_ID) });
    console.log('driver ke record se bhi hata diya:', d.id);
  }

  process.exit(0);
})().catch(e => { console.error('Error:', e.message); process.exit(1); });
