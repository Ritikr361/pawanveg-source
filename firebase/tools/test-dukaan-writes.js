// Dukaan (restaurant) app ke SAARE zaroori likhne wale kaam jaancho.
//
// Kyun banaya: test-firestore-rules.js sirf PADHNE ki jaanch karta tha.
// Dukaan app bahut kuch LIKHTA bhi hai - menu, working hours, offer,
// dukaan ki apni jaankari. Rules kasne ke baad ye sab ruk gaya tha aur
// kisi ko pata hi nahi chala, kyunki koi jaanch thi hi nahi.
//
// Chalane ka tarika (bas itna hi — koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-dukaan-writes.js"
//
// Ye tool jo bhi badalta hai wo aakhir mein WAPAS theek kar deta hai.

// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const KEY = 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
const sa = require(KEY);
admin.initializeApp({ credential: admin.credential.cert(sa) });

const PROJECT = sa.project_id;

// Web API key panel ke .env se khud padh lete hain, taaki har baar
// haath se set na karni pade. (Chahein to WEB_API_KEY se badal sakte ho.)
const API_KEY = process.env.WEB_API_KEY || (() => {
  const fs = require('fs');
  const env = fs.readFileSync('D:/Pawanveg Food With Claude/SECRETS/env-backup/Admin-Panel.env', 'utf8');
  const m = env.match(/^FIREBASE_APIKEY=(.+)$/m);
  if (!m) throw new Error('FIREBASE_APIKEY nahi mili - WEB_API_KEY khud set karo');
  return m[1].trim();
})();
const BASE = `https://firestore.googleapis.com/v1/projects/${PROJECT}/databases/(default)/documents`;

// Dukaan ka asli malik aur uski dukaan (test project ke asli record)
const VEND = '0gvjR0a5ZGNWkra6XwPnVUTZupq2';   // Pawanveg Food ka malik
const VENDOR_ID = 'OOqKgILSpbX04pZ4KlN1';       // uski dukaan ka id
const AJNABI = 'S7W3kS9tRcdRea7gOOlEM1SdRSF3'; // ek grahak - iska dukaan se kuch lena dena nahi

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

async function patchDoc(idToken, path, fields) {
  const mask = Object.keys(fields).map(k => 'updateMask.fieldPaths=' + k).join('&');
  const r = await fetch(`${BASE}/${path}?${mask}`, {
    method: 'PATCH',
    headers: { 'Authorization': 'Bearer ' + idToken, 'Content-Type': 'application/json' },
    body: JSON.stringify({ fields }),
  });
  return { status: r.status, text: (await r.text()).slice(0, 140) };
}

async function deleteDoc(idToken, path) {
  const r = await fetch(`${BASE}/${path}`, {
    method: 'DELETE',
    headers: { 'Authorization': 'Bearer ' + idToken },
  });
  return { status: r.status, text: (await r.text()).slice(0, 140) };
}

