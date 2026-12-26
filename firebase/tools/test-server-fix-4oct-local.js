/**
 * ============================================================================
 *  4 Oct 2026 ke server fix ki jaanch — EMULATOR par
 * ----------------------------------------------------------------------------
 *  referral (khud ko nahi), item hatao (refund ki hadd), door QR ka der wala
 *  sudhaar (driver type), driver withdraw (sirf driver). Live ko haath nahi.
 *
 *  CHALANE KA TARIKA (functions/.env.local se WhatsApp/Razorpay band rakho):
 *      cd "D:\Pawanveg Food With Claude\firebase"
 *      node D:/pawanveg-2o/firebase/node_modules/firebase-tools/lib/bin/firebase.js ^
 *          emulators:exec --project pawanveg-official --only functions,firestore ^
 *          "node tools/test-server-fix-4oct-local.js"
 * ============================================================================
 */
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');
if (!process.env.FIRESTORE_EMULATOR_HOST) {
    console.error('FIRESTORE_EMULATOR_HOST nahi hai — ye tool sirf emulator par chalta hai.');
    process.exit(1);
}
const admin = require('firebase-admin');
admin.initializeApp({ projectId: process.env.GCLOUD_PROJECT || 'pawanveg-official' });
const db = admin.firestore();
const TS = admin.firestore.Timestamp;

let pass = 0, fail = 0;
const failures = [];
function jaanch(naam, sahi, extra) {
    if (sahi) { pass++; console.log(`  ✓ ${naam}`); }
    else { fail++; failures.push(naam); console.log(`  ✗ ${naam}${extra ? '  (' + extra + ')' : ''}`); }
}
const ruko = (ms) => new Promise(r => setTimeout(r, ms));
async function intezaar(fn, ms = 40000) {
    const ant = Date.now() + ms;
    while (Date.now() < ant) { const v = await fn(); if (v) return v; await ruko(300); }
    return null;
}
const balance = async (uid) => Number(((await db.collection('users').doc(uid).get()).data() || {}).wallet_amount || 0);

