// Call Monitor panel — https://call.pavanveg.in/panel
// 14 Dec (Sachin): "kis se kya baat hui, kahan dikkat aayi" ek jagah dekhna.
// Sirf padhta hai: calls.jsonl, call-faisle.jsonl, inbound-calls.jsonl, phone-orders.jsonl, call-audio/, server.log
// Password: .env PANEL_PASS (cookie mein uska sha256; khaali ho to panel band)
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const D = __dirname;
const jsonl = (f) => {
  try {
    return fs.readFileSync(path.join(D, f), 'utf8').split('\n').filter(Boolean)
      .map((l) => { try { return JSON.parse(l); } catch { return null; } }).filter(Boolean);
  } catch { return []; }
};

// mu-law WAV -> 16-bit PCM WAV (Chrome/Safari mu-law WAV nahi bajate)
function muToPcmWav(buf) {
  const mu = buf.subarray(44);
  const out = Buffer.alloc(44 + mu.length * 2);
  for (let i = 0; i < mu.length; i++) {
    let u = ~mu[i] & 0xff;
    const sign = u & 0x80, exp = (u >> 4) & 7, man = u & 0x0f;
    let s = (((man << 3) + 0x84) << exp) - 0x84;
    out.writeInt16LE(sign ? -s : s, 44 + i * 2);
  }
  out.write('RIFF', 0); out.writeUInt32LE(36 + mu.length * 2, 4); out.write('WAVEfmt ', 8);
  out.writeUInt32LE(16, 16); out.writeUInt16LE(1, 20); out.writeUInt16LE(1, 22); out.writeUInt32LE(8000, 24);
  out.writeUInt32LE(16000, 28); out.writeUInt16LE(2, 32); out.writeUInt16LE(16, 34); out.write('data', 36);
  out.writeUInt32LE(mu.length * 2, 40);
  return out;
}

const FAISLA_EN = { accept: 'Accepted', reject: 'Rejected', callback: 'Call back later', item_khatam: 'On hold — confirm with customer', abhi_nahi: 'No decision', jawab_nahi: 'No answer' };

