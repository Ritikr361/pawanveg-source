// ============================================================================
//  ORDER KE PAISE KI PAKKI COPY — `order_paisa/{orderId}` (12 Dec 2026 jaanch)
// ----------------------------------------------------------------------------
//  KHAAMI (JAANCH-12-DEC-2026.md, A2 + A4):
//
//  Dukaan aur driver ki kamai (`earnings.js`) order ke un field se banti thi
//  jo dukaan/driver ka app baad mein badal sakta tha — `products`,
//  `specialDiscount`, `vendor`, `taxSetting`, `platformFee`... Driver bada
//  `special_discount` likh kar order "Completed" kare to COD ka minus PLUS ban
//  jaata. Order banate waqt `adminCommission: 0` bhi likha ja sakta tha.
//
//  In field ko Firestore ke niyam se nahi pakda ja sakta — teeno app order
//  POORA `set()` karte hain aur Dart model `products`/`vendor`/`taxSetting` ko
//  thoda badal kar likhta hai (CLAUDE.md, firestore.rules ka note). Seedhi
//  barabari lagate hi dukaan/driver ka accept atak jaata.
//
//  ILAAJ: order BANTE hi (onCreate) uske paise wale field ki copy yahan rakh
//  lo. Ye collection sirf server likhta hai (rules mein koi app nahi). Kamai,
//  refund aur item-hatao ab isi copy se chalte hain — order par baad mein
//  kuch bhi likha jaye, paisa nahi badlega.
//
//  Saath mein yahi trigger:
//    - commission DUKAAN ke document / settings se padh kar rakhta hai
//      (order par likha `adminCommission` nahi maana jaata)
//    - coupon ki jaanch karta hai (hai, chalu hai, tareekh baaki hai, kitni
//      chhoot ban sakti hai)
//    - Razorpay order ho to us payment ki parchi (`razorpay_intents`) ko IS
//      order se jod deta hai — ek payment kabhi do order ke peeche nahi
//      khada ho sakta (A4: ek payment par do refund).
//
//  Purane order (is trigger se pehle bane) ki copy nahi hoti — unpar kaam
//  pehle jaisa order ke field se hi chalta hai, log mein likh kar.
//
//  ⚠️ Panel (admin) ne order ka daam badla ho to wo yahan NAHI aata. Aisa
//     karna ho to `order_paisa/{id}.order` bhi haath se theek karna.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const crypto = require('crypto');
const firestore = admin.firestore();
// Seedha modular import — emulator ka admin-proxy `admin.firestore.Timestamp` nahi deta
const { Timestamp } = require('firebase-admin/firestore');

const REGION = 'asia-south1';
const COLL = 'order_paisa';
const PARCHI = 'razorpay_intents';

/** In field se paisa banta hai — order bante hi inki copy */
const PAISA_FIELDS = [
    'products', 'specialDiscount', 'discount', 'couponId', 'couponCode',
    'taxSetting', 'taxScope', 'platformFee', 'platformTax', 'packagingTax',
    'driverDeliveryTax', 'deliveryCharge', 'tip_amount', 'takeAway',
    'isFreeDelivery', 'payment_method', 'totalAmount', 'subTotal', 'totalTax',
    'adminCommission', 'adminCommissionType', 'authorID', 'vendorID',
    'createdAt', 'cashback',
];

/** `vendor` ka sirf paise wala hissa (poora vendor document bahut bada hai) */
const VENDOR_FIELDS = ['id', 'author', 'packagingCharge', 'isSelfDelivery', 'title'];

/** In natije wali parchi ka paisa kisi aur kaam mein lag chuka hai */
const PARCHI_KHATAM = ['wallet-topup-tha', 'wallet-mein-daala', 'gift-card-tha', 'paisa-aaya-hi-nahi', 'uid-nahi-tha'];

