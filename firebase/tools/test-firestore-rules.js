// Nayi Firestore rules ko asli grahak/driver/dukaan ban kar jaancho.
//
// Service account rules se BAHAR hota hai, isliye usse jaanch ka koi matlab
// nahi. Yahan custom token se asli user ban kar, client SDK ki tarah REST se
// baat karte hain — bilkul waise hi jaise app karta hai.
//
// Chalane ka tarika (bas itna hi — koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-firestore-rules.js"

// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const KEY = 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
const sa = require(KEY);
admin.initializeApp({ credential: admin.credential.cert(sa) });

const PROJECT = sa.project_id;

// Web API key panel ke .env se khud padh lete hain, taaki har baar haath se
// set na karni pade. (Chahein to WEB_API_KEY se badal sakte ho.)
const API_KEY = process.env.WEB_API_KEY || (() => {
  const fs = require('fs');
  const env = fs.readFileSync('D:/Pawanveg Food With Claude/SECRETS/env-backup/Admin-Panel.env', 'utf8');
  const m = env.match(/^FIREBASE_APIKEY=(.+)$/m);
  if (!m) throw new Error('FIREBASE_APIKEY nahi mili - WEB_API_KEY khud set karo');
  return m[1].trim();
})();

// custom token -> idToken (wahi jo app ke paas hota hai)
async function idTokenFor(uid) {
  const custom = await admin.auth().createCustomToken(uid);
  const r = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${API_KEY}`,
    { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: custom, returnSecureToken: true }) });
  const j = await r.json();
  if (!j.idToken) throw new Error('idToken nahi mila: ' + JSON.stringify(j).slice(0, 200));
  return j.idToken;
}

const BASE = `https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents`;

async function runQuery(idToken, body) {
  const r = await fetch(`${BASE}:runQuery`, {
    method: 'POST',
    headers: { 'Authorization': 'Bearer ' + idToken, 'Content-Type': 'application/json' },
    body: JSON.stringify(body),
  });
  return { status: r.status, text: (await r.text()).slice(0, 160) };
}

async function getDoc(idToken, path) {
  const r = await fetch(`${BASE}/${path}`, { headers: { 'Authorization': 'Bearer ' + idToken } });
  return { status: r.status, text: (await r.text()).slice(0, 120) };
}

async function patchDoc(idToken, path, fields) {
  const keys = Object.keys(fields).map(k => 'updateMask.fieldPaths=' + k).join('&');
  const r = await fetch(`${BASE}/${path}?${keys}`, {
    method: 'PATCH',
    headers: { 'Authorization': 'Bearer ' + idToken, 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields }),
  });
  return { status: r.status, text: (await r.text()).slice(0, 120) };
}

function batao(naam, res, chahiye) {
  const mila = res.status === 200 ? 'CHALA' : 'ROKA (' + res.status + ')';
  const theek = (chahiye === 'CHALA') === (res.status === 200);
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(52)} | ${mila}`);
  if (!theek) console.log('          ' + res.text);
  return theek;
}

(async () => {
  const db = admin.firestore();

  const CUST = 'S7W3kS9tRcdRea7gOOlEM1SdRSF3';           // Ritik Rathod
  const DRV  = 'aMfGsPeZPFUEWvq4JR5jQTvqys53';           // Vinod Chouhan
  const VEND = '0gvjR0a5ZGNWkra6XwPnVUTZupq2';           // Pawanveg Food (dukaan)
  const VENDOR_ID = 'OOqKgILSpbX04pZ4KlN1';

  const cust = await idTokenFor(CUST);
  const drv  = await idTokenFor(DRV);
  const vend = await idTokenFor(VEND);

  let sab = true;

  console.log('\n--- Grahak (Ritik) ---');
  sab &= batao('apne order ki list', await runQuery(cust, { structuredQuery: {
    from: [{ collectionId: 'restaurant_orders' }],
    where: { fieldFilter: { field: { fieldPath: 'authorID' }, op: 'EQUAL', value: { stringValue: CUST } } },
    limit: 5 } }), 'CHALA');
  sab &= batao('SAARE order (bina filter) — rukna chahiye', await runQuery(cust, { structuredQuery: {
    from: [{ collectionId: 'restaurant_orders' }], limit: 5 } }), 'ROKA');
  sab &= batao('kisi AUR ka user record badalna — rukna chahiye',
    await patchDoc(cust, 'users/' + DRV, { wallet_amount: { doubleValue: 999999 } }), 'ROKA');
  sab &= batao('apna user record padhna', await getDoc(cust, 'users/' + CUST), 'CHALA');

  console.log('\n--- Dukaan (Pawanveg Food) ---');
  sab &= batao('apni dukaan ke order', await runQuery(vend, { structuredQuery: {
    from: [{ collectionId: 'restaurant_orders' }],
    where: { fieldFilter: { field: { fieldPath: 'vendorID' }, op: 'EQUAL', value: { stringValue: VENDOR_ID } } },
    limit: 5 } }), 'CHALA');

  console.log('\n--- Driver (Vinod) ---');
  sab &= batao('apne assign kiye hue order', await runQuery(drv, { structuredQuery: {
    from: [{ collectionId: 'restaurant_orders' }],
    where: { fieldFilter: { field: { fieldPath: 'driverID' }, op: 'EQUAL', value: { stringValue: DRV } } },
    limit: 5 } }), 'CHALA');
  sab &= batao('purani jugaad wali query (sab dukaanon ke) — rukna chahiye',
    await runQuery(drv, { structuredQuery: {
      from: [{ collectionId: 'restaurant_orders' }],
      where: { fieldFilter: { field: { fieldPath: 'status' }, op: 'EQUAL', value: { stringValue: 'Order Accepted' } } },
      limit: 5 } }), 'ROKA');

  console.log('\n--- Paise ka hisaab ---');
  sab &= batao('apna wallet ka hisaab', await runQuery(cust, { structuredQuery: {
    from: [{ collectionId: 'wallet' }],
    where: { fieldFilter: { field: { fieldPath: 'user_id' }, op: 'EQUAL', value: { stringValue: CUST } } },
    limit: 5 } }), 'CHALA');
  sab &= batao('SABKA wallet — rukna chahiye', await runQuery(cust, { structuredQuery: {
    from: [{ collectionId: 'wallet' }], limit: 5 } }), 'ROKA');

  console.log('\n--- Menu (bina login ke bhi dikhna chahiye) ---');
  const bina = await fetch(`${BASE}/vendors?pageSize=1`);
  console.log(`  ${bina.status === 200 ? 'OK  ' : 'GALAT'} | ${'dukaan ki list bina login ke'.padEnd(52)} | ${bina.status === 200 ? 'CHALA' : 'ROKA (' + bina.status + ')'}`);
  if (bina.status !== 200) sab = false;

  console.log(sab ? '\nSAB THEEK HAI' : '\nKUCH GALAT HAI — upar dekho');
  process.exit(0);
})().catch(e => { console.error('Error:', e.message); process.exit(1); });
