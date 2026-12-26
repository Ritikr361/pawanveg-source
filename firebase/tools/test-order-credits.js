// Order poora hone par cashback aur referral ka paisa - poori jaanch.
//
// Kya jaancha jaata hai:
//   1. Cashback wale order par grahak ko cashback milta hai
//   2. Do baar nahi milta (function dobara chale to bhi)
//   3. Bina cashback wale order par kuch nahi hota
//   4. Referral: naye grahak ke PEHLE order par bulane wale ko paisa milta hai
//   5. Purane grahak (jiske pehle se order hain) par referral NAHI milta
//
// Ye tool apne naqli grahak aur naqli order banata hai, aur aakhir mein sab
// kuch mita deta hai. Kisi asli grahak ko haath nahi lagata.
//
// ⚠️ Phone par grahak ka app chalu ho to use pehle band karo, warna wo apna
//    purana cached balance likh dega aur nateeja jhootha aayega:
//      adb shell am force-stop com.pawanvegnew.user.test
//
// Chalane ka tarika (koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-order-credits.js"

// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const sa = require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });
const db = admin.firestore();

const VENDOR_ID = 'OOqKgILSpbX04pZ4KlN1';

// Naqli log - inka asli users se koi lena dena nahi
const NAYA_GRAHAK = '_jaanch_grahak_naya';
const PURANA_GRAHAK = '_jaanch_grahak_purana';
const BULANE_WALA = '_jaanch_bulane_wala';

const CASHBACK = 25;
const REFERRAL_RAKAM = 50;

