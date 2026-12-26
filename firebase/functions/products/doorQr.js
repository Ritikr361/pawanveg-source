// ============================================================================
//  DOORSTEP QR — COD order ka paisa darwaze par online lena
// ----------------------------------------------------------------------------
//  Grahak ne COD chuna tha, par delivery ke waqt kehta hai "online de dun?".
//  Aaj tak iska koi jawab nahi tha — driver ko cash hi lena padta tha, ya
//  apni niji UPI ID par lena padta tha (jo company ke hisaab se bahar chala
//  jaata hai).
//
//  Ab driver app mein ek button hai. Dabate hi USI RAKAM ka single-use UPI QR
//  banta hai, grahak kisi bhi UPI app se scan karke de deta hai, aur paisa
//  aate hi driver ki screen par apne aap tick lag jaata hai — bilkul jaise
//  Flipkart/Amazon wale karte hain.
//
// ----------------------------------------------------------------------------
//  TEEN PAKKI BAATEIN
//
//  1. RAKAM SERVER KHUD NIKAALTA HAI (`order.totalAmount`). App se aayi hui
//     rakam kabhi nahi mani jaati. Warna badla hua APK ₹500 ke order ka ₹1
//     wala QR bana leta aur order "paid" ho jaata.
//
//  2. CHAABI SIRF SERVER PAR (`functions/.env`). App kabhi Razorpay se seedha
//     baat nahi karta.
//
//  3. "PAISA AA GAYA" KA FAISLA SIRF RAZORPAY KA HAI — do raste se:
//       - webhook (turant), aur
//       - `doorQrCheck` (app har kuch second poochta hai)
//     App khud kabhi "paid" nahi likh sakta (`door_payments` par taala hai).
//     Do raste isliye ki webhook set na ho ya der se aaye, tab bhi kaam chale.
//
// ----------------------------------------------------------------------------
//  HISAAB APNE AAP SAHI BAITHTA HAI
//
//  `earnings.js` mein pehle se do raste hain:
//    - COD    -> driver ke wallet se khaane ka paisa GHATTA hai (cash uske paas hai)
//    - Online -> driver ko delivery charge + tip MILTA hai
//
//  Paisa aate hi hum order par `doorQrPaid: true` likh dete hain, aur
//  `earnings.js` use dekh kar online wala rasta chalata hai. Yaani us order ka
//  cash driver se maanga hi nahi jayega.
//
//  Agar driver ne "delivered" pehle daba diya aur paisa baad mein aaya, to
//  hisaab COD wale raste se ho chuka hoga — us haalat mein
//  `earnings.doorQrSudhaar()` ek sudhaar wali entry daal deta hai.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const crypto = require('crypto');
const earnings = require('./earnings');
const paymentGuard = require('./paymentGuard');

const firestore = admin.firestore();
const REGION = 'asia-south1';

const QR_COLLECTION = 'door_payments';
const ORDER_COLLECTION = 'restaurant_orders';

// QR kitni der chalega. Razorpay single-use QR par kam se kam 2 minute aur
// zyada se zyada 2 ghante deta hai.
//
// Pehle 15 minute tha, jab QR button dabane par banta tha. Ab app QR PEHLE SE
// bana leti hai — jaise hi driver delivery wali screen kholta hai — taaki
// darwaze par ek bhi second na lage. Us waqt driver grahak se 15-20 minute door
// ho sakta hai, isliye 30 minute rakha hai.
//
// Isse koi khatra nahi: QR single_use hai, rakam bandhi hui hai, aur istemaal
// na ho to apne aap band ho jaata hai.
const QR_MINUTES = 30;

// Order poora hone ke baad jo naam order par likha jayega. Sirf itna zaroori
// hai ki ye 'cod' na ho — `earnings.js` isi se online/COD ka faisla karta hai.
const PAID_METHOD_LABEL = 'UPI QR';

function must(cond, code, msg) {
    if (!cond) throw new functions.https.HttpsError(code, msg);
}

function chaabi() {
    const key = process.env.RAZORPAY_KEY;
    const secret = process.env.RAZORPAY_SECRET;
    if (!key || !secret) {
        console.error('[doorQr] .env mein RAZORPAY_KEY / RAZORPAY_SECRET nahi mili');
        throw new functions.https.HttpsError('failed-precondition',
            'Razorpay server par set nahi hai. Admin se kahein.');
    }
    return 'Basic ' + Buffer.from(`${key}:${secret}`).toString('base64');
}

