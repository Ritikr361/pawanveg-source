// ============================================================================
//  PAISE KA PEHREDAAR — "paisa kat gaya par order bana hi nahi"
// ----------------------------------------------------------------------------
//  31 Aug 2026. Do asli mamle pakde gaye:
//
//    30 Aug 09:42  Ujjwal Panwar  ₹345  — paisa kata, na order, na wallet
//    26 Aug 13:55  Sine Sine      ₹345  — paisa kata, order nahi aaya, to
//                                          grahak ne wahi order COD se DOBARA
//                                          diya. Yaani do baar paisa diya.
//
//  KHAAMI KAHAN THI
//
//  Razorpay se paisa katne ke BAAD order banane ka kaam PHONE karta hai:
//
//      handlePaymentSuccess()  ->  placeOrder()      // cart_controller.dart
//
//  Beech mein net gaya, app band hui, ya phone hang — paisa Razorpay ke paas
//  reh gaya aur order kahin bana hi nahi. Server ko kabhi pata hi nahi chalta
//  tha, kyunki uske paas koi list hi nahi thi ki "kis payment ka order banna
//  baaki hai".
//
//  AB KYA HAI — teen kadam
//
//    1. `razorpayCreateOrder` har payment se PEHLE ek parchi likhta hai
//       (`razorpay_intents`): kis grahak ka, kitne ka, kaunsa razorpay order.
//
//    2. Razorpay ka webhook `payment.captured` aate hi us parchi par
//       "paisa aa gaya" likh deta hai. (Ye sirf tezi ke liye hai.)
//
//    3. `paymentSweeper` har 5 minute chalta hai. 20 minute purani har parchi
//       ke liye KHUD RAZORPAY SE poochta hai ki paisa aaya ya nahi, aur phir:
//
//          order mil gaya      -> parchi band, kuch karna nahi
//          wallet top-up tha   -> parchi band, kuch karna nahi
//          kuch bhi nahi mila  -> 🔴 paisa GUM hai
//                                 -> grahak ke wallet mein daal do
//                                 -> Sachin ko WhatsApp par khabar
//
//  Kadam 3 webhook par nirbhar NAHI hai — Razorpay dashboard mein event set ho
//  ya na ho, sweeper khud jaakar dekh leta hai. Isliye ye jaal kabhi khaali
//  nahi rahega.
//
//  ⚠️ APP KO CHHUA NAHI GAYA. Poora kaam server par hai, naya APK nahi chahiye.
//
//  BAND KARNE KE SWITCH (.env):
//    PAYMENT_GUARD_OFF=1          -> poora pehredaar band
//    PAYMENT_GUARD_SIRF_KHABAR=1  -> paisa apne aap NAHI daalega, sirf
//                                    WhatsApp par khabar dega
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const REGION = 'asia-south1';
const PARCHI = 'razorpay_intents';

//  Itni der baad hi parchi ko chhedte hain. Order normally 2-3 second mein ban
//  jaata hai; 20 minute bahut udaar hai. Isse pehle chhedne par us grahak ko
//  paisa mil jayega jiska order abhi ban hi raha hai.
const DER_MINUTE = 20;

//  Order dhoondhne ki khidki: payment se 10 minute pehle se 3 ghante baad tak.
//  Peeche 10 minute isliye ki phone ki ghadi thodi aage-peeche ho sakti hai.
const KHIDKI_PEECHE_MS = 10 * 60 * 1000;
const KHIDKI_AAGE_MS = 3 * 60 * 60 * 1000;

// ---------------------------------------------------------------------------
//  1. PARCHI LIKHNA — `razorpayCreateOrder` ise bulata hai
// ---------------------------------------------------------------------------
//  Ye kabhi phenkta nahi. Parchi na bhi bane to grahak ka payment nahi rukna
//  chahiye — parchi sirf hamari suraksha ke liye hai, grahak ke kaam ki nahi.
// ---------------------------------------------------------------------------
async function parchiLikho({ uid, razorpayOrderId, receipt, paise }) {
    try {
        await firestore.collection(PARCHI).doc(String(razorpayOrderId)).set({
            uid: String(uid),
            razorpayOrderId: String(razorpayOrderId),
            receipt: String(receipt || ''),
            paise: Number(paise) || 0,
            status: 'bani',                 // bani -> paisa-aaya -> nipat-gayi
            createdAt: admin.firestore.Timestamp.now(),
        }, { merge: true });
    } catch (e) {
        console.error(`[pehredaar] parchi nahi likhi gayi (${razorpayOrderId}) - ${e.message}`);
    }
}