let sab = true;
function batao(naam, theek, extra) {
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(54)} | ${extra || ''}`);
}

const ruko = (ms) => new Promise((r) => setTimeout(r, ms));

async function balance(uid) {
  const s = await db.collection('users').doc(uid).get();
  return Number((s.data() || {}).wallet_amount || 0);
}

async function waitFor(check, seconds) {
  for (let i = 0; i < seconds * 2; i++) {
    if (await check()) return true;
    await ruko(500);
  }
  return false;
}

async function orderBanao(id, authorID, cashbackHai) {
  const data = {
    id, authorID,
    vendorID: VENDOR_ID,
    status: 'Order Placed',
    payment_method: 'COD',
    totalAmount: 200,
    createdAt: admin.firestore.Timestamp.now(),
    products: [],
  };
  if (cashbackHai) {
    data.cashback = { id: 'jaanch_cashback', cashbackValue: CASHBACK, title: 'Jaanch' };
  }
  await db.collection('restaurant_orders').doc(id).set(data);
}

async function safai() {
  const orders = ['_jaanch_cb_1', '_jaanch_cb_2', '_jaanch_ref_1', '_jaanch_ref_purana', '_jaanch_purana_ka_pehla'];
  for (const o of orders) {
    await db.collection('restaurant_orders').doc(o).delete().catch(() => {});
    await db.collection('wallet').doc(`cashback_${o}`).delete().catch(() => {});
    await db.collection('wallet').doc(`referral_${o}`).delete().catch(() => {});
    // Naqli order par `orderTimings` Cloud Function bhi waqt likh deta hai.
    // Ise na hataya to `dukaan-response-time.js` ki report mein naqli order
    // dikhne lagte hain (aur "ACCEPT HI NAHI" wali jhoothi chetavni dete hain).
    await db.collection('order_timings').doc(o).delete().catch(() => {});
  }
  for (const u of [NAYA_GRAHAK, PURANA_GRAHAK, BULANE_WALA]) {
    await db.collection('users').doc(u).delete().catch(() => {});
    await db.collection('referral').doc(u).delete().catch(() => {});
  }
}

(async () => {
  await safai();

  // ---- naqli log banao ----
  for (const u of [NAYA_GRAHAK, PURANA_GRAHAK, BULANE_WALA]) {
    await db.collection('users').doc(u).set({
      id: u, firstName: 'Jaanch', lastName: u, role: 'customer', wallet_amount: 0,
    });
  }
  // referral ki setting
  await db.collection('settings').doc('referral_amount').set(
    { referralAmount: String(REFERRAL_RAKAM) }, { merge: true });

  console.log('\n=== 1) Cashback wale order par grahak ko cashback ===');
  await orderBanao('_jaanch_cb_1', PURANA_GRAHAK, true);
  await ruko(2000);
  await db.collection('restaurant_orders').doc('_jaanch_cb_1').update({ status: 'Order Completed' });

  const mila = await waitFor(async () => (await balance(PURANA_GRAHAK)) >= CASHBACK, 60);
  batao('cashback grahak ke wallet mein aaya', mila, `balance = ${await balance(PURANA_GRAHAK)}`);
  batao('poora cashback aaya (na kam na zyada)',
    Math.abs((await balance(PURANA_GRAHAK)) - CASHBACK) < 0.001, `chahiye ${CASHBACK}`);
  batao('wallet mein hisaab ki entry bani',
    (await db.collection('wallet').doc('cashback__jaanch_cb_1').get()).exists);

  console.log('\n=== 2) Dobara chalane par phir se paisa NA jaye ===');
  const pehle = await balance(PURANA_GRAHAK);
  await db.collection('restaurant_orders').doc('_jaanch_cb_1').update({ status: 'Order Shipped' });
  await ruko(3000);
  await db.collection('restaurant_orders').doc('_jaanch_cb_1').update({ status: 'Order Completed' });
  await ruko(15000);
  batao('dobara cashback NAHI gaya', Math.abs((await balance(PURANA_GRAHAK)) - pehle) < 0.001,
    `${pehle} -> ${await balance(PURANA_GRAHAK)}`);

  console.log('\n=== 3) Bina cashback wale order par kuch na ho ===');
  const pehle3 = await balance(PURANA_GRAHAK);
  await orderBanao('_jaanch_cb_2', PURANA_GRAHAK, false);
  await ruko(2000);
  await db.collection('restaurant_orders').doc('_jaanch_cb_2').update({ status: 'Order Completed' });
  await ruko(15000);
  batao('bina cashback ke wallet nahi badla',
    Math.abs((await balance(PURANA_GRAHAK)) - pehle3) < 0.001,
    `${pehle3} -> ${await balance(PURANA_GRAHAK)}`);

  console.log('\n=== 4) Naye grahak ke PEHLE order par bulane wale ko paisa ===');
  await db.collection('referral').doc(NAYA_GRAHAK).set({
    id: NAYA_GRAHAK, referralBy: BULANE_WALA, referralCode: 'JAANCH1',
  });
  await orderBanao('_jaanch_ref_1', NAYA_GRAHAK, false);
  await ruko(2000);
  await db.collection('restaurant_orders').doc('_jaanch_ref_1').update({ status: 'Order Completed' });

  const refMila = await waitFor(async () => (await balance(BULANE_WALA)) >= REFERRAL_RAKAM, 60);
  batao('bulane wale ko referral ka paisa mila', refMila, `balance = ${await balance(BULANE_WALA)}`);

  console.log('\n=== 5) Purane grahak par referral NA mile (pehla order nahi hai) ===');
  await db.collection('referral').doc(PURANA_GRAHAK).set({
    id: PURANA_GRAHAK, referralBy: BULANE_WALA, referralCode: 'JAANCH2',
  });
  const pehle5 = await balance(BULANE_WALA);
  await orderBanao('_jaanch_ref_purana', PURANA_GRAHAK, false);
  await ruko(2000);
  await db.collection('restaurant_orders').doc('_jaanch_ref_purana').update({ status: 'Order Completed' });
  await ruko(15000);
  batao('purane grahak par referral nahi gaya',
    Math.abs((await balance(BULANE_WALA)) - pehle5) < 0.001,
    `${pehle5} -> ${await balance(BULANE_WALA)}`);

  console.log('\n=== safai ===');
  await safai();
  const bacha = (await db.collection('users').doc(NAYA_GRAHAK).get()).exists;
  batao('naqli data hata diya', !bacha);

  console.log(sab ? '\nSAB THEEK HAI' : '\nKUCH GALAT HAI - upar dekho');
  process.exit(sab ? 0 : 1);
})().catch((e) => { console.error('Error:', e.message); process.exit(1); });
