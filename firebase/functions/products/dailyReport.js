// ============================================================================
//  ROZ KI REPORT — Sachin ko subah 8 baje ek WhatsApp (26 Aug 2026)
// ----------------------------------------------------------------------------
//  KYUN CHAHIYE
//
//  Auto-pilot ka poora matlab ye hai ki aapko kuch DEKHNA na pade. Par bina
//  dekhe chalane ka ek hi surakshit tarika hai — roz ek chhoti si report jo
//  KHUD aapke paas aaye.
//
//  Isliye ye function roz subah 8 baje (IST) kal ka poora hisaab nikaalta hai,
//  Claude se uska 5 line ka saar likhwata hai, aur WhatsApp par bhej deta hai.
//
//  Report mein wahi cheezein hain jinse faisla badalta hai:
//    - kitne order, kitna paisa
//    - kitne cancel/reject hue aur kyun
//    - kaun si dukaan dheemi pad rahi hai (accept karne ka waqt)
//    - kitni delivery late hui
//    - auto-pilot ne kal kya-kya kiya (kitne nudge, kitne cancel)
//    - kis order par insaan ki nazar chahiye
//
// ----------------------------------------------------------------------------
//  AANKDA KAHAN SE AATA HAI — sab pehle se maujood hai, naya kuch nahi
//
//    restaurant_orders   order, rakam, status
//    order_timings       dukaan ne kitni der mein accept kiya (orderTimings.js)
//    wallet              `refund_<orderId>` wali row = asli refund (refund.js)
//    auto_decisions      auto-pilot ne kya kiya (autoChase.js)
//    order_chase         `dhyaanDo: true` = yahan insaan ki nazar chahiye
//
// ----------------------------------------------------------------------------
//  REPORT KABHI KHOTI NAHI
//
//  WhatsApp fail ho jaye (window band, template approve na ho, token khatam)
//  to bhi poora hisaab `daily_reports/<date>` mein likha jaata hai. Yaani
//  report banti hamesha hai — bas pahunchne ka raasta badal sakta hai.
//
// ----------------------------------------------------------------------------
//  .env
//
//    SACHIN_WHATSAPP        kis number par report jaaye (91XXXXXXXXXX)
//                           na ho to WHATSAPP_TEST_NUMBERS ka pehla number
//    DAILY_REPORT_TEMPLATE  (optional) approve hua template ka naam.
//                           Khaali ho to saada text jaata hai — wo sirf tab
//                           pahunchta hai jab aapne pichhle 24 ghante mein
//                           bot ko kuch likha ho (WhatsApp ka niyam hai).
//    REPORT_MODEL           (optional) default `claude-sonnet-5`
//    DAILY_REPORT_OFF       "1" karne par report band
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const whatsapp = require('./whatsapp');   // wa.bhejo, wa.templateBhejo

const REGION = 'asia-south1';

// Report ke liye Sonnet — yahan sirf ginti ka saar likhwana hai, bahut
// gehri soch ki zaroorat nahi. (Kharche ka hisaab AUTO-PILOT-PLAN.md mein.)
const MODEL = process.env.REPORT_MODEL || 'claude-sonnet-5';

// ---------------------------------------------------------------------------
//  ⚠️ HAIKU DO PARAMETER NAHI MAANTA — wahi jaal jo whatsapp.js mein hai
//
//  `output_config: { effort }` aur `fallbacks` Haiku par 400 dete hain. Kisi
//  din koi REPORT_MODEL=claude-haiku-4-5 kar dega (sasta karne ke liye), aur
//  bina is pehre ke us din report banna hi band ho jaati — chup-chaap.
// ---------------------------------------------------------------------------
const NAYE_PARAMETER_CHALTE_HAIN = !/haiku/i.test(MODEL);

// Delivery itni der mein na ho to "late" ginte hain
const LATE_MINUTE = 45;

// Dukaan ka accept itne second se zyada le to "dheemi"
const DHEEMI_SECOND = 300;

function claudeClient() {
    const pkg = require('@anthropic-ai/sdk');
    const Anthropic = pkg.Anthropic || pkg.default || pkg;
    return new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });
}

/** Timestamp -> milliseconds (jo bhi roop mein pada ho) */
function ms(t) {
    if (!t) return null;
    try {
        if (typeof t.toMillis === 'function') return t.toMillis();
        if (typeof t.toDate === 'function') return t.toDate().getTime();
        if (t._seconds != null) return t._seconds * 1000;
        if (t instanceof Date) return t.getTime();
    } catch (e) { /* purane data mein kuch bhi ho sakta hai */ }
    return null;
}

// ---------------------------------------------------------------------------
//  IST ka din — UTC mein nahi. "Kal" ka matlab Bharat ka kal hona chahiye,
//  Greenwich ka nahi, warna raat 11 baje ke order galat din mein ginenge.
// ---------------------------------------------------------------------------
const IST_SHIFT = 5.5 * 60 * 60 * 1000;

