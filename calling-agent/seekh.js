// ---------------------------------------------------------------------------
//  Seekhna (12 Dec) — har call ke baad bot apni baat khud jaanchta hai aur yaad rakhta hai.
//  Badi companies jaisa "production feedback loop" (Vapi/Hamming/Sierra): asli call -> review -> seekh -> agli call.
//
//  Har call ke baad (call ke beech NAHI, isliye call dheemi nahi hoti):
//    1. Poori baat-cheet calls.jsonl mein (bina audio)
//    2. Claude Haiku us call ko jaanchta hai: faisla sahi tha? kahan atka? dukaan kaise baat karti hai?
//    3. Yaad mein jaata hai:
//         seekh/dukaan/<vendorID>.json  — har dukaan ki aadat ("roti ka type poochhte hain", "jaldi bolte hain")
//         seekh/aam.json                — sab dukaan ki seekh, jitni baar dikhi utna upar
//         seekh/jaanch-ke-liye.jsonl    — jahan bot galat laga: Sachin/Claude baad mein dekhein
//    4. Agli call ke prompt mein: us dukaan ki aadat + upar ki 8 aam seekh
//
//  🔴 Jaan-boojh kar: seekh sirf Claude ke PROMPT mein jaati hai (bolne ka tareeka).
//     Order accept/reject karne wale pakke niyam (jaldi.js) khud nahi badalte — wahan galti = galat order.
//     Wahan badlav insaan dekh kar karta hai (seekh/jaanch-ke-liye.jsonl se).
//  Band: .env SEEKH_OFF=1
// ---------------------------------------------------------------------------
const fs = require('fs');
const path = require('path');
const DIR = path.join(__dirname, 'seekh');
const DUKAAN_DIR = path.join(DIR, 'dukaan');
fs.mkdirSync(DUKAAN_DIR, { recursive: true });
const AAM = path.join(DIR, 'aam.json');
const JAANCH = path.join(DIR, 'jaanch-ke-liye.jsonl');
const CALLS = path.join(__dirname, 'calls.jsonl');

const padho = (f, d) => { try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch { return d; } };
const likho = (f, o) => fs.writeFileSync(f, JSON.stringify(o, null, 1));
const saafId = id => String(id || 'demo').replace(/[^\w-]/g, '').slice(0, 40) || 'demo';

const REVIEW = `You review one finished phone call. A Hindi voice bot (PawanVeg food delivery) called a restaurant to get a new order accepted or rejected. Learn from it so the NEXT calls go better.
Be brief: every string at most 15 words. Return ONLY JSON:
{
 "faisla_sahi": true|false,                // did the bot's final decision match what the restaurant actually meant?
 "sahi_faisla": "accept|reject|item_khatam|callback|unclear",
 "galti": ["..."],                         // bot mistakes, short Hinglish (e.g. "sawaal ka jawab diye bina call kaati", "order do baar dohraya")
 "dukaan_ki_aadat": "..." | null,          // how THIS restaurant talks, useful next time, short Hinglish (e.g. "roti ka type zaroor poochhte hain", "pehle 'हेलो' do baar bolte hain"). null if nothing specific.
 "seekh": ["..."]                          // 0-2 general lessons for ALL calls, imperative English for a prompt (e.g. "When they ask 'कौन-कौन सी रोटी', give each type with its count."). Only real, reusable lessons. [] if the call went fine.
}`;

