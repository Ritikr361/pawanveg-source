// ============================================================================
//  AUTO PAYOUT — dukaan aur driver ka paisa apne aap bank mein (16 Dec 2026)
// ----------------------------------------------------------------------------
//  Sachin: "driver aur store ka paisa ek tay samay par apne aap unke khaate
//  mein chala jaaye. Payout ka maamla bahut serious hai — galti nahi chahiye."
//
//  RAASTA (Cashfree Payouts V2, x-api-version 2024-01-01)
//  16 Dec 2026 ko RazorpayX se badla — RazorpayX ka live account nahi mila.
//
//   1. payoutKhaataJodo (app se)   — dukaan maalik / driver apna bank ya UPI
//      deta hai → Cashfree mein beneficiary. Khaata `payout_khaate/{uid}` mein.
//      Live mein har naya khaata 'admin-jaanch' — panel par Approve ke baad hi
//      us par paisa jaata hai.
//
//   2. autoPayoutRaat (roz 11 PM)  — har dukaan/driver ka wallet dekh kar
//      `auto_payout_items` mein list banti hai. manzooriChahiye = true ho to
//      yahin rukta hai aur Sachin ko WhatsApp jaata hai.
//
//   3. Panel "Approve" (auto_payout_din/{din}.status = 'manzoor')
//      → autoPayoutManzoori → har item bheja jaata hai.
//
//   4. Har item:  (a) EK TRANSACTION — wallet se kaato + panel/app wali
//                     request (`payouts` / `driver_payouts`, status
//                     'In Process', auto: true) + wallet history
//                 (b) Cashfree ko transfer — transfer_id item se tay
//
//   5. cashfreeWebhook + autoPayoutPehredaar (har 15 min) — Cashfree ka
//      nateeja: SUCCESS + COMPLETED → 'Success'; FAILED / REJECTED /
//      MANUALLY_REJECTED / REVERSED → paisa wallet mein WAPAS (ek hi baar,
//      `payout_wapas_<item>` ka pehra).
//
//  🔴 GALTI ROKNE WALE PEHRE
//   - Ek din + ek aadmi = ek item id (`ap_<din>_<uid>`). Usi se panel request
//     ki id, wallet entry ki id aur Cashfree ka transfer_id banta hai.
//     Cashfree ek transfer_id par doosra transfer banata hi nahi (409
//     transfer_id_already_exists — sandbox par 16 Dec ko jaancha).
//   - Cashfree mein idempotency key NAHI hai. Isliye HAR POST se pehle
//     transfer_id se GET: mila to wahi lagao; 404 transfer_id_not_found pakka
//     mila tabhi POST. Cashfree docs: "5XX aaye to naya transfer mat banao,
//     pehle status dekho."
//   - Paisa PEHLE wallet se katta hai, phir Cashfree ko jaata hai. Ulta karte
//     to beech mein fail hone par paisa bank mein bhi jaata aur wallet mein
//     bhi rehta (do baar). Wallet mein wapas sirf tab jab:
//       (a) Cashfree ne PEHLI hi koshish par mana kiya (400/404/422) AUR
//           dobara GET par bhi transfer nahi mila, ya
//       (b) Cashfree ke GET ne khud FAILED/REJECTED/REVERSED kaha.
//     Andaze se kabhi wapas nahi — shak ho to 'atka', insaan dekhega.
//   - Bhejne se pehle Cashfree se baat ho rahi hai ya nahi (IP whitelist, key)
//     jaanch lete hain — na ho to KISI ka wallet nahi katta.
//   - Khaata badle to `khaataBadlaRokGhante` (24) tak payout nahi, aur Sachin
//     ko khabar. Kisi ka login chura kar bank badalne wala paisa nahi le payega.
//   - Hadd: ek aadmi/din aur poora din. Upar ka hissa agle din.
//   - `settings/autoPayout.chalu = false` → sab turant band (bheje ja rahe
//     beech ke item bhi ruk jaate hain).
//   - Test ka khaata Live mein nahi chalta, aur ulta bhi (khaate par `mode`).
//   - Purane RazorpayX wale khaate/item (`gateway` != 'cashfree') kabhi nahi
//     bheje jaate — khaata dobara jodna padta hai.
//
//  .env:  CASHFREE_ENV              test | live
//         CASHFREE_CLIENT_ID, CASHFREE_CLIENT_SECRET   (Payouts ki key)
//         CASHFREE_BASE_URL         (ikhtiyaari) static IP wale proxy ka pata.
//                                   Cashfree sirf whitelist IP se baat karta
//                                   hai; Cloud Function ka IP badalta rehta hai.
//         CASHFREE_PROXY_KEY        proxy ki chaabi (BASE_URL ho to zaroori).
//                                   Proxy ka code: firebase/tools/cashfree-proxy/
//  Webhook ki signature bhi CLIENT_SECRET se hi jaanchi jaati hai.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();
const { FieldValue, Timestamp } = require('firebase-admin/firestore');
const L = require('./autoPayoutLogic');

const REGION = 'asia-south1';
const KHAATE = 'payout_khaate';
const DIN = 'auto_payout_din';
const ITEMS = 'auto_payout_items';
const GATEWAY = 'cashfree';

// ---------------------------------------------------------------------------
//  Cashfree se baat (tests ise badal sakte hain: _setHttp)
// ---------------------------------------------------------------------------
function cfConfig() {
    const mode = L.cfMode(process.env.CASHFREE_ENV);
    const id = String(process.env.CASHFREE_CLIENT_ID || '').trim();
    const secret = String(process.env.CASHFREE_CLIENT_SECRET || '').trim();
    const base = String(process.env.CASHFREE_BASE_URL || '').trim().replace(/\/+$/, '')
        || (mode === 'live' ? 'https://api.cashfree.com/payout' : 'https://sandbox.cashfree.com/payout');
    const proxyKey = String(process.env.CASHFREE_PROXY_KEY || '').trim();
    // Proxy ka pata diya par chaabi nahi -> proxy mana karega; pehle hi band maano
    const theek = !!(mode && id && secret) && !(String(process.env.CASHFREE_BASE_URL || '').trim() && !proxyKey);
    return { mode, id, secret, base, proxyKey, theek };
}

async function asliHttp(method, path, body) {
    const c = cfConfig();
    const ctrl = new AbortController();
    const t = setTimeout(() => ctrl.abort(), 25000);
    try {
        const res = await fetch(c.base + path, {
            method,
            headers: {
                'x-client-id': c.id,
                'x-client-secret': c.secret,
                'x-api-version': '2024-01-01',
                'Content-Type': 'application/json',
                // Proxy (KVM2) sirf isi chaabi wali request aage bhejta hai
                ...(c.proxyKey ? { 'x-pv-proxy-key': c.proxyKey } : {}),
            },
            body: body ? JSON.stringify(body) : undefined,
            signal: ctrl.signal,
        });
        let json = null;
        try { json = await res.json(); } catch (e) { json = null; }
        return { status: res.status, json };
    } catch (e) {
        return { status: 0, json: null, netGalti: e.message };
    } finally {
        clearTimeout(t);
    }
}