async function razorpay(rasta, tarika, body) {
    let jawab;
    let data;
    try {
        jawab = await fetch(`https://api.razorpay.com/v1${rasta}`, {
            method: tarika,
            headers: {
                Authorization: chaabi(),
                'Content-Type': 'application/json',
            },
            body: body ? JSON.stringify(body) : undefined,
        });
        data = await jawab.json();
    } catch (e) {
        if (e instanceof functions.https.HttpsError) throw e;
        console.error(`[doorQr] Razorpay se baat nahi ho payi (${rasta}) - ${e.message}`);
        throw new functions.https.HttpsError('unavailable',
            'Razorpay se baat nahi ho payi. Thodi der baad koshish karein.');
    }

    if (!jawab.ok) {
        const kya = (data && data.error && data.error.description) || `HTTP ${jawab.status}`;
        console.error(`[doorQr] Razorpay ne mana kiya (${rasta}) - ${kya}`);
        throw new functions.https.HttpsError('internal', `Razorpay: ${kya}`);
    }
    return data;
}

/**
 * Order uthao aur jaancho ki is driver ka is order par QR banane ka haq hai
 * ya nahi. Har jaanch ka apna saaf message hai taaki driver ko darwaze par
 * pata chale ki dikkat kya hai.
 */
async function orderJaancho(orderId, uid) {
    must(typeof orderId === 'string' && orderId.length > 0, 'invalid-argument',
        'Order ka pata nahi chala.');

    const ref = firestore.collection(ORDER_COLLECTION).doc(orderId);
    const snap = await ref.get();
    must(snap.exists, 'not-found', 'Ye order mila hi nahi.');

    const order = snap.data() || {};

    must(order.driverID === uid, 'permission-denied',
        'Ye order aapke naam par nahi hai.');
    must(order.takeAway !== true, 'failed-precondition',
        'Takeaway order par ye nahi chalta.');
    must(String(order.payment_method || '').toLowerCase() === 'cod', 'failed-precondition',
        'Ye COD order nahi hai — paisa pehle hi mil chuka hai.');
    must(order.status !== 'Order Cancelled' && order.status !== 'Order Rejected',
        'failed-precondition', 'Ye order cancel ho chuka hai.');
    must(order.doorQrPaid !== true, 'already-exists',
        'Is order ka paisa pehle hi aa chuka hai.');

    // Rakam wahi jo grahak ne order karte waqt dekhi aur manzoor ki thi. Ye
    // order banate hi us par jama ho jaati hai aur baad mein badalti nahi.
    //
    // 20 Nov 2026: purane grahak app ke order par totalAmount (aur subTotal)
    // null aata hai, isliye QR banta hi nahi tha. Tab rakam server khud
    // products se jodta hai — wahi `grahakKaTotalNikalo()` jisse driver ke
    // COD cash ka hisaab hota hai, taaki QR aur cash ki rakam ek hi rahe.
    let rupaye = Number(order.totalAmount);
    if (order.totalAmount == null || !isFinite(rupaye) || rupaye <= 0) {
        const bill = earnings.grahakKaTotalNikalo(order);
        // Item ki list khaali ho to jod sirf delivery charge aata (₹35) — galat
        // rakam ka QR banane se behtar hai cash.
        must(bill.subTotal > 0, 'failed-precondition',
            'Is order par kul rakam likhi hi nahi hai — cash hi lena padega.');
        rupaye = Math.round(bill.kul * 100) / 100;
        console.log(`[doorQr] order ${orderId}: totalAmount khaali tha, products se jod kar Rs ${rupaye}`);
    }
    must(isFinite(rupaye) && rupaye > 0, 'failed-precondition',
        'Is order par kul rakam likhi hi nahi hai — cash hi lena padega.');

    const paise = Math.round(rupaye * 100);
    must(paise >= 100 && paise <= 10000000, 'failed-precondition',
        'Rakam hadd se bahar hai — cash hi lena padega.');

    return { ref, order, rupaye, paise };
}