module.exports = function seekhBanao({ claude, ENV, model }) {
  const OFF = ENV.SEEKH_OFF === '1';

  // Agli call ke prompt mein jodne ke liye
  function promptMeinJodo(vendorID) {
    if (OFF) return '';
    const d = padho(path.join(DUKAAN_DIR, saafId(vendorID) + '.json'), null);
    // Ek baar dikhi seekh galat bhi ho sakti hai — kam se kam 2 call mein dikhe tabhi prompt mein (SEEKH_KAM_SE_KAM)
    const aam = padho(AAM, { seekh: [] }).seekh.filter(s => s.baar >= Number(ENV.SEEKH_KAM_SE_KAM || 2)).sort((a, b) => b.baar - a.baar).slice(0, 8);
    let s = '';
    // Abhi saari call Sachin ke test number par jaati hain — "dukaan ki aadat" asal mein unki hai. Asli dukaan par call shuru ho tab SEEKH_DUKAAN=1
    if (ENV.SEEKH_DUKAAN === '1' && d?.aadat?.length) s += `\n\nWhat we know about THIS restaurant from ${d.calls} earlier call(s) (use it, but the current order data always wins):\n- ${d.aadat.slice(-5).join('\n- ')}`;
    if (aam.length) s += `\n\nLessons learned from earlier calls (the fixed rules above always win if they conflict):\n- ${aam.map(x => x.text).join('\n- ')}`;
    return s;
  }

  // Call khatam hone ke baad — kabhi throw nahi karta, call ke raste mein nahi aata
  async function callKeBaad({ key, order, history, faisla, sec, kharcha }) {
    try {
      const baat = (history || []).slice(1).map(m => {
        if (m.role === 'user') return `DUKAAN: ${String(m.content).replace(/^\(Your previous line[^)]*\)\s*/, '[bot was cut off] ')}`;
        try { const j = JSON.parse(m.content); return `BOT: ${j.bolna}   {${j.faisla}${j.minute ? ' ' + j.minute : ''}}`; } catch { return `BOT: ${m.content}`; }
      });
      const pehli = (() => { try { return JSON.parse(history[1]?.content).bolna; } catch { return ''; } })();
      const rec = { kab: new Date().toISOString(), key, vendorID: order?.vendorID || 'demo', dukaan: order?.dukaan, orderId: order?.id, sec, faisla: faisla?.faisla || 'jawab_nahi', minute: faisla?.minute ?? null, kharcha: kharcha?.kul, baat };
      fs.appendFileSync(CALLS, JSON.stringify(rec) + '\n');
      if (OFF || baat.length < 2) return; // phone hi nahi utha / ek line — seekhne ko kuch nahi

      const items = (order?.items || []).map(i => `${i.ginti} × ${i.naam}${i.vikalp ? ' [' + i.vikalp + ']' : ''}`).join(', ');
      const res = await claude.messages.create({
        model, max_tokens: 2000, system: REVIEW,
        messages: [{ role: 'user', content: `Order: ${order?.dukaan} — ${items}\nBot's final decision: ${rec.faisla}${rec.minute ? ' ' + rec.minute + ' min' : ''}\n\nCall:\n${baat.join('\n')}` }],
      });
      const txt = res.content.find(b => b.type === 'text')?.text || '';
      if (process.env.SEEKH_DEBUG) console.log('[seekh raw]', res.stop_reason, txt.slice(0, 600));
      const r = JSON.parse(txt.slice(txt.indexOf('{'), txt.lastIndexOf('}') + 1));

      // Dukaan ki aadat
      const f = path.join(DUKAAN_DIR, saafId(rec.vendorID) + '.json');
      const d = padho(f, { vendorID: rec.vendorID, dukaan: rec.dukaan, calls: 0, aadat: [], galti: 0 });
      d.calls++; d.dukaan = rec.dukaan || d.dukaan;
      if (r.dukaan_ki_aadat && !d.aadat.includes(r.dukaan_ki_aadat)) d.aadat = [...d.aadat, r.dukaan_ki_aadat].slice(-8);
      if (!r.faisla_sahi) d.galti++;
      likho(f, d);

      // Aam seekh — milti-julti dobara aaye to ginti badhao (pehle 40 akshar se milaan)
      const aam = padho(AAM, { seekh: [] });
      for (const t of (r.seekh || []).slice(0, 2)) {
        const k = String(t).toLowerCase().slice(0, 40);
        const mila = aam.seekh.find(x => x.text.toLowerCase().slice(0, 40) === k);
        if (mila) { mila.baar++; mila.akhri = rec.kab; } else aam.seekh.push({ text: String(t).slice(0, 220), baar: 1, pehli: rec.kab, akhri: rec.kab });
      }
      aam.seekh = aam.seekh.sort((a, b) => b.baar - a.baar).slice(0, 40);
      likho(AAM, aam);

      // Galat faisla / galti -> insaan ke dekhne ke liye
      if (!r.faisla_sahi || (r.galti || []).length) fs.appendFileSync(JAANCH, JSON.stringify({ ...rec, review: r }) + '\n');
      console.log(`[seekh ${key}] ${r.faisla_sahi ? 'faisla sahi' : '🔴 FAISLA GALAT (' + r.sahi_faisla + ')'} | galti: ${(r.galti || []).join('; ') || '—'} | aadat: ${r.dukaan_ki_aadat || '—'} | seekh: ${(r.seekh || []).join(' / ') || '—'}`);
    } catch (e) { console.error('[seekh]', e.message); }
  }

  return { promptMeinJodo, callKeBaad };
};

// node seekh.js -> abhi tak kya seekha
if (require.main === module) {
  const aam = padho(AAM, { seekh: [] });
  console.log('AAM SEEKH (sab dukaan):'); for (const s of aam.seekh) console.log(`  ${s.baar}x  ${s.text}`);
  console.log('\nDUKAAN KI AADAT:');
  for (const f of fs.readdirSync(DUKAAN_DIR)) { const d = padho(path.join(DUKAAN_DIR, f), {}); console.log(`  ${d.dukaan} (${d.calls} call, ${d.galti} galti): ${(d.aadat || []).join(' | ') || '—'}`); }
  const j = fs.existsSync(JAANCH) ? fs.readFileSync(JAANCH, 'utf8').trim().split('\n').filter(Boolean).length : 0;
  console.log(`\nJaanch ke liye: ${j} call (seekh/jaanch-ke-liye.jsonl)`);
}
