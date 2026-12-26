/**
 * ============================================================================
 *  Refund aur cashback ke SABOOT ki jaanch — EMULATOR par (4 Oct 2026)
 * ----------------------------------------------------------------------------
 *  refund.js ab paisa tabhi lautata hai jab paise ka saboot ho (spend_ entry,
 *  paid Razorpay parchi, door QR), aur walletCredits.js cashback ki rakam
 *  asli offer se tay karta hai. Ye tool asli trigger chala kar dekhta hai.
 *  Live ya test project ko haath nahi lagta.
 *
 *  CHALANE KA TARIKA:
 *      cd "D:\Pawanveg Food With Claude\firebase"
 *      node D:/pawanveg-2o/firebase/node_modules/firebase-tools/lib/bin/firebase.js ^
 *          emulators:exec --project pawanveg-official --only functions,firestore ^
 *          "node tools/test-refund-saboot-local.js"
 *
 *  (`--project pawanveg-official` sirf naam ke liye hai — emulator mein
 *   kuch bhi asli project par nahi jaata. Firestore emulator khud pakka
 *   karta hai: FIRESTORE_EMULATOR_HOST na ho to ye tool chalega hi nahi.)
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
function jaanch(naam, sahi) {
    if (sahi) { pass++; console.log(`  ✓ ${naam}`); }
    else { fail++; failures.push(naam); console.log(`  ✗ ${naam}`); }
}
const ruko = (ms) => new Promise(r => setTimeout(r, ms));

async function walletKaHaal(uid, docId) {
    // trigger ko thoda samay do
    for (let i = 0; i < 50; i++) {
        const d = await db.collection('wallet').doc(docId).get();
        if (d.exists) break;
        await ruko(300);
    }
    const u = await db.collection('users').doc(uid).get();
    const w = await db.collection('wallet').doc(docId).get();
    return { balance: Number((u.data() || {}).wallet_amount || 0), entry: w.exists ? w.data() : null };
}

async function order(id, data) {
    await db.collection('restaurant_orders').doc(id).set(Object.assign({
        id, authorID: 'g1', vendorID: 'v1', vendor: { author: 'm1', title: 'Test' },
        status: 'Order Placed', createdAt: TS.now(), products: [], deliveryCharge: '0', tip_amount: '0',
    }, data));
}
const cancel = (id) => db.collection('restaurant_orders').doc(id).update({ status: 'Order Cancelled' });

async function main() {
    await db.collection('users').doc('g1').set({ id: 'g1', role: 'customer', wallet_amount: 0 });
    await db.collection('users').doc('m1').set({ id: 'm1', role: 'vendor', vendorID: 'v1', wallet_amount: 0 });

    console.log('\n--- refund ---');

    // 1. Wallet order, paisa kata hi nahi -> refund nahi
    await order('w_nahi', { payment_method: 'wallet', totalAmount: 500 });
    await cancel('w_nahi');
    await ruko(3000);
    let h = await walletKaHaal('g1', 'refund_w_nahi');
    jaanch('🔴 wallet order, paisa kata hi nahi -> refund NAHI', !h.entry && h.balance === 0);

    // 2. Wallet order, spend_ hai -> utna hi wapas
    await order('w_haan', { payment_method: 'wallet', totalAmount: 200 });
    await db.collection('wallet').doc('spend_w_haan').set({ id: 'spend_w_haan', user_id: 'g1', amount: 200, isTopUp: false });
    await cancel('w_haan');
    h = await walletKaHaal('g1', 'refund_w_haan');
    jaanch('wallet order, paisa kata tha -> 200 wapas', h.entry && h.entry.amount === 200 && h.balance === 200);

    // 3. Razorpay likha, koi parchi nahi -> refund nahi
    await order('r_nahi', { payment_method: 'razorpay', totalAmount: 50000 });
    await cancel('r_nahi');
    await ruko(3000);
    h = await walletKaHaal('g1', 'refund_r_nahi');
    jaanch('🔴 "razorpay" likha par payment nahi -> refund NAHI', !h.entry && h.balance === 200);

    // 4. Razorpay, paid parchi -> wapas
    await db.collection('razorpay_intents').doc('order_RZP1').set({
        uid: 'g1', razorpayOrderId: 'order_RZP1', paise: 30000, status: 'paisa-aaya', createdAt: TS.now(),
    });
    await order('r_haan', { payment_method: 'razorpay', totalAmount: 300 });
    await cancel('r_haan');
    h = await walletKaHaal('g1', 'refund_r_haan');
    jaanch('razorpay, paid parchi mili -> 300 wapas', h.entry && h.entry.amount === 300 && h.balance === 500);

    // 5. Wahi parchi doosre order ke refund mein -> nahi
    await order('r_dobara', { payment_method: 'razorpay', totalAmount: 300 });
    await cancel('r_dobara');
    await ruko(3000);
    h = await walletKaHaal('g1', 'refund_r_dobara');
    jaanch('🔴 ek hi payment se doosre order ka refund NAHI', !h.entry && h.balance === 500);

    // 6. Parchi jiska paisa aaya hi nahi -> nahi
    await db.collection('razorpay_intents').doc('order_RZP2').set({
        uid: 'g1', razorpayOrderId: 'order_RZP2', paise: 40000, status: 'nipat-gayi',
        natija: 'paisa-aaya-hi-nahi', createdAt: TS.now(),
    });
    await order('r_chhoda', { payment_method: 'razorpay', totalAmount: 400 });
    await cancel('r_chhoda');
    await ruko(3000);
    h = await walletKaHaal('g1', 'refund_r_chhoda');
    jaanch('checkout chhoda (paisa aaya hi nahi) -> refund NAHI', !h.entry && h.balance === 500);

    // 7. COD -> kabhi nahi
    await order('c1', { payment_method: 'cod', totalAmount: 250 });
    await cancel('c1');
    await ruko(2500);
    h = await walletKaHaal('g1', 'refund_c1');
    jaanch('COD -> refund nahi', !h.entry && h.balance === 500);

    // 8. (11 Oct audit) Razorpay ₹300, dukaan ne ₹100 ka item hataya (wapas ho chuka),
    //    phir reject -> bacha ₹200 wapas aana chahiye
    await db.collection('razorpay_intents').doc('order_RZP3').set({
        uid: 'g1', razorpayOrderId: 'order_RZP3', paise: 30000, status: 'paisa-aaya', createdAt: TS.now(),
    });
    await order('r_hata', { payment_method: 'razorpay', totalAmount: 200, hataayeGayeItem: ['x'] });
    await db.collection('wallet').doc('itemhatao_r_hata').set({ id: 'itemhatao_r_hata', user_id: 'g1', amount: 100 });
    await cancel('r_hata');
    h = await walletKaHaal('g1', 'refund_r_hata');
    jaanch('item hata kar reject -> bacha 200 wapas', h.entry && h.entry.amount === 200 && h.balance === 700);

    // 9. (11 Oct audit) Completed order baad mein cancel -> apne aap refund NAHI
    await order('w_poora', { payment_method: 'wallet', totalAmount: 150 });
    await db.collection('wallet').doc('spend_w_poora').set({ id: 'spend_w_poora', user_id: 'g1', amount: 150, isTopUp: false });
    await db.collection('restaurant_orders').doc('w_poora').update({ status: 'Order Completed' });
    await ruko(2500);
    await cancel('w_poora');
    await ruko(3000);
    h = await walletKaHaal('g1', 'refund_w_poora');
    jaanch('🔴 completed order cancel -> apne aap refund NAHI', !h.entry && h.balance === 700);

    // 10. (11 Oct audit, P5) Panel ne pehle hi refund kar diya -> server dobara NAHI
    await order('w_panel', { payment_method: 'wallet', totalAmount: 120 });
    await db.collection('wallet').doc('spend_w_panel').set({ id: 'spend_w_panel', user_id: 'g1', amount: 120, isTopUp: false });
    // panel ka getRefund(): pehle grahak ka wallet + entry, phir status
    await db.collection('users').doc('g1').update({ wallet_amount: admin.firestore.FieldValue.increment(120) });
    await db.collection('wallet').doc('panel_xyz').set({
        id: 'panel_xyz', user_id: 'g1', order_id: 'w_panel', amount: 120, isTopUp: true,
        transactionUser: 'customer', note: 'Order amount refunded',
    });
    await cancel('w_panel');
    await ruko(3000);
    h = await walletKaHaal('g1', 'refund_w_panel');
    jaanch('🔴 panel pehle refund kar chuka -> server dobara NAHI (sirf panel ka 120)', !h.entry && h.balance === 820);

    // 11. Kisi aur note wali entry (jaise cashback) us order par ho -> refund phir bhi chale
    await order('w_cb', { payment_method: 'wallet', totalAmount: 80 });
    await db.collection('wallet').doc('spend_w_cb').set({ id: 'spend_w_cb', user_id: 'g1', amount: 80, isTopUp: false });
    await db.collection('wallet').doc('koi_aur').set({ id: 'koi_aur', user_id: 'g1', order_id: 'w_cb', amount: 5, isTopUp: true, note: 'Cashback' });
    await cancel('w_cb');
    h = await walletKaHaal('g1', 'refund_w_cb');
    jaanch('doosri entry (cashback) se refund nahi rukta -> 80 wapas', h.entry && h.entry.amount === 80 && h.balance === 900);

    console.log('\n--- cashback ---');
    const aaj = Date.now();
    await db.collection('cashback').doc('cb_fix').set({
        id: 'cb_fix', isEnabled: true, cashbackType: 'Fixed', cashbackAmount: 50, maximumDiscount: 50,
        minumumPurchaseAmount: 100, allPayment: true, allCustomer: true, redeemLimit: 5,
        startDate: TS.fromMillis(aaj - 864e5), endDate: TS.fromMillis(aaj + 864e5),
    });
    await db.collection('cashback').doc('cb_pct').set({
        id: 'cb_pct', isEnabled: true, cashbackType: 'Percent', cashbackAmount: 10, maximumDiscount: 30,
        minumumPurchaseAmount: 0, allPayment: true, allCustomer: true, redeemLimit: 1,
        startDate: TS.fromMillis(aaj - 864e5), endDate: TS.fromMillis(aaj + 864e5),
    });
    const poora = (id) => db.collection('restaurant_orders').doc(id).update({ status: 'Order Completed' });

    // Do order pehle — referral wali "pehla order" shart cashback ki jaanch mein na ulajhe
    await order('cb1', { payment_method: 'cod', totalAmount: 400, subTotal: 400, cashback: { id: 'cb_fix', cashbackValue: 5000 } });
    await poora('cb1');
    h = await walletKaHaal('g1', 'cashback_cb1');
    jaanch('🔴 app ne 5000 likha, offer Fixed 50 -> sirf 50', h.entry && h.entry.amount === 50);

    await order('cb2', { payment_method: 'cod', totalAmount: 400, subTotal: 400, cashback: { id: 'cb_pct', cashbackValue: 40 } });
    await poora('cb2');
    h = await walletKaHaal('g1', 'cashback_cb2');
    jaanch('Percent 10% of 400 = 40, par hadd 30 -> 30', h.entry && h.entry.amount === 30);

    await order('cb3', { payment_method: 'cod', totalAmount: 400, subTotal: 400, cashback: { id: 'nakli', cashbackValue: 999 } });
    await poora('cb3');
    await ruko(3000);
    h = await walletKaHaal('g1', 'cashback_cb3');
    jaanch('🔴 offer maujood hi nahi -> cashback nahi', !h.entry);

    await order('cb4', { payment_method: 'cod', totalAmount: 50, subTotal: 50, cashback: { id: 'cb_fix', cashbackValue: 50 } });
    await poora('cb4');
    await ruko(3000);
    h = await walletKaHaal('g1', 'cashback_cb4');
    jaanch('kam se kam khareed (100) poori nahi -> cashback nahi', !h.entry);

    // 12 Dec 2026 (B7): cb_pct ki hadd 1 — cb2 par mil chuka, dobara nahi
    await order('cb5', { payment_method: 'cod', totalAmount: 400, subTotal: 400, cashback: { id: 'cb_pct', cashbackValue: 40 } });
    await poora('cb5');
    await ruko(3000);
    h = await walletKaHaal('g1', 'cashback_cb5');
    jaanch('🔴 B7: redeemLimit 1 poori — doosri baar cashback NAHI', !h.entry);

    // 12 Dec 2026 (A4): ek parchi ek hi order ki — doosre order par pakki id
    // ho to bhi andaze se nahi milti; capture se zyada refund nahi
    await db.collection('razorpay_intents').doc('order_RZP9').set({
        uid: 'g1', razorpayOrderId: 'order_RZP9', paise: 10000, status: 'paisa-aaya', createdAt: TS.now(),
    });
    await order('r_bada', { payment_method: 'razorpay', totalAmount: 100 });
    await ruko(2500);   // orderPaisaCopy parchi jod de
    await db.collection('restaurant_orders').doc('r_bada').update({ totalAmount: 100 });
    await cancel('r_bada');
    h = await walletKaHaal('g1', 'refund_r_bada');
    jaanch('A4: copy se judi parchi -> 100 wapas', h.entry && h.entry.amount === 100);
    const pc = (await db.collection('razorpay_intents').doc('order_RZP9').get()).data() || {};
    jaanch('A4: parchi order r_bada se judi', pc.orderId === 'r_bada');

    // 12 Dec 2026 (A3): wallet order bina spend_ par dukaan ki kamai nahi
    await order('w_bina', { payment_method: 'wallet', totalAmount: 300, products: [{ price: '300', quantity: 1 }] });
    await poora('w_bina');
    await ruko(3000);
    const vk = await db.collection('wallet').doc('vendor_order_w_bina').get();
    const ruk = await db.collection('kamai_ruki').doc('vendor_w_bina').get();
    jaanch('🔴 A3: bina kate paise ke wallet order par dukaan ko kamai NAHI (kamai_ruki mein)', !vk.exists && ruk.exists);

    console.log('\n' + '='.repeat(60));
    console.log(`  Nateeja: ${pass} theek, ${fail} fail`);
    if (fail) failures.forEach(f => console.log(`    - ${f}`));
    console.log('='.repeat(60));
    process.exit(fail ? 1 : 0);
}

main().catch((e) => { console.error('Jaanch chal hi nahi payi:', e); process.exit(1); });