// ---------------------------------------------------------------------------
//  2. WEBHOOK — `payment.captured` aane par parchi par nishaan
// ---------------------------------------------------------------------------
//  `doorQr.js` ka razorpayWebhook ise bulata hai. Wahan signature pehle hi
//  jaancha ja chuka hai, isliye yahan dobara nahi jaanchte.
//
//  Ye sirf TEZI ke liye hai. Na chale to sweeper khud Razorpay se pooch lega.
// ---------------------------------------------------------------------------
async function paisaAayaKhabar(payEntity) {
    const razorpayOrderId = payEntity && payEntity.order_id;
    if (!razorpayOrderId) return;                 // QR wala payment — uska raasta alag hai

    const ref = firestore.collection(PARCHI).doc(String(razorpayOrderId));
    const snap = await ref.get();

    // Parchi hai hi nahi — purani app ka payment ho sakta hai. Tab bhi bana
    // dete hain, taaki sweeper uspar bhi nazar rakhe. uid Razorpay ke `notes`
    // se milta hai (23 Aug se hum wahan uid bhejte hain).
    if (!snap.exists) {
        const notes = payEntity.notes || {};
        if (!notes.uid) return;                   // kiska paisa hai, pata hi nahi
        await ref.set({
            uid: String(notes.uid),
            razorpayOrderId: String(razorpayOrderId),
            receipt: String(notes.receipt || ''),
            paise: Number(payEntity.amount) || 0,
            status: 'bani',
            createdAt: admin.firestore.Timestamp.now(),
            parchiWebhookSeBani: true,
        }, { merge: true });
    } else if ((snap.data() || {}).status === 'nipat-gayi') {
        return;                                   // kaam ho chuka
    }

    await ref.set({
        status: 'paisa-aaya',
        paymentId: String(payEntity.id || ''),
        payeGaye: Number(payEntity.amount) || 0,
        capturedAt: admin.firestore.Timestamp.now(),
    }, { merge: true });
}

// ---------------------------------------------------------------------------
//  Razorpay se seedha poochna
// ---------------------------------------------------------------------------
async function razorpaySePoocho(rasta) {
    const key = process.env.RAZORPAY_KEY;
    const secret = process.env.RAZORPAY_SECRET;
    if (!key || !secret) throw new Error('RAZORPAY_KEY/SECRET .env mein nahi hai');

    const auth = Buffer.from(`${key}:${secret}`).toString('base64');
    const res = await fetch(`https://api.razorpay.com/v1${rasta}`, {
        headers: { Authorization: `Basic ${auth}` },
    });
    if (!res.ok) throw new Error(`Razorpay ne ${res.status} diya (${rasta})`);
    return res.json();
}

/** Is razorpay order ka capture ho chuka payment do (ya null) */
async function capturedPaymentDhoondo(razorpayOrderId) {
    const j = await razorpaySePoocho(`/orders/${encodeURIComponent(razorpayOrderId)}/payments`);
    const list = (j && j.items) || [];
    return list.find(p => p.status === 'captured') || null;
}

// ---------------------------------------------------------------------------
//  Milaan — is paise ka kuch bana bhi ya nahi?
// ---------------------------------------------------------------------------

