// Refund wale Cloud Function ki poori jaanch.
//
// Kya jaancha jaata hai:
//   1. Prepaid order reject -> grahak ke wallet mein POORA paisa wapas
//   2. Wallet mein entry bhi banti hai (hisaab ke liye)
//   3. DO BAAR refund nahi hota (sabse zaroori - paise ka kaam hai)
//   4. COD order par kuch nahi hota (paisa liya hi nahi tha)
//   5. Cancel par bhi wahi kaam hota hai
//
// Ye tool apna NAQLI order banata hai (asli order ki nakal) aur aakhir mein
// sab kuch - order, wallet entry, aur grahak ka balance - wapas theek kar
// deta hai.
//
// Chalane ka tarika (koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-refund.js"

// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const sa = require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });
const db = admin.firestore();

const GRAHAK = 'S7W3kS9tRcdRea7gOOlEM1SdRSF3';   // Ritik Rathod
const VENDOR_ID = 'OOqKgILSpbX04pZ4KlN1';        // Pawanveg Food

let sab = true;
function batao(naam, theek, extra) {
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(52)} | ${extra || ''}`);
}

const ruko = (ms) => new Promise((r) => setTimeout(r, ms));

/** Function ko chalne ka waqt do, aur beech-beech mein dekhte raho */
async function waitFor(check, seconds) {
  for (let i = 0; i < seconds * 2; i++) {
    if (await check()) return true;
    await ruko(500);
  }
  return false;
}

async function walletBalance() {
  const s = await db.collection('users').doc(GRAHAK).get();
  return Number((s.data() || {}).wallet_amount || 0);
}

/** Ek naqli order banao - asli order jaisa dhaancha */
async function naqliOrderBanao(id, paymentMethod, rakam) {
  await db.collection('restaurant_orders').doc(id).set({
    id: id,
    authorID: GRAHAK,
    vendorID: VENDOR_ID,
    status: 'Order Placed',
    payment_method: paymentMethod,
    totalAmount: rakam,
    createdAt: admin.firestore.Timestamp.now(),
    products: [],
  });
}

async function safai(orderId) {
  await db.collection('restaurant_orders').doc(orderId).delete().catch(() => {});
  await db.collection('wallet').doc(`refund_${orderId}`).delete().catch(() => {});
  // Naqli order par `orderTimings` Cloud Function bhi waqt likh deta hai.
  // Ise na hataya to `dukaan-response-time.js` ki report mein naqli order
  // dikhne lagte hain (aur "ACCEPT HI NAHI" wali jhoothi chetavni dete hain).
  await db.collection('order_timings').doc(orderId).delete().catch(() => {});
}

(async () => {
  const shuruKaBalance = await walletBalance();
  console.log(`\ngrahak ka wallet abhi: ${shuruKaBalance}`);

  const RAKAM = 347.5;   // jaan-boojh kar aisa number jo galti se na mile
  const O1 = '_jaanch_refund_reject';
  const O2 = '_jaanch_refund_cod';
  const O3 = '_jaanch_refund_cancel';

  await safai(O1); await safai(O2); await safai(O3);

  // ================= 1) PREPAID ORDER REJECT =================
  console.log('\n=== 1) Prepaid order reject -> paisa wapas ===');
  await naqliOrderBanao(O1, 'Razorpay', RAKAM);
  await ruko(2000);
  const pehle1 = await walletBalance();

  await db.collection('restaurant_orders').doc(O1).update({ status: 'Order Rejected' });

  const mila = await waitFor(async () => (await walletBalance()) >= pehle1 + RAKAM - 0.001, 60);
  const baad1 = await walletBalance();
  batao('grahak ke wallet mein paisa aaya', mila, `${pehle1} -> ${baad1}`);
  batao('poori rakam aayi (na kam na zyada)',
    Math.abs((baad1 - pehle1) - RAKAM) < 0.001,
    `mila ${(baad1 - pehle1).toFixed(2)}, chahiye ${RAKAM}`);

  const txn = await db.collection('wallet').doc(`refund_${O1}`).get();
  batao('wallet mein hisaab ki entry bani', txn.exists);
  if (txn.exists) {
    const d = txn.data();
    batao('entry mein sahi rakam aur grahak',
      Math.abs(Number(d.amount) - RAKAM) < 0.001 && d.user_id === GRAHAK && d.isTopUp === true,
      `amount=${d.amount} user=${String(d.user_id).slice(0, 8)}...`);
  }

  // ================= 2) DO BAAR REFUND NA HO =================
  console.log('\n=== 2) Dobara chalane par phir se paisa NA jaye ===');
  const pehle2 = await walletBalance();
  // Status wapas badal kar dobara "Order Rejected" karo - function phir chalega
  await db.collection('restaurant_orders').doc(O1).update({ status: 'Order Accepted' });
  await ruko(3000);
  await db.collection('restaurant_orders').doc(O1).update({ status: 'Order Rejected' });
  await ruko(15000);
  const baad2 = await walletBalance();
  batao('dobara paisa NAHI gaya', Math.abs(baad2 - pehle2) < 0.001,
    `${pehle2} -> ${baad2}`);

  // ================= 3) COD PAR KUCH NA HO =================
  console.log('\n=== 3) COD order par kuch na ho (paisa liya hi nahi tha) ===');
  await naqliOrderBanao(O2, 'COD', RAKAM);
  await ruko(2000);
  const pehle3 = await walletBalance();
  await db.collection('restaurant_orders').doc(O2).update({ status: 'Order Rejected' });
  await ruko(15000);
  const baad3 = await walletBalance();
  batao('COD par wallet nahi badla', Math.abs(baad3 - pehle3) < 0.001, `${pehle3} -> ${baad3}`);
  const txnCod = await db.collection('wallet').doc(`refund_${O2}`).get();
  batao('COD par koi entry nahi bani', !txnCod.exists);

  // ================= 4) CANCEL PAR BHI CHALE =================
  console.log('\n=== 4) Order Cancelled par bhi paisa wapas ===');
  await naqliOrderBanao(O3, 'Razorpay', RAKAM);
  await ruko(2000);
  const pehle4 = await walletBalance();
  await db.collection('restaurant_orders').doc(O3).update({ status: 'Order Cancelled' });
  const mila4 = await waitFor(async () => (await walletBalance()) >= pehle4 + RAKAM - 0.001, 60);
  const baad4 = await walletBalance();
  batao('cancel par bhi paisa wapas', mila4, `${pehle4} -> ${baad4}`);

  // ================= SAFAI =================
  console.log('\n=== safai ===');
  await safai(O1); await safai(O2); await safai(O3);
  await db.collection('users').doc(GRAHAK).update({ wallet_amount: shuruKaBalance });
  const aakhir = await walletBalance();
  batao('grahak ka wallet wapas apni jagah', Math.abs(aakhir - shuruKaBalance) < 0.001,
    `${aakhir} (shuru mein ${shuruKaBalance})`);

  console.log(sab ? '\nSAB THEEK HAI' : '\nKUCH GALAT HAI - upar dekho');
  process.exit(sab ? 0 : 1);
})().catch((e) => { console.error('Error:', e.message); process.exit(1); });
