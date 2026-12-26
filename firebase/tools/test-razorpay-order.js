// Razorpay ka order banane wale Cloud Function ki jaanch.
//
// Ye kaam pehle PANEL karta tha. Ab `razorpayCreateOrder` Cloud Function
// karta hai — aur isi wajah se app ko ab panel ki zaroorat hi nahi.
//
// Kya-kya jaancha jaata hai:
//   1. Bina login ke koi order NA bana sake
//   2. Login wale ka order sach mein Razorpay par ban jaye
//   3. Rakam wahi ho jo bheji thi
//   4. Ulti-seedhi rakam (0, minus, bahut badi) par mana ho jaye
//
// Ye ASLI Razorpay par order banata hai — par test key par
// (`rzp_test_...`), isliye koi asli paisa nahi lagta. Razorpay par order
// banane se kuch kharcha nahi hota jab tak payment na ho.
//
// Chalane ka tarika:
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-razorpay-order.js"

module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const fs = require('fs');
const path = require('path');

const sa = require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });

const PROJECT = sa.project_id;
const REGION = 'asia-south1';
const URL = `https://${REGION}-${PROJECT}.cloudfunctions.net/razorpayCreateOrder`;

// Firebase ki web API key — wahi jagah jahan se baaki tool uthate hain.
// ⚠️ Field ka naam `FIREBASE_APIKEY` hai (beech mein underscore NAHI).
function webApiKey() {
    if (process.env.WEB_API_KEY) return process.env.WEB_API_KEY;
    const env = path.join(__dirname, '..', '..', 'SECRETS', 'env-backup', 'Admin-Panel.env');
    const m = fs.readFileSync(env, 'utf8').match(/^FIREBASE_APIKEY=(.+)$/m);
    if (!m) throw new Error('Admin-Panel.env mein FIREBASE_APIKEY nahi mili');
    return m[1].trim();
}

const JAANCH_USER = '_jaanch_razorpay_user';

let sab = true;
function batao(naam, theek, extra) {
    if (!theek) sab = false;
    console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(48)} | ${extra || ''}`);
}

/** Callable function ko bulao. Token na do to "bina login" wali koshish. */
async function bulao(body, idToken) {
    const headers = { 'Content-Type': 'application/json' };
    if (idToken) headers.Authorization = `Bearer ${idToken}`;
    const res = await fetch(URL, {
        method: 'POST',
        headers,
        body: JSON.stringify({ data: body }),
    });
    let jawab = null;
    try { jawab = await res.json(); } catch (e) { /* khaali jawab */ }
    return { status: res.status, jawab };
}

(async () => {
    // ---- naqli user banao aur uska ID token lo ----
    await admin.auth().deleteUser(JAANCH_USER).catch(() => {});
    await admin.auth().createUser({ uid: JAANCH_USER });

    const customToken = await admin.auth().createCustomToken(JAANCH_USER);
    const swap = await fetch(
        `https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${webApiKey()}`,
        {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ token: customToken, returnSecureToken: true }),
        });
    const idToken = (await swap.json()).idToken;
    if (!idToken) throw new Error('ID token nahi mila');

    console.log('\n=== 1) Bina login ke order NA bane ===\n');
    let r = await bulao({ amount: 10000, receipt_id: 'jaanch_1', currency: 'INR' });
    batao('bina token ke roka gaya', r.status === 401 || r.status === 403,
        `HTTP ${r.status}`);

    console.log('\n=== 2) Login wale ka order sach mein bane ===\n');
    r = await bulao({ amount: 10000, receipt_id: 'jaanch_2', currency: 'INR' }, idToken);
    const order = r.jawab && r.jawab.result;
    batao('order ban gaya', r.status === 200 && !!(order && order.id),
        order && order.id ? order.id : `HTTP ${r.status}`);
    batao('Razorpay ka asli order hai (id "order_" se shuru)',
        !!(order && String(order.id).startsWith('order_')));
    batao('rakam wahi hai jo bheji thi (10000 paise = ₹100)',
        !!(order && Number(order.amount) === 10000),
        order ? `mila ${order.amount}` : '');
    batao('receipt wahi hai', !!(order && order.receipt === 'jaanch_2'));
    batao('status "created" hai', !!(order && order.status === 'created'),
        order ? order.status : '');

    console.log('\n=== 3) Ulti-seedhi rakam par mana ho ===\n');
    for (const [naam, rakam] of [['rakam 0', 0], ['rakam minus', -500], ['rakam bahut badi', 999999999]]) {
        const x = await bulao({ amount: rakam, receipt_id: 'jaanch_3', currency: 'INR' }, idToken);
        batao(`${naam} -> mana`, x.status >= 400, `HTTP ${x.status}`);
    }

    const y = await bulao({ amount: 10000, currency: 'INR' }, idToken);
    batao('receipt_id ke bina -> mana', y.status >= 400, `HTTP ${y.status}`);

    const z = await bulao({ amount: 10000, receipt_id: 'j', currency: 'USD' }, idToken);
    batao('INR ke alawa currency -> mana', z.status >= 400, `HTTP ${z.status}`);

    // ---- safai ----
    await admin.auth().deleteUser(JAANCH_USER).catch(() => {});

    console.log('\n' + (sab
        ? '✅ SAB THEEK — Razorpay ka order ab bina panel ke banta hai.'
        : '❌ KUCH GALAT HAI — upar dekho.') + '\n');

    process.exit(sab ? 0 : 1);
})().catch((e) => {
    console.error('\nJaanch beech mein ruk gayi:', e.message);
    admin.auth().deleteUser(JAANCH_USER).catch(() => {}).finally(() => process.exit(1));
});