// ============================================================================
//  12 Dec 2026 jaanch (A4 + B1): PEHLE PAKKI ID, PHIR ANDAZA — aur ek
//  payment sirf EK order ka
// ----------------------------------------------------------------------------
//  Pehle sirf grahak + rakam + samay se milaate the. Do gadbad:
//    B1: app ne Razorpay ke baad bill dobara banaya (diya ₹200, order ₹220)
//        — rakam mel nahi khayi, sweeper ne ₹200 wallet mein daal diye, aur
//        khana bhi gaya.
//    A4: ek hi order do payment ko "mil gaya" lag sakta tha, aur ek payment
//        do order ko.
//  Ab:
//    1. Parchi par `orderId` laga hai (orderPaisa.js order bante hi jodta hai)
//       aur wo order maujood hai -> mil gaya, RAKAM KUCH BHI HO (B1).
//    2. `order_paisa` mein kisi order ne yahi razorpay id likhi ho -> mil gaya.
//    3. Andaza (purana app) — par sirf aisa order jo kisi AUR parchi se juda
//       na ho, aur milte hi transaction mein parchi us order se jod dete hain.
// ============================================================================
async function orderMilaKya(uid, rupaye, kabMs, razorpayOrderId, parchi) {
    const orderPaisa = require('./orderPaisa');

    // ---- 1. Parchi par pehle se juda order ----
    const p = parchi || {};
    if (p.orderId) {
        const o = await firestore.collection('restaurant_orders').doc(String(p.orderId)).get();
        if (o.exists) {
            const rakam = Number((o.data() || {}).totalAmount);
            if (isFinite(rakam) && Math.abs(rakam - rupaye) > 1) {
                console.error(`[pehredaar] 🔴 parchi ${razorpayOrderId}: diya ₹${rupaye}, order ${p.orderId} ₹${rakam} ka — ` +
                    `order mil gaya maana (payment id se juda hai), farak haath se dekho`);
            }
            return String(p.orderId);
        }
    }

    // ---- 2. Kisi order ki copy mein yahi razorpay id ----
    if (razorpayOrderId) {
        const q = await firestore.collection(orderPaisa.COLL)
            .where('razorpay.razorpayOrderId', '==', String(razorpayOrderId))
            .limit(3)
            .get();
        for (const d of q.docs) {
            const c = d.data() || {};
            if (String(c.authorID || '') !== String(uid)) continue;
            const r = await orderPaisa.parchiOrderSeJodo({ razorpayOrderId, orderId: d.id, uid, kaise: 'sweeper-exact' });
            if (r === 'jud-gaya' || r === 'pehle-se-isi-ki') return d.id;
        }
    }

    // ---- 3. Andaza (purana app) ----
    const q = await firestore.collection('restaurant_orders')
        .where('authorID', '==', String(uid))
        .orderBy('createdAt', 'desc')
        .limit(25)
        .get();

    for (const d of q.docs) {
        const o = d.data() || {};
        const t = o.createdAt && o.createdAt.toDate ? o.createdAt.toDate().getTime() : 0;
        if (!t) continue;
        if (t < kabMs - KHIDKI_PEECHE_MS || t > kabMs + KHIDKI_AAGE_MS) continue;

        // COD wale order ko nahi ginna — Sine Sine ka mamla thik yahi tha:
        // online paisa gaya, order nahi bana, to usne COD se dobara diya.
        // Us COD order ko "mil gaya" maan lete to paisa hamesha ke liye dab jaata.
        if (!/razor/i.test(String(o.payment_method || ''))) continue;

        // Rakam likhi hai to milani chahiye; purane order mein na ho to
        // sirf grahak + samay + razorpay se hi maan lete hain.
        const rakam = Number(o.totalAmount);
        if (isFinite(rakam) && Math.abs(rakam - rupaye) > 1) continue;

        // Ye order kisi AUR payment se pehle hi juda hai? Tab ye hamara nahi.
        if (!razorpayOrderId) return d.id;   // purana raasta (jaanch ke tool)
        const c = await orderPaisa.copyPadho(d.id).catch(() => null);
        const doosri = c && c.razorpay && c.razorpay.razorpayOrderId;
        if (doosri && doosri !== razorpayOrderId && ['jud-gaya', 'pehle-se-isi-ki'].includes(c.razorpay.judi)) {
            continue;   // is order ka paisa doosre payment se aaya tha
        }
        const r = await orderPaisa.parchiOrderSeJodo({ razorpayOrderId, orderId: d.id, uid, kaise: 'sweeper-andaza' });
        if (r === 'jud-gaya' || r === 'pehle-se-isi-ki') return d.id;
    }
    return null;
}

/** Gift card tha? (`giftCardBuyWithRazorpay` card ki id `rzp_<paymentId>` rakhta hai) */
async function giftMilaKya(paymentId) {
    if (!paymentId) return false;
    const snap = await firestore.collection('gift_purchases').doc(`rzp_${paymentId}`).get();
    return snap.exists;
}