// Order bina ids ke (purana app) — parchi andaze se: order se 3 ghante pehle
// tak, 15 min baad tak (ghadi ka farak).
const ANDAZA_PEECHE_MS = 3 * 60 * 60 * 1000;
const ANDAZA_AAGE_MS = 15 * 60 * 1000;

function ank(v) {
    const n = Number(v);
    return isFinite(n) ? n : 0;
}

function ms(t) {
    if (!t) return 0;
    if (typeof t.toMillis === 'function') return t.toMillis();
    if (typeof t.toDate === 'function') return t.toDate().getTime();
    if (typeof t === 'number') return t;
    return 0;
}

/** Order mein se paise wale field nikalo (gayab field chhod do — undefined Firestore nahi leta) */
function paisaFieldNikalo(order) {
    const o = order || {};
    const copy = {};
    for (const k of PAISA_FIELDS) {
        if (o[k] !== undefined) copy[k] = o[k];
    }
    if (o.vendor && typeof o.vendor === 'object') {
        const v = {};
        for (const k of VENDOR_FIELDS) {
            if (o.vendor[k] !== undefined) v[k] = o.vendor[k];
        }
        copy.vendor = v;
    }
    return copy;
}

// ----------------------------------------------------------------------------
//  Commission — wahi jagah se jahan se grahak ka app leta hai
//  (cart_controller.dart: `vendorModel.adminCommission ?? Constant.adminCommission`)
//  App `fix_commission` ko `amount` aur `commissionType` ko type padhta hai.
// ----------------------------------------------------------------------------
async function serverKaCommission(vendorID) {
    try {
        if (vendorID) {
            const v = await firestore.collection('vendors').doc(String(vendorID)).get();
            const ac = v.exists ? (v.data() || {}).adminCommission : null;
            if (ac && typeof ac === 'object') {
                return { amount: ank(ac.fix_commission), commissionType: ac.commissionType || null, kahanSe: 'vendor' };
            }
        }
        const s = await firestore.collection('settings').doc('AdminCommission').get();
        const g = s.exists ? (s.data() || {}) : {};
        return { amount: ank(g.fix_commission), commissionType: g.commissionType || null, kahanSe: 'settings' };
    } catch (e) {
        console.error(`[orderPaisa] commission nahi padh paye (${vendorID}) - ${e.message}`);
        return null;
    }
}

// ----------------------------------------------------------------------------
//  Coupon ki jaanch — app ka `Constant.calculateDiscount()` jaisa hisaab
//  Coupon ka koi "minimum order" ya "kitni baar" field hai hi nahi (12 Dec) —
//  isliye wo jaanch yahan nahi ho sakti.
// ----------------------------------------------------------------------------
function couponSeKitniChhoot(coupon, subTotal) {
    const kism = String(coupon.discountType || '').toLowerCase();
    if (kism === 'percentage' || kism === 'percent') return (ank(subTotal) * ank(coupon.discount)) / 100;
    return ank(coupon.discount);
}

async function couponJaancho(order, subTotal) {
    const o = order || {};
    const maanga = ank(o.discount);
    if (!(maanga > 0)) return { theek: true, maxChhoot: 0, kyun: 'chhoot-nahi' };
    const couponId = o.couponId;
    if (!couponId) return { theek: false, maxChhoot: 0, kyun: 'chhoot hai par couponId nahi' };

    const snap = await firestore.collection('coupons').doc(String(couponId)).get();
    if (!snap.exists) return { theek: false, maxChhoot: 0, kyun: 'coupon hai hi nahi' };
    const c = snap.data() || {};
    if (c.isEnabled === false) return { theek: false, maxChhoot: 0, kyun: 'coupon band hai' };

    const kab = ms(o.createdAt) || Date.now();
    const khatam = ms(c.expiresAt);
    if (khatam && khatam < kab) return { theek: false, maxChhoot: 0, kyun: 'coupon ki tareekh nikal chuki' };

    const dukaan = String(c.resturant_id || '').trim();
    if (dukaan && !['all', 'ALL', 'All'].includes(dukaan) && dukaan !== String(o.vendorID || '')) {
        return { theek: false, maxChhoot: 0, kyun: `coupon dukaan ${dukaan} ka hai` };
    }

    const max = Math.max(0, Math.min(ank(subTotal), couponSeKitniChhoot(c, subTotal)));
    return { theek: maanga <= max + 0.5, maxChhoot: Math.round(max * 100) / 100, kyun: maanga <= max + 0.5 ? 'theek' : 'maangi chhoot coupon se zyada' };
}

