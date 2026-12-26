// ============================================================================
//  DRIVER AUR GRAHAK KA NUMBER CHHUPANA (18 Nov 2026) — plan: NUMBER-MASKING-PLAN.md
// ----------------------------------------------------------------------------
//  App sirf orderId bhejti hai. Number server par padhe jaate hain, Exotel dono
//  ko jodta hai, aur dono ko sirf company ka number dikhta hai.
//
//  PAKKI BAATEIN
//  1. Number kabhi app ko wapas nahi jaata, na `masked_calls` mein, na log mein.
//  2. Order document par kuch nahi likhte — likhte hi dispatch/refund jagte hain.
//  3. `settings/maskedCall { enabled: true }` ke bina function kuch nahi karta.
//  4. Naqli mode (MASKED_CALL_DRY_RUN=1) SIRF pawanveg-test par chalta hai.
//
//  .env mein chahiye: EXOTEL_SID, EXOTEL_API_KEY, EXOTEL_API_TOKEN,
//  EXOTEL_CALLER_ID, MASKED_CALL_WEBHOOK_TOKEN
//  Marzi se: EXOTEL_HOST (default api.in.exotel.com), MASKED_CALL_ROZ_HAD
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const crypto = require('crypto');
const logic = require('./maskedCallLogic');

const firestore = admin.firestore();
const REGION = 'asia-south1';
const LOG = 'masked_calls';
const HAD_DOC = 'masked_call_limits';

function must(cond, code, msg) {
    if (!cond) throw new functions.https.HttpsError(code, msg);
}

function projectId() {
    return admin.app().options.projectId || '';
}

function naqliMode() {
    return process.env.MASKED_CALL_DRY_RUN === '1' && projectId() === 'pawanveg-test';
}

function exotelConfig() {
    const c = {
        sid: process.env.EXOTEL_SID,
        key: process.env.EXOTEL_API_KEY,
        token: process.env.EXOTEL_API_TOKEN,
        callerId: process.env.EXOTEL_CALLER_ID,
        host: process.env.EXOTEL_HOST || 'api.in.exotel.com',
        webhookToken: process.env.MASKED_CALL_WEBHOOK_TOKEN,
    };
    return c.sid && c.key && c.token && c.callerId && c.webhookToken ? c : null;
}

function rozKiHad() {
    const n = Number(process.env.MASKED_CALL_ROZ_HAD);
    return Number.isFinite(n) && n > 0 ? n : logic.HAD.rozKiCall;
}

/** users se number; na mile to order par jama copy se. */
async function numberNikalo(uid, orderCopy) {
    const snap = await firestore.collection('users').doc(uid).get();
    const u = snap.exists ? snap.data() || {} : {};
    return logic.numberSaaf(u.countryCode, u.phoneNumber)
        || logic.numberSaaf(orderCopy && orderCopy.countryCode, orderCopy && orderCopy.phoneNumber);
}

/** Had jaanch kar jagah pakki karo (do button ek saath dabein to bhi ek hi call). */
async function jagahPakkiKaro(orderId, uid, abMs) {
    const apna = firestore.collection(HAD_DOC).doc(`${orderId}_${uid}`);
    const roz = firestore.collection(HAD_DOC).doc(`roz_${logic.aajKiTareekh(abMs)}`);

    await firestore.runTransaction(async (tx) => {
        const [a, r] = await Promise.all([tx.get(apna), tx.get(roz)]);
        const purana = a.exists ? a.data() : {};
        const rozGinti = r.exists ? Number(r.data().count) || 0 : 0;
        const jawab = logic.hadJaancho(purana, rozGinti, abMs, rozKiHad());
        must(jawab.ok, 'resource-exhausted',
            jawab.wajah === 'gap'
                ? 'Please wait 30 seconds before calling again.'
                : 'Call limit reached. Please contact support.');
        tx.set(apna, { count: (Number(purana.count) || 0) + 1, lastAtMs: abMs }, { merge: true });
        tx.set(roz, { count: rozGinti + 1 }, { merge: true });
    });
    return { apna, roz };
}

/** Exotel ne saaf mana kiya — call lagi hi nahi, to ginti wapas. */
async function jagahWapas({ apna, roz }) {
    await firestore.runTransaction(async (tx) => {
        const [a, r] = await Promise.all([tx.get(apna), tx.get(roz)]);
        tx.set(apna, { count: Math.max(0, (Number(a.data()?.count) || 0) - 1), lastAtMs: 0 }, { merge: true });
        tx.set(roz, { count: Math.max(0, (Number(r.data()?.count) || 0) - 1) }, { merge: true });
    });
}

/**
 * Exotel ko bulao. `pakkaFail: true` tabhi jab Exotel ne khud mana kiya.
 * Net toot jaye to pata nahi call lagi ya nahi, isliye ginti wapas nahi hoti.
 */
