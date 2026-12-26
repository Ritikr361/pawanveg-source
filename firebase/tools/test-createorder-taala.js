// Panel ke Razorpay `createorder` raste par taala sach mein laga ya nahi.
//
// KYUN:
// Ye rasta app se bulaya jaata hai (Laravel ka login yahan lag hi nahi
// sakta), isliye pehle POORI DUNIYA ke liye khula tha. Koi bhi baar-baar
// bula kar hamare Razorpay account par bekaar ke order bana sakta tha.
//
// Ab app apna Firebase ID token bhejta hai aur panel use jaanchta hai.
//
// Chalane se pehle panel chalu hona chahiye:
//   php artisan serve --host=0.0.0.0 --port=8010
//
// Chalane ka tarika (koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-createorder-taala.js"

// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const fs = require('fs');
const admin = require('firebase-admin');
const sa = require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });

const API_KEY = process.env.WEB_API_KEY || (() => {
  const env = fs.readFileSync('D:/Pawanveg Food With Claude/SECRETS/env-backup/Admin-Panel.env', 'utf8');
  const m = env.match(/^FIREBASE_APIKEY=(.+)$/m);
  if (!m) throw new Error('FIREBASE_APIKEY nahi mili');
  return m[1].trim();
})();

const PANEL = process.env.PANEL_URL || 'http://127.0.0.1:8010';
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

async function bulao(idToken, amount) {
  const headers = { 'Content-Type': 'application/x-www-form-urlencoded' };
  if (idToken) headers['Authorization'] = 'Bearer ' + idToken;
  const body = new URLSearchParams({
    amount: String(amount),
    receipt_id: 'jaanch_' + Math.floor(Math.random() * 1e9),
    currency: 'INR',
  });
  const r = await fetch(`${PANEL}/payments/razorpay/createorder`, { method: 'POST', headers, body });
  const text = await r.text();
  return { status: r.status, text: text.slice(0, 140) };
}

let sab = true;
function batao(naam, res, chahiye) {
  const chala = res.status === 200;
  const theek = (chahiye === 'CHALA') === chala;
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(48)} | ${(chala ? 'CHALA' : 'ROKA (' + res.status + ')').padEnd(12)} | chahiye: ${chahiye}`);
  if (!theek) console.log('          ' + res.text.replace(/\s+/g, ' '));
}

(async () => {
  // panel chalu hai ya nahi
  try {
    await fetch(PANEL, { method: 'GET' });
  } catch (e) {
    console.log(`\nPanel chalu nahi hai (${PANEL}). Pehle ise chalao:`);
    console.log('  php artisan serve --host=0.0.0.0 --port=8010');
    process.exit(1);
  }

  console.log('\n=== YE RUKNA CHAHIYE ===');
  batao('bina kisi pehchan ke (jaise pehle khula tha)', await bulao(null, 10000), 'ROKA');
  batao('bekaar/nakli token ke saath', await bulao('yeh.ek.jhoota.token', 10000), 'ROKA');

  const token = await idTokenFor(GRAHAK);
  batao('sahi login, par rakam 0', await bulao(token, 0), 'ROKA');
  batao('sahi login, par rakam ulti-seedhi', await bulao(token, -500), 'ROKA');

  console.log('\n=== YE CHALNA CHAHIYE ===');
  batao('app jaisa: sahi login + sahi rakam', await bulao(token, 10000), 'CHALA');

  console.log(sab ? '\nSAB THEEK HAI' : '\nKUCH GALAT HAI - upar dekho');
  process.exit(sab ? 0 : 1);
})().catch((e) => { console.error('Error:', e.message); process.exit(1); });
