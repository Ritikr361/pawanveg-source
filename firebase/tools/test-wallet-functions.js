/**
 * ============================================================================
 *  Wallet wale Cloud Function ki jaanch — emulator par, bina deploy kiye
 * ----------------------------------------------------------------------------
 *  Ye sabse zaroori jaanch hai, kyunki yahan PAISA hai.
 *
 *  Khaas kar ye dekhna hai ki TOP-UP ki rakam app ke kehne par nahi, Razorpay
 *  ke jawab par tay hoti hai. Isliye yahan Razorpay ko naqli bana dete hain
 *  (asli Razorpay ko call nahi karte) aur dekhte hain ki:
 *     - sahi signature ke saath paisa aata hai, aur RAZORPAY WALI rakam aati hai
 *     - galat signature par kuch nahi hota
 *     - app 5000 kahe par Razorpay 100 kahe -> 100 hi milta hai
 *     - ek hi payment do baar bhejne par paisa ek hi baar milta hai
 *
 *  CHALANE KA TARIKA:
 *      cd "D:\Pawanveg Food With Claude\firebase"
 *      npx -y firebase-tools@13.35.1 emulators:exec --only firestore ^
 *          --project pawanveg-test "node tools/test-wallet-functions.js"
 * ============================================================================
 */

const path = require('path');
const crypto = require('crypto');
const Module = require('module');

// ---- Emulator par chalo, asli Firestore par nahi ----
process.env.FIRESTORE_EMULATOR_HOST = process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080';
process.env.GCLOUD_PROJECT = process.env.GCLOUD_PROJECT || 'pawanveg-test';
process.env.RAZORPAY_KEY = 'rzp_test_JAANCH';
process.env.RAZORPAY_SECRET = 'jaanch_ka_secret_12345';

// Function ke module functions/node_modules se uthao
const FN = path.join(__dirname, '..', 'functions');
Module.globalPaths.push(path.join(FN, 'node_modules'));
process.env.NODE_PATH = path.join(FN, 'node_modules');
Module._initPaths();

const admin = require(path.join(FN, 'node_modules', 'firebase-admin'));
admin.initializeApp({ projectId: process.env.GCLOUD_PROJECT });
const db = admin.firestore();

// ---- Razorpay ko NAQLI bana do (asli API call nahi karenge) ----
let naqliPayment = null;
global.fetch = async (url) => {
    if (!naqliPayment) return { ok: false, status: 404, json: async () => ({}) };
    return { ok: true, status: 200, json: async () => naqliPayment };
};

const wallet = require(path.join(FN, 'products', 'wallet.js'));

const GRAHAK = 'jaanch_grahak_1';

let pass = 0, fail = 0;
const failures = [];

async function jaanch(naam, fn) {
    try {
        await fn();
        pass++;
        console.log(`  ✓ ${naam}`);
    } catch (e) {
        fail++;
        failures.push(`${naam} :: ${e.message}`);
        console.log(`  ✗ ${naam}`);
        console.log(`      ${e.message}`);
    }
}

function chahiye(shart, kya) {
    if (!shart) throw new Error(kya);
}

/** Callable function ko seedha bulao (jaise Firebase bulata hai) */
function call(fn, data, uid = GRAHAK) {
    const handler = fn.run || fn;
    return handler(data, { auth: uid ? { uid } : null });
}

async function balance() {
    const s = await db.collection('users').doc(GRAHAK).get();
    return Number((s.data() || {}).wallet_amount || 0);
}

function sign(orderId, paymentId) {
    return crypto.createHmac('sha256', process.env.RAZORPAY_SECRET)
        .update(`${orderId}|${paymentId}`).digest('hex');
}

async function safai() {
    for (const c of ['wallet', 'gift_purchases']) {
        const s = await db.collection(c).get();
        for (const d of s.docs) {
            if (d.id.includes('jaanch') || (d.data().user_id === GRAHAK)) await d.ref.delete();
        }
    }
    await db.collection('users').doc(GRAHAK).delete().catch(() => {});
    await db.collection('restaurant_orders').doc('jaanch_order_1').delete().catch(() => {});
}