let http = asliHttp;
function _setHttp(f) { http = f || asliHttp; judaCache = { at: 0, ok: false }; }

function cfGalti(r) {
    const j = (r && r.json) || {};
    return `${r ? r.status : '?'} ${j.code || ''} ${j.message || (r && r.netGalti) || ''}`.trim().slice(0, 300);
}

// Cashfree mein ye transfer_id hai?  → transfer | null (pakka nahi hai) | 'pata-nahi'
// null SIRF tab jab Cashfree saaf kahe 404 transfer_id_not_found.
async function transferDhoondho(transferId) {
    if (!transferId) return 'pata-nahi';
    const r = await http('GET', `/transfers?transfer_id=${encodeURIComponent(transferId)}`);
    if (r.status === 200 && r.json && r.json.transfer_id === transferId) {
        // "Dohra" wala jawab asli haal nahi — insaan dekhe (atka tak jaayega)
        if (L.dohraJawab(r.json.status, r.json.status_code)) return 'pata-nahi';
        return r.json;
    }
    if (r.status === 404 && r.json && String(r.json.code || '') === 'transfer_id_not_found') return null;
    return 'pata-nahi';
}

// Cashfree se baat ho rahi hai? (key sahi, IP whitelist, API chalu)
// Ek nakli transfer_id poochhte hain — sahi jawab 404 transfer_id_not_found.
let judaCache = { at: 0, ok: false };
async function cfJudaHai() {
    if (Date.now() - judaCache.at < 60 * 1000) return judaCache.ok;
    let ok = false;
    try { ok = (await transferDhoondho('pvjaanch0000000000')) === null; } catch (e) { ok = false; }
    judaCache = { at: Date.now(), ok };
    return ok;
}

// ---------------------------------------------------------------------------
//  Chhote kaam
// ---------------------------------------------------------------------------
async function settingsPadho() {
    const s = await firestore.collection('settings').doc('autoPayout').get();
    return L.settingsBanao(s.exists ? s.data() : null);
}

async function khabarBhejo(text) {
    console.log('[autoPayout] khabar:', text.replace(/\n/g, ' | '));
    try {
        const ank = String(process.env.SACHIN_WHATSAPP || '').replace(/\D/g, '');
        if (ank.length < 10) return;
        const whatsapp = require('./whatsapp');
        await whatsapp.wa.bhejo('91' + ank.slice(-10), text);
    } catch (e) {
        console.error(`[autoPayout] khabar nahi gayi - ${e.message}`);
    }
}

// Kaun hai: driver (dukaan ka nahi) ya dukaan ka MAALIK. Baaki koi nahi.
async function kaunHai(uid, u) {
    const ud = u || {};
    const role = String(ud.role || '');
    if (role === 'driver' && !ud.vendorID) return { role: 'driver' };
    if (role === 'vendor' && ud.vendorID) {
        const v = await firestore.collection('vendors').doc(String(ud.vendorID)).get();
        if (v.exists && String((v.data() || {}).author || '') === uid) {
            return { role: 'dukaan', vendorID: String(ud.vendorID), dukaanNaam: String((v.data() || {}).title || '') };
        }
    }
    return null;
}

// ============================================================================
//  1. KHAATA JODO (app se)
//  Input : { type: 'bank', holderName, accountNumber, ifsc }
//          { type: 'upi',  holderName, vpa }
//  Output: { status, type, last4|vpa, ifsc }
// ============================================================================

// Cashfree ke paas jo beneficiary hai, uski detail wahi hai jo aadmi ne di?
function benMelKhata(ben, k) {
    const bi = (ben && ben.beneficiary_instrument_details) || {};
    if (k.type === 'bank') {
        return String(bi.bank_account_number || '') === k.accountNumber
            && String(bi.bank_ifsc || '').toUpperCase() === k.ifsc;
    }
    return String(bi.vpa || '').toLowerCase() === k.vpa;
}