// ----------------------------------------------------------------------------
//  Razorpay: signature + parchi ko order se jodna
// ----------------------------------------------------------------------------
function signatureSahi(razorpayOrderId, paymentId, signature) {
    const secret = process.env.RAZORPAY_SECRET;
    if (!secret) return null;   // jaanch hi nahi ho sakti
    if (!razorpayOrderId || !paymentId || !signature) return false;
    const expected = crypto.createHmac('sha256', secret)
        .update(`${razorpayOrderId}|${paymentId}`).digest('hex');
    const a = Buffer.from(expected, 'utf8');
    const b = Buffer.from(String(signature), 'utf8');
    return a.length === b.length && crypto.timingSafeEqual(a, b);
}

/**
 * Parchi ko EK order se jodo — transaction mein, ek hi baar.
 * Pehle se kisi aur order ki ho to nahi judti. Yahi "ek payment, ek order"
 * ki asli rok hai (refund.js aur paymentGuard.js dono isi ko maante hain).
 *
 * @returns {'jud-gaya'|'pehle-se-isi-ki'|'parchi-nahi'|'kisi-aur-grahak-ki'|'kisi-aur-order-ki'|'paisa-kahin-aur-laga'}
 */
async function parchiOrderSeJodo({ razorpayOrderId, orderId, uid, kaise, paymentId }) {
    if (!razorpayOrderId) return 'parchi-nahi';
    const ref = firestore.collection(PARCHI).doc(String(razorpayOrderId));
    return firestore.runTransaction(async (t) => {
        const s = await t.get(ref);
        if (!s.exists) return 'parchi-nahi';
        const p = s.data() || {};
        if (String(p.uid || '') !== String(uid || '')) return 'kisi-aur-grahak-ki';
        if (p.orderId && p.orderId !== orderId) return 'kisi-aur-order-ki';
        if (p.orderId === orderId) return 'pehle-se-isi-ki';
        if (PARCHI_KHATAM.includes(p.natija)) return 'paisa-kahin-aur-laga';
        if (p.kaam === 'topup' || p.kaam === 'giftcard') return 'paisa-kahin-aur-laga';
        const patch = { orderId: String(orderId), orderJudaAt: Timestamp.now(), orderJudaKaise: kaise || 'exact' };
        if (paymentId) patch.orderKaPaymentId = String(paymentId);
        t.update(ref, patch);
        return 'jud-gaya';
    });
}

/**
 * Purana app (order par Razorpay ids nahi): usi grahak ki, usi rakam ki,
 * order ke aas-paas ki, KHAALI parchi dhoondho (sabse nayi pehle).
 */
async function andazeSeParchiDhoondho(orderId, order) {
    const banaMs = ms(order.createdAt);
    if (!banaMs || !order.authorID) return [];
    const rakam = ank(order.totalAmount);
    const q = await firestore.collection(PARCHI)
        .where('uid', '==', String(order.authorID))
        .limit(50)
        .get();
    return q.docs.map((d) => d.data() || {})
        .filter((p) => {
            const t = ms(p.createdAt);
            if (!t || t < banaMs - ANDAZA_PEECHE_MS || t > banaMs + ANDAZA_AAGE_MS) return false;
            if (p.orderId && p.orderId !== orderId) return false;
            if (PARCHI_KHATAM.includes(p.natija)) return false;
            if (p.kaam === 'topup' || p.kaam === 'giftcard') return false;
            if (Math.abs(ank(p.paise) / 100 - rakam) > 1) return false;
            return true;
        })
        .sort((a, b) => ms(b.createdAt) - ms(a.createdAt))
        .map((p) => String(p.razorpayOrderId));
}

