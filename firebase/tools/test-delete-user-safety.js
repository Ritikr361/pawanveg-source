// deleteUser Cloud Function ki suraksha jaancho.
//
// KYUN BANAYA:
// Pehle is function mein pehchaan ki koi jaanch thi HI NAHI. Duniya ka koi bhi
// aadmi, bina login kiye, ek request bhej kar KISI KA BHI Firebase account mita
// sakta tha - admin ka, saare driver ka, saari dukaanon ka. URL public hota hai.
//
// Ab niyam ye hai:
//   - Admin (panel)  -> kisi ka bhi account mita sakta hai
//   - Aam aadmi      -> SIRF apna account
//   - Bina login     -> kuch nahi
//
// YE TOOL KISI ASLI USER KO NAHI CHHUTA. Jaanch ke liye apne do naqli user
// khud banata hai aur aakhir mein unhe khud hi mita deta hai.
//
// Chalane ka tarika (koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-delete-user-safety.js"

// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const fs = require('fs');
const admin = require('firebase-admin');

const KEY = 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
const sa = require(KEY);
admin.initializeApp({ credential: admin.credential.cert(sa) });

const API_KEY = process.env.WEB_API_KEY || (() => {
  const env = fs.readFileSync('D:/Pawanveg Food With Claude/SECRETS/env-backup/Admin-Panel.env', 'utf8');
  const m = env.match(/^FIREBASE_APIKEY=(.+)$/m);
  if (!m) throw new Error('FIREBASE_APIKEY nahi mili - WEB_API_KEY khud set karo');
  return m[1].trim();
})();

const FN_URL = `https://us-central1-${sa.project_id}.cloudfunctions.net/deleteUser`;

async function idTokenFor(uid, claims) {
  const custom = await admin.auth().createCustomToken(uid, claims || {});
  const r = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${API_KEY}`,
    { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ token: custom, returnSecureToken: true }) });
  const j = await r.json();
  if (!j.idToken) throw new Error('idToken nahi mila: ' + JSON.stringify(j).slice(0, 200));
  return j.idToken;
}

/** App bilkul aise hi bulata hai - Bearer token + {data:{uid}} */
async function deleteUserBulao(idToken, uid) {
  const headers = { 'Content-Type': 'application/json' };
  if (idToken) headers['Authorization'] = 'Bearer ' + idToken;
  const r = await fetch(FN_URL, {
    method: 'POST',
    headers,
    body: JSON.stringify({ data: { uid } }),
  });
  const text = await r.text();
  let code = '';
  try { code = (JSON.parse(text).error || {}).status || ''; } catch (e) { /* jaane do */ }
  return { status: r.status, code, text: text.slice(0, 160) };
}

let sab = true;
function batao(naam, res, chahiye) {
  const chala = res.status === 200;
  const theek = (chahiye === 'CHALA') === chala;
  if (!theek) sab = false;
  const mila = chala ? 'CHALA' : `ROKA (${res.status}${res.code ? ' ' + res.code : ''})`;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(52)} | ${mila.padEnd(24)} | chahiye: ${chahiye}`);
  if (!theek) console.log('          ' + res.text.replace(/\s+/g, ' '));
}

(async () => {
  // ---- jaanch ke liye do naqli user (asli user ko haath nahi lagate) ----
  const A = await admin.auth().createUser({ displayName: 'Jaanch ka user A' });
  const B = await admin.auth().createUser({ displayName: 'Jaanch ka user B' });
  console.log(`\n(jaanch ke liye do naqli user bana diye: ${A.uid.slice(0, 8)}..., ${B.uid.slice(0, 8)}...)`);

  const tokenA = await idTokenFor(A.uid);
  const tokenAdmin = await idTokenFor('jaanch-ka-admin', { admin: true });

  console.log('\n=== YE RUKNA CHAHIYE ===');

  batao('bina login ke kisi ka account mitana',
    await deleteUserBulao(null, B.uid), 'ROKA');

  batao('aam aadmi DOOSRE ka account mitaye',
    await deleteUserBulao(tokenA, B.uid), 'ROKA');

  batao('uid diye bina bulana',
    await deleteUserBulao(tokenA, ''), 'ROKA');

  console.log('\n=== YE CHALNA CHAHIYE ===');

  batao('admin (panel) kisi ka bhi account mitaye',
    await deleteUserBulao(tokenAdmin, B.uid), 'CHALA');

  batao('aam aadmi APNA account mitaye ("delete my account")',
    await deleteUserBulao(tokenA, A.uid), 'CHALA');

  // ---- sach mein mite ya nahi? ----
  console.log('\n=== SACH MEIN MITE? ===');
  for (const [naam, uid] of [['admin ne jise mitaya', B.uid], ['jisne khud ko mitaya', A.uid]]) {
    let bacha = true;
    try { await admin.auth().getUser(uid); } catch (e) { bacha = false; }
    if (bacha) sab = false;
    console.log(`  ${bacha ? 'GALAT' : 'OK  '} | ${naam.padEnd(52)} | ${bacha ? 'ABHI BHI HAI' : 'mit gaya'}`);
  }

  // ---- safai: kuch bach gaya ho to hata do ----
  for (const uid of [A.uid, B.uid]) {
    try { await admin.auth().deleteUser(uid); } catch (e) { /* pehle hi mit chuka */ }
  }

  console.log(sab ? '\nSAB THEEK HAI' : '\nKUCH GALAT HAI - upar dekho');
  process.exit(sab ? 0 : 1);
})().catch((e) => { console.error('Error:', e.message); process.exit(1); });
