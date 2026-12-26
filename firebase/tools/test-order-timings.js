// Order ka waqt-hisaab sach mein record hota hai ya nahi.
//
// Jaanchta hai:
//   1. Order banne aur accept hone ka waqt dono likhe jaate hain
//   2. Accept hone mein jitni der lagi, wo sahi nikalti hai
//   3. Dobara chalne par PEHLA waqt hi rehta hai (badalta nahi)
//   4. Reject hone ka waqt bhi likha jaata hai
//   5. Order par kuch NAHI likha jaata (warna baaki function jag jaate hain)
//
// Naqli order banata hai aur aakhir mein sab mita deta hai.
//
// Chalane ka tarika (koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-order-timings.js"

// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const sa = require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });
const db = admin.firestore();

const VENDOR_ID = 'OOqKgILSpbX04pZ4KlN1';
const GRAHAK = 'S7W3kS9tRcdRea7gOOlEM1SdRSF3';
const O1 = '_jaanch_timing_accept';
const O2 = '_jaanch_timing_reject';

let sab = true;
function batao(naam, theek, extra) {
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(52)} | ${extra || ''}`);
}
const ruko = (ms) => new Promise((r) => setTimeout(r, ms));

async function waitFor(check, seconds) {
  for (let i = 0; i < seconds * 2; i++) {
    if (await check()) return true;
    await ruko(500);
  }
  return false;
}

async function timing(id) {
  const s = await db.collection('order_timings').doc(id).get();
  return s.exists ? s.data() : null;
}

async function orderBanao(id) {
  await db.collection('restaurant_orders').doc(id).set({
    id, authorID: GRAHAK, vendorID: VENDOR_ID,
    status: 'Order Placed', payment_method: 'COD', totalAmount: 100,
    createdAt: admin.firestore.Timestamp.now(), products: [],
  });
}

async function safai() {
  for (const o of [O1, O2]) {
    await db.collection('restaurant_orders').doc(o).delete().catch(() => {});
    await db.collection('order_timings').doc(o).delete().catch(() => {});
  }
}

(async () => {
  await safai();

  console.log('\n=== 1) Order bana -> accept hua ===');
  await orderBanao(O1);
  const bana = await waitFor(async () => { const t = await timing(O1); return t && t.placedAt; }, 60);
  batao('order banne ka waqt likha gaya', bana);

  // Jaan-boojh kar 6 second ruko, taaki der naapi ja sake
  await ruko(6000);
  await db.collection('restaurant_orders').doc(O1).update({ status: 'Order Accepted' });

  const acc = await waitFor(async () => { const t = await timing(O1); return t && t.acceptedAt; }, 60);
  batao('accept hone ka waqt likha gaya', acc);

  const t1 = await timing(O1);
  let der = null;
  if (t1 && t1.acceptedAt && t1.createdAt) {
    der = (t1.acceptedAt.toMillis() - t1.createdAt.toMillis()) / 1000;
  }
  batao('der sahi nikli (6 sec ke aas-paas)',
    der !== null && der >= 5 && der <= 25, `${der === null ? '?' : der.toFixed(1)} sec`);

  batao('dukaan ka id bhi likha gaya', t1 && t1.vendorID === VENDOR_ID);

  console.log('\n=== 2) Dobara chalne par PEHLA waqt hi rehna chahiye ===');
  const purana = t1.acceptedAt.toMillis();
  await db.collection('restaurant_orders').doc(O1).update({ status: 'Order Shipped' });
  await ruko(4000);
  await db.collection('restaurant_orders').doc(O1).update({ status: 'Order Accepted' });
  await ruko(12000);
  const t1b = await timing(O1);
  batao('accept ka waqt nahi badla', t1b.acceptedAt.toMillis() === purana);

  console.log('\n=== 3) Order par kuch likha to nahi gaya ===');
  const ord = (await db.collection('restaurant_orders').doc(O1).get()).data() || {};
  const nayeField = Object.keys(ord).filter((k) => /timing|acceptedAt|placedAt|statusTimes/i.test(k));
  batao('order par koi naya field nahi jud"a', nayeField.length === 0,
    nayeField.length ? nayeField.join(', ') : 'saaf');

  console.log('\n=== 4) Reject ka waqt bhi likha jaye ===');
  await orderBanao(O2);
  await ruko(3000);
  await db.collection('restaurant_orders').doc(O2).update({ status: 'Order Rejected' });
  const rej = await waitFor(async () => { const t = await timing(O2); return t && t.rejectedAt; }, 60);
  batao('reject hone ka waqt likha gaya', rej);

  console.log('\n=== safai ===');
  await safai();
  batao('naqli data hata diya', (await timing(O1)) === null);

  console.log(sab ? '\nSAB THEEK HAI' : '\nKUCH GALAT HAI - upar dekho');
  process.exit(sab ? 0 : 1);
})().catch((e) => { console.error('Error:', e.message); process.exit(1); });
