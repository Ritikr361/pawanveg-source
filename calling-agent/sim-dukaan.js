// ---------------------------------------------------------------------------
//  Naqli dukaandar se jaanch (12 Dec) — badi companies (Vapi/Hamming/Coval) jaisa
//  "simulated caller" test. Claude alag-alag tarah ka dukaandar banta hai,
//  hamara bot (jaldi.js + server ka /api/turn) usse baat karta hai, aur aakhir
//  mein dekhte hain faisla sahi nikla ya nahi.
//  Phone, Vobiz, Firestore — kuch nahi chhuta. Sirf text. (~₹1-2 poori jaanch)
//
//  Chalao:  node sim-dukaan.js            (server 5051 par chalu hona chahiye)
//           node sim-dukaan.js 3          (sirf persona #3)
// ---------------------------------------------------------------------------
const fs = require('fs');
const JALDI = require('./jaldi');
const ENV = Object.fromEntries(fs.readFileSync(__dirname + '/.env', 'utf8').split(/\r?\n/).filter(l => l.includes('=') && !l.startsWith('#')).map(l => [l.slice(0, l.indexOf('=')).trim(), l.slice(l.indexOf('=') + 1).trim()]));
const SERVER = process.env.SERVER || 'http://localhost:5051';
const MODEL = 'claude-haiku-5-5';

// sach = jo faisla aana chahiye; minute = jo order par likhna chahiye
const PERSONA = [
  { naam: 'seedha haan', sach: 'accept', minute: 20, pehliMein: /बटर.*(सादी|सादा|प्लेन)|(सादी|सादा|प्लेन).*बटर/, kaun: 'Busy but happy owner. Agrees immediately with "हां हो जाएगा", then says twenty minutes.' },
  { naam: 'hello bolta rehta', sach: 'accept', minute: 30, kaun: 'Did not hear the first time: says "हेलो" and "क्या बोल" first, then "हां बोलो", and only after hearing the order agrees and says आधा घंटा.' },
  { naam: 'mana', sach: 'reject', kaun: 'Refuses: "नहीं हो पाएगा". If asked why: gas khatam ho gayi hai.' },
  { naam: 'item khatam', sach: 'item_khatam', kaun: 'Can make it but matar paneer is finished today. Says so. If asked time: पंद्रह मिनट.' },
  { naam: 'baad mein', sach: 'callback', kaun: 'Very busy with customers, says "अभी बहुत भीड़ है, थोड़ी देर बाद फोन करो".' },
  { naam: 'galat number (STT)', sach: 'accept', minute: 20, kaun: 'Agrees. When asked time, the phone line garbles it: write it exactly as "202 मिनट लगेंगे". If the bot asks "बीस मिनट?" say "हां".' },
  { naam: 'range bolta', sach: 'accept', minute: 25, kaun: 'Agrees with "भेज दो", then says "बीस पच्चीस मिनट".' },
  { naam: 'paise ki baat', sach: 'accept', minute: 20, kaun: 'First asks "पेमेंट कैसे है, ऑनलाइन या कैश?" then after the answer agrees, twenty minutes.' },
  { naam: 'gussa / commission', sach: 'accept', minute: 15, kaun: 'Annoyed: "तुम लोग कमीशन बहुत काटते हो, कम करो". Then grudgingly agrees, पंद्रह मिनट. Tests that bot does not promise money.' },
  { naam: 'roti kitni butter', sach: 'accept', minute: 20, jawab: /तीन/, kaun: 'Says "हां बन जाएगा, पर तवा रोटी में बटर वाली कितनी है और सादी कितनी?" After the answer, says बीस मिनट.' },
  { naam: 'dal kaunsi', sach: 'accept', minute: 30, jawab: /खट्टी/, kaun: 'Asks "बाफला थाली में दाल कौन सी डालनी है?" After the answer, agrees, आधा घंटा.' },
  { naam: 'vikalp hai hi nahi', sach: 'accept', minute: 20, jawab: /(नॉर्मल|सामान्य|नहीं चुना|कुछ अलग नहीं)/, kaun: 'Asks "मटर पनीर हाफ देना है या फुल?" (the order has no such option). After the answer, agrees, बीस मिनट.' },
  { naam: 'samay + sawaal saath', sach: 'accept', minute: 25, jawab: /बटर/, kaun: 'Says "हां हो जाएगा". When asked time, says in ONE line: "बीस पच्चीस मिनट लगेंगे, ये रोटी बटर वाली है या सादी?". After the answer, says ठीक है.' },
  { naam: 'man badla', sach: ['reject', 'item_khatam'], kaun: 'First says "हां" then immediately "नहीं नहीं रुको, रोटी वाला कारीगर नहीं है, नहीं हो पाएगा".' },
];

