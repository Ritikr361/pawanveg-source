// ============================================================================
//  WALLET ORDER KA PEHREDAAR — bina kate paise wala order (12 Dec 2026, A3)
// ----------------------------------------------------------------------------
//  Grahak ka app pehle order banata hai, PHIR `walletSpendForOrder` bulata hai
//  (cart_controller.dart -> setOrder). Paisa na kate to app khud order cancel
//  karta hai. Par badla hua app (ya beech mein band hua app) wo call kabhi
//  karta hi nahi — order "Wallet" ka bana, dukaan ne banaya, driver le gaya,
//  aur grahak ka ek rupaya nahi kata. Dispatch (`pawanveg-2o`, us-central1)
//  aur dukaan ka app paise ki jaanch nahi karte.
//
//  Ye har minute dekhta hai: pichhle 60 min ke "wallet" order, 3 min se
//  purane, jinka `wallet/spend_<orderId>` nahi hai -> order cancel
//  (`cancelFault: 'payment'` — cancelSettlement.js us par kisi ko paisa nahi
//  deta, refund.js ko kata hua paisa milta hi nahi isliye refund bhi nahi).
//
//  Cancel TRANSACTION mein hota hai jo `spend_` aur order dono padhta hai —
//  `walletSpendForOrder` bhi wahi dono padhta hai. Isliye "paisa kat gaya aur
//  order bhi cancel" kabhi nahi ho sakta.
//
//  Doosra pehra `earnings.js` mein: `spend_` na ho to dukaan ki kamai ruki
//  (`kamai_ruki`).
//
//  BAND KARNE KA SWITCH: .env WALLET_PEHREDAAR_OFF=1
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const REGION = 'asia-south1';

/** Itni der tak app ko `walletSpendForOrder` bulane ka mauka */
const MOHLAT_MS = 3 * 60 * 1000;
/** Isse purane order nahi dekhte (kharcha + purane atke order) */
const KHIDKI_MS = 60 * 60 * 1000;

const KHATAM = ['Order Cancelled', 'Order Rejected', 'Order Completed'];

function ms(t) {
    if (!t) return 0;
    if (typeof t.toMillis === 'function') return t.toMillis();
    if (typeof t.toDate === 'function') return t.toDate().getTime();
    return 0;
}

/** Ek order: paisa kata nahi to cancel. @returns 'cancel-kiya'|'paisa-kata'|'aage-badh-gaya'|... */
async function ekOrderJaancho(ref) {
    const spendRef = firestore.collection('wallet').doc(`spend_${ref.id}`);
    return firestore.runTransaction(async (t) => {
        const sp = await t.get(spendRef);
        const o = await t.get(ref);
        if (!o.exists) return 'order-nahi';
        if (sp.exists) return 'paisa-kata';
        const order = o.data() || {};
        if (String(order.payment_method || '').toLowerCase() !== 'wallet') return 'wallet-nahi';
        if (KHATAM.includes(order.status)) return 'khatam';
        t.update(ref, {
            status: 'Order Cancelled',
            cancelFault: 'payment',
            cancelNote: 'Wallet se paisa nahi kata tha',
            autoCancelBy: 'wallet-pehredaar',
            autoCancelReason: 'walletSpendForOrder nahi chala — paisa kata hi nahi',
            autoCancelAt: admin.firestore.Timestamp.now(),
        });
        return 'cancel-kiya';
    });
}

async function jaanchChalao(abMs) {
    const ab = abMs || Date.now();
    const se = admin.firestore.Timestamp.fromMillis(ab - KHIDKI_MS);
    // Sirf createdAt par range — single-field index, naya index nahi chahiye
    const snap = await firestore.collection('restaurant_orders')
        .where('createdAt', '>=', se)
        .limit(500)
        .get();

    const ginti = {};
    for (const d of snap.docs) {
        const o = d.data() || {};
        if (String(o.payment_method || '').toLowerCase() !== 'wallet') continue;
        if (KHATAM.includes(o.status)) continue;
        const bana = ms(o.createdAt);
        if (!bana || ab - bana < MOHLAT_MS) continue;
        try {
            const r = await ekOrderJaancho(d.ref);
            ginti[r] = (ginti[r] || 0) + 1;
            if (r === 'cancel-kiya') {
                console.error(`[walletPehredaar] 🔴 order ${d.id}: wallet se paisa kata hi nahi — CANCEL kiya ` +
                    `(grahak ${o.authorID}, ₹${o.totalAmount})`);
            }
        } catch (e) {
            console.error(`[walletPehredaar] order ${d.id}: galti - ${e.message}`);
        }
    }
    return ginti;
}

exports.walletOrderPehredaar = functions
    .region(REGION)
    .pubsub
    .schedule('every 1 minutes')
    .timeZone('Asia/Kolkata')
    .onRun(async () => {
        if (process.env.WALLET_PEHREDAAR_OFF === '1') {
            console.log('[walletPehredaar] WALLET_PEHREDAAR_OFF=1 — band hai');
            return null;
        }
        const ginti = await jaanchChalao();
        if (Object.keys(ginti).length) console.log('[walletPehredaar]', JSON.stringify(ginti));
        return null;
    });

exports._jaanch = { ekOrderJaancho, jaanchChalao, MOHLAT_MS };
