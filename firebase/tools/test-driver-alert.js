// ============================================================================
//  Driver ke "naya order" alert ka test — seedha FCM se
// ----------------------------------------------------------------------------
//  Ye BILKUL wahi message bhejta hai jo deliveryDispatch (Cloud Function)
//  driver ko bhejta hai — data-only + high priority.
//
//  Firestore mein kuch likhta NAHI hai, isliye:
//    - kisi asli order par koi asar nahi padta
//    - Cloud Function deploy kiye bina bhi app ka hissa test ho jaata hai
//    - driver ka app login na ho tab bhi chalta hai (token seedha dete hain)
//
//  Chalane ka tarika:
//    $env:NODE_PATH="D:\Pawanveg Food With Claude\firebase\functions\node_modules"
//    $env:DRIVER_TOKEN="<phone ka fcm token>"
//    node "D:\Pawanveg Food With Claude\firebase\tools\test-driver-alert.js"
//
//  Token kahan se milega (phone USB se juda ho):
//    adb shell run-as com.pawanveg.driver.test cat shared_prefs/com.google.android.gms.appid.xml
//
//  Ya DRIVER_TOKEN na dein to `users` collection se pehla driver utha lega
//  jiska fcmToken maujood hai.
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

const ORDER_ID = process.argv[2] || ('test-driver-' + (process.argv[3] || '1'));

(async () => {
  let token = process.env.DRIVER_TOKEN;

  if (!token) {
    const snap = await db.collection('users').where('role', '==', 'driver').get();
    const withToken = snap.docs.filter(d => d.data().fcmToken);
    if (withToken.length === 0) throw new Error('koi driver nahi mila jiska fcmToken ho');
    const u = withToken[0];
    token = u.data().fcmToken;
    console.log('driver :', `${u.data().firstName || ''} ${u.data().lastName || ''}`.trim(), `(${u.id})`);
  } else {
    console.log('driver : DRIVER_TOKEN se (seedha phone ka token)');
  }
  console.log('token  :', token.slice(0, 22) + '...');

  const title = 'Naya order aaya hai';
  const body = 'Order accept karne ke liye 2 minute hain';

  await admin.messaging().send({
    token: token,
    data: {
      type: 'new_order_driver',
      orderId: String(ORDER_ID),
      title: title,
      body: body,
      customerName: 'Test Grahak',
      itemsSummary: '2 x Paneer Tikka, 3 x Butter Naan',
      amount: 'Rs 560',
      paymentMethod: 'cod',
      vendorTitle: 'Pawanveg',
    },
    android: { priority: 'high', ttl: 5 * 60 * 1000 },
    apns: {
      headers: { 'apns-priority': '10' },
      payload: { aps: { alert: { title, body }, sound: 'default', 'content-available': 1 } },
    },
  });

  console.log('\nbhej diya — driver ke phone par alert aana chahiye. order:', ORDER_ID);
  process.exit(0);
})().catch(e => { console.error('Error:', e.message); process.exit(1); });