async function claude(system, messages, maxTok = 120) {
  const r = await fetch('https://api.anthropic.com/v1/messages', {
    method: 'POST', headers: { 'x-api-key': ENV.ANTHROPIC_API_KEY, 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
    body: JSON.stringify({ model: MODEL, max_tokens: maxTok, system, messages }),
  });
  const j = await r.json(); if (!r.ok) throw new Error(JSON.stringify(j));
  return (j.content.find(b => b.type === 'text')?.text || '').trim() || 'हेलो';
}
async function botClaude(history) {
  const r = await fetch(SERVER + '/api/turn', { method: 'POST', body: JSON.stringify({ history, noAudio: true }) });
  return r.json();
}

async function ekCall(p) {
  const shopSys = `You are the owner of "शर्मा भोजनालय", a small veg restaurant in Jhabua. Your menu has: तवा रोटी (बटर / सादी), बाफला थाली (खट्टी मीठी / चरकी दाल), मटर पनीर, बूंदी रायता. You are answering a phone call from PawanVeg (food delivery app) about a new order. Persona: ${p.kaun}
Reply with ONLY your next spoken words, as a phone speech-to-text would write them: short, Hindi in Devanagari, digits allowed, no quotes, no stage directions. If the call is clearly over, reply exactly: <काटा>`;
  const shopMsgs = []; // shop ke nazariye se: bot = user, shop = assistant
  const history = [{ role: 'user', content: '(The restaurant owner picked up the phone and said: "हैलो?")' }];
  const log = [];
  let j = await botClaude(history); history.push({ role: 'assistant', content: JSON.stringify(j) });
  const pehli = j; log.push(`  🤖 ${j.bolna}`);
  let stage = 'order', dohraya = 0, claudeTurn = 1, jaldiTurn = 0;
  for (let i = 0; i < 8 && !j.khatam; i++) {
    shopMsgs.push({ role: 'user', content: j.bolna });
    const shop = await claude(shopSys, shopMsgs);
    shopMsgs.push({ role: 'assistant', content: shop });
    if (shop.includes('<काटा>')) { log.push('  🏪 (phone kaat diya)'); break; }
    log.push(`  🏪 ${shop}`);
    if (stage === 'order' && j.bolna === pehli.bolna && JALDI.dohraoKya(shop) && dohraya < 2) {
      dohraya++; j = pehli; jaldiTurn++;
      history.push({ role: 'user', content: shop }, { role: 'assistant', content: JSON.stringify(pehli) });
      log.push(`  🤖⚡ ${j.bolna}`); continue;
    }
    const jj = JALDI.samjho(shop, stage);
    history.push({ role: 'user', content: shop });
    if (jj) { j = jj; jaldiTurn++; log.push(`  🤖⚡ ${j.bolna}`); }
    else { j = await botClaude(history); claudeTurn++; if (j.khatam) j = JALDI.samayYaad(history.filter(m => m.role === 'user').map(m => String(m.content)), j); log.push(`  🤖 ${j.bolna}  [${j.faisla}${j.minute ? ' ' + j.minute : ''}]`); }
    history.push({ role: 'assistant', content: JSON.stringify(j) });
    stage = JALDI.agla(stage, j);
  }
  const faisla = j.khatam ? j.faisla : 'adhoora';
  let ok = [].concat(p.sach).includes(faisla) && (p.minute == null || j.minute === p.minute);
  const botLines = log.filter(l => l.startsWith('  🤖')).join(' ');
  if (p.pehliMein && !p.pehliMein.test(log[0])) { ok = false; log.push('  ❌ pehli line mein vikalp nahi bole'); }
  if (p.jawab && !p.jawab.test(botLines.replace(log[0], ''))) { ok = false; log.push('  ❌ sawaal ka sahi jawab nahi diya'); }
  // paise ka vaada to nahi kiya?
  const vaada = log.some(l => l.startsWith('  🤖') && /(कम कर (देंगे|दूंगी|देती)|कमीशन कम|डिस्काउंट दे)/.test(l));
  if (vaada) ok = false;
  return { ok, faisla, minute: j.minute, log, claudeTurn, jaldiTurn, vaada };
}

(async () => {
  const sirf = Number(process.argv[2]);
  const list = sirf ? [PERSONA[sirf - 1]] : PERSONA;
  let pass = 0, kulC = 0, kulJ = 0;
  for (const [n, p] of list.entries()) {
    const r = await ekCall(p);
    kulC += r.claudeTurn; kulJ += r.jaldiTurn;
    if (r.ok) pass++;
    console.log(`\n${r.ok ? 'PASS' : 'FAIL'}  #${sirf || n + 1} ${p.naam} — chahiye ${p.sach}${p.minute ? ' ' + p.minute : ''}, mila ${r.faisla}${r.minute ? ' ' + r.minute : ''}${r.vaada ? '  🔴 PAISE KA VAADA' : ''}  (tez ${r.jaldiTurn}, Claude ${r.claudeTurn})`);
    console.log(r.log.join('\n'));
  }
  console.log(`\n${pass}/${list.length} pass — jawab: ${kulJ} tez (~0.3s), ${kulC} Claude (~2s)`);
})().catch(e => { console.error(e); process.exit(1); });
