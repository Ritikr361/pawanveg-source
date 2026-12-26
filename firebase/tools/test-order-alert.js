// ============================================================================
//  Dukaan ke "naya order" alert ka end-to-end test
// ----------------------------------------------------------------------------
//  Ek naqli order banata hai jiska status "Order Placed" hai. Us se
//  orderNotifications wala Cloud Function chalta hai, jo dukaan ko data-only
//  push bhejta hai, jisse app ka background handler jagta hai aur poori-screen
//  wala alert khulta hai.
//
//  Chalane ka tarika (firebase\functions ke node_modules chahiye):
//    $env:NODE_PATH="D:\Pawanveg Food With Claude\firebase\functions\node_modules"
//    node "D:\Pawanveg Food With Claude\firebase\tools\test-order-alert.js" 1
//
//  Driver wala function "Order Placed" par kuch nahi karta, isliye kisi driver
//  ko notification nahi jayega. Test order aakhir mein khud mit jaata hai.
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

// Kis dukaan par bhejna hai (test Firebase ki "Pawanveg" dukaan)
const VENDOR_ID = process.env.VENDOR_ID || 'OOqKgILSpbX04pZ4KlN1';
const WAIT_SEC = Number(process.env.WAIT_SEC || 40);

const TEST_ID = 'zz_test_alert_' + (process.argv[2] || '1');

(async () => {
  const vSnap = await db.collection('vendors').doc(VENDOR_ID).get();
  if (!vSnap.exists) throw new Error('dukaan nahi mili: ' + VENDOR_ID);
  const vendor = vSnap.data();

  // Dukaan ka malik — isi ke fcmToken par notification jaata hai
  const uSnap = await db.collection('users').doc(String(vendor.author)).get();
  const token = uSnap.exists ? uSnap.data().fcmToken : null;
  console.log('dukaan  :', vendor.title);
  console.log('malik   :', vendor.author);
  console.log('token   :', token ? token.slice(0, 22) + '...' : 'NAHI HAI — alert nahi aayega!');

  // -------------------------------------------------------------------------
  //  Naqli order = ASLI order ki nakal
  //
  //  Pehle yahan haath se order banaya jaata tha. Dikkat ye thi ki uska
  //  dhaancha asli order jaisa nahi hota — koi field number chahiye thi aur
  //  text chali gayi, koi field thi hi nahi. Nateeja: dukaan ki order list
  //  hi toot jaati thi ("FormatException: Invalid double") aur test ka
  //  matlab hi khatam ho jaata tha.
  //
  //  Isliye ab usi dukaan ka sabse naya asli order utha kar uski nakal
  //  banate hain, aur sirf id / status / waqt badalte hain. Isse dhaancha
  //  hamesha bilkul sahi rehta hai.
  // -------------------------------------------------------------------------
  const prevSnap = await db.collection('restaurant_orders')
    .where('vendorID', '==', VENDOR_ID)
    .orderBy('createdAt', 'desc').limit(1).get();
  if (prevSnap.empty) {
    throw new Error('is dukaan ka koi purana order nahi mila — nakal kis cheez ki banayein?');
  }
  const sample = prevSnap.docs[0];
  console.log('nakal is order ki:', sample.id);

  const order = Object.assign({}, sample.data(), {
    id: TEST_ID,
    status: 'Order Placed',
    createdAt: admin.firestore.Timestamp.now(),
    driverID: null,
    _isTestDoc: true,
  });

  console.log('\ntest order bana raha hoon:', TEST_ID);
  await db.collection('restaurant_orders').doc(TEST_ID).set(order);
  console.log('ban gaya — ab dukaan ke phone par alert aana chahiye.');

  console.log(`${WAIT_SEC} second ruk raha hoon...`);
  await new Promise(r => setTimeout(r, WAIT_SEC * 1000));

  await db.collection('restaurant_orders').doc(TEST_ID).delete();
  console.log('test order mita diya.');
  process.exit(0);
})().catch(e => { console.error('Error:', e.message); process.exit(1); });