async function main() {
    console.log(`\nEmulator: ${process.env.FIRESTORE_EMULATOR_HOST}\n`);
    await safai();
    await db.collection('users').doc(GRAHAK).set({ id: GRAHAK, role: 'customer', wallet_amount: 0 });

    // =====================================================================
    console.log('[A] Top-up — rakam Razorpay se aati hai, app se nahi');
    // =====================================================================

    await jaanch('sahi signature par paisa aata hai, aur Razorpay wali rakam aati hai', async () => {
        naqliPayment = { order_id: 'ord_A', status: 'captured', currency: 'INR', amount: 50000 }; // 500 rupaye
        const r = await call(wallet.walletTopUp, {
            razorpay_order_id: 'ord_A', razorpay_payment_id: 'pay_A',
            razorpay_signature: sign('ord_A', 'pay_A'),
        });
        chahiye(r.amount === 500, `rakam 500 honi chahiye thi, mili ${r.amount}`);
        chahiye(await balance() === 500, `balance 500 hona chahiye tha, hai ${await balance()}`);
    });

    await jaanch('GALAT signature par kuch nahi hota (sabse zaroori)', async () => {
        naqliPayment = { order_id: 'ord_B', status: 'captured', currency: 'INR', amount: 100000 };
        let ruka = false;
        try {
            await call(wallet.walletTopUp, {
                razorpay_order_id: 'ord_B', razorpay_payment_id: 'pay_B',
                razorpay_signature: 'bilkul_galat_signature',
            });
        } catch (e) { ruka = true; }
        chahiye(ruka, 'galat signature chal gaya!');
        chahiye(await balance() === 500, `balance nahi badalna chahiye tha, hai ${await balance()}`);
    });

    await jaanch('app 5000 kahe par Razorpay 100 kahe -> sirf 100 milte hain', async () => {
        naqliPayment = { order_id: 'ord_C', status: 'captured', currency: 'INR', amount: 10000 }; // 100
        const r = await call(wallet.walletTopUp, {
            razorpay_order_id: 'ord_C', razorpay_payment_id: 'pay_C',
            razorpay_signature: sign('ord_C', 'pay_C'),
            amount: 5000,          // <- app ka jhooth, ise andekha hona chahiye
        });
        chahiye(r.amount === 100, `100 milne chahiye the, mile ${r.amount}`);
        chahiye(await balance() === 600, `balance 600 hona chahiye tha, hai ${await balance()}`);
    });

    await jaanch('wahi payment DOBARA bhejo to paisa dobara nahi milta', async () => {
        naqliPayment = { order_id: 'ord_A', status: 'captured', currency: 'INR', amount: 50000 };
        const r = await call(wallet.walletTopUp, {
            razorpay_order_id: 'ord_A', razorpay_payment_id: 'pay_A',
            razorpay_signature: sign('ord_A', 'pay_A'),
        });
        chahiye(r.pehleHoChuka === true, 'dobara wala pakda nahi gaya');
        chahiye(await balance() === 600, `balance 600 hi rehna chahiye tha, hai ${await balance()}`);
    });

    await jaanch('payment "captured" na ho to paisa nahi milta', async () => {
        naqliPayment = { order_id: 'ord_D', status: 'authorized', currency: 'INR', amount: 90000 };
        let ruka = false;
        try {
            await call(wallet.walletTopUp, {
                razorpay_order_id: 'ord_D', razorpay_payment_id: 'pay_D',
                razorpay_signature: sign('ord_D', 'pay_D'),
            });
        } catch (e) { ruka = true; }
        chahiye(ruka, 'aadhe payment par bhi paisa mil gaya!');
        chahiye(await balance() === 600, `balance 600 rehna chahiye tha, hai ${await balance()}`);
    });

    await jaanch('bina login top-up nahi hota', async () => {
        let ruka = false;
        try {
            await call(wallet.walletTopUp, { razorpay_order_id: 'x', razorpay_payment_id: 'y', razorpay_signature: 'z' }, null);
        } catch (e) { ruka = true; }
        chahiye(ruka, 'bina login chal gaya!');
    });

    // =====================================================================
    console.log('\n[B] Order ka paisa katna');
    // =====================================================================

    await db.collection('restaurant_orders').doc('jaanch_order_1').set({
        id: 'jaanch_order_1', authorID: GRAHAK, status: 'Order Placed', totalAmount: 250,
    });

    await jaanch('order ki rakam ORDER se aati hai (app jo bheje wo andekha)', async () => {
        const r = await call(wallet.walletSpendForOrder, { orderId: 'jaanch_order_1', amount: 1 });
        chahiye(r.amount === 250, `250 katne chahiye the, kate ${r.amount}`);
        chahiye(await balance() === 350, `balance 350 hona chahiye tha, hai ${await balance()}`);
    });

    await jaanch('wahi order dobara bhejo to dobara nahi katta', async () => {
        const r = await call(wallet.walletSpendForOrder, { orderId: 'jaanch_order_1' });
        chahiye(r.pehleHoChuka === true, 'dobara wala pakda nahi gaya');
        chahiye(await balance() === 350, `balance 350 hi rehna chahiye tha, hai ${await balance()}`);
    });

    await jaanch('kisi AUR ka order nahi kata ja sakta', async () => {
        let ruka = false;
        try {
            await call(wallet.walletSpendForOrder, { orderId: 'jaanch_order_1' }, 'koi_aur_aadmi');
        } catch (e) { ruka = true; }
        chahiye(ruka, 'doosre ka order kat gaya!');
    });

    await jaanch('balance se zyada ka order nahi katta (minus mein nahi jaata)', async () => {
        await db.collection('restaurant_orders').doc('jaanch_order_2').set({
            id: 'jaanch_order_2', authorID: GRAHAK, status: 'Order Placed', totalAmount: 99999,
        });
        let ruka = false;
        try {
            await call(wallet.walletSpendForOrder, { orderId: 'jaanch_order_2' });
        } catch (e) { ruka = true; }
        chahiye(ruka, 'balance se zyada kat gaya!');
        chahiye(await balance() === 350, `balance 350 rehna chahiye tha, hai ${await balance()}`);
        await db.collection('restaurant_orders').doc('jaanch_order_2').delete();
    });

    // =====================================================================
    console.log('\n[C] Gift card');
    // =====================================================================

    await db.collection('gift_purchases').doc('jaanch_gift_1').set({
        id: 'jaanch_gift_1', giftCode: '1111222233334444', giftPin: '123456',
        price: 200, redeem: false,
        expireDate: admin.firestore.Timestamp.fromMillis(Date.now() + 86400000),
    });

    await jaanch('sahi code+pin par gift card bhunta hai', async () => {
        const r = await call(wallet.giftCardRedeem, { giftCode: '1111222233334444', giftPin: '123456' });
        chahiye(r.amount === 200, `200 milne chahiye the, mile ${r.amount}`);
        chahiye(await balance() === 550, `balance 550 hona chahiye tha, hai ${await balance()}`);
    });

    await jaanch('wahi gift card DOBARA nahi bhunta', async () => {
        let ruka = false;
        try {
            await call(wallet.giftCardRedeem, { giftCode: '1111222233334444', giftPin: '123456' });
        } catch (e) { ruka = true; }
        chahiye(ruka, 'gift card do baar bhun gaya!');
        chahiye(await balance() === 550, `balance 550 rehna chahiye tha, hai ${await balance()}`);
    });

    await jaanch('galat pin par kuch nahi hota', async () => {
        await db.collection('gift_purchases').doc('jaanch_gift_2').set({
            id: 'jaanch_gift_2', giftCode: '5555666677778888', giftPin: '999999',
            price: 300, redeem: false,
            expireDate: admin.firestore.Timestamp.fromMillis(Date.now() + 86400000),
        });
        let ruka = false;
        try {
            await call(wallet.giftCardRedeem, { giftCode: '5555666677778888', giftPin: '000000' });
        } catch (e) { ruka = true; }
        chahiye(ruka, 'galat pin chal gaya!');
        chahiye(await balance() === 550, `balance nahi badalna chahiye tha, hai ${await balance()}`);
    });

    await jaanch('tareekh nikal chuke gift card par kuch nahi hota', async () => {
        await db.collection('gift_purchases').doc('jaanch_gift_3').set({
            id: 'jaanch_gift_3', giftCode: '9999000011112222', giftPin: '111111',
            price: 400, redeem: false,
            expireDate: admin.firestore.Timestamp.fromMillis(Date.now() - 86400000),
        });
        let ruka = false;
        try {
            await call(wallet.giftCardRedeem, { giftCode: '9999000011112222', giftPin: '111111' });
        } catch (e) { ruka = true; }
        chahiye(ruka, 'purana gift card chal gaya!');
    });

    await safai();
    for (const g of ['jaanch_gift_1', 'jaanch_gift_2', 'jaanch_gift_3']) {
        await db.collection('gift_purchases').doc(g).delete().catch(() => {});
    }

    console.log('\n' + '='.repeat(64));
    console.log(`  Nateeja: ${pass} theek, ${fail} fail`);
    if (fail) {
        console.log('\n  Jo fail hue:');
        failures.forEach(f => console.log(`    - ${f}`));
    }
    console.log('='.repeat(64) + '\n');
    process.exit(fail ? 1 : 0);
}

main().catch((e) => {
    console.error('Jaanch chal hi nahi payi:', e);
    process.exit(1);
});