// ============================================================================
//  1. QR BANAO
// ============================================================================
exports.doorQrCreate = functions.region(REGION).https.onCall(async (data, context) => {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Pehle app mein login karein.');
    const uid = context.auth.uid;

    const orderId = data && data.orderId;
    const { order, rupaye, paise } = await orderJaancho(orderId, uid);

    // ---- Pehle se koi QR chalu ho to wahi lauta do ----
    //
    // Driver ne do baar button daba diya, ya screen dobara khuli — dono
    // haalat mein naya QR banana galat hai: purana bhi active rehta aur
    // grahak dono mein se kisi par bhi de sakta tha.
    const purane = await firestore.collection(QR_COLLECTION)
        .where('orderId', '==', orderId)
        .where('status', '==', 'active')
        .limit(5)
        .get();

    const ab = Date.now();
    for (const d of purane.docs) {
        const q = d.data() || {};
        const khatam = q.closeBy ? q.closeBy.toMillis() : 0;
        if (q.amountPaise === paise && khatam > ab + 30 * 1000) {
            console.log(`[doorQr] order ${orderId}: pehle wala QR ${d.id} hi de diya`);
            return {
                qrId: d.id,
                imageUrl: q.imageUrl,
                amount: q.amount,
                closeBy: Math.floor(khatam / 1000),
                status: 'active',
            };
        }
    }

    // ---- Naya QR ----
    const closeBy = Math.floor(ab / 1000) + QR_MINUTES * 60;

    const qr = await razorpay('/payments/qr_codes', 'POST', {
        type: 'upi_qr',
        name: 'Pawanveg',
        usage: 'single_use',      // ek baar chalega, phir apne aap band
        fixed_amount: true,       // single_use ke saath ye zaroori hai
        payment_amount: paise,
        description: `Order ${String(orderId).slice(0, 20)}`,
        close_by: closeBy,
        notes: {
            orderId: String(orderId),
            driverId: String(uid),
        },
    });

    await firestore.collection(QR_COLLECTION).doc(qr.id).set({
        id: qr.id,
        orderId: String(orderId),
        driverID: String(uid),
        vendorID: order.vendorID || null,
        authorID: order.authorID || null,
        amount: rupaye,
        amountPaise: paise,
        imageUrl: qr.image_url || null,
        status: 'active',
        createdAt: admin.firestore.Timestamp.now(),
        closeBy: admin.firestore.Timestamp.fromMillis(closeBy * 1000),
    });

    console.log(`[doorQr] order ${orderId}: QR ${qr.id} bana (${paise} paise)`);

    // ---- Usi order ke baaki chalu QR band karo ----
    //
    // 24 Aug 2026 — upar wali "purana QR ho to wahi lauta do" wali jaanch
    // sirf tab kaam karti hai jab call ek ke baad ek aayein. App do call EK
    // SAATH bhej deta tha (prewarm aur button) — dono ne ek hi pal mein dekha
    // "koi QR nahi hai" aur dono ne bana diya.
    //
    // App wali jad theek kar di hai (dekho `DoorQrPrewarm.ruko`), par yahan
    // bhi jhaadu laga dete hain: ek order par ek waqt mein ek hi QR zinda
    // rahna chahiye. Warna doosra 30 minute tak scan hone layak pada rehta
    // hai aur grahak ka paisa DOBARA kat sakta hai.
    //
    // Ye kaam jawab lautane se pehle hota hai par fail hone par rukta nahi —
    // driver darwaze par khada hai, uska QR usse zyada zaroori hai.
    try {
        const bache = await firestore.collection(QR_COLLECTION)
            .where('orderId', '==', orderId)
            .where('status', '==', 'active')
            .limit(10)
            .get();

        for (const d of bache.docs) {
            if (d.id === qr.id) continue;
            try {
                await razorpay(`/payments/qr_codes/${d.id}/close`, 'POST', {});
            } catch (e) {
                // Razorpay ne pehle hi band kar diya hoga — hamari taraf se
                // band hi maana jayega.
                console.warn(`[doorQr] fazool QR ${d.id} Razorpay par band karte waqt: ${e.message}`);
            }
            await d.ref.update({
                status: 'closed',
                closedAt: admin.firestore.Timestamp.now(),
                closedReason: 'duplicate',
            });
            console.log(`[doorQr] order ${orderId}: fazool QR ${d.id} band kar diya`);
        }
    } catch (e) {
        console.error(`[doorQr] order ${orderId}: fazool QR dhoondhte waqt - ${e.message}`);
    }

    // Samay nikal chuke QR par nishaan laga do (upar `nikleHueParNishaan` dekho).
    await nikleHueParNishaan();

    return {
        qrId: qr.id,
        imageUrl: qr.image_url,
        amount: rupaye,
        closeBy: closeBy,
        status: 'active',
    };
});