function istDinKiSeema(kitneDinPehle) {
    const abIst = new Date(Date.now() + IST_SHIFT);
    const y = abIst.getUTCFullYear();
    const m = abIst.getUTCMonth();
    const d = abIst.getUTCDate() - (kitneDinPehle || 0);

    const dinShuruIst = Date.UTC(y, m, d);          // us din ki 00:00 IST
    return {
        tareekh: new Date(dinShuruIst).toISOString().slice(0, 10),
        shuru: dinShuruIst - IST_SHIFT,             // asli (UTC) milliseconds
        khatam: dinShuruIst - IST_SHIFT + 24 * 60 * 60 * 1000,
    };
}

function samay(sec) {
    if (sec == null) return '-';
    if (sec < 60) return `${Math.round(sec)}s`;
    return `${Math.floor(sec / 60)}m ${Math.round(sec % 60)}s`;
}

// ===========================================================================
//  AANKDA JAMA KARO
// ===========================================================================
async function aankdaJamaKaro(din) {
    const shuru = admin.firestore.Timestamp.fromMillis(din.shuru);
    const khatam = admin.firestore.Timestamp.fromMillis(din.khatam);

    // ---- 1. Kal ke order ----
    // Ek hi field par filter — index apne aap ban jaata hai.
    const orderSnap = await firestore.collection('restaurant_orders')
        .where('createdAt', '>=', shuru)
        .where('createdAt', '<', khatam)
        .get();

    const ginti = {
        kul: 0, completed: 0, cancelled: 0, rejected: 0, chal_rahe: 0,
        autoCancel: 0, takeAway: 0,
    };
    let gmv = 0;
    const grahak = new Set();
    const dukaanWar = {};   // vendorID -> { naam, kul, cancel, reject }
    let late = 0;

    for (const doc of orderSnap.docs) {
        const o = doc.data();
        ginti.kul++;

        const status = String(o.status || '');
        if (status === 'Order Completed') ginti.completed++;
        else if (status === 'Order Cancelled') ginti.cancelled++;
        else if (status === 'Order Rejected') ginti.rejected++;
        else ginti.chal_rahe++;

        if (o.autoCancelBy === 'auto-pilot') ginti.autoCancel++;
        if (o.takeAway === true) ginti.takeAway++;

        // Paisa sirf us order ka jo poora hua — cancel/reject ka paisa gina
        // jaye to GMV jhoothi badi dikhegi.
        if (status === 'Order Completed') {
            const r = Number(o.totalAmount);
            if (isFinite(r)) gmv += r;
        }

        if (o.authorID) grahak.add(String(o.authorID));

        const vid = String(o.vendorID || (o.vendor && o.vendor.id) || 'anjaan');
        if (!dukaanWar[vid]) {
            dukaanWar[vid] = {
                naam: (o.vendor && o.vendor.title) || vid,
                kul: 0, cancel: 0, reject: 0, acceptSec: [],
            };
        }
        dukaanWar[vid].kul++;
        if (status === 'Order Cancelled') dukaanWar[vid].cancel++;
        if (status === 'Order Rejected') dukaanWar[vid].reject++;
    }

    // ---- 2. Dukaan ne kitni der mein accept kiya (order_timings se) ----
    let acceptKulSec = 0, acceptKitne = 0, acceptHiNahi = 0;
    try {
        const tSnap = await firestore.collection('order_timings')
            .where('createdAt', '>=', shuru)
            .where('createdAt', '<', khatam)
            .get();

        for (const doc of tSnap.docs) {
            const t = doc.data();
            const bana = ms(t.createdAt);
            const accept = ms(t.acceptedAt);
            const poora = ms(t.completedAt);

            if (bana && accept) {
                const sec = (accept - bana) / 1000;
                if (sec >= 0 && sec < 3600) {      // 1 ghante se upar = kuch aur gadbad
                    acceptKulSec += sec;
                    acceptKitne++;
                    const vid = String(t.vendorID || 'anjaan');
                    if (dukaanWar[vid]) dukaanWar[vid].acceptSec.push(sec);
                }
            } else if (bana && !accept) {
                acceptHiNahi++;
            }

            if (bana && poora && (poora - bana) / 60000 > LATE_MINUTE) late++;
        }
    } catch (e) {
        console.error('[report] order_timings nahi padh paye:', e.message);
    }

    // ---- 3. Kal kitna refund gaya (wallet ki refund_ wali row hi sach hai) ----
    let refundRakam = 0, refundKitne = 0;
    try {
        const wSnap = await firestore.collection('wallet')
            .where('date', '>=', shuru)
            .where('date', '<', khatam)
            .get();

        for (const doc of wSnap.docs) {
            if (!doc.id.startsWith('refund_')) continue;
            const r = Number(doc.data().amount);
            if (isFinite(r)) { refundRakam += r; refundKitne++; }
        }
    } catch (e) {
        console.error('[report] wallet nahi padh paye:', e.message);
    }

    // ---- 4. Auto-pilot ne kal kya kiya ----
    const autoKaam = {};
    try {
        const aSnap = await firestore.collection('auto_decisions')
            .where('kab', '>=', shuru)
            .where('kab', '<', khatam)
            .get();
        for (const doc of aSnap.docs) {
            const k = String(doc.data().kaam || 'anjaan');
            autoKaam[k] = (autoKaam[k] || 0) + 1;
        }
    } catch (e) {
        console.error('[report] auto_decisions nahi padh paye:', e.message);
    }

    // ---- 5. Kis par insaan ki nazar chahiye ----
    let dhyaanDo = [];
    try {
        const dSnap = await firestore.collection('order_chase')
            .where('dhyaanDo', '==', true)
            .limit(20)
            .get();
        dhyaanDo = dSnap.docs.map(d => d.id);
    } catch (e) {
        console.error('[report] order_chase nahi padh paye:', e.message);
    }

    // ---- 6. Dheemi dukaan ki list ----
    const dheemiDukaan = Object.keys(dukaanWar).map(vid => {
        const d = dukaanWar[vid];
        const avg = d.acceptSec.length
            ? d.acceptSec.reduce((a, b) => a + b, 0) / d.acceptSec.length
            : null;
        return { naam: d.naam, kul: d.kul, cancel: d.cancel, reject: d.reject, avgAcceptSec: avg };
    }).filter(d => (d.avgAcceptSec != null && d.avgAcceptSec > DHEEMI_SECOND) || d.cancel > 0 || d.reject > 0)
      .sort((a, b) => (b.cancel + b.reject) - (a.cancel + a.reject))
      .slice(0, 5);

    return {
        tareekh: din.tareekh,
        ginti: ginti,
        gmv: Math.round(gmv),
        alagGrahak: grahak.size,
        avgAcceptSec: acceptKitne ? Math.round(acceptKulSec / acceptKitne) : null,
        acceptHiNahi: acceptHiNahi,
        lateDelivery: late,
        refundRakam: Math.round(refundRakam),
        refundKitne: refundKitne,
        autoKaam: autoKaam,
        dhyaanDo: dhyaanDo,
        dheemiDukaan: dheemiDukaan,
    };
}