exports.payoutKhaataJodo = functions.region(REGION).https.onCall(async (data, context) => {
    if (!context.auth || !context.auth.uid) {
        throw new functions.https.HttpsError('unauthenticated', 'Pehle login kijiye.');
    }
    const uid = context.auth.uid;
    const c = cfConfig();
    if (!c.theek) {
        console.error('[autoPayout] CASHFREE_* .env mein set nahi');
        throw new functions.https.HttpsError('unavailable', 'Abhi ye suvidha chalu nahi hai.');
    }

    // Pehle kaun hai, phir uski detail
    const u = await firestore.collection('users').doc(uid).get();
    if (!u.exists) throw new functions.https.HttpsError('not-found', 'Aapka khaata nahi mila.');
    const kaun = await kaunHai(uid, u.data());
    if (!kaun) throw new functions.https.HttpsError('permission-denied', 'Ye suvidha sirf dukaan maalik aur driver ke liye hai.');

    const k = L.khaataJaancho(data);
    if (k.galti) throw new functions.https.HttpsError('invalid-argument', k.galti);

    // Din mein 5 se zyada badlav nahi (koi baar-baar galat khaate na aazmaye)
    const khaataRef = firestore.collection(KHAATE).doc(uid);
    const purana = await khaataRef.get();
    const p = purana.exists ? purana.data() : {};
    const aaj = L.istTareekh();
    const aajKeBadlav = p.badlavDin === aaj ? L.ank(p.badlavGinti) : 0;
    if (aajKeBadlav >= 5) {
        throw new functions.https.HttpsError('resource-exhausted', 'Aaj bahut baar badla gaya. Kal koshish kijiye.');
    }

    // Beneficiary ki id khaate ki detail se tay hai — same khaata dobara jode
    // to wahi beneficiary. Cashfree 409 deta hai (code dono haalat mein
    // `conflict_with_existing_beneficiary`, farak sirf message mein):
    //   "beneficiary_id already exists"       → wahi id GET karke milao
    //   "...bank_account_number... exists"    → yahi khaata kisi AUR id se
    //                                           pehle se hai → wahi id lo,
    //                                           par admin dekhega
    let benId = L.beneficiaryId(c.mode, uid, k);
    const instrument = k.type === 'bank'
        ? { bank_account_number: k.accountNumber, bank_ifsc: k.ifsc }
        : { vpa: k.vpa };
    const r = await http('POST', '/beneficiary', {
        beneficiary_id: benId,
        beneficiary_name: L.cfNaam(k.holderName),
        beneficiary_instrument_details: instrument,
    });
    const msg = String((r.json && r.json.message) || '');
    let ben = null;
    let kisiAurKa = false;
    if (r.status >= 200 && r.status < 300 && r.json && r.json.beneficiary_id === benId) {
        ben = r.json;
    } else if (r.status === 409 && /beneficiary_id/i.test(msg)) {
        const g = await http('GET', `/beneficiary?beneficiary_id=${encodeURIComponent(benId)}`);
        if (g.status === 200 && g.json && g.json.beneficiary_id === benId) ben = g.json;
    } else if (r.status === 409 && k.type === 'bank') {
        const g = await http('GET', `/beneficiary?bank_account_number=${encodeURIComponent(k.accountNumber)}&bank_ifsc=${encodeURIComponent(k.ifsc)}`);
        if (g.status === 200 && g.json && g.json.beneficiary_id) {
            ben = g.json;
            benId = String(g.json.beneficiary_id);
            kisiAurKa = true;
        }
    }
    if (ben && !benMelKhata(ben, k)) {
        console.error(`[autoPayout] ${uid}: beneficiary ${benId} ki detail mel nahi khaati`);
        ben = null;
    }
    if (!ben) {
        console.error(`[autoPayout] ${uid}: beneficiary nahi bana - ${cfGalti(r)}`);
        if (L.jawabKaMatlab(r.status) === 'nahi-bana') {
            throw new functions.https.HttpsError('invalid-argument', 'Bank ne ye detail nahi maani. Account number / IFSC / UPI dobara jaanchiye.');
        }
        throw new functions.https.HttpsError('unavailable', 'Abhi khaata nahi jud paya. Thodi der baad koshish kijiye.');
    }

    // Jaanch: Test → seedha chalu. Live → har naya khaata team dekhegi (panel
    // par Approve). Cashfree ne khaata kharab bataya → galat.
    const benStatus = String(ben.beneficiary_status || '').toUpperCase();
    let status = c.mode === 'test' ? 'chalu' : 'admin-jaanch';
    const jaanch = { tarika: c.mode === 'test' ? 'test-mode' : 'haath-se', cfStatus: benStatus || null };
    if (['INVALID', 'FAILED', 'CANCELLED', 'DELETED'].includes(benStatus)) {
        status = 'galat';
        jaanch.kaaran = `Cashfree: beneficiary ${benStatus}`;
    } else if (kisiAurKa) {
        status = 'admin-jaanch';
        jaanch.kaaran = 'Ye bank khaata pehle se kisi aur ne bhi joda hai';
    } else if (status === 'admin-jaanch') {
        jaanch.kaaran = 'Naya khaata — team jaanchegi';
    }

    const ab = Timestamp.now();
    const pichhla = p.beneficiaryId || p.fundAccountId || null;
    await khaataRef.set({
        uid,
        role: kaun.role,
        vendorID: kaun.vendorID || null,
        type: k.type,
        holderName: k.holderName,
        last4: k.type === 'bank' ? k.accountNumber.slice(-4) : null,
        ifsc: k.type === 'bank' ? k.ifsc : null,
        vpa: k.type === 'upi' ? k.vpa : null,
        gateway: GATEWAY,
        mode: c.mode,
        beneficiaryId: benId,
        status,                        // chalu | admin-jaanch | galat
        jaanch,
        badlaAt: ab,
        badlavDin: aaj,
        badlavGinti: aajKeBadlav + 1,
        pichhlaBeneficiaryId: pichhla,
        updatedAt: ab,
    });

    if (purana.exists && pichhla && pichhla !== benId) {
        await khabarBhejo(`🔔 Payout khaata BADLA\n${kaun.role === 'dukaan' ? 'Dukaan: ' + kaun.dukaanNaam : 'Driver'} (${uid})\nNaya: ${k.type === 'bank' ? 'A/c ****' + k.accountNumber.slice(-4) + ' ' + k.ifsc : k.vpa}\nNaam: ${k.holderName}\nAgle payout ${(await settingsPadho()).khaataBadlaRokGhante} ghante tak ruke rahenge. Aapne nahi karwaya to turant batayein.`);
    }
    if (status !== 'chalu') {
        await khabarBhejo(`🔎 Payout khaata jaanchna hai: ${kaun.role === 'dukaan' ? kaun.dukaanNaam : 'Driver ' + uid} — ${jaanch.kaaran || status}. Panel → Auto Payout → Khaate.`);
    }

    console.log(`[autoPayout] ${uid} (${kaun.role}) khaata juda: ${k.type} -> ${status}`);
    return {
        status, type: k.type,
        last4: k.type === 'bank' ? k.accountNumber.slice(-4) : null,
        ifsc: k.type === 'bank' ? k.ifsc : null,
        vpa: k.type === 'upi' ? k.vpa : null,
    };
});

// App ke liye: mera khaata kya hai (number ke aakhri 4 ank hi)
exports.payoutKhaataDekho = functions.region(REGION).https.onCall(async (data, context) => {
    if (!context.auth || !context.auth.uid) {
        throw new functions.https.HttpsError('unauthenticated', 'Pehle login kijiye.');
    }
    const k = await firestore.collection(KHAATE).doc(context.auth.uid).get();
    if (!k.exists) return { hai: false };
    const d = k.data();
    return {
        hai: true, type: d.type, holderName: d.holderName, last4: d.last4 || null,
        ifsc: d.ifsc || null, vpa: d.vpa || null, status: d.status,
        modeMilta: d.gateway === GATEWAY && d.mode === cfConfig().mode,
    };
});