let sab = true;
function batao(naam, res, chahiye) {
  const mila = res.status === 200 ? 'CHALA' : 'ROKA (' + res.status + ')';
  const theek = (chahiye === 'CHALA') === (res.status === 200);
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(50)} | ${mila.padEnd(11)} | chahiye: ${chahiye}`);
  if (!theek) console.log('          ' + res.text.replace(/\s+/g, ' '));
}

(async () => {
  const db = admin.firestore();
  const vend = await idTokenFor(VEND);
  const ajnabi = await idTokenFor(AJNABI);

  // Purani haalat yaad rakh lo, taaki aakhir mein wapas kar sakein
  const pehle = (await db.collection('vendors').doc(VENDOR_ID).get()).data() || {};
  const purana_reststatus = pehle.reststatus === undefined ? null : pehle.reststatus;
  const purana_subOrders = pehle.subscriptionTotalOrders === undefined ? null : pehle.subscriptionTotalOrders;

  // Jaanch ke liye ek naqli menu item - asli menu ko haath nahi lagate
  const TEST_PRODUCT = '_jaanch_ka_item_mat_hatao';

  console.log('\n=== DUKAAN APNA KAAM KAR PAA RAHI HAI? (ye sab CHALNA chahiye) ===');

  batao('dukaan khuli/band karna (reststatus)',
    await patchDoc(vend, `vendors/${VENDOR_ID}`, { reststatus: { booleanValue: true } }), 'CHALA');

  batao('dukaan ka naam/jaankari badalna',
    await patchDoc(vend, `vendors/${VENDOR_ID}`, { title: { stringValue: pehle.title || 'Pawanveg Food' } }), 'CHALA');

  batao('menu mein naya item daalna',
    await patchDoc(vend, `vendor_products/${TEST_PRODUCT}`, {
      vendorID: { stringValue: VENDOR_ID },
      name: { stringValue: 'Jaanch ka item' },
    }), 'CHALA');

  batao('menu ka item hatana',
    await deleteDoc(vend, `vendor_products/${TEST_PRODUCT}`), 'CHALA');

  console.log('\n=== DOOSRE KI DUKAAN SE DOOR RAHE? (ye sab RUKNA chahiye) ===');

  batao('ajnabi doosre ki dukaan band kar de',
    await patchDoc(ajnabi, `vendors/${VENDOR_ID}`, { reststatus: { booleanValue: false } }), 'ROKA');

  batao('ajnabi doosre ki dukaan ke menu mein item daale',
    await patchDoc(ajnabi, `vendor_products/${TEST_PRODUCT}`, {
      vendorID: { stringValue: VENDOR_ID },
      name: { stringValue: 'Ghuspaith' },
    }), 'ROKA');

  batao('dukaan apna commission khud ghata le',
    await patchDoc(vend, `vendors/${VENDOR_ID}`, {
      adminCommission: { mapValue: { fields: { commissionType: { stringValue: 'Percent' }, fix_commission: { doubleValue: 0 } } } },
    }), 'ROKA');

  console.log('\n=== JAAN-BOOJH KAR KHULA CHHODA HAI (ye CHALNA chahiye) ===');

  // Subscription wale field rules mein ROKE NAHI gaye. Ye soch-samajh kar hai:
  // app KHUD in par likhta hai - subscription khareedne par
  // (subscription_controller.dart) aur har order par ginti ghatane ke liye
  // (home_screen.dart mein subscriptionTotalOrders - 1). Rok lagate to
  // dukaan ka app har order par fail hone lagta.
  //
  // Khatra kam hai: ye sirf "kitne order ki ijaazat hai" wali ginti hai,
  // paisa nahi. Aur Jhabua ki dukaanein hamari apni hain, koi ajnabi
  // marketplace nahi. Commission aur kamai (adminCommission/walletAmount)
  // par rok upar lagi hui hai - wahi asli paise wali cheez hai.
  //
  // Aage kabhi subscription ka kaam panel/Cloud Function par le jaayein,
  // tab is par bhi rok laga dena aur is jaanch ko 'ROKA' kar dena.
  batao('dukaan apni order-ginti badal sakti hai (khula hai)',
    await patchDoc(vend, `vendors/${VENDOR_ID}`, {
      subscriptionTotalOrders: { stringValue: '999999' },
    }), 'CHALA');

  // ---- safai: jo badla tha wapas theek karo ----
  //
  // DHYAN: jo jaanch 'CHALA' deti hai wo dukaan ka data SACH MEIN badal deti
  // hai. Isliye har aisi cheez ki purani value upar padh kar rakhi jaati hai
  // aur yahan wapas likhi jaati hai. Ye bhoolna mehnga padta hai - ek baar
  // test ne dukaan ki order-ginti 999999 chhod di thi.
  const wapas = {};
  wapas.reststatus = purana_reststatus === null
    ? admin.firestore.FieldValue.delete()
    : purana_reststatus;
  wapas.subscriptionTotalOrders = purana_subOrders === null
    ? admin.firestore.FieldValue.delete()
    : purana_subOrders;

  await db.collection('vendors').doc(VENDOR_ID).update(wapas);
  await db.collection('vendor_products').doc(TEST_PRODUCT).delete();

  console.log(sab ? '\nSAB THEEK HAI' : '\nKUCH GALAT HAI - upar dekho');
  process.exit(sab ? 0 : 1);
})().catch(e => { console.error('Error:', e.message); process.exit(1); });