// ============================================================================
//  SAMAY NIKAL CHUKE QR PAR NISHAAN — chhota jhaadu
// ----------------------------------------------------------------------------
//  25 Aug 2026. `door_payments` mein 10 doc `status: 'active'` pade the jabki
//  sab ka `closeBy` kab ka nikal chuka tha. Paise ka koi khatra nahi hai —
//  Razorpay apni taraf se QR band kar hi deta hai, aur "purana QR wapas do"
//  wali jaanch bhi `closeBy` dekhti hai, samay nikla hua QR kabhi lautaati
//  nahi. Bas hisaab ganda dikhta tha: report mein 10 QR "chalu" lagte the.
//
//  Jad: `qr_code.closed` webhook har baar nahi aata (kabhi Razorpay bhejta hi
//  nahi, kabhi der se). Isliye ab Razorpay ki khabar ka intezaar nahi karte —
//  hamare paas `closeBy` pehle se likha hai, wahi sach maan lete hain.
//
//  Alag se koi scheduled function nahi banaya. Ye jhaadu QR banate waqt hi
//  chal jaata hai — har delivery par 20 tak purane doc saaf, jo is chhoti
//  collection ke liye kaafi se zyada hai. Fail ho to chup-chaap chhod deta
//  hai; driver darwaze par khada hai, uska QR is safai se zyada zaroori hai.
// ============================================================================
async function nikleHueParNishaan() {
    try {
        const ab = admin.firestore.Timestamp.now();

        // Sirf `status` par chhaanaa hai, `closeBy` ki jaanch yahan JavaScript
        // mein. Dono ko ek saath Firestore se poochne par composite index
        // banwana padta, aur live project par index file se DEPLOY karna
        // khatarnaak hai — usme 193 index hain jabki live par sirf 46. Ek hi
        // field par chhaanne wali query bina kisi index ke chal jaati hai.
        const chalu = await firestore.collection(QR_COLLECTION)
            .where('status', '==', 'active')
            .limit(20)
            .get();

        const nikle = chalu.docs.filter((d) => {
            const cb = (d.data() || {}).closeBy;
            return cb && cb.toMillis() < ab.toMillis();
        });
        if (nikle.length === 0) return;

        const batch = firestore.batch();
        nikle.forEach((d) => {
            batch.update(d.ref, {
                status: 'expired',
                closedAt: ab,
                closedReason: 'samay-nikal-gaya',
            });
        });
        await batch.commit();
        console.log(`[doorQr] jhaadu: ${nikle.length} purane QR par "expired" ka nishaan laga`);
    } catch (e) {
        console.warn(`[doorQr] jhaadu chala hi nahi - ${e.message}`);
    }
}

// ============================================================================
//  2. PAISA AAYA YA NAHI — app har kuch second ye poochta hai
// ----------------------------------------------------------------------------
//  Webhook turant khabar karta hai, par uspar poora bharosa nahi kiya ja
//  sakta — dashboard par set na ho, ya der se aaye. Isliye app khud bhi
//  poochta rehta hai. Jawab dono baar Razorpay se hi aata hai.
// ============================================================================
exports.doorQrCheck = functions.region(REGION).https.onCall(async (data, context) => {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Pehle app mein login karein.');
    const uid = context.auth.uid;

    const qrId = data && data.qrId;
    must(typeof qrId === 'string' && qrId.startsWith('qr_'), 'invalid-argument',
        'QR ka pata nahi chala.');

    const ref = firestore.collection(QR_COLLECTION).doc(qrId);
    const snap = await ref.get();
    must(snap.exists, 'not-found', 'Ye QR mila hi nahi.');

    const qr = snap.data() || {};
    must(qr.driverID === uid, 'permission-denied', 'Ye QR aapka nahi hai.');

    // Webhook pehle hi likh chuka ho to Razorpay ko dobara tang karne ki
    // zaroorat nahi.
    if (qr.status === 'paid') {
        return { status: 'paid', paymentId: qr.paymentId || null, amount: qr.amount };
    }

    const jawab = await razorpay(`/payments/qr_codes/${qrId}/payments`, 'GET');
    const list = (jawab && jawab.items) || [];
    const mila = list.find((p) => p && p.status === 'captured');

    if (!mila) {
        const khatam = qr.closeBy && qr.closeBy.toMillis() < Date.now();
        return { status: khatam ? 'expired' : 'active', amount: qr.amount };
    }

    await paisaAaya(qrId, mila.id, Number(mila.amount) || qr.amountPaise, 'poochh-kar');
    return { status: 'paid', paymentId: mila.id, amount: qr.amount };
});