// ============================================================================
//  2. ROZ RAAT KI LIST
// ============================================================================
async function listBanao(din, s, c) {
    const nateeja = { din, items: 0, kul: 0, chhode: [] };
    const ab = Date.now();
    const log = (uid, naam, kaaran, rakam) => nateeja.chhode.push({ uid, naam, kaaran, rakam: rakam || 0 });

    // Kaun-kaun: dukaan maalik (vendors.author) + driver
    const log2 = [];
    if (s.dukaan) {
        const vs = await firestore.collection('vendors').get();
        vs.forEach((v) => {
            const vd = v.data() || {};
            if (vd.author) log2.push({ uid: String(vd.author), role: 'dukaan', vendorID: v.id, naam: String(vd.title || v.id) });
        });
    }
    if (s.driver) {
        const ds = await firestore.collection('users').where('role', '==', 'driver').get();
        ds.forEach((d) => {
            const dd = d.data() || {};
            if (dd.vendorID) return;
            // Salary wale driver ka wallet kamai nahi, COD/cash ka hisaab hai
            // (driver ka hisaab roz haath se hota hai) — default mein unhe nahi.
            const tareeka = String(dd.driverEarningType || 'salary');
            if (!s.driverKeTareeke.includes(tareeka)) return;
            log2.push({ uid: d.id, role: 'driver', naam: `${dd.firstName || ''} ${dd.lastName || ''}`.trim() || d.id });
        });
    }

    // Ek uid ek hi baar (ek maalik ki do dukaan ho to bhi wallet ek hai)
    const dekhe = new Set();
    let dinKaJod = 0;

    for (const a of log2) {
        if (dekhe.has(a.uid)) continue;
        dekhe.add(a.uid);

        const [uSnap, kSnap] = await Promise.all([
            firestore.collection('users').doc(a.uid).get(),
            firestore.collection(KHAATE).doc(a.uid).get(),
        ]);
        if (!uSnap.exists) continue;
        const u = uSnap.data() || {};
        if (a.role === 'dukaan' && (String(u.role || '') !== 'vendor' || String(u.vendorID || '') !== a.vendorID)) continue;
        if (u.active === false) continue;

        const balance = L.ank(u.wallet_amount);
        const rakam = L.rakamNikalo(balance, s);
        if (rakam <= 0) continue; // chhoti rakam — report mein bhi nahi, warna list lambi

        if (!kSnap.exists) { log(a.uid, a.naam, 'bank khaata nahi juda', rakam); continue; }
        const k = kSnap.data();
        if (k.gateway !== GATEWAY || !k.beneficiaryId) { log(a.uid, a.naam, 'khaata dobara jodna hoga (naya system)', rakam); continue; }
        if (k.status !== 'chalu') { log(a.uid, a.naam, `khaata ${k.status}`, rakam); continue; }
        if (k.mode !== c.mode) { log(a.uid, a.naam, `khaata ${k.mode} mode ka hai`, rakam); continue; }
        const badla = k.badlaAt && k.badlaAt.toMillis ? k.badlaAt.toMillis() : 0;
        if (ab - badla < s.khaataBadlaRokGhante * 3600 * 1000) { log(a.uid, a.naam, 'khaata abhi-abhi badla', rakam); continue; }
        if (dinKaJod + rakam > s.ekDinHadd) { log(a.uid, a.naam, 'din ki hadd poori', rakam); continue; }

        const id = L.itemId(din, a.uid);
        const ref = firestore.collection(ITEMS).doc(id);
        const bana = await firestore.runTransaction(async (t) => {
            const x = await t.get(ref);
            if (x.exists) return false;
            t.set(ref, {
                id, din, uid: a.uid, role: a.role, vendorID: a.vendorID || null, naam: a.naam,
                rakam, balanceTab: balance,
                gateway: GATEWAY, beneficiaryId: k.beneficiaryId, khaataType: k.type,
                khaataDikhao: k.type === 'bank' ? `****${k.last4} ${k.ifsc}` : k.vpa,
                mode: c.mode,
                transferId: L.transferId(id),
                referenceId: L.transferId(id),   // panel yahi dikhata hai
                status: 'manzoori-baaki', // poori list ban jaane ke baad hi 'manzoor' (raatKaKaam)
                koshish: 0,
                createdAt: Timestamp.now(),
            });
            return true;
        });
        if (bana) {
            dinKaJod += rakam;
            nateeja.items++;
            nateeja.kul += rakam;
        }
    }
    return nateeja;
}

function reportText(n, s, c) {
    const lines = [
        `💸 Auto Payout ${n.din} (${c.mode === 'live' ? 'LIVE' : 'TEST'})`,
        `${n.items} payout, kul ₹${n.kul}`,
    ];
    if (s.manzooriChahiye && n.items) lines.push('➡️ Panel mein "Auto Payout" par Approve dabayein, tabhi jaayega.');
    if (n.chhode.length) {
        lines.push(`\nRuke (${n.chhode.length}):`);
        n.chhode.slice(0, 15).forEach((x) => lines.push(`- ${x.naam}: ₹${x.rakam} (${x.kaaran})`));
        if (n.chhode.length > 15) lines.push(`...aur ${n.chhode.length - 15}`);
    }
    return lines.join('\n');
}

async function raatKaKaam(din) {
    const s = await settingsPadho();
    const c = cfConfig();
    if (!s.chalu) { console.log('[autoPayout] settings/autoPayout.chalu = false — band'); return { band: true }; }
    if (!c.theek) { await khabarBhejo('⚠️ Auto Payout nahi chala: CASHFREE_* .env mein set nahi hai.'); return { band: true }; }

    const dinRef = firestore.collection(DIN).doc(din);
    const shuru = await firestore.runTransaction(async (t) => {
        const d = await t.get(dinRef);
        if (d.exists) return false; // ek din ek hi baar list
        t.set(dinRef, { din, status: 'ban-rahi', mode: c.mode, gateway: GATEWAY, createdAt: Timestamp.now() });
        return true;
    });
    if (!shuru) { console.log(`[autoPayout] ${din} ki list pehle ban chuki`); return { pehle: true }; }

    let n;
    try {
        n = await listBanao(din, s, c);
    } catch (e) {
        console.error(`[autoPayout] ${din}: list adhoori - ${e.message}`);
        await dinRef.set({ status: 'galti', galti: e.message, manzooriChahiye: true }, { merge: true });
        await khabarBhejo(`🔴 Auto Payout ${din}: list banate waqt galti (${e.message}). Kuch nahi bheja gaya.`);
        return { galti: e.message };
    }
    await dinRef.set({
        status: n.items === 0 ? 'khaali' : (s.manzooriChahiye ? 'manzoori-baaki' : 'manzoor'),
        items: n.items, kul: n.kul, chhode: n.chhode.slice(0, 200),
        manzooriChahiye: s.manzooriChahiye,
        listBaniAt: Timestamp.now(),
    }, { merge: true });

    await khabarBhejo(reportText(n, s, c));
    if (!s.manzooriChahiye && n.items) {
        await itemsManzoorKaro(din, 'apne-aap');
        await dinBhejo(din);
    }
    return n;
}

exports.autoPayoutRaat = functions.region(REGION)
    .runWith({ timeoutSeconds: 540, memory: '512MB' })
    .pubsub.schedule('0 23 * * *').timeZone('Asia/Kolkata')
    .onRun(async () => {
        await raatKaKaam(L.istTareekh());
        return null;
    });