/** Razorpay order ke liye parchi jodo — pehle pakki id se, warna andaze se */
async function razorpayParchiJodo(orderId, order) {
    const rOrder = order.razorpay_order_id ? String(order.razorpay_order_id) : '';
    const rPay = order.razorpay_payment_id ? String(order.razorpay_payment_id) : '';
    const sig = order.razorpay_signature ? String(order.razorpay_signature) : '';
    const nateeja = { razorpayOrderId: rOrder || null, paymentId: rPay || null, signatureSahi: null, judi: null, kaise: null };

    if (rOrder) {
        nateeja.signatureSahi = signatureSahi(rOrder, rPay, sig);
        if (nateeja.signatureSahi === false) {
            console.error(`[orderPaisa] 🔴 order ${orderId}: Razorpay signature GALAT (${rOrder}/${rPay}) — payment id nahi maani`);
            nateeja.paymentId = null;
        }
        nateeja.kaise = 'exact';
        nateeja.judi = await parchiOrderSeJodo({
            razorpayOrderId: rOrder, orderId, uid: order.authorID, kaise: 'exact',
            paymentId: nateeja.signatureSahi === false ? null : rPay,
        });
        if (!['jud-gaya', 'pehle-se-isi-ki'].includes(nateeja.judi)) {
            console.error(`[orderPaisa] 🔴 order ${orderId}: parchi ${rOrder} nahi judi — ${nateeja.judi}`);
        }
        return nateeja;
    }

    // Purana app — andaze se
    nateeja.kaise = 'andaza';
    for (const id of await andazeSeParchiDhoondho(orderId, order)) {
        const r = await parchiOrderSeJodo({ razorpayOrderId: id, orderId, uid: order.authorID, kaise: 'andaza' });
        if (r === 'jud-gaya' || r === 'pehle-se-isi-ki') {
            nateeja.razorpayOrderId = id;
            nateeja.judi = r;
            return nateeja;
        }
    }
    nateeja.judi = 'koi-khaali-parchi-nahi';
    console.error(`[orderPaisa] 🔴 order ${orderId}: Razorpay order hai par koi khaali parchi nahi mili ` +
        `(₹${order.totalAmount}, grahak ${order.authorID}) — refund/kamai ke waqt saboot nahi milega`);
    return nateeja;
}

// ============================================================================
//  TRIGGER — order bante hi copy
// ============================================================================
async function copyBanao(orderId, order) {
    const ref = firestore.collection(COLL).doc(String(orderId));
    const o = order || {};

    const copy = {
        orderId: String(orderId),
        authorID: o.authorID || null,
        vendorID: o.vendorID || null,
        banaAt: Timestamp.now(),
        order: paisaFieldNikalo(o),
    };

    copy.commission = await serverKaCommission(o.vendorID);
    if (copy.commission && ank(o.adminCommission) !== copy.commission.amount) {
        console.error(`[orderPaisa] 🔴 order ${orderId}: order par adminCommission ${o.adminCommission} likha, ` +
            `${copy.commission.kahanSe} mein ${copy.commission.amount} hai — server wala maana jayega`);
    }

    try {
        const earnings = require('./earnings');
        const subTotal = earnings.subTotalNikalo(o.products || []);
        copy.coupon = await couponJaancho(o, subTotal);
        if (!copy.coupon.theek) {
            console.error(`[orderPaisa] 🔴 order ${orderId}: coupon ki chhoot ${o.discount} theek nahi — ${copy.coupon.kyun} ` +
                `(max ${copy.coupon.maxChhoot})`);
        }
    } catch (e) {
        console.error(`[orderPaisa] order ${orderId}: coupon nahi jaancha - ${e.message}`);
        copy.coupon = null;
    }

    if (/razor/i.test(String(o.payment_method || ''))) {
        try {
            copy.razorpay = await razorpayParchiJodo(orderId, o);
        } catch (e) {
            console.error(`[orderPaisa] order ${orderId}: parchi jodne mein galti - ${e.message}`);
            copy.razorpay = { judi: 'galti', galti: String(e.message).slice(0, 200) };
        }
    }

    try {
        await ref.create(copy);   // create = ek hi baar; dobara chale to purani copy hi rahe
        return 'ban-gayi';
    } catch (e) {
        if (e && (e.code === 6 || /already exists/i.test(String(e.message)))) return 'pehle-se-thi';
        throw e;
    }
}

