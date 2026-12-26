// ============================================================================
//  AUTO PAYOUT — saaf hisaab wale kaam (16 Dec 2026)
// ----------------------------------------------------------------------------
//  Isme Firebase ya Cashfree ko koi call nahi hai, sirf jaanch aur ginti hai.
//  Isliye har function ka test bina internet ke chal sakta hai
//  (`tools/test-auto-payout-logic.js`). Firebase wala hissa `autoPayout.js`
//  mein hai.
// ============================================================================

const crypto = require('crypto');

// ---------------------------------------------------------------------------
//  Settings: Firestore `settings/autoPayout`. Jo field nahi hai, uski jagah
//  yeh default lagta hai. Shuru mein sab band hai (chalu: false).
// ---------------------------------------------------------------------------
const DEFAULT_SETTINGS = Object.freeze({
    chalu: false,             // 🔴 band = koi naya payout nahi banega, na jaayega
    manzooriChahiye: true,    // true = roz ki list panel mein Approve hone par hi jaayegi
    dukaan: true,             // dukaan maalikon ko payout
    driver: true,             // driver ko payout
    minRakam: 100,            // isse kam balance par payout nahi (₹)
    rokRakam: 0,              // har wallet mein itna chhod do (₹) — baad ke refund/katauti ke liye
    ekAadmiHadd: 25000,       // ek aadmi ko ek din mein isse zyada nahi (₹)
    ekDinHadd: 200000,        // poore din mein isse zyada nahi (₹)
    khaataBadlaRokGhante: 24, // khaata badla ho to itne ghante tak payout nahi
    // Kis kamai wale driver ko payout. 'salary' jaan-boojh kar nahi — unka
    // wallet COD cash ka hisaab hai, kamai nahi.
    driverKeTareeke: ['affiliate', 'perParcel'],
});

function ank(v) {
    const n = Number(v);
    return isFinite(n) ? n : 0;
}

function settingsBanao(raw) {
    const r = raw || {};
    const s = { ...DEFAULT_SETTINGS };
    for (const k of ['chalu', 'manzooriChahiye', 'dukaan', 'driver']) {
        if (typeof r[k] === 'boolean') s[k] = r[k];
    }
    for (const k of ['minRakam', 'rokRakam', 'ekAadmiHadd', 'ekDinHadd', 'khaataBadlaRokGhante']) {
        if (r[k] !== undefined && r[k] !== null && isFinite(Number(r[k])) && Number(r[k]) >= 0) {
            s[k] = Number(r[k]);
        }
    }
    if (Array.isArray(r.driverKeTareeke)) {
        s.driverKeTareeke = r.driverKeTareeke.map(String).filter((x) => ['salary', 'affiliate', 'perParcel'].includes(x));
    }
    // minRakam kabhi ₹1 se kam nahi (Cashfree ka minimum ₹1 hai)
    if (s.minRakam < 1) s.minRakam = 1;
    return s;
}

// ---------------------------------------------------------------------------
//  Kitna bhejna hai: sirf poore rupaye (paise ka jhanjhat nahi), rokRakam
//  chhod kar, ek aadmi ki hadd tak. 0 = is baar kuch nahi.
// ---------------------------------------------------------------------------
function rakamNikalo(balance, s) {
    const b = ank(balance);
    let r = Math.floor(b - ank(s.rokRakam) + 1e-9);
    if (r > s.ekAadmiHadd) r = Math.floor(s.ekAadmiHadd);
    if (r < s.minRakam) return 0;
    return r;
}

// ---------------------------------------------------------------------------
//  IST ki aaj ki tareekh "YYYY-MM-DD"
// ---------------------------------------------------------------------------
function istTareekh(ms) {
    const d = new Date((ms === undefined ? Date.now() : ms) + 5.5 * 3600 * 1000);
    return d.toISOString().slice(0, 10);
}

// ---------------------------------------------------------------------------
//  Ek din + ek aadmi = ek item. Yahi id panel ki request ki id bhi hai, aur
//  isi se Cashfree ka transfer_id banta hai — isliye ek din mein ek
//  aadmi ko do payout ho hi nahi sakte, chahe function kitni baar chale.
// ---------------------------------------------------------------------------
function itemId(din, uid) {
    return `ap_${din}_${uid}`;
}

// Cashfree transfer_id: max 40, sirf a-z A-Z 0-9 _ . Item id mein '-' hai
// (tareekh), isliye hash. Har baar wahi — Cashfree ek transfer_id par doosra
// transfer banata hi nahi (DUPLICATE_TRANSFER), yahi hamara dohra-pehra hai.
function transferId(id) {
    return 'pv' + crypto.createHash('sha256').update(String(id)).digest('hex').slice(0, 36);
}

// Cashfree beneficiary_id: max 50. Khaate ki detail se banta hai — same
// aadmi + same khaata = same id (dobara jodne par naya beneficiary nahi).
function beneficiaryId(mode, uid, k) {
    const s = [mode, uid, k.type, k.accountNumber || '', k.ifsc || '', k.vpa || ''].join('|');
    return 'pvb' + crypto.createHash('sha256').update(s).digest('hex').slice(0, 40);
}

// Cashfree beneficiary_name: sirf akshar aur space
function cfNaam(n) {
    return String(n || '').replace(/[^A-Za-z ]/g, ' ').replace(/\s+/g, ' ').trim().slice(0, 100);
}