async function main() {
    console.log('\n--- referral ---');
    await db.collection('settings').doc('referral_amount').set({ referralAmount: '25' });
    for (const u of ['r_bulane', 'r_naya', 'r_khud']) {
        await db.collection('users').doc(u).set({ id: u, role: 'customer', wallet_amount: 0 });
    }
    await db.collection('referral').doc('r_bulane').set({ id: 'r_bulane', referralBy: '', referralCode: 'AAA1' });
    await db.collection('referral').doc('r_naya').set({ id: 'r_naya', referralBy: 'r_bulane', referralCode: 'BBB2' });
    await db.collection('referral').doc('r_khud').set({ id: 'r_khud', referralBy: 'r_khud', referralCode: 'CCC3' });

    const pehlaOrder = async (id, uid) => {
        await db.collection('restaurant_orders').doc(id).set({
            id, authorID: uid, vendorID: 'v1', vendor: { author: 'm1' }, status: 'Order Placed',
            payment_method: 'cod', totalAmount: 100, createdAt: TS.now(), products: [],
        });
        await db.collection('restaurant_orders').doc(id).update({ status: 'Order Completed' });
    };
    await pehlaOrder('ref_o1', 'r_naya');
    const mila = await intezaar(async () => (await db.collection('wallet').doc('referral_ref_o1').get()).exists);
    jaanch('asli referral: bulane wale ko 25', mila && (await balance('r_bulane')) === 25);

    await pehlaOrder('ref_o2', 'r_khud');
    await ruko(5000);
    jaanch('🔴 khud ko referralBy likha -> referral NAHI', !(await db.collection('wallet').doc('referral_ref_o2').get()).exists);

    console.log('\n--- item hatao ---');
    await db.collection('users').doc('ih_g').set({ id: 'ih_g', role: 'customer', wallet_amount: 0 });
    await db.collection('restaurant_orders').doc('ih_o').set({
        id: 'ih_o', authorID: 'ih_g', vendorID: 'v1', vendor: { author: 'm1' }, status: 'Order Placed',
        payment_method: 'razorpay', totalAmount: 120, discount: 100, createdAt: TS.now(),
        deliveryCharge: '0', tip_amount: '0',
        products: [
            { id: 'a', name: 'Paneer', price: '200', discountPrice: '0', quantity: 1, extras_price: '0' },
            { id: 'b', name: 'Roti', price: '20', discountPrice: '0', quantity: 1, extras_price: '0' },
        ],
    });
    await db.collection('restaurant_orders').doc('ih_o').update({ itemHatao: ['a'] });
    const ih = await intezaar(async () => {
        const w = await db.collection('wallet').doc('itemhatao_ih_o').get();
        return w.exists ? w.data() : null;
    });
    const o = (await db.collection('restaurant_orders').doc('ih_o').get()).data();
    jaanch('🔴 coupon bade hone par naya total minus nahi (0)', Number(o.totalAmount) === 0, `total ${o.totalAmount}`);
    jaanch('🔴 refund diye hue (120) se zyada nahi', ih && Number(ih.amount) <= 120 && Number(ih.amount) > 0, ih && `refund ${ih.amount}`);

    console.log('\n--- door QR ka der wala sudhaar ---');
    const earnings = require('../functions/products/earnings.js');
    const qrOrder = { driverID: null, deliveryCharge: '35', tip_amount: '10', isFreeDelivery: false };
    await db.collection('users').doc('d_salary').set({ id: 'd_salary', role: 'driver', wallet_amount: -300 });
    await db.collection('wallet').doc('driver_qr1').set({ id: 'driver_qr1', amount: -300 });
    await earnings.doorQrSudhaar('qr1', Object.assign({}, qrOrder, { driverID: 'd_salary' }));
    jaanch('🔴 salary driver: sirf kata hua 300 wapas, extra kuch nahi', (await balance('d_salary')) === 0, `balance ${await balance('d_salary')}`);

    await db.collection('users').doc('d_parcel').set({ id: 'd_parcel', role: 'driver', wallet_amount: -260, driverEarningType: 'perParcel', perParcelRate: 40 });
    await db.collection('wallet').doc('driver_qr2').set({ id: 'driver_qr2', amount: -260 });
    await earnings.doorQrSudhaar('qr2', Object.assign({}, qrOrder, { driverID: 'd_parcel' }));
    jaanch('perParcel driver: 260 wapas + apna rate 40', (await balance('d_parcel')) === 40, `balance ${await balance('d_parcel')}`);

    await db.collection('users').doc('d_aff').set({ id: 'd_aff', role: 'driver', wallet_amount: -255, driverEarningType: 'affiliate' });
    await db.collection('wallet').doc('driver_qr3').set({ id: 'driver_qr3', amount: -255 });
    await earnings.doorQrSudhaar('qr3', Object.assign({}, qrOrder, { driverID: 'd_aff' }));
    jaanch('affiliate driver: 255 wapas + delivery 35 + tip 10', (await balance('d_aff')) === 45, `balance ${await balance('d_aff')}`);

    console.log('\n--- driver withdraw ---');
    const wallet = require('../functions/products/wallet.js');
    await db.collection('users').doc('w_grahak').set({ id: 'w_grahak', role: 'customer', wallet_amount: 500 });
    await db.collection('users').doc('w_driver').set({ id: 'w_driver', role: 'driver', wallet_amount: 500 });
    let galti = null;
    try { await wallet.driverWithdrawRequest.run({ amount: 100, requestId: 'req_grahak_1' }, { auth: { uid: 'w_grahak' } }); }
    catch (e) { galti = e.code || e.message; }
    jaanch('🔴 grahak withdraw request nahi bana sakta', galti === 'permission-denied' && (await balance('w_grahak')) === 500, `galti ${galti}`);
    let theek = null;
    try { theek = await wallet.driverWithdrawRequest.run({ amount: 100, requestId: 'req_driver_1' }, { auth: { uid: 'w_driver' } }); }
    catch (e) { theek = e.message; }
    jaanch('driver withdraw request bana sakta hai', theek && theek.status === 'ho-gaya' && (await balance('w_driver')) === 400, JSON.stringify(theek));

    console.log('\n' + '='.repeat(60));
    console.log(`  Nateeja: ${pass} theek, ${fail} fail`);
    if (fail) failures.forEach(f => console.log(`    - ${f}`));
    console.log('='.repeat(60));
    process.exit(fail ? 1 : 0);
}
main().catch((e) => { console.error('Jaanch chal hi nahi payi:', e); process.exit(1); });