// ============================================================================
//  3. MANZOORI (panel) → bhejo
// ============================================================================
exports.autoPayoutManzoori = functions.region(REGION)
    .runWith({ timeoutSeconds: 540, memory: '512MB' })
    .firestore.document(`${DIN}/{din}`)
    .onUpdate(async (change, context) => {
        const pehle = change.before.data() || {};
        const ab = change.after.data() || {};
        if (pehle.status === 'manzoor' || ab.status !== 'manzoor') return null;
        if (pehle.status !== 'manzoori-baaki') {
            console.log(`[autoPayout] ${context.params.din}: '${pehle.status}' se seedha manzoor — anadekha`);
            return null;
        }
        const din = context.params.din;
        await itemsManzoorKaro(din, ab.manzoorBy || null);
        await dinBhejo(din);
        return null;
    });

// Din ke 'manzoori-baaki' item → 'manzoor' ('roka' wale chhoot jaate hain)
async function itemsManzoorKaro(din, by) {
    const q = await firestore.collection(ITEMS).where('din', '==', din).where('status', '==', 'manzoori-baaki').get();
    for (const d of q.docs) {
        await firestore.runTransaction(async (t) => {
            const x = await t.get(d.ref);
            if ((x.data() || {}).status === 'manzoori-baaki') {
                t.update(d.ref, { status: 'manzoor', manzoorAt: Timestamp.now(), manzoorBy: by });
            }
        });
    }
}

async function dinBhejo(din) {
    const dinRef = firestore.collection(DIN).doc(din);
    // Cashfree se baat hi na ho rahi ho (IP whitelist / key) to kisi ka wallet
    // mat kaato — item 'manzoor' hi rahenge, pehredaar baad mein bhejega.
    if (!(await cfJudaHai())) {
        await dinRef.set({ status: 'cashfree-nahi-juda', hisaabAt: Timestamp.now() }, { merge: true });
        await khabarBhejo(`⚠️ Auto Payout ${din}: Cashfree se baat nahi ho pa rahi (key / IP whitelist). Kisi ka wallet nahi kata. Theek hote hi pehredaar khud bhej dega.`);
        return;
    }
    await dinRef.set({ status: 'bhej-rahe', bhejnaShuruAt: Timestamp.now() }, { merge: true });
    const q = await firestore.collection(ITEMS).where('din', '==', din).where('status', '==', 'manzoor').get();
    let ruka = false;
    for (const d of q.docs) {
        const s = await settingsPadho();
        if (!s.chalu) { ruka = true; break; }
        try {
            await itemBhejo(d.id);
        } catch (e) {
            console.error(`[autoPayout] ${d.id}: ${e.message}`);
        }
    }
    await dinRef.set({ status: ruka ? 'beech-mein-band' : 'bheja', bhejnaKhatamAt: Timestamp.now() }, { merge: true });
    await dinKaHisaabLikho(din);
}

// ============================================================================
//  4. EK ITEM BHEJO
// ============================================================================
function requestRef(item) {
    return firestore.collection(item.role === 'driver' ? 'driver_payouts' : 'payouts').doc(item.id);
}

// (a) wallet se kaato — ek transaction, ek hi baar
async function kaato(itemId) {
    const itemRef = firestore.collection(ITEMS).doc(itemId);
    const rok = (await settingsPadho()).rokRakam;
    const mode = cfConfig().mode;
    return firestore.runTransaction(async (t) => {
        const x = await t.get(itemRef);
        if (!x.exists) return 'item-nahi';
        const item = x.data();
        if (item.status !== 'manzoor') return item.status;

        const kRef = firestore.collection(KHAATE).doc(item.uid);
        const uRef = firestore.collection('users').doc(item.uid);
        const rRef = requestRef(item);
        const wRef = firestore.collection('wallet').doc(`withdraw_${itemId}`);
        const [k, u, r, w] = await Promise.all([t.get(kRef), t.get(uRef), t.get(rRef), t.get(wRef)]);

        const chhodo = (kaaran) => {
            t.update(itemRef, { status: 'chhoda', kaaran, updatedAt: Timestamp.now() });
            return 'chhoda';
        };
        if (r.exists || w.exists) return chhodo('request pehle se bani (dohra)');
        if (item.gateway !== GATEWAY || !item.beneficiaryId || !item.transferId) return chhodo('purane system ka item');
        const kd = k.exists ? k.data() : {};
        if (kd.gateway !== GATEWAY || kd.beneficiaryId !== item.beneficiaryId || kd.status !== 'chalu') return chhodo('list ke baad khaata badla');
        if (!mode || kd.mode !== mode || item.mode !== mode) return chhodo('mode badla');
        if (!u.exists) return chhodo('user nahi mila');
        if ((u.data() || {}).active === false) return chhodo('account band (active false)');
        const balance = L.ank((u.data() || {}).wallet_amount);
        if (balance - item.rakam + 0.001 < rok) return chhodo(`balance kam (₹${balance})`);

        const ab = Timestamp.now();
        t.update(uRef, { wallet_amount: FieldValue.increment(-item.rakam) });
        const req = {
            id: itemId,
            amount: item.rakam,
            paymentStatus: 'In Process',
            withdrawMethod: item.khaataType === 'upi' ? 'upi' : 'bank',
            note: `Auto payout ${item.din}`,
            adminNote: null,
            paidDate: ab,
            auto: true,                         // panel isse Manual Pay chhupata hai
            autoPayoutItem: itemId,
        };
        if (item.role === 'driver') req.driverID = item.uid;
        else { req.vendorID = item.vendorID; req.requestedBy = item.uid; }
        t.set(rRef, req);
        t.set(wRef, {
            id: `withdraw_${itemId}`,
            user_id: item.uid,
            amount: item.rakam,
            isTopUp: false,
            payment_status: 'success',
            payment_method: req.withdrawMethod,
            transactionUser: item.role === 'driver' ? 'driver' : 'vendor',
            note: 'Auto payout (bank mein)',
            payout_request_id: itemId,
            date: ab,
        });
        t.update(itemRef, { status: 'kata', kataAt: ab, koshish: 0, updatedAt: ab });
        return 'kata-kiya';
    });
}

// Item ka status sirf tab badlo jab abhi wo `pehleSe` mein se ho (transaction).
// Isse status kabhi peeche nahi khisakta (jaise wapas → bheja).
async function badloAgar(itemRef, pehleSe, data) {
    return firestore.runTransaction(async (t) => {
        const x = await t.get(itemRef);
        if (!x.exists || !pehleSe.includes((x.data() || {}).status)) return false;
        t.update(itemRef, { ...data, updatedAt: Timestamp.now() });
        return true;
    });
}

const TAALA_MS = 90 * 1000;          // ek bhejne wale ka taala (HTTP timeout 25s × 3 se bada)
const DOBARA_HADD_MS = 20 * 3600e3;  // itne der baad bhi 'kata' → atka, insaan dekhe

