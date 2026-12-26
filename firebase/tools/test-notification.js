// Notification ka end-to-end test.
// Ek naqli order banata hai (id "zz_test_notification_"), jisse Cloud Function
// chalta hai aur grahak ko notification jaana chahiye. Test ke baad khud hi
// mita deta hai, taaki asli order ki list mein kachra na rahe.
// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const KEY = process.env.SA_KEY ||
  'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
admin.initializeApp({ credential: admin.credential.cert(require(KEY)) });
const db = admin.firestore();

const TEST_ID = 'zz_test_notification_' + process.argv[2];

(async () => {
  // asli order se grahak/dukaan ki jaankari udhaar le lo
  const real = (await db.collection('restaurant_orders')
    .orderBy('createdAt', 'desc').limit(1).get()).docs[0].data();

  console.log('test order bana raha hoon:', TEST_ID);
  await db.collection('restaurant_orders').doc(TEST_ID).set({
    id: TEST_ID,
    status: 'Order Completed',        // -> grahak ko "driver_completed" jayega
    authorID: real.authorID,
    author: real.author,
    vendorID: real.vendorID,
    vendor: real.vendor,
    driverID: real.driverID,
    products: [],
    totalAmount: 1,
    createdAt: admin.firestore.Timestamp.now(),
    takeAway: false,
    isPosOrder: false,
    _isTestDoc: true,
  });
  console.log('ban gaya. Cloud Function ko chalne ka waqt de raha hoon...');

  await new Promise(r => setTimeout(r, 25000));

  console.log('test order mita raha hoon...');
  await db.collection('restaurant_orders').doc(TEST_ID).delete();
  console.log('mit gaya.');
  process.exit(0);
})().catch(e => { console.error('Error:', e.message); process.exit(1); });