function dikkatein(c) {
  const d = [];
  if (c.type === 'store') {
    if (!c.uthi) d.push({ lvl: 'red', t: 'Phone not picked up' });
    if (c.faisla === 'callback') d.push({ lvl: 'amber', t: 'Store asked to call back — order not updated' });
    if (c.faisla === 'item_khatam') d.push({ lvl: 'amber', t: 'On hold (item unavailable or over 35 min) — call the customer, then call the shop back' });
    if (c.uthi && (!c.faisla || c.faisla === 'abhi_nahi' || c.faisla === 'jawab_nahi')) d.push({ lvl: 'red', t: 'Call ended without a decision' });
    if (/FAIL/i.test(c.orderPar || '')) d.push({ lvl: 'red', t: 'Could not update order: ' + c.orderPar });
    if (c.review && c.review.faisla_sahi === false) d.push({ lvl: 'red', t: `Review: decision looks wrong (should be ${c.review.sahi_faisla})` });
    if (c.sec > 75) d.push({ lvl: 'amber', t: `Long call (${c.sec}s)` });
  }
  if (c.type === 'customer' && c.bandKaro) d.push({ lvl: 'amber', t: 'Customer asked not to be called again' });
  if (c.type === 'customer' && c.sec > 150) d.push({ lvl: 'amber', t: `Long call (${c.sec}s)` });
  const khaali = (c.baat || []).filter((l) => /^(DUKAAN|GRAHAK):\s*$/.test(l) || /\(silence/.test(l)).length;
  if (khaali) d.push({ lvl: 'amber', t: `${khaali} empty / unheard reply` });
  const cut = (c.baat || []).filter((l) => /was cut off/.test(l)).length;
  if (cut) d.push({ lvl: 'gray', t: `Bot was interrupted ${cut}x` });
  for (const g of (c.review?.galti || [])) d.push({ lvl: 'gray', t: g });
  return d;
}

function sabCall() {
  const audio = (() => { try { return fs.readdirSync(path.join(D, 'call-audio')).sort(); } catch { return []; } })();
  const audioOf = (key) => audio.filter((f) => f.startsWith(key + '-'));
  const faisle = jsonl('call-faisle.jsonl');
  const used = new Set();
  const out = [];

  for (const c of jsonl('calls.jsonl')) {
    const t = Date.parse(c.kab);
    const i = faisle.findIndex((f, j) => !used.has(j) && String(f.orderId || '').startsWith(c.orderId || '~') && Math.abs(Date.parse(f.kab) - t) < 60000);
    const f = i >= 0 ? faisle[i] : {};
    if (i >= 0) used.add(i);
    out.push({
      type: 'store', key: c.key, kab: c.kab, naam: c.dukaan, to: f.callTo || '', orderId: f.orderId || c.orderId,
      uthi: true, sec: c.sec, faisla: c.faisla, minute: c.minute, wajah: f.wajah, orderPar: f.orderPar || 'test call (order not changed)',
      kharcha: c.kharcha, baat: c.baat, review: c.review, audio: audioOf(c.key),
    });
  }
  faisle.forEach((f, j) => {
    if (used.has(j)) return;
    out.push({
      type: 'store', kab: f.kab, naam: f.dukaan, to: f.callTo, orderId: f.orderId, uthi: (f.sec || 0) > 0,
      sec: f.sec || 0, faisla: f.faisla, minute: f.minute, wajah: f.wajah, orderPar: f.orderPar, baat: [], audio: [],
    });
  });
  const phoneOrders = jsonl('phone-orders.jsonl');
  for (const c of jsonl('inbound-calls.jsonl')) {
    const t = Date.parse(c.kab);
    const po = phoneOrders.filter((p) => Math.abs(Date.parse(p.kab) - t) < 5 * 60000 && p.phone === c.phone);
    out.push({
      type: 'customer', key: c.key, kab: c.kab, naam: c.naam || 'Customer', to: c.phone ? '…' + c.phone : '', sec: c.sec,
      ticket: c.ticket, kharcha: c.kharcha, baat: c.baat, audio: audioOf(c.key), bahar: c.bahar || null, dikkatGrahak: c.dikkat || null, dikkatKism: c.dikkatKism || null, bandKaro: !!c.bandKaro,
      uthi: (c.sec || 0) > 0,
      phoneOrder: po.map((p) => ({ dukaan: p.dukaan, kul: p.kul ?? (p.cart || []).reduce((s, x) => s + (x.kul || 0), 0), asli: p.asli, items: (p.cart || []).map((x) => `${x.ginti}× ${x.naam}${x.vikalp ? ' (' + x.vikalp + ')' : ''}`) })),
    });
  }
  for (const c of out) { c.dikkat = dikkatein(c); c.faislaEn = FAISLA_EN[c.faisla] || c.faisla || ''; }
  return out.sort((a, b) => Date.parse(b.kab) - Date.parse(a.kab));
}

function logDikkat() {
  try {
    const st = fs.statSync(path.join(D, 'server.log'));
    const fd = fs.openSync(path.join(D, 'server.log'), 'r');
    const n = Math.min(st.size, 400000), b = Buffer.alloc(n);
    fs.readSync(fd, b, 0, n, st.size - n); fs.closeSync(fd);
    return b.toString('utf8').split('\n')
      .filter((l) => /🔴|fail|error|Error|jawab nahi|NO_ANSWER|busy|hadd/i.test(l) && !/^\s*at /.test(l))
      .slice(-60).reverse();
  } catch { return []; }
}

module.exports = function ({ ENV, FS, VB, vbHead, GP = () => null, SUDHAR = null }) {
  const PASS = ENV.PANEL_PASS || '';
  const TOKEN = PASS ? crypto.createHash('sha256').update('pv-panel:' + PASS).digest('hex') : '';
  const authed = (rq) => !!TOKEN && (rq.headers.cookie || '').split(/;\s*/).includes('pvp=' + TOKEN);
  let bal = { at: 0, v: null };
  async function balance() {
    if (Date.now() - bal.at < 60000) return bal.v;
    bal.at = Date.now();
    try {
      const r = await fetch(`https://api.vobiz.ai/api/v1/Account/${VB.id}/balance`, { headers: vbHead() });
      const j = await r.json();
      bal.v = j.balances?.[0]?.available_balance ?? j.balance ?? j.cash_credits ?? j.available_balance ?? j.data?.balance ?? null;
    } catch { bal.v = null; }
    return bal.v;
  }

  return async function panel(rq, res, U) {
    if (!U.pathname.startsWith('/panel')) return false;
    if (!PASS) { res.writeHead(503, { 'Content-Type': 'text/plain' }); res.end('Panel is off (PANEL_PASS not set)'); return true; }

    if (U.pathname === '/panel/login' && rq.method === 'POST') {
      let b = ''; for await (const c of rq) b += c;
      const p = new URLSearchParams(b).get('p') || '';
      const ok = p.length === PASS.length && crypto.timingSafeEqual(Buffer.from(p), Buffer.from(PASS));
      if (!ok) await new Promise((r) => setTimeout(r, 1500));
      res.writeHead(302, ok
        ? { 'Set-Cookie': `pvp=${TOKEN}; Path=/panel; HttpOnly; Secure; SameSite=Lax; Max-Age=${60 * 60 * 24 * 60}`, Location: '/panel' }
        : { Location: '/panel?bad=1' });
      res.end(); return true;
    }
    if (!authed(rq)) {
      if (U.pathname !== '/panel') { res.writeHead(401); res.end(); return true; }
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      res.end(LOGIN(U.searchParams.has('bad'))); return true;
    }
    if (U.pathname === '/panel/logout') {
      res.writeHead(302, { 'Set-Cookie': 'pvp=; Path=/panel; Max-Age=0', Location: '/panel' }); res.end(); return true;
    }
    if (U.pathname === '/panel/undo' && rq.method === 'POST') {
      const id = U.searchParams.get('id') || '';
      const r = SUDHAR && /^[\w-]+$/.test(id) ? await SUDHAR.wapas(id, 'undo') : 'nahi';
      console.log('[panel] undo', id, '->', r);
      res.writeHead(200, { 'Content-Type': 'application/json' }); res.end(JSON.stringify({ r })); return true;
    }
    if (U.pathname === '/panel/data') {
      const calls = sabCall();
      const haal = FS.haal();
      // Grahak pehredaar ki "not picked up" call (calls.jsonl mein nahi aati) bhi dikhao
      for (const g of jsonl('grahak-pehredaar.jsonl').filter((x) => x.t === 'natija' && x.uthiNahi)) {
        calls.push({ type: 'customer', kab: g.kab, naam: 'Customer ' + g.phone, to: g.phone, sec: 0, uthi: false, bahar: { kaaran: 'left the app' }, baat: [], audio: [], dikkat: [{ lvl: 'amber', t: 'Follow-up call not picked up' }], faislaEn: '' });
      }
      calls.sort((a, b) => Date.parse(b.kab) - Date.parse(a.kab));
      let gp = null; try { gp = GP()?.haal() || null; } catch {}
      let sudhar = []; try { sudhar = SUDHAR ? await SUDHAR.list() : []; } catch {}
      const j = { calls, gp, sudhar, haal: { ...haal, orders: (haal.orders || []).slice(-30).reverse() }, log: logDikkat(), balance: await balance(), now: new Date().toISOString() };
      res.writeHead(200, { 'Content-Type': 'application/json; charset=utf-8', 'Cache-Control': 'no-store' });
      res.end(JSON.stringify(j)); return true;
    }
    const m = U.pathname.match(/^\/panel\/audio\/([\w.-]+\.wav)$/);
    if (m) {
      const f = path.join(D, 'call-audio', m[1]);
      if (!fs.existsSync(f)) { res.writeHead(404); res.end(); return true; }
      const w = muToPcmWav(fs.readFileSync(f));
      res.writeHead(200, { 'Content-Type': 'audio/wav', 'Content-Length': w.length, 'Cache-Control': 'private, max-age=86400' });
      res.end(w); return true;
    }
    res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store' });
    res.end(PAGE); return true;
  };
};

const CSS = `
:root{--bg:#f6f7f9;--card:#fff;--ink:#16181d;--mut:#6b7280;--line:#e5e7eb;--brand:#0f9d58;--red:#dc2626;--redbg:#fef2f2;--amb:#b45309;--ambbg:#fffbeb;--blue:#2563eb}
*{box-sizing:border-box}body{margin:0;font:14px/1.45 system-ui,-apple-system,Segoe UI,Roboto,sans-serif;background:var(--bg);color:var(--ink)}
header{position:sticky;top:0;z-index:5;background:#fff;border-bottom:1px solid var(--line);padding:10px 16px;display:flex;align-items:center;gap:12px;flex-wrap:wrap}
h1{font-size:16px;margin:0;font-weight:650}h1 b{color:var(--brand)}
.muted{color:var(--mut)}.sp{flex:1}
a.btn,button{font:inherit;border:1px solid var(--line);background:#fff;border-radius:8px;padding:6px 10px;cursor:pointer;color:var(--ink);text-decoration:none}
button.on{background:var(--ink);color:#fff;border-color:var(--ink)}
main{max-width:1100px;margin:0 auto;padding:14px}
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:10px;margin-bottom:14px}
.stat{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:10px 12px}
.stat .n{font-size:22px;font-weight:700;font-variant-numeric:tabular-nums}.stat .l{color:var(--mut);font-size:12px}
.stat.red .n{color:var(--red)}
.bar{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px;align-items:center}
input[type=search]{font:inherit;border:1px solid var(--line);border-radius:8px;padding:6px 10px;min-width:200px;flex:1}
.call{background:var(--card);border:1px solid var(--line);border-radius:12px;margin-bottom:8px;overflow:hidden}
.call.bad{border-left:4px solid var(--red)}.call.warn{border-left:4px solid #f59e0b}
.row{display:flex;gap:10px;align-items:center;padding:10px 12px;cursor:pointer;flex-wrap:wrap}
.row .who{font-weight:600;min-width:160px}.row .t{color:var(--mut);font-size:12px;min-width:120px;font-variant-numeric:tabular-nums}
.pill{font-size:12px;border-radius:999px;padding:2px 8px;background:#f3f4f6;white-space:nowrap}
.pill.g{background:#e7f6ee;color:#0b7a43}.pill.r{background:var(--redbg);color:var(--red)}.pill.a{background:var(--ambbg);color:var(--amb)}.pill.b{background:#eff6ff;color:var(--blue)}
.body{display:none;border-top:1px solid var(--line);padding:12px;background:#fcfcfd}.call.open .body{display:block}
.meta{display:flex;gap:14px;flex-wrap:wrap;color:var(--mut);font-size:12px;margin-bottom:10px}.meta b{color:var(--ink);font-weight:600}
.chat{display:flex;flex-direction:column;gap:6px;margin-bottom:10px}
.msg{max-width:80%;padding:7px 10px;border-radius:12px;font-size:14px}
.msg.bot{background:#eef2ff;align-self:flex-start;border-bottom-left-radius:3px}
.msg.them{background:#e7f6ee;align-self:flex-end;border-bottom-right-radius:3px}
.msg.empty{background:var(--ambbg);color:var(--amb);font-style:italic}
.msg .tag{display:block;font-size:11px;color:var(--mut);margin-top:2px}
.issues{margin:0 0 10px;padding:0;list-style:none}.issues li{padding:4px 8px;border-radius:6px;margin-bottom:3px;font-size:13px}
.issues .red{background:var(--redbg);color:var(--red)}.issues .amber{background:var(--ambbg);color:var(--amb)}.issues .gray{background:#f3f4f6;color:#374151}
.audio{display:flex;flex-wrap:wrap;gap:6px}.audio div{font-size:11px;color:var(--mut)}audio{height:32px;width:220px}
section.box{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:12px;margin-bottom:14px}
section.box h2{font-size:14px;margin:0 0 8px}
pre{white-space:pre-wrap;word-break:break-word;font:12px/1.4 ui-monospace,Consolas,monospace;margin:0;max-height:420px;overflow:auto}
table{width:100%;border-collapse:collapse;font-size:13px}td,th{text-align:left;padding:5px 6px;border-bottom:1px solid var(--line)}th{color:var(--mut);font-weight:500}
.empty-state{padding:30px;text-align:center;color:var(--mut)}
`;

const LOGIN = (bad) => `<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Call Monitor</title><style>${CSS}
.lg{max-width:320px;margin:15vh auto;background:#fff;border:1px solid var(--line);border-radius:14px;padding:22px}.lg input{width:100%;font:inherit;padding:9px;border:1px solid var(--line);border-radius:8px;margin:10px 0}.lg button{width:100%;background:var(--brand);color:#fff;border:0;padding:9px}</style></head>
<body><form class="lg" method="post" action="/panel/login"><h1>PawanVeg <b>Call Monitor</b></h1>
<input type="password" name="p" placeholder="Password" autofocus required>${bad ? '<div style="color:var(--red);font-size:13px;margin-bottom:8px">Wrong password</div>' : ''}<button>Log in</button></form></body></html>`;

const PAGE = `<!DOCTYPE html><html><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Call Monitor</title><style>${CSS}</style></head><body>
<header><h1>PawanVeg <b>Call Monitor</b></h1><span class="muted" id="upd"></span><span class="sp"></span>
<span class="pill" id="mode"></span><span class="pill" id="bal"></span><a class="btn" href="/panel/logout">Log out</a></header>
<main>
<div class="stats" id="stats"></div>
<div class="bar" id="tabs">
 <button data-t="calls" class="on">Calls</button><button data-t="issues">Problems</button><button data-t="fixes">Fixes</button><button data-t="queue">Live queue</button><button data-t="log">Server log</button>
</div>
<div id="v-calls">
 <div class="bar">
  <button data-f="all" class="on">All</button><button data-f="store">Store calls</button><button data-f="customer">Customer calls</button><button data-f="follow">Left-app follow-ups</button><button data-f="bad">With problems</button>
  <select id="day"><option value="today">Today</option><option value="7" selected>Last 7 days</option><option value="all">All time</option></select>
  <input type="search" id="q" placeholder="Search store, number, order id, words…">
 </div>
 <div id="list"></div>
</div>
<div id="v-issues" hidden></div>
<div id="v-fixes" hidden></div>
<div id="v-queue" hidden></div>
<div id="v-log" hidden><section class="box"><h2>Errors &amp; warnings from server log (newest first)</h2><pre id="logpre"></pre></section></div>
</main>
<script>
let DATA=null,F='all',T='calls',OPEN=new Set();
const $=s=>document.querySelector(s);
const esc=s=>String(s??'').replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const IST=d=>new Date(d).toLocaleString('en-IN',{timeZone:'Asia/Kolkata',day:'2-digit',month:'short',hour:'2-digit',minute:'2-digit',hour12:true});
const istDay=d=>new Date(d).toLocaleDateString('en-CA',{timeZone:'Asia/Kolkata'});
function pillFor(c){
 if(c.type==='customer'&&c.bahar&&c.uthi===false) return '<span class="pill a">Follow-up</span><span class="pill r">Not picked up</span>';
 if(c.type==='customer') return (c.bahar?'<span class="pill a">Follow-up (left app)</span>':'<span class="pill b">Customer call</span>')+(c.phoneOrder?.length?'<span class="pill g">Phone order</span>':'')+(c.ticket?'<span class="pill a">Complaint ticket</span>':'');
 if(!c.uthi) return '<span class="pill r">Not picked up</span>';
 const k={accept:'g',reject:'r',callback:'a',item_khatam:'a'}[c.faisla]||'r';
 return '<span class="pill '+k+'">'+esc(c.faislaEn||'No decision')+(c.minute?' · '+c.minute+' min':'')+'</span>';
}
function lvl(c){return c.dikkat.some(d=>d.lvl==='red')?'bad':c.dikkat.some(d=>d.lvl==='amber')?'warn':''}
function filtered(){
 const day=$('#day').value,q=$('#q').value.trim().toLowerCase(),today=istDay(Date.now());
 return DATA.calls.filter(c=>{
  if(F==='store'&&c.type!=='store')return false;if(F==='customer'&&c.type!=='customer')return false;if(F==='follow'&&!c.bahar)return false;
  if(F==='bad'&&!lvl(c))return false;
  if(day==='today'&&istDay(c.kab)!==today)return false;
  if(day==='7'&&Date.now()-Date.parse(c.kab)>7*864e5)return false;
  if(q&&!JSON.stringify([c.naam,c.to,c.orderId,c.baat,c.wajah]).toLowerCase().includes(q))return false;
  return true;});
}
function chat(c){
 if(!c.baat?.length) return '<div class="muted" style="margin-bottom:10px">No conversation recorded'+(c.uthi===false?' — the phone was not picked up.':'.')+'</div>';
 return '<div class="chat">'+c.baat.map(l=>{
  const m=l.match(/^(BOT|DUKAAN|GRAHAK):\\s*([\\s\\S]*)$/);if(!m)return '<div class="msg bot">'+esc(l)+'</div>';
  let txt=m[2],tag='';const t=txt.match(/\\s*\\{([^}]*)\\}\\s*$/);if(t){tag=t[1];txt=txt.slice(0,t.index)}
  const note=txt.match(/^\\((Your previous line[^)]*)\\)\\s*/);let pre='';if(note){pre='<span class="tag">⚠ '+esc(note[1])+'</span>';txt=txt.slice(note[0].length)}
  const who=m[1]==='BOT'?'bot':'them',empty=who==='them'&&(!txt.trim()||/\\(silence/.test(txt));
  return '<div class="msg '+who+(empty?' empty':'')+'">'+pre+(empty?'(nothing heard)':esc(txt))+(tag?'<span class="tag">bot decision: '+esc(tag)+'</span>':'')+'</div>';
 }).join('')+'</div>';
}
function card(c,i){
 const id=(c.key||c.kab)+i;const open=OPEN.has(id);
 const meta=[['Time',IST(c.kab)],['Number',c.to],['Duration',c.sec!=null?c.sec+'s':''],['Order',c.orderId?String(c.orderId).slice(0,8):''],['Order update',c.orderPar],['Reason',c.wajah],['Cost',c.kharcha!=null?'₹'+c.kharcha:'']]
  .filter(x=>x[1]).map(x=>'<span>'+x[0]+': <b>'+esc(x[1])+'</b></span>').join('');
 const iss=c.dikkat.length?'<ul class="issues">'+c.dikkat.map(d=>'<li class="'+d.lvl+'">'+esc(d.t)+'</li>').join('')+'</ul>':'';
 const bh=c.bahar?'<div class="meta"><span>Why we called: <b>'+esc(c.bahar.kaaran)+'</b></span>'+(c.dikkatGrahak?'<span>Customer said: <b>'+esc(c.dikkatGrahak)+'</b></span>':'')+'</div>':'';
 const po=(c.phoneOrder||[]).map(p=>'<div class="meta"><span>Phone order: <b>'+esc(p.dukaan)+'</b></span><span>'+esc(p.items.join(', '))+'</span><span>Total <b>₹'+esc(p.kul)+'</b></span><span>'+(p.asli?'Real order':'Draft only')+'</span></div>').join('');
 const au=c.audio?.length?'<div class="muted" style="font-size:12px;margin-bottom:4px">What the '+(c.type==='store'?'store':'customer')+' said (recorded clips, in order):</div><div class="audio">'+c.audio.map(f=>'<div><audio controls preload="none" src="/panel/audio/'+encodeURIComponent(f)+'"></audio><br>'+esc(f.replace(/^.*?-(\\d+)-(\\w+)\\.wav$/,'#$1 $2'))+'</div>').join('')+'</div>':'';
 return '<div class="call '+lvl(c)+(open?' open':'')+'" data-id="'+esc(id)+'"><div class="row"><span class="t">'+IST(c.kab)+'</span><span class="who">'+esc(c.naam)+'</span>'+pillFor(c)+
  (c.sec?'<span class="pill">'+c.sec+'s</span>':'')+(c.dikkat.filter(d=>d.lvl!=='gray').length?'<span class="pill r">'+c.dikkat.filter(d=>d.lvl!=='gray').length+' problem</span>':'')+'<span class="sp"></span><span class="muted">'+esc(c.to||'')+'</span></div>'+
  '<div class="body"><div class="meta">'+meta+'</div>'+bh+po+iss+chat(c)+au+'</div></div>';
}
function render(){
 if(!DATA)return;
 const today=istDay(Date.now()),td=DATA.calls.filter(c=>istDay(c.kab)===today),st=td.filter(c=>c.type==='store');
 const acc=st.filter(c=>c.faisla==='accept').length,rej=st.filter(c=>c.faisla==='reject').length,nop=st.filter(c=>!c.uthi).length,bad=td.filter(c=>lvl(c)==='bad').length;
 const cost=td.reduce((s,c)=>s+(c.kharcha||0),0);
 $('#stats').innerHTML=[[st.length,'Store calls today'],[acc,'Accepted'],[rej,'Rejected'],[nop,'Not picked up',nop?'red':''],[td.filter(c=>c.type==='customer').length,'Customer calls today'],[bad,'Calls with problems',bad?'red':''],['₹'+cost.toFixed(2),'Cost today']]
  .map(s=>'<div class="stat '+(s[2]||'')+'"><div class="n">'+s[0]+'</div><div class="l">'+s[1]+'</div></div>').join('');
 const h=DATA.haal;$('#mode').textContent=h.pehredaar?(h.asliDukaan?'Calling: store numbers':'Calling: test number '+h.callTo):'Auto-calling OFF';
 $('#mode').className='pill '+(h.pehredaar?'g':'r');
 $('#bal').textContent='Vobiz: '+(DATA.balance!=null?'₹'+Number(DATA.balance).toFixed(2):'—');
 $('#upd').textContent='Updated '+new Date(DATA.now).toLocaleTimeString('en-IN',{timeZone:'Asia/Kolkata'});
 const L=filtered();$('#list').innerHTML=L.length?L.map(card).join(''):'<div class="empty-state">No calls here yet.</div>';
 const probs=DATA.calls.filter(c=>c.dikkat.some(d=>d.lvl!=='gray'));
 $('#v-issues').innerHTML='<section class="box"><h2>Calls with problems ('+probs.length+')</h2>'+(probs.length?'<table><tr><th>Time</th><th>Who</th><th>Problem</th></tr>'+probs.map(c=>'<tr><td>'+IST(c.kab)+'</td><td>'+esc(c.naam)+'<br><span class="muted">'+esc(c.to||'')+'</span></td><td>'+c.dikkat.filter(d=>d.lvl!=='gray').map(d=>esc(d.t)).join('<br>')+'</td></tr>').join('')+'</table>':'<div class="muted">No problems 🎉</div>')+'</section>'+
  '<section class="box"><h2>What the bot got wrong (auto-review after each call)</h2>'+(DATA.calls.filter(c=>c.review?.galti?.length).map(c=>'<div style="margin-bottom:8px"><b>'+esc(c.naam)+'</b> <span class="muted">'+IST(c.kab)+'</span><ul class="issues">'+c.review.galti.map(g=>'<li class="gray">'+esc(g)+'</li>').join('')+'</ul></div>').join('')||'<div class="muted">Nothing yet.</div>')+'</section>';
 $('#v-queue').innerHTML='<section class="box"><h2>Orders the bot is watching</h2><div class="meta"><span>Waits <b>'+h.deriMin+' min</b> for the store to accept in the app before calling</span><span>Calls today <b>'+(h.aajCall?.ginti||0)+' / '+h.hadd+'</b></span><span>Writes result to order: <b>'+(h.likho?'Yes':'No')+'</b></span></div>'+
  (h.orders?.length?'<table><tr><th>Order</th><th>Store</th><th>Status</th><th>Number</th></tr>'+h.orders.map(o=>'<tr><td>'+esc(o.id.slice(0,8))+'</td><td>'+esc(o.dukaan||'')+'</td><td>'+esc(({intezaar:'Waiting for app',call_gayi:'Calling now',call_khatam:'Call done',dobara_lagegi:'Will retry'})[o.haal]||o.haal)+(o.faisla?.faisla?' · '+esc(o.faisla.faisla):'')+(o.orderPar?' · '+esc(o.orderPar):'')+'</td><td>'+esc(o.num||'')+'</td></tr>').join('')+'</table>':'<div class="muted">No new orders since the server started.</div>')+'</section>';
 const g=DATA.gp;
 $('#v-queue').innerHTML+='<section class="box"><h2>Customers who left the app (follow-up calls)</h2>'+(!g?'<div class="muted">Not running.</div>':'<div class="meta"><span>Status: <b>'+(g.on?'ON':'OFF')+'</b></span><span>Calls go to: <b>'+esc(g.callTo)+'</b></span><span>Call <b>'+g.deriMin+' min</b> after they leave</span><span>Only <b>'+(g.sab?'everyone':'stuck customers')+'</b></span><span>Hours <b>'+esc(g.samay)+'</b></span><span>Today <b>'+g.aaj+' / '+g.hadd+'</b></span><span>Do-not-call list <b>'+g.dnd+'</b></span></div>'+
  (g.grahak.length?'<table><tr><th>Customer</th><th>Left on</th><th>Why stuck</th><th>Status</th></tr>'+g.grahak.map(x=>'<tr><td>'+esc(x.phone||'—')+'</td><td>'+esc(x.screen||'')+'</td><td>'+esc(x.kaaran||'—')+'</td><td>'+esc(({call_gayi:'Calling now',call_khatam:'Called',chhoda:'Skipped'})[x.haal]||x.haal)+(x.wajah?' — '+esc(x.wajah):'')+(x.natija?' — '+esc(x.natija):'')+'</td></tr>').join('')+'</table>':'<div class="muted">No customers left the app recently.</div>'))+'</section>';
 const said=DATA.calls.filter(c=>c.dikkatGrahak);
 $('#v-issues').innerHTML+='<section class="box"><h2>Why customers left the app (from follow-up calls)</h2>'+(said.length?'<table><tr><th>Time</th><th>Customer</th><th>What they said</th></tr>'+said.map(c=>'<tr><td>'+IST(c.kab)+'</td><td>'+esc(c.naam)+'</td><td>'+esc(c.dikkatGrahak)+'</td></tr>').join('')+'</table>':'<div class="muted">No follow-up calls yet.</div>')+'</section>';
 const KISM={app_bug:['App bug — needs a code fix','r'],login_otp:['Login / OTP','r'],paisa:['Money / payment — team','a'],dukaan:['Store closed / item missing','a'],delivery_area:['Outside delivery area','a'],samjhana:['Did not know how — bot explained','g'],sirf_dekh:['Just browsing','g'],kuch_aur:['Other','']};
 const grp={};DATA.calls.filter(c=>c.dikkatKism).forEach(c=>{(grp[c.dikkatKism]=grp[c.dikkatKism]||[]).push(c)});
 const STH={laga:'Active',wapas:'Restored (auto)',undo:'Undone',haath_se_badla:'Changed by hand'};
 $('#v-fixes').innerHTML='<section class="box"><h2>Changes the bot made by itself</h2><div class="muted" style="margin-bottom:8px">When a store says on the call that an item is finished, the bot hides that item in the app and turns it back on the next morning at 6:00.</div>'+
  (DATA.sudhar.length?'<table><tr><th>When</th><th>Store</th><th>What</th><th>Why</th><th>Status</th><th></th></tr>'+DATA.sudhar.map(x=>'<tr><td>'+IST(x.kab)+'</td><td>'+esc(x.dukaan)+'</td><td>Hid item <b>'+esc(x.item)+'</b><br><span class="muted">back on '+IST(x.wapasKab)+'</span></td><td>'+esc(x.kyun)+'</td><td>'+esc(STH[x.haal]||x.haal)+'</td><td>'+(x.haal==='laga'?'<button data-undo="'+esc(x.id)+'">Undo</button>':'')+'</td></tr>').join('')+'</table>':'<div class="muted">No changes yet.</div>')+'</section>'+
  '<section class="box"><h2>Fix queue — what customers told us</h2>'+(Object.keys(grp).length?'<table><tr><th>Kind</th><th>Calls</th><th>What they said (latest)</th></tr>'+Object.entries(grp).sort((a,b)=>b[1].length-a[1].length).map(([k,v])=>'<tr><td><span class="pill '+(KISM[k]?.[1]||'')+'">'+esc(KISM[k]?.[0]||k)+'</span></td><td>'+v.length+'</td><td>'+v.slice(0,3).map(c=>'"'+esc(c.dikkatGrahak)+'"').join('<br>')+'</td></tr>').join('')+'</table>':'<div class="muted">No follow-up calls with a problem yet.</div>')+'</section>';
 $('#logpre').textContent=DATA.log.join('\\n')||'No errors.';
}
async function load(){try{const r=await fetch('/panel/data',{cache:'no-store'});if(r.status===401)return location.reload();DATA=await r.json();render()}catch(e){$('#upd').textContent='Could not refresh'}}
document.addEventListener('click',async e=>{
 const u=e.target.closest('[data-undo]');if(u){if(!confirmUndo(u))return;u.disabled=true;await fetch('/panel/undo?id='+encodeURIComponent(u.dataset.undo),{method:'POST'});return load()}
 const r=e.target.closest('.row');if(r){const c=r.parentElement;c.classList.toggle('open');c.classList.contains('open')?OPEN.add(c.dataset.id):OPEN.delete(c.dataset.id);return}
 const f=e.target.closest('[data-f]');if(f){F=f.dataset.f;document.querySelectorAll('[data-f]').forEach(b=>b.classList.toggle('on',b===f));render();return}
 const t=e.target.closest('[data-t]');if(t){T=t.dataset.t;document.querySelectorAll('[data-t]').forEach(b=>b.classList.toggle('on',b===t));['calls','issues','fixes','queue','log'].forEach(v=>$('#v-'+v).hidden=v!==T)}
});
function confirmUndo(b){if(b.dataset.sure)return true;b.dataset.sure=1;b.textContent='Sure? Tap again';setTimeout(()=>{delete b.dataset.sure;b.textContent='Undo'},4000);return false}
$('#q').oninput=render;$('#day').onchange=render;
load();setInterval(()=>{if(![...document.querySelectorAll('audio')].some(a=>!a.paused))load()},15000);
</script></body></html>`;