async function exotelBulao(c, form) {
    const url = `https://${c.host}/v1/Accounts/${encodeURIComponent(c.sid)}/Calls/connect.json`;
    let jawab;
    let data = {};
    try {
        jawab = await fetch(url, {
            method: 'POST',
            headers: {
                Authorization: 'Basic ' + Buffer.from(`${c.key}:${c.token}`).toString('base64'),
                'Content-Type': 'application/x-www-form-urlencoded',
                Accept: 'application/json',
            },
            body: form.toString(),
            signal: AbortSignal.timeout(15000),
        });
        data = await jawab.json().catch(() => ({}));
    } catch (e) {
        console.error('[maskedCall] Exotel se baat nahi hui:', logic.numberChhupao(e.message));
        return { ok: false, pakkaFail: false };
    }
    const sid = data && data.Call && data.Call.Sid;
    if (!jawab.ok || !sid) {
        const kya = data && data.RestException && data.RestException.Message;
        console.error(`[maskedCall] Exotel ne mana kiya (HTTP ${jawab.status}):`, logic.numberChhupao(kya));
        return { ok: false, pakkaFail: true };
    }
    return { ok: true, sid };
}

// ============================================================================
//  1. CALL LAGAO — app se
// ============================================================================
exports.maskedCall = functions.region(REGION).runWith({ timeoutSeconds: 30 }).https.onCall(async (data, context) => {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Please log in first.');
    const uid = context.auth.uid;

    const setting = await firestore.collection('settings').doc('maskedCall').get();
    must(setting.exists && setting.data().enabled === true, 'failed-precondition',
        'Calling is not available right now.');

    const orderId = data && data.orderId;
    must(typeof orderId === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(orderId), 'invalid-argument',
        'Order not found.');

    const snap = await firestore.collection('restaurant_orders').doc(orderId).get();
    must(snap.exists, 'not-found', 'Order not found.');
    const order = snap.data() || {};

    const jod = logic.kaunKisko(order, uid);
    must(jod.galti !== 'permission-denied', 'permission-denied', 'This order is not linked to your account.');
    must(!jod.galti, 'failed-precondition', 'Calling is available only during an active delivery.');

    const copy = { grahak: order.author, driver: order.driver };
    const [apnaNumber, saamneNumber] = await Promise.all([
        numberNikalo(uid, copy[jod.role]),
        numberNikalo(jod.saamneWala, copy[jod.saamneRole]),
    ]);
    must(apnaNumber && saamneNumber && apnaNumber !== saamneNumber, 'failed-precondition',
        'Could not connect this call. Please contact support.');

    const naqli = naqliMode();
    const c = exotelConfig();
    must(naqli || c, 'failed-precondition', 'Calling is not available right now.');

    const abMs = Date.now();
    const jagah = await jagahPakkiKaro(orderId, uid, abMs);

    const logRef = firestore.collection(LOG).doc();
    await logRef.set({
        orderId,
        callerUid: uid,
        callerRole: jod.role,
        receiverUid: jod.saamneWala,
        status: 'lag_rahi',
        naqli,
        exotelSid: null,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
    });

    if (naqli) {
        await logRef.update({ status: 'naqli', exotelSid: `naqli-${logRef.id}` });
        return { ok: true, callId: logRef.id };
    }

    const statusUrl = `https://${REGION}-${projectId()}.cloudfunctions.net/maskedCallStatus?token=${encodeURIComponent(c.webhookToken)}`;
    const nateeja = await exotelBulao(c, logic.exotelForm({
        from: apnaNumber,
        to: saamneNumber,
        callerId: c.callerId,
        callId: logRef.id,
        statusUrl,
    }));

    if (!nateeja.ok) {
        await logRef.update({ status: nateeja.pakkaFail ? 'exotel_mana' : 'pata_nahi' });
        if (nateeja.pakkaFail) await jagahWapas(jagah);
        throw new functions.https.HttpsError('unavailable', 'Could not connect the call. Please try again.');
    }

    await logRef.update({ status: 'lag_gayi', exotelSid: nateeja.sid });
    return { ok: true, callId: logRef.id };
});

// ============================================================================
//  2. CALL KA NATEEJA — Exotel se (ispar signature nahi aata, isliye URL ka token)
// ============================================================================
function tokenSahi(mila, asli) {
    const a = crypto.createHash('sha256').update(String(mila || '')).digest();
    const b = crypto.createHash('sha256').update(String(asli || '')).digest();
    return crypto.timingSafeEqual(a, b);
}

exports.maskedCallStatus = functions.region(REGION).https.onRequest(async (req, res) => {
    if (req.method !== 'POST') return res.status(405).send('POST only');

    const asli = process.env.MASKED_CALL_WEBHOOK_TOKEN;
    if (!asli) return res.status(503).send('not configured');
    if (!tokenSahi(req.query.token, asli)) return res.status(403).send('forbidden');

    const k = logic.webhookPadho(req.body);
    if (!k) return res.status(200).send('ignored');

    const ref = firestore.collection(LOG).doc(k.callId);
    const snap = await ref.get();
    if (!snap.exists) return res.status(200).send('ignored');

    const purana = snap.data() || {};
    if (purana.exotelSid && k.exotelSid !== purana.exotelSid) return res.status(200).send('ignored');

    await ref.update({
        status: k.status,
        durationSec: k.durationSec,
        endedAt: admin.firestore.FieldValue.serverTimestamp(),
    });
    return res.status(200).send('ok');
});
