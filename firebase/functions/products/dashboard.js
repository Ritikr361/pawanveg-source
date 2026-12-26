// ============================================================================
//  LIVE DASHBOARD — ek page jahan sab dikhta hai (26 Aug 2026)
// ----------------------------------------------------------------------------
//  Sachin ka sawaal: *"koi dashboard bana kar do jahan live dikhe."*
//
//  `tools/dekho-whatsapp.js` computer par chalta hai. Par jaanch ke liye
//  computer kholna padta hai, aur Sachin ka zyada waqt phone par jaata hai.
//  Isliye ye ek page — kisi bhi phone ke browser mein khul jaata hai aur har
//  30 second mein khud taaza ho jaata hai.
//
// ----------------------------------------------------------------------------
//  🔴 TAALA — is page par grahak ke NAAM AUR NUMBER dikhte hain
//
//  Cloud Function ka URL public hota hai. Bina taale ke koi bhi ise khol kar
//  Pawanveg ke saare grahak, unke number aur unki baat-cheet padh leta.
//
//  Isliye `.env` mein `DASHBOARD_KEY` chahiye, aur URL mein `?k=<wahi>`.
//  Key set hi na ho to page khulta hi nahi — "band hai" keh kar lautta hai.
//  (Ye Firebase login se kamzor hai, par ek link phone par kholne ke liye
//   theek hai. Key kabhi WhatsApp/screenshot mein baahar mat jaane dena.)
//
// ----------------------------------------------------------------------------
//  KHARCHA
//
//  Har baar page khulne par ~7 chhoti query chalti hain. 30 second wale
//  refresh par ek aadmi ke liye din bhar mein ~2,800 page = ~20,000 read.
//  Firestore ka daam ₹0.03 per 1,000 read hai, yaani **₹0.60 per din**.
//  Tab khula chhod dena mehnga nahi hai, par bina zaroorat 10 tab mat kholo.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const REGION = 'asia-south1';
const IST = 5.5 * 60 * 60 * 1000;

// Itne ghante se purana order "atka hua" nahi ginte — wo mara hua data hai
// (asli project mein aise 95+ order pade hain, `autoChase.js` dekho)
const PURANA_GHANTE = 24;

const LATE_MINUTE = 45;

function ms(t) {
    if (!t) return null;
    try {
        if (typeof t.toMillis === 'function') return t.toMillis();
        if (t._seconds != null) return t._seconds * 1000;
    } catch (e) { /* purana data */ }
    return null;
}

function aajShuru() {
    const ist = new Date(Date.now() + IST);
    return Date.UTC(ist.getUTCFullYear(), ist.getUTCMonth(), ist.getUTCDate()) - IST;
}

function ghadi(t) {
    const m = ms(t);
    if (!m) return '—';
    return new Date(m + IST).toISOString().slice(11, 16);
}

function kabSe(t) {
    const m = ms(t);
    if (!m) return '';
    const min = Math.round((Date.now() - m) / 60000);
    if (min < 60) return `${min} min`;
    if (min < 1440) return `${Math.round(min / 60)} ghante`;
    return `${Math.round(min / 1440)} din`;
}

