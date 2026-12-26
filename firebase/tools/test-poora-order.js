// POORA ORDER — shuru se aakhir tak ek hi jaanch.
//
// Ye tool order ka poora safar chala kar dekhta hai:
//
//    Order Placed -> Order Accepted -> Driver Pending -> Driver Accepted
//                 -> Order Shipped -> Order Completed
//
// aur har kadam par ye jaanchta hai ki:
//    - Cloud Function ne apna kaam kiya (dispatch, timings, kamai)
//    - Firestore ke niyam ne sahi logon ko hi likhne diya
//    - driver ke paas order sach mein pahuncha
//    - aakhir mein dukaan aur driver ka paisa sahi bana
//
// ⚠️ ZAROORI BAAT — likhna har role ke APNE login se hota hai
//
//    Admin SDK (service account) niyamon se BAHAR hota hai. Agar hum usse
//    likhte, to jaanch jhooth bolti — niyam toote hue hote aur pata hi nahi
//    chalta. Isliye har kadam wahi banda karta hai jo app mein karta hai:
//    dukaan apne token se, driver apne token se. Bilkul waise hi jaise app
//    karta hai.
//
// Aakhir mein sab naqli data mita diya jaata hai.
//
// Chalane ka tarika:
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-poora-order.js"

module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const fs = require('fs');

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

const ORDER = '_jaanch_poora_test';
const DUKAAN = '0gvjR0a5ZGNWkra6XwPnVUTZupq2';        // pawanveg007@gmail.com
const DRIVER = 'aMfGsPeZPFUEWvq4JR5jQTvqys53';        // Vinod Chouhan
const NAKAL_SE = '8cb66df9-ffb1-4687-90a4-878bfaf8e996';  // asli order jiski nakal banti hai