// Cashfree ka transfer mila → item 'bheja', phir uska nateeja lagao
async function transferLagao(itemId, tr) {
    const itemRef = firestore.collection(ITEMS).doc(itemId);
    await badloAgar(itemRef, ['kata'], {
        status: 'bheja', payoutId: tr.cf_transfer_id ? String(tr.cf_transfer_id) : null,
        gwStatus: tr.status || null, gwStatusCode: tr.status_code || null,
        bhejaAt: Timestamp.now(), galti: null, taalaTak: null,
    });
    await statusLagao(itemId, tr);
    return 'bheja';
}

// (b) Cashfree ko bhejo. 'kata' wale item par hi.
//  - Pehle TAALA (transaction): ek waqt mein ek hi bhejne wala. Do jagah se
//    (manzoori trigger + pehredaar) ek saath POST nahi jaata.
//  - Body PEHLI baar item par save hoti hai, har dobara koshish wahi bhejti hai.
//  - POST se PEHLE transfer_id se GET:  mila → wahi lagao | pata-nahi → ruko |
//    pakka nahi hai → POST.
//  - POST ka jawab:
//      200 + transfer      → asli nateeja GET se lo (POST ke jawab par wapas nahi)
//      409 already_exists  → pehle se bana hai → GET se lagao
//      400/404/422         → GET se dobara pakka karo; tab bhi nahi hai aur ye
//                            PEHLI koshish thi → wapas; warna atka
//      baaki (5xx/401/403/net) → pata nahi → pehredaar baad mein
async function cashfreeKoBhejo(itemId) {
    const itemRef = firestore.collection(ITEMS).doc(itemId);
    const c = cfConfig();
    const ab = Date.now();

    const lock = await firestore.runTransaction(async (t) => {
        const x = await t.get(itemRef);
        const it = x.data() || {};
        if (it.status !== 'kata') return { nahi: it.status };
        const taala = it.taalaTak && it.taalaTak.toMillis ? it.taalaTak.toMillis() : 0;
        if (taala > ab) return { nahi: 'taala' };
        if (it.gateway !== GATEWAY || !it.transferId || !it.beneficiaryId) return { item: it, puranaSystem: true };
        const kab = it.kataAt && it.kataAt.toMillis ? it.kataAt.toMillis() : ab;
        if (ab - kab > DOBARA_HADD_MS) return { item: it, purana: true };
        if (!c.theek || c.mode !== it.mode) return { item: it, keyNahi: true };
        if (!it.body) {
            it.body = {
                transfer_id: it.transferId,
                transfer_amount: it.rakam,
                transfer_currency: 'INR',
                transfer_mode: it.khaataType === 'upi' ? 'upi' : 'imps',
                beneficiary_details: { beneficiary_id: it.beneficiaryId },
                transfer_remarks: L.narration(it.role),
            };
        }
        t.update(itemRef, { body: it.body, taalaTak: Timestamp.fromMillis(ab + TAALA_MS), koshish: FieldValue.increment(1), updatedAt: Timestamp.now() });
        return { item: it, pehliKoshish: L.ank(it.koshish) === 0 };
    });
    if (lock.nahi) return lock.nahi;
    const item = lock.item;

    if (lock.puranaSystem) return atkaKaro(itemId, item, 'purane system (RazorpayX) ka item — haath se dekhein');
    if (lock.keyNahi) {
        await itemRef.update({ galti: 'Cashfree key/mode nahi mila', taalaTak: null, updatedAt: Timestamp.now() });
        return 'kata';
    }
    if (lock.purana) return atkaKaro(itemId, item, 'bahut der se jawab nahi');

    const rukJao = async (galti) => {
        await itemRef.update({ galti: String(galti).slice(0, 300), taalaTak: null, updatedAt: Timestamp.now() });
        return 'kata';
    };

    // 1. Pehle dekho — kahin pichhli koshish mein ban to nahi gaya
    const pehle = await transferDhoondho(item.transferId);
    if (pehle === 'pata-nahi') return rukJao('Cashfree se status nahi mila (GET)');
    if (pehle) return transferLagao(itemId, pehle);

    // 2. Pakka nahi bana → bhejo
    const r = await http('POST', '/transfers', item.body);
    const j = r.json || {};
    const code = String(j.code || '');

    if (r.status >= 200 && r.status < 300 && j.transfer_id === item.transferId) {
        // Asli haal GET se. Final-fail (REJECTED/FAILED) par wapas tabhi jab
        // GET bhi wahi kahe — POST ke jawab par akele wapas nahi.
        if (L.statusKaKaam(j.status, j.status_code) === 'wapas' || L.dohraJawab(j.status, j.status_code)) {
            const pakka = await transferDhoondho(item.transferId);
            if (pakka && pakka !== 'pata-nahi') return transferLagao(itemId, pakka);
            return rukJao(`Cashfree: ${j.status} ${j.status_code || ''} — GET se pakka nahi hua`);
        }
        return transferLagao(itemId, j);
    }
    if (r.status === 409 || /already_exists|duplicate/i.test(code)) {
        const pakka = await transferDhoondho(item.transferId);
        if (pakka && pakka !== 'pata-nahi') return transferLagao(itemId, pakka);
        return rukJao(`409 ${code} par transfer nahi mila`);
    }
    if (L.jawabKaMatlab(r.status) === 'nahi-bana') {
        const galti = cfGalti(r);
        const phir = await transferDhoondho(item.transferId);
        if (phir && phir !== 'pata-nahi') return transferLagao(itemId, phir);
        if (phir === 'pata-nahi') return rukJao(galti);
        if (!lock.pehliKoshish) {
            // Pichhli koshish ka jawab kho gaya tha — shak hai, insaan dekhe
            return atkaKaro(itemId, item, `mana (${galti}) par pehle jawab kho gaya tha`);
        }
        // Pakka: pehli koshish, Cashfree ne mana kiya, GET bhi 404 → paisa gaya hi nahi
        console.error(`[autoPayout] ${itemId}: Cashfree ne mana kiya - ${galti}`);
        await itemRef.update({ galti, taalaTak: null, updatedAt: Timestamp.now() });
        await wapasDo(itemId, `Cashfree ne mana kiya: ${galti}`);
        return 'wapas';
    }
    // Pata nahi — pehredaar pehle GET karega, phir zaroorat ho to wahi body
    return rukJao(cfGalti(r));
}

// Atka: paisa wallet se kata hai, Cashfree ka haal pakka nahi. Pehle
// transfer_id se dhoondho; mile to wahi lagao, warna insaan ke liye chhodo.
async function atkaKaro(itemId, item, kaaran) {
    const itemRef = firestore.collection(ITEMS).doc(itemId);
    const mila = await transferDhoondho(item.transferId);
    if (mila && mila !== 'pata-nahi') return transferLagao(itemId, mila);
    const hua = await badloAgar(itemRef, ['kata'], { status: 'atka', atkaKaaran: String(kaaran).slice(0, 300), taalaTak: null });
    if (hua) {
        await khabarBhejo(`🔴 Payout ATKA: ${item.naam} ₹${item.rakam} — ${kaaran}. Wallet se kat chuka hai. Cashfree dashboard mein transfer id ${item.transferId || '-'} dekhein; na mile to panel se wapas karein.`);
    }
    return 'atka';
}