/** HTML mein daalne se pehle — warna kisi ke naam mein `<` ho to page toot jaye */
function safe(s) {
    return String(s == null ? '' : s)
        .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
        .replace(/"/g, '&quot;');
}

function das(n) { return String(n || '').replace(/\D/g, '').slice(-10); }

// ===========================================================================
//  AANKDA JAMA KARO
// ===========================================================================
async function aankda() {
    const shuru = admin.firestore.Timestamp.fromMillis(aajShuru());
    const puranaSe = admin.firestore.Timestamp.fromMillis(Date.now() - PURANA_GHANTE * 3600 * 1000);

    const [orderSnap, chaseSnap, bhejeSnap, ticketSnap, chatSnap] = await Promise.all([
        firestore.collection('restaurant_orders').where('createdAt', '>=', shuru).get(),
        firestore.collection('auto_decisions').where('kab', '>=', shuru).get(),
        firestore.collection('whatsapp_bheje').where('kab', '>=', shuru).get(),
        firestore.collection('support_tickets').where('status', '==', 'khula').limit(30).get(),
        firestore.collection('whatsapp_chats').orderBy('aakhri_baat', 'desc').limit(15).get(),
    ]);

    // ---- Aaj ke order ----
    const g = { kul: 0, poore: 0, cancel: 0, reject: 0, chal: 0 };
    let gmv = 0;
    const grahak = new Set();
    for (const d of orderSnap.docs) {
        const o = d.data();
        g.kul++;
        const s = String(o.status || '');
        if (s === 'Order Completed') { g.poore++; const r = Number(o.totalAmount); if (isFinite(r)) gmv += r; }
        else if (s === 'Order Cancelled') g.cancel++;
        else if (s === 'Order Rejected') g.reject++;
        else g.chal++;
        if (o.authorID) grahak.add(String(o.authorID));
    }

    // ---- Abhi atke hue order (sirf 24 ghante ke andar wale) ----
    const atke = [];
    for (const status of ['Order Placed', 'Order Accepted', 'Driver Pending']) {
        const s = await firestore.collection('restaurant_orders')
            .where('status', '==', status)
            .orderBy('createdAt', 'desc')
            .limit(25)
            .get();
        for (const d of s.docs) {
            const o = d.data();
            const bana = ms(o.createdAt);
            if (!bana || bana < ms(puranaSe)) break;   // naye se purane kram mein hai
            atke.push({
                id: d.id,
                status: status,
                dukaan: (o.vendor && o.vendor.title) || '',
                grahak: `${(o.author && o.author.firstName) || ''}`.trim(),
                rakam: o.totalAmount,
                minute: Math.round((Date.now() - bana) / 60000),
            });
        }
    }
    atke.sort((a, b) => b.minute - a.minute);

    // ---- Auto-pilot ----
    const autoKaam = {};
    const autoAakhri = [];
    for (const d of chaseSnap.docs) {
        const a = d.data();
        const k = String(a.kaam || '?');
        autoKaam[k] = (autoKaam[k] || 0) + 1;
        autoAakhri.push(a);
    }
    autoAakhri.sort((a, b) => (ms(b.kab) || 0) - (ms(a.kab) || 0));

    // ---- WhatsApp ----
    const bheje = bhejeSnap.docs.map(d => d.data())
        .sort((a, b) => (ms(b.kab) || 0) - (ms(a.kab) || 0));
    const bhejeFail = bheje.filter(b => !b.gaya).length;
    const bhejeKis = {};
    bheje.forEach(b => { bhejeKis[b.template] = (bhejeKis[b.template] || 0) + 1; });

    // ---- Baat-cheet: har chat ka aakhri message ----
    const chats = [];
    for (const d of chatSnap.docs) {
        const c = d.data() || {};
        let aakhri = null;
        try {
            const m = await firestore.collection('whatsapp_chats').doc(d.id)
                .collection('msgs').orderBy('kab', 'desc').limit(1).get();
            if (!m.empty) aakhri = m.docs[0].data();
        } catch (e) { /* chhod do */ }
        chats.push({ number: d.id, kab: c.aakhri_baat, aakhri: aakhri });
    }

    // ---- Ticket ----
    const ticket = ticketSnap.docs.map(d => Object.assign({ id: d.id }, d.data()))
        .sort((a, b) => (ms(b.banaya) || 0) - (ms(a.banaya) || 0));

    // ---- Kal ki report ----
    let report = null;
    try {
        const kal = new Date(aajShuru() + IST - 86400000).toISOString().slice(0, 10);
        const r = await firestore.collection('daily_reports').doc(kal).get();
        if (r.exists) report = r.data();
    } catch (e) { /* chhod do */ }

    return {
        g, gmv: Math.round(gmv), grahak: grahak.size,
        atke, autoKaam, autoAakhri, bheje, bhejeFail, bhejeKis, chats, ticket, report,
    };
}

// ===========================================================================
//  PAGE
// ===========================================================================
function page(a) {
    const kaamKaNaam = {
        'dukaan-nudge-1': 'dukaan ko pehla',
        'dukaan-nudge-2': 'dukaan ko doosra',
        'auto-cancel': 'order cancel kiya',
        'cancel-roka': 'cancel roka (switch band)',
        'grahak-ko-bataya': 'grahak ko bataya',
        'driver-broadcast': 'sab driver bulaye',
        'driver-chetavni': 'grahak ko dobara',
        'shikayat-refund': 'shikayat par paisa wapas',
        'shikayat-bharpai': 'shikayat par bharpai',
    };

    const tile = (naam, val, rang) =>
        `<div class="t"><div class="tv" style="color:${rang || 'var(--fg)'}">${safe(val)}</div><div class="tn">${safe(naam)}</div></div>`;

    const atkeRows = a.atke.length
        ? a.atke.map(o => {
            const rang = o.minute >= 10 ? 'red' : (o.minute >= 5 ? 'amber' : '');
            const kya = o.status === 'Order Placed' ? 'dukaan ne accept nahi kiya' : 'driver ka intezaar';
            return `<tr class="${rang}"><td class="mono">${o.minute}m</td><td>${safe(o.dukaan)}</td>
                <td class="dim">${safe(kya)}</td><td class="mono dim">#${safe(o.id.slice(-6))}</td></tr>`;
        }).join('')
        : `<tr><td colspan="4" class="ok">✅ ek bhi order atka hua nahi hai</td></tr>`;

    const autoRows = Object.keys(a.autoKaam).length
        ? Object.keys(a.autoKaam).sort((x, y) => a.autoKaam[y] - a.autoKaam[x])
            .map(k => `<tr><td class="mono">${a.autoKaam[k]}x</td><td>${safe(kaamKaNaam[k] || k)}</td></tr>`).join('')
        : `<tr><td colspan="2" class="dim">aaj kuch nahi karna pada</td></tr>`;

    const bhejeRows = a.bheje.length
        ? a.bheje.slice(0, 15).map(b => `<tr class="${b.gaya ? '' : 'red'}">
            <td class="mono">${ghadi(b.kab)}</td>
            <td class="mono">…${safe(das(b.kisko).slice(-4))}</td>
            <td>${b.gaya ? '' : '🔴 '}${safe(b.template)}</td></tr>`).join('')
        : `<tr><td colspan="3" class="dim">aaj ek bhi message nahi gaya</td></tr>`;

    const chatRows = a.chats.length
        ? a.chats.map(c => {
            const m = c.aakhri;
            const kaun = m ? (m.role === 'user' ? 'grahak' : 'bot') : '';
            const text = m ? String(m.text || '').replace(/\s+/g, ' ').slice(0, 70) : '';
            return `<tr><td class="mono">…${safe(das(c.number).slice(-4))}</td>
                <td class="dim mono">${safe(kabSe(c.kab))}</td>
                <td><span class="dim">${safe(kaun)}:</span> ${safe(text)}</td></tr>`;
        }).join('')
        : `<tr><td colspan="3" class="dim">kisi ne kuch nahi likha</td></tr>`;

    const ticketRows = a.ticket.length
        ? a.ticket.slice(0, 10).map(t => `<tr class="amber">
            <td class="mono">${ghadi(t.banaya)}</td>
            <td>${safe(String(t.naam || das(t.wa_number).slice(-4)))}</td>
            <td>${safe(String(t.wajah || '').slice(0, 80))}</td></tr>`).join('')
        : `<tr><td colspan="3" class="ok">✅ koi khula ticket nahi</td></tr>`;

    const saar = a.report && a.report.saar
        ? `<div class="card"><h2>Kal ka saar</h2><pre class="saar">${safe(a.report.saar)}</pre></div>`
        : '';

    return `<!doctype html><html lang="hi"><head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="refresh" content="30">
<title>Pawanveg — live</title>
<style>
:root{--bg:#0f1115;--card:#181b22;--fg:#e8eaed;--dim:#8b93a1;--line:#262a33;
      --red:#ff5c5c;--amber:#ffb020;--green:#3ecf8e}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--fg);
     font:15px/1.5 -apple-system,BlinkMacSystemFont,"Segoe UI",Roboto,sans-serif;
     padding:12px;padding-bottom:40px}
h1{font-size:17px;margin:0 0 2px}
h2{font-size:13px;margin:0 0 10px;color:var(--dim);text-transform:uppercase;letter-spacing:.06em}
.top{display:flex;justify-content:space-between;align-items:baseline;margin-bottom:14px}
.top .when{font-size:12px;color:var(--dim)}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:14px;margin-bottom:12px}
.tiles{display:grid;grid-template-columns:repeat(auto-fit,minmax(88px,1fr));gap:10px}
.t{text-align:center}
.tv{font-size:22px;font-weight:600;line-height:1.2}
.tn{font-size:11px;color:var(--dim);margin-top:2px}
table{width:100%;border-collapse:collapse;font-size:14px}
td{padding:7px 6px;border-top:1px solid var(--line);vertical-align:top}
tr:first-child td{border-top:none}
.mono{font-family:ui-monospace,SFMono-Regular,Menlo,monospace;font-size:13px;white-space:nowrap}
.dim{color:var(--dim)}
.red td{color:var(--red)}
.amber td{color:var(--amber)}
.ok{color:var(--green)}
.saar{white-space:pre-wrap;font:inherit;margin:0;color:var(--fg)}
.foot{color:var(--dim);font-size:11px;text-align:center;margin-top:16px}
</style></head><body>

<div class="top">
  <h1>Pawanveg — live</h1>
  <div class="when">${ghadi(admin.firestore.Timestamp.now())} · har 30 sec</div>
</div>

<div class="card">
  <h2>Aaj</h2>
  <div class="tiles">
    ${tile('order', a.g.kul)}
    ${tile('paisa', '₹' + a.gmv)}
    ${tile('grahak', a.grahak)}
    ${tile('poore', a.g.poore, 'var(--green)')}
    ${tile('chal rahe', a.g.chal)}
    ${tile('cancel', a.g.cancel + a.g.reject, (a.g.cancel + a.g.reject) ? 'var(--red)' : null)}
  </div>
</div>

<div class="card">
  <h2>🔴 Abhi atke hue order</h2>
  <table>${atkeRows}</table>
</div>

<div class="card">
  <h2>🤖 Auto-pilot ne aaj kya kiya</h2>
  <table>${autoRows}</table>
</div>

<div class="card">
  <h2>📤 WhatsApp par bheje${a.bhejeFail ? ` · <span style="color:var(--red)">${a.bhejeFail} fail</span>` : ''}</h2>
  <table>${bhejeRows}</table>
</div>

<div class="card">
  <h2>💬 Baat-cheet</h2>
  <table>${chatRows}</table>
</div>

<div class="card">
  <h2>🎫 Khule ticket</h2>
  <table>${ticketRows}</table>
</div>

${saar}

<div class="foot">Ye page sirf padhta hai — yahan se kuch badla nahi ja sakta.</div>
</body></html>`;
}

// ===========================================================================
exports.dashboard = functions
    .region(REGION)
    .runWith({ timeoutSeconds: 60, memory: '512MB' })
    .https.onRequest(async (req, res) => {
        // ---- Taala ----
        const key = process.env.DASHBOARD_KEY;
        if (!key) {
            res.status(503).send('Dashboard band hai — .env mein DASHBOARD_KEY nahi hai.');
            return;
        }
        if (String(req.query.k || '') !== key) {
            // Kya galat hai wo mat batao — jo jaanta hai use pata hai
            res.status(404).send('Not found');
            return;
        }

        try {
            const a = await aankda();
            res.set('Cache-Control', 'no-store');
            res.status(200).send(page(a));
        } catch (e) {
            console.error('[dashboard] fail:', e.message);
            res.status(500).send('Dashboard nahi bana: ' + String(e.message));
        }
    });