let sab = true;
function batao(naam, theek, extra) {
    if (!theek) sab = false;
    console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(52)} | ${extra || ''}`);
}
const ruko = (ms) => new Promise((r) => setTimeout(r, ms));

async function jabTak(check, seconds) {
    for (let i = 0; i < seconds * 2; i++) {
        if (await check()) return true;
        await ruko(500);
    }
    return false;
}

async function idTokenFor(uid) {
    const custom = await admin.auth().createCustomToken(uid);
    const r = await fetch(
        `https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key=${API_KEY}`,
        {
            method: 'POST', headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ token: custom, returnSecureToken: true }),
        });
    const j = await r.json();
    if (!j.idToken) throw new Error('idToken nahi mila');
    return j.idToken;
}

/** Kisi ke apne login se document par kuch field badlo (niyam lagenge) */
async function badlo(idToken, path, fields) {
    const mask = Object.keys(fields).map((k) => 'updateMask.fieldPaths=' + k).join('&');
    const r = await fetch(`${BASE}/${path}?${mask}`, {
        method: 'PATCH',
        headers: { Authorization: 'Bearer ' + idToken, 'Content-Type': 'application/json' },
        body: JSON.stringify({ fields }),
    });
    return { status: r.status, text: (await r.text()).slice(0, 160) };
}

const S = (v) => ({ stringValue: String(v) });
const ARR = (list) => ({ arrayValue: { values: list.map(S) } });

async function order() {
    return (await db.collection('restaurant_orders').doc(ORDER).get()).data() || {};
}
async function balance(uid) {
    const d = await db.collection('users').doc(uid).get();
    return Number((d.data() || {}).wallet_amount || 0);
}

async function safai() {
    await db.collection('restaurant_orders').doc(ORDER).delete().catch(() => {});
    await db.collection('order_timings').doc(ORDER).delete().catch(() => {});
    for (const w of ['vendor_order_', 'vendor_tax_', 'driver_']) {
        await db.collection('wallet').doc(w + ORDER).delete().catch(() => {});
    }
    await db.collection('users').doc(DRIVER)
        .update({ orderRequestData: [], inProgressOrderID: [] }).catch(() => {});
}

(async () => {
    console.log('\nTaiyari...');
    await safai();

    // Dono ka balance 0 se shuru — taaki aakhir mein hisaab saaf dikhe
    await db.collection('users').doc(DUKAAN).update({ wallet_amount: 0 });
    await db.collection('users').doc(DRIVER).update({ wallet_amount: 0 });

    // Ek ASLI order ki nakal — data bilkul asli jaisa rahe
    const src = (await db.collection('restaurant_orders').doc(NAKAL_SE).get()).data();
    const o = Object.assign({}, src);
    o.id = ORDER;
    o.status = 'Order Placed';
    o.driverID = null;
    o.driverRequestedTo = null;
    o.rejectedByDrivers = [];
    o.payment_method = 'COD';
    o.createdAt = admin.firestore.Timestamp.now();
    await db.collection('restaurant_orders').doc(ORDER).set(o);

    const dukaanToken = await idTokenFor(DUKAAN);
    const driverToken = await idTokenFor(DRIVER);

    // ======================================================================
    console.log('\n=== 1) DUKAAN order accept karti hai ===\n');
    let r = await badlo(dukaanToken, `restaurant_orders/${ORDER}`, {
        status: S('Order Accepted'),
        estimatedTimeToPrepare: S('00:20'),
    });
    batao('dukaan apne login se order accept kar payi', r.status === 200, `HTTP ${r.status}`);
    if (r.status !== 200) console.log('       jawab:', r.text);

    // ======================================================================
    console.log('\n=== 2) Cloud Function driver dhoondh kar order bhejta hai ===\n');
    const bheja = await jabTak(async () => !!(await order()).driverRequestedTo, 90);
    const o2 = await order();
    batao('order driver ko bheja gaya', bheja, `driverRequestedTo = ${o2.driverRequestedTo || '-'}`);
    batao('sahi driver ko gaya', o2.driverRequestedTo === DRIVER);
    batao('status ab "Driver Pending" hai', o2.status === 'Driver Pending', o2.status);

    const du = (await db.collection('users').doc(DRIVER).get()).data() || {};
    batao('driver ke orderRequestData mein order aa gaya',
        Array.isArray(du.orderRequestData) && du.orderRequestData.includes(ORDER),
        JSON.stringify(du.orderRequestData));

    // Yahi wo kadam hai jo 17 Aug se pehle TOOTA hua tha
    const padha = await fetch(`${BASE}/restaurant_orders/${ORDER}`,
        { headers: { Authorization: 'Bearer ' + driverToken } });
    batao('driver order PADH sakta hai (yahi toota hua tha)',
        padha.status === 200, `HTTP ${padha.status}`);

    // ======================================================================
    console.log('\n=== 3) DRIVER order accept karta hai ===\n');
    r = await badlo(driverToken, `users/${DRIVER}`, {
        orderRequestData: { arrayValue: { values: [] } },
        inProgressOrderID: ARR([ORDER]),
    });
    batao('driver apna record badal paaya', r.status === 200, `HTTP ${r.status}`);

    r = await badlo(driverToken, `restaurant_orders/${ORDER}`, {
        status: S('Driver Accepted'),
        driverID: S(DRIVER),
    });
    batao('driver order accept kar paaya', r.status === 200, `HTTP ${r.status}`);
    if (r.status !== 200) console.log('       jawab:', r.text);

    // ======================================================================
    console.log('\n=== 4) Cloud Function order ko "Order Shipped" karta hai ===\n');
    const shipped = await jabTak(async () => (await order()).status === 'Order Shipped', 90);
    batao('status apne aap "Order Shipped" hua', shipped, (await order()).status);

    // ======================================================================
    console.log('\n=== 5) DRIVER delivery poori karta hai ===\n');
    r = await badlo(driverToken, `restaurant_orders/${ORDER}`, { status: S('Order Completed') });
    batao('driver order poora kar paaya', r.status === 200, `HTTP ${r.status}`);

    // ======================================================================
    console.log('\n=== 6) Kamai apne aap pahunchi? ===\n');
    const dukaanKoMila = await jabTak(async () => (await balance(DUKAAN)) !== 0, 90);
    batao('dukaan ko paisa mila', dukaanKoMila, `balance = ${await balance(DUKAAN)}`);
    batao('dukaan ke order ki entry bani',
        (await db.collection('wallet').doc(`vendor_order_${ORDER}`).get()).exists);
    batao('dukaan ke tax ki entry bani',
        (await db.collection('wallet').doc(`vendor_tax_${ORDER}`).get()).exists);

    const driverKa = await jabTak(async () => (await balance(DRIVER)) !== 0, 90);
    batao('driver ka wallet bhi hila', driverKa, `balance = ${await balance(DRIVER)}`);
    // COD tha, isliye driver ke paas company ka cash hai -> wallet ghatna chahiye
    batao('COD tha isliye driver ka wallet GHATA', (await balance(DRIVER)) < 0);

    // ======================================================================
    console.log('\n=== 7) Waqt ka hisaab bhi bana? ===\n');
    const t = (await db.collection('order_timings').doc(ORDER).get()).data();
    batao('order_timings ka record bana', !!t);
    if (t) {
        const kadam = Object.keys(t).filter((k) => k !== 'orderId');
        console.log('       kadam:', kadam.join(', '));
    }

    // ======================================================================
    console.log('\nNaqli data hata raha hoon...');
    await safai();
    await db.collection('users').doc(DUKAAN).update({ wallet_amount: 0 });
    await db.collection('users').doc(DRIVER).update({ wallet_amount: 0 });

    console.log('\n' + (sab
        ? '✅ POORA ORDER SHURU SE AAKHIR TAK THEEK CHALA.'
        : '❌ KAHIN GADBAD HAI — upar dekho.') + '\n');

    process.exit(sab ? 0 : 1);
})().catch((e) => {
    console.error('\nJaanch beech mein ruk gayi:', e.message);
    safai().finally(() => process.exit(1));
});