// ===========================================================================
//  BINA AI KE REPORT — AI fail ho jaye to bhi report jaani chahiye
// ===========================================================================
function saadiReport(a) {
    const g = a.ginti;
    const lines = [
        `📊 ${a.tareekh}`,
        `${g.kul} order · ₹${a.gmv} · ${a.alagGrahak} grahak`,
        `${g.completed} poore · ${g.cancelled} cancel · ${g.rejected} reject · ${g.chal_rahe} chal rahe`,
        `Dukaan ka accept: ${samay(a.avgAcceptSec)}${a.acceptHiNahi ? ` · ${a.acceptHiNahi} accept hi nahi hue` : ''}`,
        `${a.lateDelivery} late (${LATE_MINUTE} min se upar) · refund ₹${a.refundRakam} (${a.refundKitne})`,
    ];

    const autoKul = Object.values(a.autoKaam).reduce((x, y) => x + y, 0);
    if (autoKul) {
        lines.push(`Auto-pilot: ${Object.keys(a.autoKaam).map(k => `${k} ${a.autoKaam[k]}`).join(' · ')}`);
    }

    if (a.dheemiDukaan.length) {
        lines.push('Dhyaan dene layak dukaan:');
        a.dheemiDukaan.forEach(d => {
            lines.push(`  • ${d.naam} — ${d.kul} order, accept ${samay(d.avgAcceptSec)}${d.cancel ? `, ${d.cancel} cancel` : ''}${d.reject ? `, ${d.reject} reject` : ''}`);
        });
    }

    if (a.dhyaanDo.length) {
        lines.push(`🔴 ${a.dhyaanDo.length} order par nazar chahiye: ${a.dhyaanDo.slice(0, 5).map(x => '#' + x.slice(-6)).join(', ')}`);
    }

    return lines.join('\n');
}