exports.orderPaisaCopy = functions
    .region(REGION)
    .firestore
    .document('restaurant_orders/{orderID}')
    .onCreate(async (snap, context) => {
        const orderId = context.params.orderID;
        try {
            const kya = await copyBanao(orderId, snap.data() || {});
            console.log(`[orderPaisa] order ${orderId}: copy ${kya}`);
        } catch (e) {
            console.error(`[orderPaisa] 🔴 order ${orderId}: copy nahi bani - ${e.message}`);
            throw e;   // Google dobara chalayega
        }
        return null;
    });

// ============================================================================
//  PADHNA — kamai/refund/item-hatao ke liye
// ----------------------------------------------------------------------------
//  Order ke upar copy ke paise wale field chadha do. Copy na ho (purana
//  order) to order jaisa hai waisa, `copy: null` ke saath.
// ============================================================================
async function copyPadho(orderId) {
    const s = await firestore.collection(COLL).doc(String(orderId)).get();
    return s.exists ? (s.data() || {}) : null;
}

function copySeOrder(order, copy) {
    if (!copy || !copy.order) return Object.assign({}, order);
    const merged = Object.assign({}, order, copy.order);
    // vendor: baaki jaankari order se, paise wala hissa copy se
    merged.vendor = Object.assign({}, order.vendor || {}, copy.order.vendor || {});
    if (copy.commission) {
        merged.adminCommission = copy.commission.amount;
        merged.adminCommissionType = copy.commission.commissionType;
    }
    if (Array.isArray(copy.hataayeGayeItem)) merged.hataayeGayeItem = copy.hataayeGayeItem;
    return merged;
}

async function paisaWalaOrder(orderId, order) {
    let copy = null;
    try {
        copy = await copyPadho(orderId);
    } catch (e) {
        console.error(`[orderPaisa] order ${orderId}: copy nahi padh paye - ${e.message}`);
        throw e;
    }
    if (!copy) {
        console.log(`[orderPaisa] order ${orderId}: copy nahi hai (purana order) — order ke field maane`);
    }
    return { order: copySeOrder(order || {}, copy), copy };
}

/** Item hatane ke baad copy bhi badlo (server ka hi kaam) */
async function copyMeinItemHatao(orderId, { products, totalAmount, hataayeGayeItem }) {
    const ref = firestore.collection(COLL).doc(String(orderId));
    const s = await ref.get();
    if (!s.exists) return 'copy-nahi';
    await ref.update({
        'order.products': products,
        'order.totalAmount': totalAmount,
        hataayeGayeItem,
        itemHataneKaWaqt: Timestamp.now(),
    });
    return 'badla';
}

exports.COLL = COLL;
exports.PARCHI_KHATAM = PARCHI_KHATAM;
exports.paisaFieldNikalo = paisaFieldNikalo;
exports.copySeOrder = copySeOrder;
exports.copyPadho = copyPadho;
exports.paisaWalaOrder = paisaWalaOrder;
exports.copyMeinItemHatao = copyMeinItemHatao;
exports.parchiOrderSeJodo = parchiOrderSeJodo;
exports.signatureSahi = signatureSahi;
exports._jaanch = { copyBanao, couponJaancho, couponSeKitniChhoot, serverKaCommission, andazeSeParchiDhoondho, razorpayParchiJodo };