async function itemBhejo(itemId) {
    if (!(await cfJudaHai())) return 'cashfree-nahi-juda'; // wallet nahi kata
    const k = await kaato(itemId);
    if (k !== 'kata-kiya') return k; // kisi aur ne kaata ho to wahi bhejega
    return cashfreeKoBhejo(itemId);
}

// ============================================================================
//  5. NATEEJA LAGAO — `tr` hamesha Cashfree ka transfer (GET / POST jawab)
// ============================================================================
async function statusLagao(itemId, tr) {
    const itemRef = firestore.collection(ITEMS).doc(itemId);
    const x = await itemRef.get();
    if (!x.exists || !tr) return null;
    const item = x.data();
    if (!item.transferId || tr.transfer_id !== item.transferId) {
        console.error(`[autoPayout] ${itemId}: transfer_id alag (${item.transferId} vs ${tr.transfer_id}) — anadekha`);
        return null;
    }
    const cfId = tr.cf_transfer_id ? String(tr.cf_transfer_id) : null;
    if (item.payoutId && cfId && String(item.payoutId) !== cfId) {
        console.error(`[autoPayout] ${itemId}: cf_transfer_id alag (${item.payoutId} vs ${cfId}) — anadekha`);
        return null;
    }
    const naya = L.lagaoKya(item.status, tr.status, tr.status_code);
    if (!naya) return null;

    if (naya === 'wapas') {
        await itemRef.update({ gwStatus: tr.status || null, gwStatusCode: tr.status_code || null, payoutId: cfId || item.payoutId || null, updatedAt: Timestamp.now() });
        return wapasDo(itemId, `Cashfree: ${tr.status} ${tr.status_code || ''} ${tr.status_description || ''}`.trim());
    }
    if (naya === 'processed') {
        const utr = tr.transfer_utr || null;
        await firestore.runTransaction(async (t) => {
            const y = await t.get(itemRef);
            const st = (y.data() || {}).status;
            if (st === 'wapas' || st === 'processed') return;
            t.update(itemRef, { status: 'processed', gwStatus: tr.status, gwStatusCode: tr.status_code || null, payoutId: cfId || item.payoutId || null, utr, processedAt: Timestamp.now(), updatedAt: Timestamp.now() });
            t.set(requestRef(item), { paymentStatus: 'Success', utr, adminNote: `UTR ${utr || '-'}` }, { merge: true });
        });
        return 'processed';
    }
    await badloAgar(itemRef, ['kata', 'bheja'], { status: 'bheja', gwStatus: tr.status || null, gwStatusCode: tr.status_code || null, payoutId: cfId || item.payoutId || null, taalaTak: null });
    return 'bheja';
}

// Paisa wallet mein wapas — zindagi mein ek hi baar (pehredaar doc)
async function wapasDo(itemId, kaaran) {
    const itemRef = firestore.collection(ITEMS).doc(itemId);
    const pRef = firestore.collection('wallet').doc(`payout_wapas_${itemId}`);
    const kya = await firestore.runTransaction(async (t) => {
        const [x, p] = await Promise.all([t.get(itemRef), t.get(pRef)]);
        if (!x.exists) return 'item-nahi';
        const item = x.data();
        if (p.exists || item.status === 'wapas') return 'pehle-ho-chuka';
        if (!['kata', 'bheja', 'processed', 'atka'].includes(item.status)) return 'kata-hi-nahi';
        const ab = Timestamp.now();
        t.update(firestore.collection('users').doc(item.uid), { wallet_amount: FieldValue.increment(item.rakam) });
        t.set(pRef, {
            id: `payout_wapas_${itemId}`, user_id: item.uid, amount: item.rakam, isTopUp: true,
            payment_status: 'success', payment_method: 'wallet',
            transactionUser: item.role === 'driver' ? 'driver' : 'vendor',
            note: 'Bank payout nahi hua — paisa wallet mein wapas', payout_request_id: itemId, date: ab,
        });
        t.set(requestRef(item), { paymentStatus: 'Failed', adminNote: String(kaaran).slice(0, 300) }, { merge: true });
        t.update(itemRef, { status: 'wapas', wapasKaaran: String(kaaran).slice(0, 300), wapasAt: ab, updatedAt: ab });
        return 'wapas';
    });
    if (kya === 'wapas') {
        const item = (await itemRef.get()).data();
        await khabarBhejo(`❌ Payout fail — ₹${item.rakam} ${item.naam} ke wallet mein wapas\nWajah: ${kaaran}`);
    }
    return kya;
}

// ============================================================================
//  6. WEBHOOK (Cashfree Payouts V2)
//  Signature jaanch ke baad bhi webhook ki body par bharosa NAHI — transfer_id
//  se Cashfree se khud poochh kar wahi lagate hain. Isliye purana / ulta-pulta
//  / dohra event kuch bigaad nahi sakta, aur dedup ki zaroorat nahi.
//  Jawab hamesha 200 (Cashfree 5 fail par webhook band kar deta hai) — kuch
//  chhoota to pehredaar pakad lega.
// ============================================================================
exports.cashfreePayoutWebhook = functions.region(REGION).https.onRequest(async (req, res) => {
    if (req.method !== 'POST') { res.status(405).send('POST'); return; }
    const c = cfConfig();
    if (!L.cfSignatureSahi(req.rawBody, req.get('x-webhook-timestamp'), req.get('x-webhook-signature'), c.secret)) {
        console.error('[autoPayout] webhook: signature galat — phenka');
        res.status(400).send('bad signature');
        return;
    }
    try {
        const ev = req.body || {};
        const type = String(ev.type || '');
        const data = ev.data || {};
        if (type.startsWith('TRANSFER_') && data.transfer_id) {
            const tid = String(data.transfer_id);
            const q = await firestore.collection(ITEMS).where('transferId', '==', tid).limit(1).get();
            if (q.empty) {
                console.error(`[autoPayout] webhook: transfer ${tid} ka item nahi mila (${type})`);
            } else {
                const tr = await transferDhoondho(tid);
                if (tr && tr !== 'pata-nahi') await statusLagao(q.docs[0].id, tr);
                else console.error(`[autoPayout] webhook: ${tid} ka status nahi mila — pehredaar dekhega`);
            }
        } else if (type === 'LOW_BALANCE_ALERT') {
            await khabarBhejo(`⚠️ Cashfree payout khaate mein paisa kam: ₹${data.current_balance}. Payout fail honge — paisa daalein.`);
        } else {
            console.log(`[autoPayout] webhook: ${type} — kuch nahi karna`);
        }
    } catch (e) {
        console.error('[autoPayout] webhook galti:', e.message);
    }
    res.status(200).send('ok');
});