// ============================================================================
//  3. QR BAND KARO — grahak mana kar de to driver cash le lega
// ============================================================================
exports.doorQrCancel = functions.region(REGION).https.onCall(async (data, context) => {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Pehle app mein login karein.');
    const uid = context.auth.uid;

    const qrId = data && data.qrId;
    must(typeof qrId === 'string' && qrId.startsWith('qr_'), 'invalid-argument',
        'QR ka pata nahi chala.');

    const ref = firestore.collection(QR_COLLECTION).doc(qrId);
    const snap = await ref.get();
    must(snap.exists, 'not-found', 'Ye QR mila hi nahi.');

    const qr = snap.data() || {};
    must(qr.driverID === uid, 'permission-denied', 'Ye QR aapka nahi hai.');

    // Paisa aa chuka hai to band karne ka sawal hi nahi.
    if (qr.status === 'paid') {
        return { status: 'paid' };
    }

    try {
        await razorpay(`/payments/qr_codes/${qrId}/close`, 'POST', {});
    } catch (e) {
        // Razorpay ne pehle hi band kar diya hoga (samay nikal gaya) — koi baat
        // nahi, hamari taraf se bhi band hi maana jayega.
        console.warn(`[doorQr] ${qrId} band karte waqt: ${e.message}`);
    }

    await ref.update({
        status: 'closed',
        closedAt: admin.firestore.Timestamp.now(),
    });

    console.log(`[doorQr] ${qrId} band kar diya (driver ne cash liya)`);
    return { status: 'closed' };
});

// ============================================================================
//  4. RAZORPAY KA WEBHOOK — "paisa aa gaya" ki turant khabar
// ----------------------------------------------------------------------------
//  Ye URL sabke liye khula hota hai, isliye SIGNATURE JAANCHNA ZAROORI HAI.
//  Bina uske koi bhi nakli "paisa aa gaya" bhej kar muft mein khaana le jaata.
//
//  Razorpay dashboard mein daalna hai:
//    URL    : https://asia-south1-<project>.cloudfunctions.net/razorpayWebhook
//    Events : qr_code.credited, qr_code.closed, payment.captured
//
//  `payment.captured` 31 Aug 2026 ko juda — app ke checkout ka paisa aane par
//  paise ke pehredaar ko khabar deta hai (dekho `paymentGuard.js`). Agar ye
//  event dashboard mein chalu na ho to bhi kaam rukta nahi — sweeper har 5
//  minute mein khud Razorpay se pooch leta hai.
//    Secret : wahi jo functions/.env ke RAZORPAY_WEBHOOK_SECRET mein hai
// ============================================================================
exports.razorpayWebhook = functions.region(REGION).https.onRequest(async (req, res) => {
    if (req.method !== 'POST') {
        res.status(405).send('POST hi chalega');
        return;
    }

    const secret = process.env.RAZORPAY_WEBHOOK_SECRET;
    if (!secret) {
        console.error('[webhook] .env mein RAZORPAY_WEBHOOK_SECRET nahi hai');
        res.status(500).send('server set nahi hai');
        return;
    }

    // Signature hamesha KACHCHE body par banta hai. `req.body` (parsed JSON) se
    // dobara JSON.stringify karne par ek-aadha space/kram badal sakta hai aur
    // signature kabhi nahi milega.
    const kachcha = req.rawBody;
    const bheja = String(req.get('x-razorpay-signature') || '');
    const apna = crypto.createHmac('sha256', secret).update(kachcha).digest('hex');

    const dono = Buffer.from(apna, 'utf8');
    const unka = Buffer.from(bheja, 'utf8');
    if (dono.length !== unka.length || !crypto.timingSafeEqual(dono, unka)) {
        console.warn('[webhook] signature nahi mila — request phenk di');
        res.status(400).send('signature galat');
        return;
    }

    let ghatna;
    try {
        ghatna = JSON.parse(kachcha.toString('utf8'));
    } catch (e) {
        res.status(400).send('body theek nahi');
        return;
    }

    const kya = ghatna && ghatna.event;
    const payload = (ghatna && ghatna.payload) || {};
    const qrEntity = payload.qr_code && payload.qr_code.entity;
    const payEntity = payload.payment && payload.payment.entity;

    try {
        if (kya === 'qr_code.credited' && qrEntity && payEntity) {
            await paisaAaya(qrEntity.id, payEntity.id, Number(payEntity.amount), 'webhook');
        } else if (kya === 'payment.captured' && payEntity) {
            // 31 Aug 2026 — app ke checkout ka payment (QR wala nahi).
            // Sirf parchi par nishaan lagata hai; asli faisla sweeper karta
            // hai. Isliye ye event Razorpay dashboard mein na bhi chalu ho,
            // paisa phir bhi gum nahi hoga — bas khabar thodi der se milegi.
            await paymentGuard.paisaAayaKhabar(payEntity);
        } else if (kya === 'qr_code.closed' && qrEntity) {
            const ref = firestore.collection(QR_COLLECTION).doc(qrEntity.id);
            const snap = await ref.get();
            // Paid wale ko chhedna nahi — paid hone par bhi Razorpay QR band
            // karta hai aur yahi event bhejta hai.
            if (snap.exists && (snap.data() || {}).status === 'active') {
                await ref.update({
                    status: 'closed',
                    closedAt: admin.firestore.Timestamp.now(),
                });
            }
        }
    } catch (e) {
        console.error(`[webhook] ${kya} sambhalte waqt galti - ${e.message}`);
        // Razorpay ko 500 dene par wo dobara bhejta hai — yahi chahiye.
        res.status(500).send('baad mein dobara bhejein');
        return;
    }

    res.status(200).send('ok');
});