/**
 * Wallet top-up tha kya?
 *
 * `walletTopUp` wallet document ki id `topup_<paymentId>` rakhta hai — isliye
 * ye jaanch andaze par nahi, bilkul pakki hai.
 */
async function topupMilaKya(paymentId) {
    if (!paymentId) return false;
    const snap = await firestore.collection('wallet').doc(`topup_${paymentId}`).get();
    return snap.exists;
}

// ---------------------------------------------------------------------------
//  Sachin ko khabar
// ---------------------------------------------------------------------------
async function khabarBhejo(text) {
    try {
        const ank = String(process.env.SACHIN_WHATSAPP || '').replace(/\D/g, '');
        if (ank.length < 10) {
            console.log('[pehredaar] SACHIN_WHATSAPP set nahi hai — khabar sirf log mein');
            return;
        }
        const whatsapp = require('./whatsapp');
        await whatsapp.wa.bhejo('91' + ank.slice(-10), text);
    } catch (e) {
        // Khabar na jaana kaam rokne ki wajah nahi — paisa to daala ja chuka hai
        console.error(`[pehredaar] khabar nahi bheji ja saki - ${e.message}`);
    }
}

// ---------------------------------------------------------------------------
//  Ek parchi ka niptara
// ---------------------------------------------------------------------------
async function parchiNiptao(doc) {
    const p = doc.data() || {};
    const ref = doc.ref;
    const uid = String(p.uid || '');
    if (!uid) {
        await ref.set({
            status: 'nipat-gayi', natija: 'uid-nahi-tha',
            settledAt: admin.firestore.Timestamp.now(),
        }, { merge: true });
        return 'uid-nahi-tha';
    }

    // ---- Razorpay se sach poocho (webhook par bharosa nahi karte) ----
    let payment = null;
    try {
        payment = await capturedPaymentDhoondo(p.razorpayOrderId);
    } catch (e) {
        console.error(`[pehredaar] ${p.razorpayOrderId}: Razorpay se baat nahi hui - ${e.message}`);
        return 'razorpay-se-baat-nahi-hui';       // agli baar dobara dekhenge
    }

    if (!payment) {
        // Paisa aaya hi nahi — grahak ne beech mein chhod diya. Parchi band.
        await ref.set({
            status: 'nipat-gayi', natija: 'paisa-aaya-hi-nahi',
            settledAt: admin.firestore.Timestamp.now(),
        }, { merge: true });
        return 'paisa-aaya-hi-nahi';
    }

    const paymentId = String(payment.id);
    const rupaye = Number(payment.amount) / 100;
    const kabMs = Number(payment.created_at) * 1000;

    // ---- 1. Order bana? ----
    const orderId = await orderMilaKya(uid, rupaye, kabMs, String(p.razorpayOrderId || doc.id), p);
    if (orderId) {
        await ref.set({
            status: 'nipat-gayi', natija: 'order-mil-gaya',
            paymentId, orderId, settledAt: admin.firestore.Timestamp.now(),
        }, { merge: true });
        return 'order-mil-gaya';
    }

    // ---- 2. Wallet top-up tha? ----
    if (await topupMilaKya(paymentId)) {
        await ref.set({
            status: 'nipat-gayi', natija: 'wallet-topup-tha',
            paymentId, settledAt: admin.firestore.Timestamp.now(),
        }, { merge: true });
        return 'wallet-topup-tha';
    }

    // ---- 2.5 Gift card tha? (12 Dec 2026, B2) ----
    if (await giftMilaKya(paymentId)) {
        await ref.set({
            status: 'nipat-gayi', natija: 'gift-card-tha',
            paymentId, settledAt: admin.firestore.Timestamp.now(),
        }, { merge: true });
        return 'gift-card-tha';
    }

    // ---- 3. 🔴 PAISA GUM HAI ----
    const kabIST = new Date(kabMs).toLocaleString('en-IN', { timeZone: 'Asia/Kolkata' });

    if (process.env.PAYMENT_GUARD_SIRF_KHABAR === '1') {
        await ref.set({
            status: 'nipat-gayi', natija: 'gum-hai-sirf-khabar-di',
            paymentId, rupaye, settledAt: admin.firestore.Timestamp.now(),
        }, { merge: true });
        await khabarBhejo(
            `🔴 Paisa kata par order nahi bana\n\n` +
            `₹${rupaye} — ${kabIST}\ngrahak: ${uid}\npayment: ${paymentId}\n\n` +
            `(PAYMENT_GUARD_SIRF_KHABAR chalu hai — wallet mein daala NAHI gaya)`);
        return 'gum-hai-sirf-khabar-di';
    }

    // paisaJodo transaction ke andar chalta hai aur wallet doc ki id se hi
    // dobara-daalne se rokta hai — isliye sweeper do baar chal jaye to bhi
    // paisa do baar nahi jaayega.
    const wallet = require('./wallet');
    const kya = await wallet.paisaJodo({
        uid,
        rakam: rupaye,
        walletDocId: `rescue_${paymentId}`,
        extra: {
            payment_method: 'Razorpay',
            note: 'Payment hua par order nahi bana - paisa wapas wallet mein',
            razorpay_payment_id: paymentId,
            razorpay_order_id: String(p.razorpayOrderId),
        },
    });

    await ref.set({
        status: 'nipat-gayi',
        natija: kya === 'ho-gaya' ? 'wallet-mein-daala' : `wallet-mein-nahi-daala:${kya}`,
        paymentId, rupaye,
        settledAt: admin.firestore.Timestamp.now(),
    }, { merge: true });

    if (kya === 'ho-gaya') {
        console.log(`[pehredaar] 🔴 ${uid}: ₹${rupaye} gum tha — wallet mein daal diya (${paymentId})`);
        await khabarBhejo(
            `🔴 Paisa kata par order nahi bana\n\n` +
            `₹${rupaye} — ${kabIST}\ngrahak: ${uid}\npayment: ${paymentId}\n\n` +
            `✅ Paisa grahak ke wallet mein daal diya gaya hai.\n` +
            `Grahak ko ek call kar lena accha rahega.`);
    } else {
        console.error(`[pehredaar] ${uid}: ₹${rupaye} wallet mein NAHI daala - ${kya} (${paymentId})`);
        await khabarBhejo(
            `🔴 Paisa kata, order nahi bana, aur wallet mein bhi NAHI daala ja saka\n\n` +
            `₹${rupaye} — ${kabIST}\ngrahak: ${uid}\npayment: ${paymentId}\nwajah: ${kya}\n\n` +
            `Ye haath se dekhna padega.`);
    }

    return kya === 'ho-gaya' ? 'wallet-mein-daala' : 'wallet-mein-nahi-daala';
}

