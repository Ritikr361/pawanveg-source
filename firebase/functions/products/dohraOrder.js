// ===========================================================================
//  dohraOrderRoko — ek hi order do baar bane to doosra apne aap cancel
//  (14 Dec 2026)
// ---------------------------------------------------------------------------
//  KYUN: grahak app ka "Pay Now" do baar dab jaata tha aur ~1.2 second ke
//  farak se DO order ban jaate the (21 din mein ~8 jodi — Dada Ji, Bharat,
//  Momo Street, Apna...). App mein fix ho gaya (commit 92c3424), par bahut se
//  grahak app update hi nahi karte. Isliye rok server par bhi.
//
//  PEHCHAAN — sab ek saath mile tabhi "dohra":
//    - wahi grahak (authorID), wahi dukaan (vendorID)
//    - wahi saamaan (har line ka id + ginti)
//    - DOHRA_SECOND (10 sec) ke andar bana
//    - dono COD — sirf COD ko chhoote hain (neeche wajah)
//
//  KAUN CANCEL HOTA HAI: hamesha BAAD wala (createdAt; barabar ho to bada id).
//  Dono order ka trigger ek saath chalta hai aur dono ek-doosre ko dekhte hain —
//  isliye niyam aisa ho ki dono ka faisla ek hi nikle. Pehla order bachta hai.
//
//  SIRF COD KYUN: online/wallet par dohra order ka matlab ya to do baar paisa
//  (tab cancel + refund.js ka refund sahi hai) ya ek hi payment par do order
//  (tab refund dena = khana + paisa dono). Dono ko yahan se pehchaan nahi
//  sakte, isliye unhe sirf log karte hain. 95%+ order waise bhi COD hain.
//
//  CANCEL KA ASAR (jaancha hua):
//    - refund.js: COD par kuch nahi
//    - cancelSettlement.js: driverID nahi hai -> kuch nahi
//    - whatsappOrderUpdate: COD cancel par template nahi jaata
//    - orderNotifications: dukaan ko "cancel" ka notification (sahi — usne
//      do order dekhe the, ab use pata chale ki ek cancel hai)
//    - calling agent: phone se pehle status dekhta hai -> cancel par phone nahi
//
//  Cancel sirf transaction mein, aur sirf jab order abhi bhi "Order Placed"
//  ho — dukaan ne accept kar liya ho to kuch nahi chhedte.
//
//  Band karna ho: .env mein DOHRA_ORDER_OFF=1
// ===========================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');

const DOHRA_SECOND = 10;

function samaanKiPehchaan(products) {
    if (!Array.isArray(products)) return '';
    return products
        .map(p => `${String((p && p.id) || '')}x${Number((p && p.quantity) || 0)}`)
        .sort()
        .join('|');
}

function waqt(o) {
    const t = o && o.createdAt;
    if (!t) return null;
    if (typeof t.toMillis === 'function') return t.toMillis();
    if (typeof t._seconds === 'number') return t._seconds * 1000;
    return null;
}

function isCod(o) {
    return String((o && o.payment_method) || '').toLowerCase() === 'cod';
}

/**
 * Ye order (id, data) dohra hai ya nahi — aur hai to kis order ka.
 * `pichhle` = usi grahak ke haal ke order ({id, data}).
 * Bina Firebase ke chalta hai, isliye test seedha isi ko bulata hai.
 */
function asliOrderDhundho(id, o, pichhle) {
    const meraWaqt = waqt(o);
    if (meraWaqt == null) return null;
    const meriPehchaan = samaanKiPehchaan(o.products);
    if (!meriPehchaan) return null;

    for (const p of pichhle) {
        if (!p || p.id === id) continue;
        const d = p.data || {};
        if (d.vendorID !== o.vendorID) continue;
        if (!isCod(d)) continue;
        if (d.dohraOrder === true) continue; // khud dohra tha — asli nahi
        if (samaanKiPehchaan(d.products) !== meriPehchaan) continue;
        const unkaWaqt = waqt(d);
        if (unkaWaqt == null) continue;
        if (Math.abs(meraWaqt - unkaWaqt) > DOHRA_SECOND * 1000) continue;

        // Wo PEHLE bana tha? Tab main dohra hoon.
        const woPehle = unkaWaqt < meraWaqt || (unkaWaqt === meraWaqt && p.id < id);
        if (woPehle) return p.id;
    }
    return null;
}

exports.asliOrderDhundho = asliOrderDhundho;

exports.dohraOrderRoko = functions
    .region('asia-south1')
    .firestore
    .document('restaurant_orders/{orderID}')
    .onCreate(async (snap, context) => {
        if (process.env.DOHRA_ORDER_OFF === '1') return null;

        const id = context.params.orderID;
        const o = snap.data() || {};
        if (o.status !== 'Order Placed') return null;
        if (o.isPosOrder === true) return null;
        if (!o.authorID || !o.vendorID) return null;

        const db = admin.firestore();
        // Index authorID + createdAt DESC pehle se hai (grahak app ki order list).
        const qs = await db.collection('restaurant_orders')
            .where('authorID', '==', o.authorID)
            .orderBy('createdAt', 'desc')
            .limit(8)
            .get();
        const pichhle = qs.docs.map(d => ({ id: d.id, data: d.data() }));

        if (!isCod(o)) {
            const asli = asliOrderDhundhoKoiBhi(id, o, pichhle);
            if (asli) {
                console.warn(`[dohra] ⚠️ ${id} shayad ${asli} ka dohra hai par payment "${o.payment_method}" hai — chhoda, haath se dekho`);
            }
            return null;
        }

        const asli = asliOrderDhundho(id, o, pichhle);
        if (!asli) return null;

        const ref = db.collection('restaurant_orders').doc(id);
        const nateeja = await db.runTransaction(async tx => {
            const taaza = await tx.get(ref);
            if (!taaza.exists) return 'order hi nahi';
            const t = taaza.data();
            if (t.status !== 'Order Placed') return 'pehle se ' + t.status;
            tx.update(ref, {
                status: 'Order Cancelled',
                dohraOrder: true,
                dohraKaAsli: asli,
                cancelFault: 'dohra',
            });
            return 'cancel';
        });

        console.log(`[dohra] ${id} = ${asli} ka dohra (${o.vendor && o.vendor.title}) -> ${nateeja}`);
        return null;
    });

// Online/wallet ke liye sirf khabar — payment ki shart ke bina wahi milaan.
function asliOrderDhundhoKoiBhi(id, o, pichhle) {
    const sab = pichhle.map(p => ({ id: p.id, data: Object.assign({}, p.data, { payment_method: 'cod' }) }));
    return asliOrderDhundho(id, Object.assign({}, o, { payment_method: 'cod' }), sab);
}