// ============================================================================
//  PAISA AANE PAR ASLI KAAM — ek hi jagah, dono raston ke liye
// ----------------------------------------------------------------------------
//  Webhook aur `doorQrCheck` dono yahi bulate hain. Transaction ke andar
//  isliye ki dono ek saath aa jayein to kaam DO BAAR na ho.
// ============================================================================
async function paisaAaya(qrId, paymentId, milePaise, kahanSe) {
    const qrRef = firestore.collection(QR_COLLECTION).doc(qrId);

    const natija = await firestore.runTransaction(async (t) => {
        const qrSnap = await t.get(qrRef);
        if (!qrSnap.exists) return { kya: 'qr-nahi-mila' };

        const qr = qrSnap.data() || {};
        if (qr.status === 'paid') return { kya: 'pehle-ho-chuka' };

        const orderRef = firestore.collection(ORDER_COLLECTION).doc(String(qr.orderId));
        const orderSnap = await t.get(orderRef);
        if (!orderSnap.exists) return { kya: 'order-nahi-mila' };

        const order = orderSnap.data() || {};

        t.update(qrRef, {
            status: 'paid',
            paymentId: String(paymentId),
            amountReceivedPaise: milePaise,
            paidAt: admin.firestore.Timestamp.now(),
            source: kahanSe,
        });

        // Order par mohar. `doorQrPaid` hi asli nishaan hai —
        // `earnings.js` isi ko dekh kar COD ki jagah online wala rasta chalata
        // hai. `payment_method` bhi badal dete hain taaki panel aur receipt par
        // sahi naam dikhe.
        t.update(orderRef, {
            doorQrPaid: true,
            doorQrPaymentId: String(paymentId),
            doorQrAmount: qr.amount,
            doorQrPaidAt: admin.firestore.Timestamp.now(),
            payment_method: PAID_METHOD_LABEL,
        });

        return { kya: 'ho-gaya', orderId: String(qr.orderId), order };
    });

    if (natija.kya === 'ho-gaya') {
        console.log(`[doorQr] ${qrId}: paisa aa gaya (${kahanSe}), order ${natija.orderId}`);

        // Order pehle hi "Order Completed" ho chuka ho to kamai ka hisaab COD
        // wale raste se ho chuka hai — use sudhaarna padega.
        if (natija.order.status === 'Order Completed') {
            try {
                const kya = await earnings.doorQrSudhaar(natija.orderId, natija.order);
                console.log(`[doorQr] ${natija.orderId}: hisaab ka sudhaar -> ${kya}`);
            } catch (e) {
                console.error(`[doorQr] ${natija.orderId}: sudhaar fail - ${e.message}`);
            }
        }
    } else {
        console.log(`[doorQr] ${qrId}: ${natija.kya} (${kahanSe})`);
    }

    return natija.kya;
}