// ===========================================================================
//  CLAUDE SE SAAR — ginti ko insaan ki bhasha mein
// ===========================================================================
async function claudeSeSaar(a) {
    if (!process.env.ANTHROPIC_API_KEY) return null;

    const system = [
        'Tum Pawanveg (khaana delivery) ke maalik Sachin ke liye roz ki report likhte ho.',
        'Sachin Hindi (Roman lipi) mein padhte hain. WhatsApp par jaata hai.',
        '',
        'NIYAM:',
        '- 6 line se zyada mat likho.',
        '- Pehli line: kal ka ek line ka haal (order, paisa).',
        '- Uske baad SIRF wo baatein jo AAJ kuch karne layak hain.',
        '- Jo cheez theek chal rahi hai uspar line mat kharaab karo.',
        '- Aankde badha-chadha kar mat likho. Jo diya hai wahi likho.',
        '- Koi sujhav do to ek hi do, aur wo karne layak ho.',
        '- Bhasha saadi. Angrezi ke bade shabd nahi.',
    ].join('\n');

    const body = {
        model: MODEL,
        max_tokens: 700,
        system: system,
        messages: [{
            role: 'user',
            content: 'Kal ka poora aankda (JSON). Iska saar likho:\n\n' + JSON.stringify(a, null, 1),
        }],
    };

    // ⚠️ Haiku par ye 400 deta hai — upar wala pehra dekho
    if (NAYE_PARAMETER_CHALTE_HAIN) {
        body.output_config = { effort: 'low' };
    }

    try {
        const res = await claudeClient().messages.create(body);
        const text = (res.content || [])
            .filter(b => b.type === 'text')
            .map(b => b.text)
            .join('\n')
            .trim();
        return text || null;
    } catch (e) {
        console.error('[report] Claude fail:', e.message);
        return null;
    }
}

// ===========================================================================
//  BHEJNA
// ===========================================================================
function kiskoBhejein() {
    const seedha = String(process.env.SACHIN_WHATSAPP || '').replace(/\D/g, '');
    if (seedha.length >= 10) return '91' + seedha.slice(-10);

    const test = String(process.env.WHATSAPP_TEST_NUMBERS || '').split(',')[0] || '';
    const ank = test.replace(/\D/g, '');
    return ank.length >= 10 ? '91' + ank.slice(-10) : null;
}

async function reportBhejo(text, a) {
    const kisko = kiskoBhejein();
    if (!kisko) {
        console.log('[report] SACHIN_WHATSAPP set nahi hai — report sirf Firestore mein hai');
        return false;
    }

    const tpl = process.env.DAILY_REPORT_TEMPLATE;
    if (tpl) {
        // Template ka raasta — 24 ghante ki window ki zaroorat nahi
        return await whatsapp.wa.templateBhejo(kisko, tpl, [
            String(a.ginti.kul), String(a.gmv), text.slice(0, 800),
        ]);
    }

    // Saada text — sirf tab pahunchta hai jab pichhle 24 ghante mein aapne
    // bot ko kuch likha ho. Isliye upar ka template raasta behtar hai.
    return await whatsapp.wa.bhejo(kisko, text);
}

// ===========================================================================
//  ROZ SUBAH 8 BAJE (IST)
// ===========================================================================
exports.dailyReport = functions
    .region(REGION)
    .runWith({ timeoutSeconds: 300, memory: '512MB' })
    .pubsub
    .schedule('0 8 * * *')
    .timeZone('Asia/Kolkata')
    .onRun(async () => {
        if (process.env.DAILY_REPORT_OFF === '1') {
            console.log('[report] DAILY_REPORT_OFF=1 — band hai');
            return null;
        }

        const din = istDinKiSeema(1);   // kal
        console.log(`[report] ${din.tareekh} ka hisaab bana rahe hain`);

        let a;
        try {
            a = await aankdaJamaKaro(din);
        } catch (e) {
            console.error('[report] aankda jama nahi kar paye:', e.message);
            return null;
        }

        const saada = saadiReport(a);
        const saar = await claudeSeSaar(a);

        // Claude fail ho to bhi report jaani chahiye — isliye saada wala backup
        const text = saar ? `${saar}\n\n— — —\n${saada}` : saada;

        // Pehle likho, phir bhejo. Bhejna fail ho jaye to bhi hisaab bacha rahe.
        try {
            await firestore.collection('daily_reports').doc(din.tareekh).set({
                tareekh: din.tareekh,
                aankda: a,
                saar: saar || null,
                text: text,
                model: saar ? MODEL : null,
                banaKab: admin.firestore.Timestamp.now(),
            });
        } catch (e) {
            console.error('[report] Firestore mein nahi likh paye:', e.message);
        }

        const gaya = await reportBhejo(text, a);
        console.log(`[report] ${din.tareekh}: ${gaya ? 'bhej diya' : 'NAHI bheja (daily_reports mein padi hai)'}`);

        return null;
    });

// ===========================================================================
//  Sirf jaanch ke liye
// ===========================================================================
exports._jaanch = { aankdaJamaKaro, saadiReport, claudeSeSaar, istDinKiSeema, kiskoBhejein, samay };