// ---------------------------------------------------------------------------
//  Khaate ki jaanch (app se aaya data)
// ---------------------------------------------------------------------------
function naamSaaf(n) {
    return String(n || '')
        .normalize('NFKD')
        .replace(/[^A-Za-z0-9 .'\-_/()]/g, ' ')
        .replace(/\s+/g, ' ')
        .trim()
        .slice(0, 50)
        .replace(/[^A-Za-z0-9.]+$/, '');
}

function khaataJaancho(data) {
    const d = data || {};
    const type = String(d.type || '').toLowerCase();
    const holderName = naamSaaf(d.holderName);
    if (holderName.length < 3 || cfNaam(holderName).replace(/ /g, '').length < 3) return { galti: 'Khaata dhaarak ka poora naam likhiye (kam se kam 3 akshar, English mein).' };

    if (type === 'bank') {
        const accountNumber = String(d.accountNumber || '').replace(/\s+/g, '');
        const ifsc = String(d.ifsc || '').replace(/\s+/g, '').toUpperCase();
        if (!/^\d{9,18}$/.test(accountNumber)) return { galti: 'Account number galat hai (9 se 18 ank hone chahiye).' };
        if (!/^[A-Z]{4}0[A-Z0-9]{6}$/.test(ifsc)) return { galti: 'IFSC code galat hai (jaise SBIN0001234).' };
        return { type, holderName, accountNumber, ifsc };
    }
    if (type === 'upi') {
        const vpa = String(d.vpa || '').trim().toLowerCase();
        if (vpa.length > 100 || !/^[a-z0-9.\-_]{2,}@[a-z0-9]{2,}$/.test(vpa)) {
            return { galti: 'UPI ID galat hai (jaise naam@okaxis).' };
        }
        return { type, holderName, vpa };
    }
    return { galti: 'Bank ya UPI chuniye.' };
}

// ---------------------------------------------------------------------------
//  Cashfree transfer status → hamara kaam
//  Docs: "successful only when both the status is SUCCESS and the status
//  code is COMPLETED" — SUCCESS + SENT_TO_BENEFICIARY abhi pakka nahi.
//  REVERSED = bank ne baad mein lauta diya → wapas.
// ---------------------------------------------------------------------------
const WAPAS = new Set(['FAILED', 'REJECTED', 'MANUALLY_REJECTED', 'REVERSED']);

function statusKaKaam(status, statusCode) {
    const s = String(status || '').toUpperCase();
    const c = String(statusCode || '').toUpperCase();
    if (s === 'SUCCESS' && c === 'COMPLETED') return 'poora';
    if (WAPAS.has(s)) return 'wapas';
    return 'intezaar'; // RECEIVED, QUEUED, PENDING, APPROVAL_PENDING, SUCCESS+SENT_TO_BENEFICIARY
}

// Duplicate transfer_id wala jawab (REJECTED/FAILED + DUPLICATE_*) asli
// nateeja NAHI hai — asli transfer pehle se bana pada hai.
function dohraJawab(status, statusCode) {
    const s = String(status || '').toUpperCase();
    return (s === 'REJECTED' || s === 'FAILED') && /DUPLICATE/i.test(String(statusCode || ''));
}

// Item abhi jis haal mein hai, usme naya status lagana chahiye ya nahi.
// 'wapas' ke baad kuch nahi badalta (paisa wallet mein laut chuka).
// 'processed' ke baad sirf wapas (reversed) aa sakta hai.
function lagaoKya(itemStatus, status, statusCode) {
    if (dohraJawab(status, statusCode)) return null;
    const kaam = statusKaKaam(status, statusCode);
    if (itemStatus === 'wapas') return null;
    if (itemStatus === 'processed') return kaam === 'wapas' ? 'wapas' : null;
    if (!['kata', 'bheja', 'atka'].includes(itemStatus)) return null;
    if (kaam === 'poora') return 'processed';
    if (kaam === 'wapas') return 'wapas';
    return 'bheja';
}

// Cashfree ke jawab ka HTTP code: bana ya pakka nahi bana?
//  - 2xx              → bana
//  - 400/404/422      → pakka nahi bana (galat data, beneficiary nahi)
//  - baaki (403, 409, 429, 5xx, network) → pata nahi → pehle GET, phir dobara
//    (Cashfree: "5XX par naya transaction mat karo, pehle status dekho")
function jawabKaMatlab(httpStatus) {
    if (httpStatus >= 200 && httpStatus < 300) return 'bana';
    if (httpStatus === 400 || httpStatus === 404 || httpStatus === 422) return 'nahi-bana';
    return 'pata-nahi';
}

// transfer_remarks: max 70, akshar/ank/space
function narration(role) {
    return role === 'driver' ? 'PawanVeg Driver Payout' : 'PawanVeg Store Payout';
}

// CASHFREE_ENV=test|live — aur kuch nahi chalega
function cfMode(env) {
    const e = String(env || '').trim().toLowerCase();
    return e === 'test' || e === 'live' ? e : null;
}

// Cashfree webhook V2: base64(HMAC-SHA256(timestamp + rawBody, client secret))
function cfSignatureSahi(rawBody, timestamp, signature, secret) {
    if (!secret || !signature || !rawBody || !timestamp) return false;
    const raw = Buffer.isBuffer(rawBody) ? rawBody.toString('utf8') : String(rawBody);
    const exp = crypto.createHmac('sha256', secret).update(String(timestamp) + raw).digest('base64');
    const a = Buffer.from(exp);
    const b = Buffer.from(String(signature));
    return a.length === b.length && crypto.timingSafeEqual(a, b);
}

module.exports = {
    DEFAULT_SETTINGS, settingsBanao, rakamNikalo, istTareekh, itemId, transferId,
    beneficiaryId, cfNaam, khaataJaancho, statusKaKaam, dohraJawab, lagaoKya,
    jawabKaMatlab, narration, cfMode, cfSignatureSahi, ank,
};
