// ============================================================================
//  NUMBER MASKING KA HISAAB (18 Nov 2026) — sirf saaf logic, Firebase nahi
// ----------------------------------------------------------------------------
//  Alag file isliye ki `tools/test-masked-call.js` ise bina net aur bina
//  Firebase ke jaanch sake. Asli function `maskedCall.js` mein hai.
// ============================================================================

// Sirf inhi status par call lagti hai. Order khatam hone ke baad rasta band.
const CHALU_STATUS = ['Driver Accepted', 'Order Shipped', 'In Transit'];

const HAD = {
    orderParCall: 6,         // ek aadmi, ek order par
    gapMs: 30 * 1000,        // do call ke beech
    rozKiCall: 500,          // poore din ki (galti se bill na badhe)
    callSecond: 300,         // ek call zyada se zyada 5 minute
    ghantiSecond: 30,
};

// Exotel ke aakhri status (docs: StatusCallback)
const AAKHRI_STATUS = ['completed', 'failed', 'busy', 'no-answer'];

/** Koi bhi roop (+91, 0, space) -> +91XXXXXXXXXX. Galat number par null. */
function numberSaaf(countryCode, phone) {
    const code = String(countryCode == null ? '' : countryCode).replace(/\D/g, '');
    if (code && code !== '91') return null; // sirf bharat ke number
    let n = String(phone == null ? '' : phone).replace(/\D/g, '');
    if (n.length === 12 && n.startsWith('91')) n = n.slice(2);
    if (n.length === 11 && n.startsWith('0')) n = n.slice(1);
    return /^[6-9]\d{9}$/.test(n) ? `+91${n}` : null;
}

/**
 * Call karne wala kaun hai aur use kisse jodna hai.
 * Galat ho to { galti: <HttpsError code> }.
 */
function kaunKisko(order, uid) {
    const o = order || {};
    if (!uid) return { galti: 'unauthenticated' };

    const grahak = o.authorID || '';
    const driver = o.driverID || '';
    if (uid !== grahak && uid !== driver) return { galti: 'permission-denied' };
    if (!CHALU_STATUS.includes(o.status)) return { galti: 'failed-precondition' };
    if (!grahak || !driver || grahak === driver) return { galti: 'failed-precondition' };

    return uid === driver
        ? { role: 'driver', saamneWala: grahak, saamneRole: 'grahak' }
        : { role: 'grahak', saamneWala: driver, saamneRole: 'driver' };
}

/** Is aadmi ko abhi call karne dein ya nahi. */
function hadJaancho(purana, rozKiGinti, abMs, rozHad = HAD.rozKiCall) {
    const p = purana || {};
    const ginti = Number(p.count) || 0;
    const pichhli = Number(p.lastAtMs) || 0;
    if ((Number(rozKiGinti) || 0) >= rozHad) return { ok: false, wajah: 'roz' };
    if (ginti >= HAD.orderParCall) return { ok: false, wajah: 'order' };
    if (pichhli && abMs - pichhli < HAD.gapMs) return { ok: false, wajah: 'gap' };
    return { ok: true };
}

/** IST ki tareekh — din ki ginti raat 12 baje (bharat ke) badalti hai. */
function aajKiTareekh(abMs) {
    return new Date(abMs + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

/** Exotel "Connect Two Numbers" ka form. */
function exotelForm({ from, to, callerId, callId, statusUrl }) {
    const f = new URLSearchParams();
    f.set('From', from);
    f.set('To', to);
    f.set('CallerId', callerId);
    f.set('CallType', 'trans');
    f.set('TimeLimit', String(HAD.callSecond));
    f.set('TimeOut', String(HAD.ghantiSecond));
    f.set('Record', 'false');
    f.set('CustomField', callId);
    if (statusUrl) {
        f.set('StatusCallback', statusUrl);
        f.set('StatusCallbackEvents[0]', 'terminal');
        f.set('StatusCallbackContentType', 'application/json');
    }
    return f;
}

/** Log mein number kabhi na jaye — Exotel ke error mein number aa sakta hai. */
function numberChhupao(text) {
    return String(text == null ? '' : text).replace(/\+?\d[\d\s-]{7,}\d/g, '***');
}

/** Exotel ke webhook se kaam ki baatein. Galat ho to null. */
function webhookPadho(body) {
    const b = body || {};
    const callId = String(b.CustomField || '');
    const status = String(b.Status || '').toLowerCase();
    if (!/^[A-Za-z0-9_-]{10,64}$/.test(callId)) return null;
    if (!AAKHRI_STATUS.includes(status)) return null;
    const sekand = Number(b.ConversationDuration);
    return {
        callId,
        status,
        exotelSid: String(b.CallSid || ''),
        durationSec: Number.isFinite(sekand) && sekand >= 0 ? Math.round(sekand) : 0,
    };
}

module.exports = {
    CHALU_STATUS,
    HAD,
    AAKHRI_STATUS,
    numberSaaf,
    kaunKisko,
    hadJaancho,
    aajKiTareekh,
    exotelForm,
    numberChhupao,
    webhookPadho,
};