// ============================================================================
//  7. PEHREDAAR (har 15 min) — atke item, aur webhook na aaye to khud poochho
// ============================================================================
async function pehredaar() {
    const c = cfConfig();
    if (!c.theek) return;
    if (!(await cfJudaHai())) { console.error('[autoPayout] pehredaar: Cashfree se baat nahi ho rahi'); return; }
    const ab = Date.now();

    // 'manzoor' — manzoor ho chuke par bheje nahi gaye (beech mein band kiya
    // tha, Cashfree juda nahi tha, ya function ka samay khatam ho gaya).
    const s = await settingsPadho();
    if (s.chalu) {
        const manzoor = await firestore.collection(ITEMS).where('status', '==', 'manzoor').limit(30).get();
        for (const d of manzoor.docs) {
            const it = d.data();
            const kab = (it.manzoorAt || it.createdAt);
            if (kab && kab.toMillis && ab - kab.toMillis() < 10 * 60 * 1000) continue;
            try { await itemBhejo(d.id); } catch (e) { console.error(`[autoPayout] ${d.id}: ${e.message}`); }
        }
    }

    // 'kata' — paisa kata, Cashfree tak pahuncha ya nahi pata nahi → GET, phir dobara
    const kata = await firestore.collection(ITEMS).where('status', '==', 'kata').limit(50).get();
    for (const d of kata.docs) {
        const it = d.data();
        const kab = it.kataAt && it.kataAt.toMillis ? it.kataAt.toMillis() : 0;
        if (ab - kab < 5 * 60 * 1000) continue;
        try {
            if (L.ank(it.koshish) >= 12) await atkaKaro(d.id, it, `12 baar koshish, jawab nahi (${it.galti || '-'})`);
            else await cashfreeKoBhejo(d.id);
        } catch (e) { console.error(`[autoPayout] ${d.id}: ${e.message}`); }
    }

    // 'bheja' — nateeja nahi aaya to khud poochho
    const bheja = await firestore.collection(ITEMS).where('status', '==', 'bheja').limit(100).get();
    for (const d of bheja.docs) {
        const it = d.data();
        if (!it.transferId) continue;
        try {
            const tr = await transferDhoondho(it.transferId);
            if (tr && tr !== 'pata-nahi') await statusLagao(d.id, tr);
        } catch (e) { console.error(`[autoPayout] ${d.id}: ${e.message}`); }
    }
}

exports.autoPayoutPehredaar = functions.region(REGION)
    .runWith({ timeoutSeconds: 300 })
    .pubsub.schedule('every 15 minutes')
    .onRun(async () => {
        try { await pehredaar(); } catch (e) { console.error('[autoPayout] pehredaar:', e.message); }
        return null;
    });

// ============================================================================
//  8. ATKA ITEM PAR ADMIN KA FAISLA (panel: adminFaisla = 'wapas' | 'paid')
//  'wapas' se pehle bhi Cashfree se poochhte hain — wahan transfer mila (aur
//  fail nahi hua) to wapas karne se MANA, kyunki paisa ja chuka hai.
// ============================================================================
exports.autoPayoutAtkaFaisla = functions.region(REGION).firestore
    .document(`${ITEMS}/{id}`)
    .onUpdate(async (change, context) => {
        const pehle = change.before.data() || {};
        const ab = change.after.data() || {};
        if (!ab.adminFaisla || pehle.adminFaisla === ab.adminFaisla || ab.status !== 'atka') return null;
        const id = context.params.id;
        const ref = change.after.ref;
        let mila = ab.transferId ? await transferDhoondho(ab.transferId) : null;
        if (mila && mila !== 'pata-nahi' && L.dohraJawab(mila.status, mila.status_code)) mila = 'pata-nahi';

        if (ab.adminFaisla === 'wapas') {
            if (mila === 'pata-nahi') {
                await ref.update({ adminFaislaNateeja: 'Cashfree se pakka nahi ho paya — thodi der baad dobara dabayein', adminFaisla: null });
                return null;
            }
            if (mila && L.statusKaKaam(mila.status, mila.status_code) !== 'wapas') {
                await badloAgar(ref, ['atka'], { status: 'bheja', payoutId: mila.cf_transfer_id ? String(mila.cf_transfer_id) : null, gwStatus: mila.status, adminFaislaNateeja: `Wapas NAHI kiya: Cashfree mein transfer ${mila.cf_transfer_id || ab.transferId} (${mila.status}) mila`, adminFaisla: null });
                await statusLagao(id, mila);
                return null;
            }
            await wapasDo(id, `Admin ne wapas kiya${mila ? ' (Cashfree: ' + mila.status + ')' : ' (Cashfree mein transfer nahi mila)'}`);
            await ref.update({ adminFaislaNateeja: 'Wallet mein wapas' });
            return null;
        }
        if (ab.adminFaisla === 'paid') {
            const asli = mila && mila !== 'pata-nahi' ? mila : null;
            await firestore.runTransaction(async (t) => {
                const x = await t.get(ref);
                if ((x.data() || {}).status !== 'atka') return;
                const utr = (asli && asli.transfer_utr) || ab.adminUtr || null;
                t.update(ref, { status: 'processed', utr, payoutId: asli && asli.cf_transfer_id ? String(asli.cf_transfer_id) : null, processedAt: Timestamp.now(), adminFaislaNateeja: 'Admin ne Paid maana', updatedAt: Timestamp.now() });
                t.set(requestRef(ab), { paymentStatus: 'Success', utr, adminNote: 'Admin ne Paid maana' }, { merge: true });
            });
        }
        return null;
    });

async function dinKaHisaabLikho(din) {
    const q = await firestore.collection(ITEMS).where('din', '==', din).get();
    const ginti = {};
    let gaya = 0;
    q.forEach((d) => {
        const it = d.data();
        ginti[it.status] = (ginti[it.status] || 0) + 1;
        if (['kata', 'bheja', 'processed'].includes(it.status)) gaya += it.rakam;
    });
    await firestore.collection(DIN).doc(din).set({ ginti, gayaYaJaRaha: gaya, hisaabAt: Timestamp.now() }, { merge: true });
}

// Tests ke liye
exports._test = { raatKaKaam, listBanao, kaato, cashfreeKoBhejo, itemBhejo, statusLagao, wapasDo, pehredaar, dinBhejo, transferDhoondho, cfJudaHai, _setHttp, cfConfig };