// ---------------------------------------------------------------------------
//  3. SWEEPER — har 5 minute
// ---------------------------------------------------------------------------
exports.paymentSweeper = functions
    .region(REGION)
    .pubsub
    .schedule('every 5 minutes')
    .timeZone('Asia/Kolkata')
    .onRun(async () => {
        if (process.env.PAYMENT_GUARD_OFF === '1') {
            console.log('[pehredaar] PAYMENT_GUARD_OFF=1 — band hai');
            return null;
        }

        const haddMs = Date.now() - DER_MINUTE * 60 * 1000;

        // Sirf ek field par shart hai, isliye kisi naye index ki zaroorat nahi.
        const q = await firestore.collection(PARCHI)
            .where('status', 'in', ['bani', 'paisa-aaya'])
            .limit(100)
            .get();

        const purani = q.docs.filter(d => {
            const c = (d.data() || {}).createdAt;
            return c && c.toMillis && c.toMillis() <= haddMs;
        });

        if (purani.length === 0) return null;

        const ginti = {};
        for (const d of purani) {
            try {
                const natija = await parchiNiptao(d);
                ginti[natija] = (ginti[natija] || 0) + 1;
            } catch (e) {
                console.error(`[pehredaar] ${d.id} nipatate waqt galti - ${e.message}`);
            }
        }

        console.log(`[pehredaar] ${purani.length} parchi dekhi:`, JSON.stringify(ginti));
        return null;
    });

exports.parchiLikho = parchiLikho;
exports.paisaAayaKhabar = paisaAayaKhabar;
exports._jaanch = { parchiNiptao, orderMilaKya, topupMilaKya, giftMilaKya, capturedPaymentDhoondo };
