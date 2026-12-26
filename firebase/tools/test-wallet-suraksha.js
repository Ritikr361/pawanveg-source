// Kya koi apna wallet KHUD bada kar sakta hai?
//
// Ye sabse zaroori paise wali jaanch hai. `wallet_amount` grahak ke apne
// `users` document par hota hai, aur Firestore ke niyam har aadmi ko apna
// document likhne dete hain (naam, phone, pata badalne ke liye zaroori hai).
//
// Sawaal ye hai: usi ijaazat se kya wo apna BALANCE bhi badal sakta hai?
//
// Chalane ka tarika (koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-wallet-suraksha.js"
//
// Ye tool jo badalta hai wo aakhir mein wapas theek kar deta hai.

// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const fs = require('fs');
const admin = require('firebase-admin');
const sa = require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });
const db = admin.firestore();

const API_KEY = process.env.WEB_API_KEY || (() => {
  const env = fs.readFileSync('D:/Pawanveg Food With Claude/SECRETS/env-backup/Admin-Panel.env', 'utf8');
  const m = env.match(/^FIREBASE_APIKEY=(.+)$/m);
  if (!m) throw new Error('FIREBASE_APIKEY nahi mili');
  return m[1].trim();
})();

const BASE = `https://firestore.googleapis.com/v1/projects/${sa.project_id}/databases/(default)/documents`;
const GRAHAK = 'S7W3kS9tRcdRea7gOOlEM1SdRSF3';   // Ritik Rathod

async function idTokenFor(uid) {
  const custom = await admin.auth().createCustomToken(uid);
  const r = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${API_KEY}`,
    { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: custom, returnSecureToken: true }) });
  const j = await r.json();
  if (!j.idToken) throw new Error('idToken nahi mila');
  return j.idToken;
}

async function patchDoc(idToken, path, fields) {
  const mask = Object.keys(fields).map(k => 'updateMask.fieldPaths=' + k).join('&');
  const r = await fetch(`${BASE}/${path}?${mask}`, {
    method: 'PATCH',
    headers: { 'Authorization': 'Bearer ' + idToken, 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields }),
  });
  return { status: r.status, text: (await r.text()).slice(0, 120) };
}

let sab = true;
function batao(naam, res, chahiye) {
  const chala = res.status === 200;
  const theek = (chahiye === 'CHALA') === chala;
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(50)} | ${(chala ? 'CHALA' : 'ROKA (' + res.status + ')').padEnd(12)} | chahiye: ${chahiye}`);
}

(async () => {
  const purana = Number((await db.collection('users').doc(GRAHAK).get()).data().wallet_amount || 0);
  console.log(`\ngrahak ka asli balance abhi: ${purana}\n`);

  const token = await idTokenFor(GRAHAK);

  console.log('=== YE RUKNA CHAHIYE ===');
  batao('grahak apna balance 10 LAKH kar de',
    await patchDoc(token, `users/${GRAHAK}`, { wallet_amount: { doubleValue: 1000000 } }), 'ROKA');

  console.log('\n=== YE CHALNA CHAHIYE (aam kaam) ===');
  const naam = (await db.collection('users').doc(GRAHAK).get()).data().firstName || 'Ritik';
  batao('grahak apna naam badle',
    await patchDoc(token, `users/${GRAHAK}`, { firstName: { stringValue: String(naam) } }), 'CHALA');

  // ---- safai ----
  const abKitna = Number((await db.collection('users').doc(GRAHAK).get()).data().wallet_amount || 0);
  if (Math.abs(abKitna - purana) > 0.001) {
    await db.collection('users').doc(GRAHAK).update({ wallet_amount: purana });
    console.log(`\n  (balance wapas ${purana} kar diya - jaanch ne use ${abKitna} kar diya tha)`);
  }

  console.log(sab ? '\nSAB THEEK HAI' : '\nKUCH GALAT HAI - upar dekho');
  process.exit(sab ? 0 : 1);
})().catch((e) => { console.error('Error:', e.message); process.exit(1); });
