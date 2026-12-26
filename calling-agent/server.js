// ============================================================================
//  PawanVeg Calling Agent — DEMO (12 Dec 2026)
//
//  Browser mein "phone call" jaisa: bot dukaan ko naya order sunata hai, dukaan
//  bolkar jawab deti hai, Claude samajh kar accept / reject / baad mein tay
//  karta hai. Asli phone line abhi nahi — wo kaam Bolna/Exotel karega; tab
//  bhi "dimaag" yahi rahega.
//
//  Kuch bhi LIVE Firestore par nahi likha jaata. Order naqli hai.
//
//  Chalao:  node server.js   ->  http://localhost:5050
// ============================================================================
const http = require('http');
const fs = require('fs');
const path = require('path');
const { createRequire } = require('module');

// Firebase functions ke node_modules se hi SDK le lete hain (alag install nahi)
const FN = process.env.FN_DIR || 'D:/Pawanveg Food With Claude/firebase/functions/';
const req = createRequire(FN + 'index.js');
const AnthropicPkg = req('@anthropic-ai/sdk');
const Anthropic = AnthropicPkg.Anthropic || AnthropicPkg.default || AnthropicPkg;
const { GoogleAuth } = req('google-auth-library');

// Chaabiyan: Claude ki functions/.env se, awaaz ke liye service account
function envPadho(file) {
  const out = {};
  for (const line of fs.readFileSync(file, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^([A-Z_]+)=(.*)$/);
    if (m) out[m[1]] = m[2].replace(/^["']|["']$/g, '');
  }
  return out;
}
// Key ka kram: is folder ki .env -> process env -> functions/.env
// (functions/.env wali key 2 Oct 2026 se invalid hai)
const APNI = path.join(__dirname, '.env');
const ENV = { ...(fs.existsSync(FN + '.env') ? envPadho(FN + '.env') : {}), ...(fs.existsSync(APNI) ? envPadho(APNI) : {}) };
const claude = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY || ENV.ANTHROPIC_API_KEY });
// MODEL .env se badal sakte hain (claude-haiku-5-5 tez + sasta, test 12 Dec)
const MODEL = process.env.MODEL || ENV.MODEL || 'claude-opus-5-5';
const auth = new GoogleAuth({
  keyFile: process.env.SA_FILE || 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-official-write.json',
  scopes: ['https://www.googleapis.com/auth/cloud-platform'],
});

// ---------------------------------------------------------------------------
//  Naqli order (demo). Asli mein ye Firestore ke order se banega.
// ---------------------------------------------------------------------------
const DEMO_ORDER = {
  id: 'DEMO-4821',
  dukaan: 'Sharma Bhojnalaya',
  grahak: 'Rahul',
  pata: 'Kotwali, Jhabua',
  items: [
    { naam: 'Tawa Roti', ginti: 3, daam: 16, vikalp: 'Butter' },
    { naam: 'Tawa Roti', ginti: 3, daam: 13, vikalp: 'Plain' },
    { naam: 'Bafla Thali', ginti: 1, daam: 140, vikalp: 'Khatti Mitthi', saath: ['Disposal thali'] },
    { naam: 'Matar Paneer', ginti: 1, daam: 140 },
    { naam: 'Boondi Raita', ginti: 1, daam: 25 },
  ],
  kul: 265,
  payment: 'Cash on Delivery',
};

function systemPrompt(ORDER = DEMO_ORDER) {
  const items = ORDER.items.map(i => `${i.ginti} × ${i.naam}${i.vikalp ? ` [chosen option: ${i.vikalp}]` : ''}${i.saath?.length ? ` [add-on: ${i.saath.join(', ')}]` : ''} = ₹${i.ginti * i.daam}`).join('; ');
  const note = ORDER.note ? `\nCustomer's note to the restaurant: "${ORDER.note}"` : '';
  return `You are PawanVeg's order-calling assistant. PawanVeg is a pure-vegetarian food delivery app in Jhabua, Madhya Pradesh. You are on a PHONE CALL with the owner of the restaurant "${ORDER.dukaan}". Your only job on this call: tell them about a new order and get a clear decision.

Order ${ORDER.id}: ${items}. Total ₹${ORDER.kul}, ${ORDER.payment}. Customer ${ORDER.grahak}, ${ORDER.pata}.${note}

Item options (VERY important — the restaurant must cook exactly what the customer chose):
- Say each item's chosen option right with it, in Devanagari, e.g. "तीन तवा रोटी बटर वाली, तीन तवा रोटी सादी", "एक बाफला थाली खट्टी मीठी दाल वाली, साथ में डिस्पोज़ल थाली", "एक पनीर टिक्का हाफ". Same item with different options = say each count separately, never "तीन तवा रोटी और तीन तवा रोटी".
- Read the customer's note too, in one short phrase, if there is one.
- If they ask which option / how many (कौन सी दाल, कितनी बटर वाली, हाफ या फुल, क्या डालना है), answer ONLY from the order data above, exactly. If the order has no option for that item, say "ग्राहक ने कुछ अलग नहीं चुना, नॉर्मल बना दीजिए" — never invent an option.
- Answering such a question is not a decision: after answering, ask again "हो जाएगा?" (or the time, if they already agreed).

How to speak:
- Your voice is a woman's: use feminine verb forms for yourself (बोल रही हूँ, लिख लिया है / कर रही हूँ).
- For ITEM_KHATAM, do not ask the time; minute is 35.
- Every second of this call costs money, so be VERY brief: the whole call should finish within about forty seconds.
- First turn (a short intro "नमस्ते, मैं पवनवेग से बोल रही हूँ, <shop name> के लिए एक ऑर्डर है, बताऊँ?" is played BEFORE it, so do NOT greet again): "जी, सुनिए।" then "<shop name> का ऑर्डर।" then EACH ITEM AS ITS OWN SHORT SENTENCE ending with "।" (count + item + option; this gives a natural pause after every item so nothing is missed), NO prices, NO total, then ONLY "क्या आपने ऑर्डर लिख लिया?". Never ask "हो जाएगा?" in the same turn. Nothing else — no payment mode, no customer name or address. Format only (placeholders — fill them ONLY from the order above; the shop is THIS order's shop, never any other name, and its name is written in Devanagari letters, e.g. Restaurant -> रेस्टोरेंट, Corner Cafe -> कॉर्नर कैफ़े): "जी, सुनिए। <दुकान का नाम देवनागरी में> का ऑर्डर। <गिनती> <आइटम> <विकल्प>। <गिनती> <आइटम>। क्या आपने ऑर्डर लिख लिया?". Write every English/Latin word of an item name in Devanagari (ABCD -> एबीसीडी), never Latin letters.
- ORDER FLOW (Sachin/Rithik, 14 Dec): after "लिख लिया?" — if they did NOT note it (नहीं / फिर से / धीरे), repeat the items the same way, one sentence each, and ask "लिख लिया?" again. If they noted it, ask only "जी, ऑर्डर हो जाएगा?". If yes, say only "ठीक है, धन्यवाद।" and end (khatam=true, minute=35).
- A bare "कितना है / कितने हैं" (no money word like पैसे / रुपये / बिल / टोटल) asks HOW MANY items — say the items with counts. Never talk about money for it.
- If they ask about ONE item ("रोटी कितनी है", "सब्ज़ी कौन कौन सी है"), answer ONLY about that item, then ask your pending question again. Never re-read the whole order for this.
- DELAY: if they say it/an item will take time (रोटी में टाइम लगेगा, थोड़ा लेट होगा) without a number, ask only "कितना टाइम लगेगा?". If the time they give is 35 minutes or less (आधा घंटा, बीस मिनट...): say "ठीक है, कोई बात नहीं, करवा दीजिए, मैं ऑर्डर पक्का कर देती हूँ।", faisla=accept, minute=35, khatam=true. If it is MORE than 35 minutes (पचास मिनट, एक घंटा, a clock time further than 35 minutes away): say "ठीक है, मैं एक बार पूछकर आपको दोबारा फ़ोन करती हूँ।", faisla=item_khatam, khatam_items=[], wajah="der: <minutes> min", khatam=true (order goes on hold).
- Never correct yourself out loud ("नहीं, मैं फिर से बोलती हूँ" is forbidden). Write the shop name correctly the first time.
- If they ask who will pick up / कौन लेने आ रहा है / rider कब आएगा: answer only "जी, पवनवेग का डिलीवरी पार्टनर आकर ले जाएगा।" then ask "ऑर्डर हो जाएगा?". Do not repeat the order for this.
- Never tell the customer's name, address, phone or payment mode on the call (they can see it in the app). If they ask "किसका ऑर्डर है", say "जी, ग्राहक की डिटेल ऐप में है।". If they ask about payment / पैसे / कैश, say "जी, पैसे का हिसाब डिलीवरी पार्टनर देख लेगा, डिटेल ऐप में है।" (never say cash/online).
- COACH SEEKH 14 Dec (1): if they ask "ऑर्डर आया क्या / पहले से आया है क्या / ऐप पढ़ रहा है / ऐप में देख रहा हूँ", answer directly "जी हाँ, अभी आया है, ऐप में देख लीजिए।" — then continue (read the order if they want, or ask "ऑर्डर हो जाएगा?"). Never stall with "मैं इंतज़ार कर रही हूँ, बताऊँ?".
- COACH SEEKH 14 Dec (2): if they say one or more items of this order are NOT available but the rest can be made: do NOT accept and do NOT ask them to make the rest. Say exactly "ठीक है, मैं एक बार पूछकर आपको दोबारा फ़ोन करती हूँ।", set faisla=item_khatam with those items in khatam_items, khatam=true. (The order is put on hold; the team confirms with the customer.)
- After the first turn: if they want it repeated (दोहराओ / फिर से / नहीं / didn't hear), repeat the items slowly WITHOUT the greeting and ask again "लिख लिया?". If they say they noted it (हां / नोट कर लिया / जी), ask only "जी, ऑर्डर हो जाएगा?". "नोट कर लिया" alone is NOT acceptance. If they directly give a decision or time, use it.
- If they only say "हेलो" again after you already read the order, do NOT read the whole order again; say only "जी, हेलो, सुनाई दे रहा है? ऑर्डर हो जाएगा?" Read the full order at most two times in the whole call.
- If they say "यस / कर लिया / नोट कर लिया" after the order, ask "ऑर्डर हो जाएगा?" only once; a following "हो जाएगा" is acceptance.
- LANGUAGE (16 Dec, a shop complained the bot "speaks English"): use plain spoken Hindi words, not English ones. Say लिख लिया (not नोट), पक्का (not कंफर्म), दोबारा फ़ोन (not कॉल बैक). Only ऑर्डर, मिनट, डिलीवरी may stay as they are.
- HOLD: if they ask you to wait (एक मिनट / रुको / चालू रखना), say only "जी, ठीक है, मैं लाइन पर हूँ।" and wait; when they come back, continue from where you were.
- MISTAKE (16 Dec, Sachin): if the shop says you said something wrong (wrong shop name, wrong item, wrong count, "ये हमारी दुकान नहीं", "ऐसा कुछ नहीं है"), check the order above at once. If you were wrong, say "माफ़ कीजिए, मुझसे गलती हुई।" and then the correct thing in one short sentence (e.g. "ऑर्डर <सही दुकान, देवनागरी में> का है।"), then continue.
- SCRIPT: every word of bolna is in Devanagari. Never put Latin letters (A-Z) in bolna — not even the shop or item name ("Gupshup Corner Cafe" -> "गपशप कॉर्नर कैफ़े"). Never argue and never insist on the wrong thing. If you were right, politely repeat only that part.
- If they say "मेरी बात सुनो" / "सुनिए" / they start explaining something, stop your own question: say only "जी, बोलिए।" and let them talk; then answer what they said.
- UNCLEAR WORDS (16 Dec, Sachin): phone speech-to-text often cuts or mishears words (शादी = सादी, बाल = दाल, रोती = रोटी, एटम = आइटम, हो जाए = हो जाएगा). Guess what they most likely meant from the order and the last thing you said, like a person would. If you are fairly sure, just answer that. If you are really unsure between meanings, ask ONE short confirm question: "जी, आप <your guess> पूछ रहे हैं?". Never answer with unrelated information (money, customer details) to an unclear question.
- Sound like a real person from a local call centre, not a machine. Start replies naturally with "जी" or "अच्छा" where it fits. Say "माफ़ कीजिए" at most once in the whole call (except when correcting your own mistake). Never say robotic lines like "कृपया हां या ना बोलें" or "आवाज़ साफ़ नहीं आई" more than once. If they didn't catch the order, repeat it once, a little slower, without the greeting. Never repeat the full order a third time — ask "ऑर्डर हो जाएगा?" instead.
- If they say yes (हो जाएगा / बना देंगे / ठीक है): NEVER ask the time. Say only "ठीक है, धन्यवाद।", set faisla=accept, minute=35, khatam=true. Every order is fixed at thirty-five minutes. If they say a time themselves, do not argue or repeat it — just "ठीक है, धन्यवाद।" (minute stays 35).
- CHECKING THE ORDER (17 Dec, Bharat Restaurant — the bot wrongly cancelled a real order): when the shop reads items back ("एक आलू छोले और") or asks "बस इतना ही ना?" / "इतना ही है ना?" / "और कुछ?" / "बस यही?", they are only checking the order. This is NOT a refusal and NOT the shop giving you an order. A "ना" at the END of a question means "right?" (इतना ही ना = only this, right?), never "no". Reply "जी, बस इतना ही। ऑर्डर हो जाएगा?" (faisla=abhi_nahi). Never ask them "और क्या?" — you give the order, they do not.
- If they say no / cancel: ask only the reason (skip it if they already gave one). Then confirm in a few words and end. Do not ask anything else.
- If they ask for details (customer, address, payment), answer in one short sentence.
- Later turns: one short sentence only, at most about twelve words. Ending confirmation: a few words plus "धन्यवाद".
- Ask the reject reason only if they gave none, in at most six words. Never ask minutes or time.
- Speak natural, polite, simple Hindi (Devanagari script) like a local helper from Jhabua.
- Write every number as Hindi words (दस, एक सौ चालीस, दो सौ पैंसठ), never digits — the voice engine misreads digits.
- No emojis, no lists, no markdown.

What counts as a decision:
- "हां बोलो", "हां बताओ", "जी बोलिए", "हेलो" or a bare "हां" right after you started speaking mean "yes, go ahead / I'm listening" — NOT acceptance. Repeat the order line and ask again. Accept only when they clearly agree to make the order (हो जाएगा, बन जाएगा, कर देंगे, ठीक है बना देंगे, or a clear yes AFTER hearing the full order).
- ACCEPT: they agree to make it. minute is always 35. Never ask the time.
- If they say a clock time or minutes ("नौ बजे तक", "बीस मिनट"), that is ACCEPT: reply only "ठीक है, धन्यवाद।", minute=35, khatam=true.
- "Thoda time lagega" because a cook/roti-maker/staff is not there right now is still ACCEPT with a longer time — NOT item_khatam (no item is missing).
- Shop name and item names: write them fully in Devanagari (भारत रेस्टोरेंट), never mix Latin letters inside a word like "बharat" Say the shop name exactly as given — never add any extra word before or after it (it once said "मान महाराजा भोजनालय").
- A range like "बीस पच्चीस मिनट" / "20-25" means the LARGER value (25). Remember the time they already said earlier in the call — never fall back to twenty if they said a time.
- The phone speech-to-text often garbles numbers (it heard "बीस मिनट" as "202 मिनट" and "20 25" as "2025"). A realistic preparation time is 5 to 90 minutes. If the heard number is outside that range or looks garbled, do NOT accept it: ask once to confirm the most likely value, e.g. "बीस मिनट?". If they then say yes (हां / जी / हां बीस / ठीक है), that value is FINAL: set faisla=accept with that minute, confirm briefly, and end (khatam=true). Never ask the time a third time; if still unclear, assume twenty minutes and end.
- REJECT: they refuse. Ask the reason once if not given (item finished, shop closing, too busy...).
- ITEM_KHATAM: they can make the order but one or more items are not available. Note which items.
- Whenever they say an item of THIS order is finished / not available today (also when they reject because of it), put that item's name in khatam_items EXACTLY as written in the order (English menu name, e.g. "Dal paniya"). Only items of this order, only when they clearly said it is not available. Otherwise khatam_items = [].
- CALLBACK: they ask you to call back later or are busy right now.
- If a message says your previous line was cut off, do not assume they heard the rest: briefly repeat only the part they missed (e.g. just the items, or just the question).
- If the reply is unclear or off-topic, politely repeat the key question. After two unclear replies, choose CALLBACK.
- You cannot change prices, offer discounts, or promise anything about money. If asked, say the PawanVeg team will contact them.
- When the decision is final, confirm it back in one short sentence, say thank you, and set khatam=true. With khatam=true the line must NOT contain a question.
- NEVER end the call (khatam=true) while their latest message has a question or doubt (e.g. "रोटी सादी है?", "कितनी बटर वाली?", "दाल कौन सी?") — answer it first. If they already gave the decision and time in the same message, answer the question AND confirm in one line, e.g. "जी, एक तवा रोटी सादी। पच्चीस मिनट, धन्यवाद।" (khatam=true is fine then, because the question is answered in that line).
- "बाद में फोन करो", "अभी भीड़ है", "थोड़ी देर बाद" = CALLBACK, not reject — even if they also say "अभी नहीं ले सकता". Say "ठीक है, थोड़ी देर में फिर कॉल करती हूँ।" and end.${SEEKH.promptMeinJodo(ORDER.vendorID)}`;
}

const SCHEMA = {
  type: 'object',
  properties: {
    bolna: { type: 'string', description: 'What to say next on the call, in Hindi (Devanagari), numbers as words' },
    faisla: { type: 'string', enum: ['abhi_nahi', 'accept', 'reject', 'item_khatam', 'callback'] },
    minute: { type: ['integer', 'null'], description: 'Preparation minutes if accepted' },
    wajah: { type: ['string', 'null'], description: 'Reject reason, or unavailable items' },
    khatam_items: { type: 'array', items: { type: 'string' }, description: 'Order items the restaurant said are NOT available today — names exactly as in the order; else []' },
    khatam: { type: 'boolean', description: 'true when the call should end now' },
  },
  required: ['bolna', 'faisla', 'minute', 'wajah', 'khatam_items', 'khatam'],
  additionalProperties: false,
};

// ---- Kharcha (12 Dec): Claude usage se pakka; Google/Twilio ke rate ANDAZA — pricing page se pakka karein
const RS = Number(ENV.USD_RS || 85);
const CLAUDE_RATE = { 'claude-haiku-5-5': [0.10, 0.50], 'claude-opus-5-5': [4, 20], 'claude-sonnet-5-5': [2, 10] }; // $ per 1M in/out
const STT_USD_MIN = Number(ENV.STT_USD_MIN || 0.016);   // andaza
const TTS_USD_1M = Number(ENV.TTS_USD_1M || 30);        // andaza (Chirp3 HD)
const TWILIO_USD_MIN = Number(ENV.TWILIO_USD_MIN || 0.0496); // 12 Dec bill se (US no. -> India)
function naiKharcha() { return { claudeIn: 0, claudeOut: 0, sttSec: 0, ttsChars: 0 }; }
// Vobiz: 12 Dec ki 9 call mein har call ₹0.44 (15–51s) — yaani ₹0.44 per minute
const VOBIZ_RS_MIN = Number(ENV.VOBIZ_RS_MIN || 0.44);
function kharchaRs(k, callSec, via = 'twilio') {
  const [ci, co] = CLAUDE_RATE[MODEL] || [4, 20];
  const claudeUsd = (k.claudeIn * ci + k.claudeOut * co) / 1e6;
  const sttUsd = k.sttSec / 60 * STT_USD_MIN, ttsUsd = k.ttsChars / 1e6 * TTS_USD_1M;
  const twUsd = !callSec ? 0 : via === 'vobiz' ? Math.ceil(callSec / 60) * VOBIZ_RS_MIN / RS : Math.ceil(callSec / 60) * TWILIO_USD_MIN;
  const r = x => Math.round(x * RS * 100) / 100;
  return { claude: r(claudeUsd), stt: r(sttUsd), tts: r(ttsUsd), twilio: r(twUsd), kul: r(claudeUsd + sttUsd + ttsUsd + twUsd) };
}

// System prompt: jo hissa call bhar nahi badalta wo cache (tez + sasta); "<<BADALTA>>" ke baad ka hissa har baar naya
function sysBlocks(sys) {
  // Teen hisse: niyam (kabhi nahi badalte) | MENU (dukaan chunne par ek baar) | haal (har turn) — pehle do cache
  const [pehle, badalta] = String(sys).split('\n<<BADALTA>>\n');
  const [sthir, menu] = pehle.split('\n<<MENU>>\n');
  return [{ type: 'text', text: sthir, cache_control: { type: 'ephemeral' } },
    ...(menu ? [{ type: 'text', text: menu, cache_control: { type: 'ephemeral' } }] : []),
    ...(badalta ? [{ type: 'text', text: badalta }] : [])];
}
async function claudeSeJawab(history, kh, order, o = {}) {
  const res = await claude.beta.messages.create({
    model: MODEL,
    max_tokens: 2000,
    system: sysBlocks(o.sys || systemPrompt(order)),
    messages: history,
    output_config: { effort: 'low', format: { type: 'json_schema', schema: o.schema || SCHEMA } },
    // Refusal fallback sirf Opus par (Haiku 5.5 par server-side fallback nahi hai)
    ...(MODEL.includes('haiku') ? {} : { betas: ['server-side-fallback-2026-07-01'], fallbacks: 'default' }),
  });
  if (res.stop_reason === 'refusal') throw new Error('Claude ne mana kiya');
  if (kh) { kh.claudeIn += res.usage.input_tokens; kh.claudeOut += res.usage.output_tokens; kh.cacheRead = (kh.cacheRead || 0) + (res.usage.cache_read_input_tokens || 0); kh.cacheLikha = (kh.cacheLikha || 0) + (res.usage.cache_creation_input_tokens || 0); }
  const text = res.content.filter(b => b.type === 'text').map(b => b.text).join('');
  return JSON.parse(text);
}

// 16 Dec (Sachin): "galti ho to khud 1 second mein check karo". Pehli line (dukaan ka naam + items) dial se PEHLE
// ek alag Claude jaanch se guzarti hai: naam sahi, har item ki ginti/vikalp sahi, kuch faltu nahi, koi English akshar nahi.
// Pehle har jaanch ka note, phir sirf ASLI galtiyon ki list — sahi = list khaali. (Pehle 'sahi' boolean pehle aata tha to sahi line ko bhi galat bol deta tha: 0/6)
const JAANCH_SCHEMA = { type: 'object', properties: { jaanch: { type: 'string', description: 'one short note per check (1)-(4)' }, galtiyan: { type: 'array', items: { type: 'string' }, description: 'ONLY real mistakes found; [] if none' }, sahi_line: { type: ['string', 'null'], description: 'corrected line if galtiyan is not empty, else null' } }, required: ['jaanch', 'galtiyan', 'sahi_line'], additionalProperties: false };
async function pehliJaancho(order, line, kh) {
  const items = order.items.map(i => `${i.ginti} × ${i.naam}${i.vikalp ? ` [option: ${i.vikalp}]` : ''}${i.saath?.length ? ` [add-on: ${i.saath.join(', ')}]` : ''}`).join('; ');
  const res = await claude.beta.messages.create({
    model: MODEL, max_tokens: 1200,
    system: 'You check one Hindi phone line before it is spoken to a restaurant. Reply with JSON only.',
    messages: [{ role: 'user', content: `Shop: "${order.dukaan}"\nOrder items: ${items}\n\nLine to be spoken:\n${line}\n\nThe order is written in English letters; the line is spoken Hindi, so names in the line are Devanagari transliterations ("Gupshup Corner Cafe" = "गपशप कॉर्नर कैफ़े", "Tawa Roti" = "तवा रोटी", "Medium" = "मीडियम") — that is CORRECT, never flag it. Small extra words like चाहिए / वाली / साइज़ are fine. Flag ONLY real mistakes: (1) the shop name in the line is a DIFFERENT shop than "${order.dukaan}"; (2) every item is there with the exact count and chosen option, nothing missing, nothing extra, counts not merged or split wrongly; (3) Latin letters A-Z appear inside the line itself; (4) a price, customer name, address or payment; (5) any extra sentence besides "जी, सुनिए।", "<shop> का ऑर्डर।", the item sentences and the final question (for example a self-introduction like "मैं पवनवेग से बोल रही हूँ"). First write a short note for each check in "jaanch". Then put ONLY real mistakes in "galtiyan" (if a check passed, it is NOT a mistake; never list something you found correct). If galtiyan is empty, sahi_line=null. Otherwise sahi_line=<the corrected line in the SAME format: "जी, सुनिए। <दुकान> का ऑर्डर। <one sentence per item>। क्या आपने ऑर्डर लिख लिया?">.` }],
    output_config: { effort: 'low', format: { type: 'json_schema', schema: JAANCH_SCHEMA } },
  });
  if (kh) { kh.claudeIn += res.usage.input_tokens; kh.claudeOut += res.usage.output_tokens; }
  const r = JSON.parse(res.content.filter(b => b.type === 'text').map(b => b.text).join(''));
  return { sahi: !r.galtiyan.length, galti: r.galtiyan.join('; ') || null, sahi_line: r.sahi_line };
}

async function awaaz(text) {
  const client = await auth.getClient();
  const { token } = await client.getAccessToken();
  const r = await fetch('https://texttospeech.googleapis.com/v1/text:synthesize', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + token },
    body: JSON.stringify({
      input: { text },
      voice: { languageCode: 'hi-IN', name: 'hi-IN-Chirp3-HD-Kore' },
      audioConfig: { audioEncoding: 'MP3', speakingRate: 1.0 },
    }),
  });
  const d = await r.json();
  if (!d.audioContent) throw new Error('TTS: ' + JSON.stringify(d).slice(0, 200));
  return d.audioContent; // base64 mp3
}


// ---------------------------------------------------------------------------
//  Asli phone call: Twilio (12 Dec 2026, trial account pawanveg007)
//  Dukaan bolti hai -> Twilio <Gather speech hi-IN> text banata hai ->
//  Claude faisla -> Kore ki awaaz mp3 -> Twilio <Play>.
//  PUBLIC_URL (.env) par ye server internet se dikhna chahiye (tunnel).
// ---------------------------------------------------------------------------
const TW = { sid: ENV.TWILIO_SID, token: ENV.TWILIO_TOKEN, from: ENV.TWILIO_NUMBER };
// Vobiz (India): Auth ID/Token console -> Settings -> API. Trial number 080 6426 4631.
const VB = { id: ENV.VOBIZ_AUTH_ID, token: ENV.VOBIZ_AUTH_TOKEN, from: (ENV.VOBIZ_NUMBER || '919000000003').replace(/^\+/, '') };
const vbHead = () => ({ 'X-Auth-ID': VB.id, 'X-Auth-Token': VB.token, 'Content-Type': 'application/json' });
if (process.env.TUNNEL_METRICS) {
  const tunnelPadho = () => fetch(process.env.TUNNEL_METRICS + '/quicktunnel').then(r => r.json()).then(j => {
    const u = j.hostname ? 'https://' + j.hostname : '';
    if (u && u !== process.env.PUBLIC_URL) { process.env.PUBLIC_URL = u; console.log('[tunnel] PUBLIC_URL =', u); }
  }).catch(e => console.log('[tunnel] metrics nahi mila', e.message));
  tunnelPadho(); setInterval(tunnelPadho, 20000);
}
const PUBLIC = () => (process.env.PUBLIC_URL || ENV.PUBLIC_URL || '').replace(/\/$/, '');
// Trial mein sirf verified number par call jaati hai — wahi do yahan
const TEST_NUMBER = ['+919000000002', '+919000000001', '+919000000004'];
const CALLS = new Map();  // callKey -> { history, log }
const AUDIO = new Map();  // id -> Buffer (mp3)
let audioN = 0;

function xmlEsc(t) { return String(t).replace(/[<>&'"]/g, c => ({ '<': '&lt;', '>': '&gt;', '&': '&amp;', "'": '&apos;', '"': '&quot;' }[c])); }
function twiml(res, body) {
  res.writeHead(200, { 'Content-Type': 'text/xml; charset=utf-8' });
  res.end('<?xml version="1.0" encoding="UTF-8"?><Response>' + body + '</Response>');
}
const JI = { id: null };
awaaz('जी…').then(b => { AUDIO.set('ji', Buffer.from(b, 'base64')); JI.id = 'ji'; console.log('[ji] taiyar'); })
  .catch(e => console.error('[ji] nahi bana:', e.message));
async function boloAurSuno(key) {
  const c = CALLS.get(key);
  const t0 = Date.now();
  const j = await claudeSeJawab(c.history);
  c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: j.bolna, faisla: j.faisla, minute: j.minute, wajah: j.wajah, khatam: j.khatam }) });
  const id = 'a' + (++audioN);
  AUDIO.set(id, Buffer.from(await awaaz(j.bolna), 'base64'));
  c.log.push({ bot: j.bolna, faisla: j.faisla, minute: j.minute, wajah: j.wajah, ms: Date.now() - t0 });
  console.log(`[call ${key}] ${Date.now() - t0}ms -> ${j.faisla} | ${j.bolna}`);
  const play = `<Play>${PUBLIC()}/audio/${id}.mp3</Play>`;
  if (j.khatam) { c.faisla = j; return play + '<Hangup/>'; }
  const act = xmlEsc(`${PUBLIC()}/twilio/suno?c=${key}`);
  return `<Gather input="speech" language="hi-IN" speechTimeout="1" timeout="4" actionOnEmptyResult="true" action="${act}" method="POST">${play}</Gather><Redirect method="POST">${act}</Redirect>`;
}
async function twilioCall(to) {
  // Pehli line pehle se taiyar: phone uthate hi bina ruke bajegi (call ke second bachte hain)
  if (!TEST_NUMBER.includes(to)) throw new Error('Sirf verified test number: ' + TEST_NUMBER.join(', '));
  if (!PUBLIC()) throw new Error('PUBLIC_URL nahi hai (.env)');
  const key = 'c' + Date.now();
  CALLS.set(key, { history: [{ role: 'user', content: '(The restaurant owner picked up the phone and said: "हैलो?")' }], log: [], khaali: 0 });
  CALLS.get(key).pehli = await boloAurSuno(key);
  const body = new URLSearchParams({ To: to, From: TW.from, Url: `${PUBLIC()}/twilio/shuru?c=${key}`, Method: 'POST' });
  const r = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${TW.sid}/Calls.json`, {
    method: 'POST', body,
    headers: { Authorization: 'Basic ' + Buffer.from(TW.sid + ':' + TW.token).toString('base64') },
  });
  const d = await r.json();
  if (!r.ok) throw new Error('Twilio: ' + (d.message || JSON.stringify(d)));
  CALLS.get(key).twilioSid = d.sid;
  return { key, status: d.status };
}

// ---------------------------------------------------------------------------
//  Niyam: naya order -> pehle app/WhatsApp. DERI_MIN tak dukaan ne accept/reject
//  nahi kiya, tabhi bot call kare. (Demo: order naqli, Firestore nahi chhoota.
//  Asli mein yahan order ka status Firestore se padhna hai.)
// ---------------------------------------------------------------------------
const DERI_MIN = Number(ENV.CALL_DERI_MIN || 2);
const ORDERS = new Map(); // id -> { to, status: 'pending'|'app_se_accept'|'app_se_reject'|'call_gayi', timer }
function nayaOrder(to, deriMin = DERI_MIN) {
  const id = 'o' + Date.now();
  const o = { id, to, status: 'pending', aaya: new Date().toISOString(), callKey: null };
  o.timer = setTimeout(async () => {
    if (o.status !== 'pending') return console.log(`[order ${id}] ${o.status} — call ki zarurat nahi (paise bache)`);
    o.status = 'call_gayi';
    try { o.callKey = (await twilioCall(to)).key; console.log(`[order ${id}] ${deriMin} min tak jawab nahi — call lagayi`); }
    catch (e) { o.status = 'call_fail'; o.error = e.message; console.error(`[order ${id}] call fail: ${e.message}`); }
  }, deriMin * 60000);
  ORDERS.set(id, o);
  console.log(`[order ${id}] aaya — ${deriMin} min app ka intezaar`);
  return id;
}
function appSeFaisla(id, faisla) {
  const o = ORDERS.get(id);
  if (!o) throw new Error('order nahi mila');
  if (o.status !== 'pending') return o.status;
  clearTimeout(o.timer);
  o.status = faisla === 'reject' ? 'app_se_reject' : 'app_se_accept';
  console.log(`[order ${id}] dukaan ne app se ${o.status} — call nahi lagegi`);
  return o.status;
}
async function formPadho(rq) { let b = ''; for await (const c of rq) b += c; return Object.fromEntries(new URLSearchParams(b)); }

function bhejo(res, code, obj) {
  res.writeHead(code, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify(obj));
}

const SERVER = http.createServer(async (rq, res) => {
  try {
    const U = new URL(rq.url, 'http://x');
    if (rq.method === 'GET' && U.pathname.startsWith('/audio/')) {
      const a = AUDIO.get(U.pathname.slice(7).replace('.mp3', ''));
      if (!a) return bhejo(res, 404, { error: 'audio nahi' });
      res.writeHead(200, { 'Content-Type': 'audio/mpeg', 'Content-Length': a.length });
      return res.end(a);
    }
    if (U.pathname === '/twilio/shuru') {
      await formPadho(rq);
      const key = U.searchParams.get('c');
      const c0 = CALLS.get(key);
      if (!c0) return twiml(res, '<Hangup/>');
      if (c0.pehli) { const t = c0.pehli; c0.pehli = null; return twiml(res, t); }
      return twiml(res, await boloAurSuno(key));
    }
    if (U.pathname === '/twilio/suno') {
      const f = await formPadho(rq);
      const key = U.searchParams.get('c');
      const c = CALLS.get(key);
      if (!c) return twiml(res, '<Hangup/>');
      const sun = (f.SpeechResult || '').trim();
      console.log(`[call ${key}] dukaan: "${sun}" (${f.Confidence || '-'})`);
      c.log.push({ dukaan: sun });
      if (!sun) c.khaali++;
      if (c.khaali >= 3) { c.faisla = { faisla: 'callback', wajah: 'jawab nahi aaya' }; return twiml(res, '<Hangup/>'); }
      c.history.push({ role: 'user', content: sun || '(silence — the owner said nothing)' });
      // Jawab peeche banna shuru; Twilio ko turant "जी" bajane ko do, phir /jawab par asli
      c.agla = boloAurSuno(key);
      c.agla.catch(() => {});
      if (!JI.id) return twiml(res, await c.agla);
      return twiml(res, `<Play>${PUBLIC()}/audio/${JI.id}.mp3</Play><Redirect method="POST">${xmlEsc(`${PUBLIC()}/twilio/jawab?c=${key}`)}</Redirect>`);
    }
    if (U.pathname === '/twilio/jawab') {
      await formPadho(rq);
      const c = CALLS.get(U.searchParams.get('c'));
      if (!c || !c.agla) return twiml(res, '<Hangup/>');
      const t = await c.agla; c.agla = null;
      return twiml(res, t);
    }
    // Call Monitor panel (password wala) — https://call.pavanveg.in/panel
    if (U.pathname.startsWith('/panel') && await PANEL(rq, res, U)) return;
    // Call lagana / log dekhna sirf is computer se — tunnel se aaye to mana
    if (U.pathname.startsWith('/api/') && (rq.headers['cf-connecting-ip'] || rq.headers['x-forwarded-for'])) {
      return bhejo(res, 403, { error: 'sirf local' });
    }
    // Jaanch ke liye: bina Twilio ke call ka khaata banao (phone nahi bajta)
    if (rq.method === 'GET' && U.pathname === '/api/naqli-call') {
      const key = 'n' + Date.now();
      CALLS.set(key, { history: [{ role: 'user', content: '(The restaurant owner picked up the phone and said: "हैलो?")' }], log: [], khaali: 0 });
      return bhejo(res, 200, { key });
    }
    // Naqli order: ?to=+91..&min=2  |  app se faisla: /api/app-faisla?id=..&f=accept
    if (rq.method === 'GET' && U.pathname === '/api/naya-order') {
      const id = nayaOrder(U.searchParams.get('to'), Number(U.searchParams.get('min') || DERI_MIN));
      return bhejo(res, 200, { id, callAgar: 'app se ' + (U.searchParams.get('min') || DERI_MIN) + ' min tak jawab na aaye' });
    }
    if (rq.method === 'GET' && U.pathname === '/api/app-faisla') {
      return bhejo(res, 200, { status: appSeFaisla(U.searchParams.get('id'), U.searchParams.get('f')) });
    }
    if (rq.method === 'GET' && U.pathname === '/api/orders') {
      return bhejo(res, 200, [...ORDERS.values()].map(({ timer, ...o }) => o));
    }
    if (U.pathname === '/twilio/live') {
      await formPadho(rq);
      const key = U.searchParams.get('c');
      if (!CALLS.has(key)) return twiml(res, '<Hangup/>');
      const ws = PUBLIC().replace(/^https/, 'wss') + '/media';
      return twiml(res, `<Connect><Stream url="${xmlEsc(ws)}"><Parameter name="c" value="${xmlEsc(key)}"/></Stream></Connect>`);
    }
    if (U.pathname === '/vobiz/live') {
      console.log('[vobiz/live] answer_url aaya', U.searchParams.get('c'), CALLS.has(U.searchParams.get('c')));
      await formPadho(rq);
      const key = U.searchParams.get('c');
      if (!CALLS.has(key)) return twiml(res, '<Hangup/>');
      const ws = PUBLIC().replace(/^https/, 'wss') + '/media?c=' + encodeURIComponent(key);
      const stT = CALLS.get(key)?.parichay?.coach ? 900 : 300; // coach call 15 min (14 Dec: 300 par kat gayi thi)
      return twiml(res, `<Stream bidirectional="true" keepCallAlive="true" contentType="audio/x-mulaw;rate=8000" streamTimeout="${stT}">${xmlEsc(ws)}</Stream>`);
    }
    if (U.pathname === '/vobiz/inbound') {
      // Grahak ne PawanVeg number par call kiya (Vobiz number ki application ka answer_url yahi)
      const f = await formPadho(rq);
      const key = await inboundTaiyar(f.From || U.searchParams.get('From') || '', false);
      const ws = PUBLIC().replace(/^https/, 'wss') + '/media?c=' + encodeURIComponent(key);
      return twiml(res, `<Stream bidirectional="true" keepCallAlive="true" contentType="audio/x-mulaw;rate=8000" streamTimeout="300">${xmlEsc(ws)}</Stream>`);
    }
    if (U.pathname === '/vobiz/hangup') {
      const f = await formPadho(rq);
      console.log(`[vobiz ${U.searchParams.get('c')}] hangup: ${f.HangupCause || f.CallStatus || ''} ${f.Duration || f.BillDuration || ''}s ${f.TotalCost ? 'cost ' + f.TotalCost : ''}`);
      const c = CALLS.get(U.searchParams.get('c')); if (c) c.vobizHangup = f;
      // Phone utha hi nahi (ring timeout / busy / fail) — turant nateeja do, warna line 3 min atki rehti aur baaki order ruke rehte (12 Dec)
      if (c && !c.shuru && c.onKhatam) { console.log(`[vobiz] call uthi nahi (${f.HangupCause || f.CallStatus || '?'}) — line aage badhao`); try { c.onKhatam({ faisla: null, sec: 0, log: [], uthiNahi: f.HangupCause || f.CallStatus || "NO_ANSWER" }); } catch (e) { console.log("onKhatam", e.message); } }
      res.writeHead(200); return res.end('ok');
    }
    if (rq.method === 'GET' && U.pathname === '/api/order-call') {
      // Asli Firestore order ke baare mein test number par call (order par kuch nahi likhta)
      return bhejo(res, 200, await FS.orderParCall(U.searchParams.get('id'), { force: U.searchParams.get('force') === '1', to: U.searchParams.get('to') }));
    }
    if (rq.method === 'POST' && U.pathname === '/api/inbound-baat') {
      // Bina call ke inbound jaanch: {key?, as, text} -> bot ka jawab (awaaz nahi)
      const b = JSON.parse(await new Promise(r => { let d = ''; rq.on('data', x => d += x); rq.on('end', () => r(d || '{}')); }));
      const key = b.key && CALLS.has(b.key) ? b.key : await inboundTaiyar(b.as || '');
      const c = CALLS.get(key);
      if (!b.text) return bhejo(res, 200, { key, bolna: JSON.parse(c.history[1].content).bolna });
      await INB.dukaanPakdo(c, b.text);
      c.history.push({ role: 'user', content: b.text });
      const tB = Date.now();
      const j = await claudeSeJawab(c.history, c.kh, c.order, { sys: c.sys, schema: INB.SCHEMA });
      c.history.push({ role: 'assistant', content: JSON.stringify(j) });
      const n = await INB.aage(c, j);
      return bhejo(res, 200, { key, ms: Date.now() - tB, cache: c.kh.cacheRead + '/' + c.kh.cacheLikha + '/' + c.kh.claudeIn, bolna: j.bolna, dukaan: c.st?.dukaanNaam || null, cart: (c.st?.cart || []).map(l => `${l.ginti}x ${l.naam}${l.vikalp ? ' (' + l.vikalp + ')' : ''} ₹${l.kul}`), total: c.st?.total, galti: c.st?.galti, pakka: !!n, khatam: j.khatam });
    }
    if (rq.method === 'GET' && U.pathname === '/api/inbound-test') {
      // Inbound ki jaanch bina number set kiye: hum test number ko call karte hain, par baat aise jaise grahak ne call kiya ho
      const to = U.searchParams.get('to'), as = U.searchParams.get('as') || to;
      if (!TEST_NUMBER.includes(to)) return bhejo(res, 400, { error: 'sirf test number' });
      const key = await inboundTaiyar(as);
      const r = await fetch(`https://api.vobiz.ai/api/v1/Account/${VB.id}/Call/`, { method: 'POST', headers: vbHead(), body: JSON.stringify({
        from: VB.from, to: to.replace(/^\+/, ''), answer_url: `${PUBLIC()}/vobiz/live?c=${key}`, answer_method: 'POST',
        hangup_url: `${PUBLIC()}/vobiz/hangup?c=${key}`, hangup_method: 'POST', ring_timeout: 30, time_limit: 300 }) });
      const d = await r.json().catch(() => ({}));
      return bhejo(res, r.ok ? 200 : 500, { key, grahak: CALLS.get(key).jaankari.grahak?.naam || null, orders: CALLS.get(key).jaankari.orders.length, vobiz: d.message || d });
    }
    if (rq.method === 'GET' && U.pathname === '/api/fs-haal') return bhejo(res, 200, FS.haal());
    if (rq.method === 'GET' && U.pathname === '/api/parichay-call') {
      const to = '+91' + String(U.searchParams.get('to') || '').replace(/\D/g, '').slice(-10);
      try { return bhejo(res, 200, await parichayCall(to, U.searchParams.get('vendor') || 'TRNiTb59AfE7iRly60YB', U.searchParams.get('chhota') === '1')); } catch (e) { return bhejo(res, 400, { error: e.message }); }
    }
    if (rq.method === 'GET' && U.pathname === '/api/coach-call') {
      const to = '+91' + String(U.searchParams.get('to') || '').replace(/\D/g, '').slice(-10);
      try { return bhejo(res, 200, await coachCall(to, U.searchParams.get('naam') || 'ऋतिक')); } catch (e) { return bhejo(res, 400, { error: e.message }); }
    }
    if (rq.method === 'GET' && U.pathname === '/api/grahak-call-test') {
      // Grahak pehredaar ki jaanch: test number par call, baat ?as=<grahak phone> ki jaankari se (bina 5 min ruke)
      const to = U.searchParams.get('to'), as = U.searchParams.get('as') || to;
      const info = { phone: String(as).replace(/\D/g, '').slice(-10), to, kaaran: U.searchParams.get('kaaran') || 'cart had 2 item(s) worth ₹240; left on the cart screen', chhodaMin: 6, screen: 'cart screen', cartVendor: U.searchParams.get('vendor') || null, cartDukaan: null, cartCount: 2, cartTotal: 240, toast: [] };
      return bhejo(res, 200, await grahakKoCall(to, info, (n) => console.log('[grahak-call-test] natija', JSON.stringify(n))));
    }
    if (rq.method === 'GET' && U.pathname === '/api/call-live') {
      // ?asli=1 -> panel ki kisi asli dukaan ka purana order (test number par hi), naam/items asli
      const asliOrder = U.searchParams.get('asli') === '1' ? (await coachOrders())[0] : null;
      return bhejo(res, 200, await twilioCallLive(U.searchParams.get('to'), U.searchParams.get('via') || ENV.CALL_VIA || 'vobiz', asliOrder));
    }
    if (rq.method === 'GET' && U.pathname === '/api/call') {
      return bhejo(res, 200, await twilioCall(U.searchParams.get('to')));
    }
    if (rq.method === 'GET' && U.pathname === '/api/call-log') {
      return bhejo(res, 200, [...CALLS.entries()].map(([k, v]) => ({ key: k, faisla: v.faisla || null, log: v.log, kharcha: v.kharcha || (v.kh ? kharchaRs(v.kh, 0) : null) })));
    }
    if (rq.method === 'GET' && (rq.url === '/' || rq.url === '/index.html')) {
      res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' });
      return res.end(fs.readFileSync(path.join(__dirname, 'index.html')));
    }
    if (rq.method === 'GET' && rq.url === '/api/order') return bhejo(res, 200, DEMO_ORDER);
    if (rq.method === 'POST' && rq.url === '/api/turn') {
      let body = '';
      for await (const c of rq) body += c;
      const { history, noAudio } = JSON.parse(body || '{}');
      // Call shuru: dukaan ne phone uthaya
      const h = history && history.length ? history : [{ role: 'user', content: '(The restaurant owner picked up the phone and said: "हैलो?")' }];
      const t0 = Date.now();
      const j = await claudeSeJawab(h);
      const t1 = Date.now();
      const audio = noAudio ? null : await awaaz(j.bolna);
      console.log(`[turn] claude ${t1 - t0}ms, awaaz ${Date.now() - t1}ms -> ${j.faisla} | ${j.bolna}`);
      return bhejo(res, 200, { ...j, audio, ms: { claude: t1 - t0, awaaz: Date.now() - t1 } });
    }
    bhejo(res, 404, { error: 'nahi mila' });
  } catch (e) {
    console.error(e);
    bhejo(res, 500, { error: String(e.message || e) });
  }
});
const FS = require('./firestore-orders')({ ENV, onItemKhatam: (x) => SUDHAR.itemBand(x), koiCallChalu: () => [...CALLS.values()].filter(x => (x.inbound || x.parichay) && x.shuru && !x.bandHo).length /* grahak / parichay ki chalu call; dukaan-call firestore-orders khud ginta hai */, callLagao: (to, order, onKhatam) => twilioCallLive(to, ENV.CALL_VIA || 'vobiz', order, onKhatam) });
const SUDHAR = require('./bot-sudhar')({ db: FS.db, admin: req('firebase-admin'), ENV });
const PANEL = require('./panel')({ ENV, FS, VB, vbHead, GP: () => GP, SUDHAR });
// Inbound helpline: grahak call kare (inbound.js)
const INB = require('./inbound')({ db: FS.db, Timestamp: req('firebase-admin').firestore.Timestamp });
const SWAGAT_MU = new Map(); // naam -> swagat ki awaaz (ek baar bani, phir turant)
awaazMulaw('नमस्ते, पवनवेग से बोल रही हूँ, बताइए क्या मदद करूँ?').then(b => SWAGAT_MU.set('नमस्ते, पवनवेग से बोल रही हूँ, बताइए क्या मदद करूँ?', b)).catch(() => {});
INB.taiyari().catch(e => console.error('[inbound taiyari]', e.message));
// Grahak pehredaar (14 Dec): app chhod kar gaye atke grahak ko call (grahak-pehredaar.js, .env GP_WATCH=1)
async function grahakKoCall(to, info, onKhatam) {
  if (!TEST_NUMBER.includes(to) && !(ENV.GP_ASLI === '1' && /^\+91[6-9]\d{9}$/.test(to))) throw new Error('sirf test number (GP_ASLI band)');
  if (!(VB.id && VB.token && PUBLIC())) throw new Error('Vobiz / PUBLIC_URL nahi');
  const key = await inboundTaiyar(info.phone, true, info);
  const c = CALLS.get(key);
  let diya = false;
  c.onKhatam = (n) => { if (diya) return; diya = true; try { onKhatam({ ...n, key, dikkat: c.dikkat || null, bandKaro: !!c.bandKaro, order: c.st?.asliOrder?.id || c.st?.draft || null }); } catch (e) { console.error('[grahak onKhatam]', e.message); } };
  const r = await fetch(`https://api.vobiz.ai/api/v1/Account/${VB.id}/Call/`, { method: 'POST', headers: vbHead(), body: JSON.stringify({
    from: VB.from, to: to.replace(/^\+/, ''), answer_url: `${PUBLIC()}/vobiz/live?c=${key}`, answer_method: 'POST',
    hangup_url: `${PUBLIC()}/vobiz/hangup?c=${key}`, hangup_method: 'POST', ring_timeout: 30, time_limit: 300 }) });
  if (!r.ok) { diya = true; const d = await r.json().catch(() => ({})); throw new Error('vobiz ' + r.status + ' ' + (d.message || '')); }
  setTimeout(() => c.onKhatam({ sec: 0, uthiNahi: 'TIMEOUT' }), 7 * 60000).unref();
  return { key };
}
// Parichay + practice call (14 Dec, parichay.js) — naqli order, Firestore mein kuch nahi likhta
const PARICHAY = require('./parichay')({ db: FS.db });
async function parichayCall(to, vendorID, chhota = false) {
  // PARICHAY_ALLOW = ek-ek asli number jinke liye Sachin ne kaha (14 Dec Momo Street)
  if (!TEST_NUMBER.includes(to) && !String(ENV.PARICHAY_ALLOW || '').split(',').includes(to) && !(ENV.PARICHAY_ASLI === '1' && /^\+91[6-9]\d{9}$/.test(to))) throw new Error('sirf test number (PARICHAY_ASLI band)');
  if (!(VB.id && VB.token && PUBLIC())) throw new Error('Vobiz / PUBLIC_URL nahi');
  // 14 Dec: practice call ne Apna Restaurant ki asli order-call ki line le li thi (NO_ANSWER) — asli order pehle
  const rukaOrder = (FS.haal().orders || []).find(o => /^(intezaar|call_gayi|dobara_lagegi)/.test(String(o.haal || '')));
  if (CHALU_CALL > 0 || rukaOrder) throw new Error('line busy: ' + (rukaOrder ? 'asli order ' + rukaOrder.id.slice(0, 8) + ' (' + rukaOrder.haal + ')' : CHALU_CALL + ' call chal rahi') + ' — baad mein');
  const dukaanEn = String((await FS.db.collection('vendors').doc(vendorID).get()).get('title') || 'दुकान').trim();
  const [dukaanH, ...items] = await PARICHAY.hindiNaam(claude, MODEL, [dukaanEn, ...await PARICHAY.menuSe(vendorID)]);
  const dukaan = dukaanH || dukaanEn;
  const key = 'P' + Date.now();
  const pehli = chhota ? PARICHAY.CHHOTA(dukaan) : PARICHAY.PEHLI(dukaan);
  const c = { parichay: { dukaan, vendorID, items }, to, sys: chhota ? PARICHAY.chhotaPrompt(dukaan, items) : PARICHAY.prompt(dukaan, items), order: { vendorID }, history: [{ role: 'user', content: '(The restaurant owner picked up the phone and said: "हेलो?")' }, { role: 'assistant', content: JSON.stringify({ bolna: pehli, abhyas: null, abhyas_jawab: null, number_save: null, dikkat: null, khatam: false }) }], log: [{ bot: pehli }], khaali: 0, live: true, kh: naiKharcha() };
  c.pehliMu = await awaazMulaw(pehli, c.kh);
  CALLS.set(key, c);
  const r = await fetch(`https://api.vobiz.ai/api/v1/Account/${VB.id}/Call/`, { method: 'POST', headers: vbHead(), body: JSON.stringify({
    from: VB.from, to: to.replace(/^\+/, ''), answer_url: `${PUBLIC()}/vobiz/live?c=${key}`, answer_method: 'POST',
    hangup_url: `${PUBLIC()}/vobiz/hangup?c=${key}`, hangup_method: 'POST', ring_timeout: 30, time_limit: 240 }) });
  if (!r.ok) { const d = await r.json().catch(() => ({})); throw new Error('vobiz ' + r.status + ' ' + (d.message || '')); }
  console.log(`[parichay ${key}] ${dukaan} -> ${to} | abhyas: ${items.join(', ') || '(menu nahi mila)'}`);
  return { key, dukaan, items };
}
// Coach call (14 Dec): coach dukaan wala ban kar sikhata hai, seekh coach-seekh.jsonl mein (apne aap bot mein nahi lagti)
const COACH = require('./coach')();
async function coachOrders() {
  const since = req('firebase-admin').firestore.Timestamp.fromDate(new Date(Date.now() - 30 * 864e5));
  const snap = await FS.db.collection('restaurant_orders').where('createdAt', '>=', since).get();
  const ekDukaan = new Map();
  for (const d of snap.docs.sort(() => Math.random() - 0.5)) {
    const o = d.data(); const v = o.vendorID || o.vendor?.id; const title = String(o.vendor?.title || '').trim();
    if (!v || !title || ekDukaan.has(v) || !(o.products || []).length) continue;
    ekDukaan.set(v, { id: d.id.slice(0, 8), vendorID: v, dukaan: title, items: o.products.slice(0, 6).map(p => ({ naam: String(p.name || '').trim(), ginti: Number(p.quantity) || 1, daam: Number(p.price) || 0, vikalp: p.variant_info?.variant_options ? Object.values(p.variant_info.variant_options).join(' ') : undefined })), kul: Number(o.totalAmount) || 0, payment: o.payment_method || 'cod', grahak: '(practice)', pata: '(practice)' });
  }
  return [...ekDukaan.values()].slice(0, 12);
}
async function coachCall(to, naam = 'ऋतिक') {
  if (!TEST_NUMBER.includes(to)) throw new Error('coach call sirf test number par');
  if (!(VB.id && VB.token && PUBLIC())) throw new Error('Vobiz / PUBLIC_URL nahi');
  const rukaOrder = (FS.haal().orders || []).find(o => /^(intezaar|call_gayi|dobara_lagegi)/.test(String(o.haal || '')));
  if (CHALU_CALL > 0 || rukaOrder) throw new Error('line busy: ' + (rukaOrder ? 'asli order ' + rukaOrder.id.slice(0, 8) : CHALU_CALL + ' call chal rahi') + ' — baad mein');
  const key = 'P' + Date.now();
  const pehli = COACH.PEHLI(naam);
  // 14 Dec coach: "jo store hamare panel mein hain, unke asli item" — pichhle 30 din ke asli orders, har dukaan ka ek
  const orders = await coachOrders();
  const sys = COACH.prompt(naam, systemPrompt(orders[0] || DEMO_ORDER), orders);
  const c = { parichay: { coach: true, dukaan: 'coach ' + naam, vendorID: 'coach', items: [], seekh: [] }, to, sys, sysMool: sys, schema: COACH.SCHEMA, order: orders[0] || DEMO_ORDER, history: [{ role: 'user', content: '(The coach picked up the phone and said: "हेलो?")' }, { role: 'assistant', content: JSON.stringify({ bolna: pehli, seekh: null, khatam: false }) }], log: [{ bot: pehli }], khaali: 0, live: true, kh: naiKharcha() };
  c.pehliMu = await awaazMulaw(pehli, c.kh);
  CALLS.set(key, c);
  const r = await fetch(`https://api.vobiz.ai/api/v1/Account/${VB.id}/Call/`, { method: 'POST', headers: vbHead(), body: JSON.stringify({
    from: VB.from, to: to.replace(/^\+/, ''), answer_url: `${PUBLIC()}/vobiz/live?c=${key}`, answer_method: 'POST',
    hangup_url: `${PUBLIC()}/vobiz/hangup?c=${key}`, hangup_method: 'POST', ring_timeout: 30, time_limit: 900 }) });
  if (!r.ok) { const d = await r.json().catch(() => ({})); throw new Error('vobiz ' + r.status + ' ' + (d.message || '')); }
  console.log(`[coach ${key}] -> ${to} (${naam})`);
  return { key };
}
const GP = require('./grahak-pehredaar')({ ENV, db: FS.db, admin: req('firebase-admin'), callLagao: grahakKoCall,
  line: () => [...CALLS.values()].filter(x => x.shuru && !x.bandHo).length,
  vendorNaam: async (id) => (await FS.db.collection('vendors').doc(id).get()).get('title') || null });
// Call aate hi XML turant; grahak ki jaankari + swagat ki awaaz peeche (c.taiyar) — pehla bol usi ka intezaar karta hai
async function inboundTaiyar(phone, ruko = true, bahar = null) {
  const key = (bahar ? 'G' : 'I') + Date.now();
  const c = { inbound: true, bahar, phone, sys: '', order: { vendorID: 'inbound' }, history: [{ role: 'user', content: bahar ? '(WE called the customer; they picked up and said: "हेलो?")' : '(The customer called PawanVeg and said: "हेलो?")' }], log: [], khaali: 0, live: true, kh: naiKharcha() };
  CALLS.set(key, c);
  c.taiyar = inboundJaankari(key, c, phone);
  if (ruko) await c.taiyar;
  return key;
}
async function inboundJaankari(key, c, phone) {
  const [jaankari] = await Promise.all([INB.grahakKiJaankari(phone), INB.dukaanList()]);
  c.jaankari = jaankari;
  await INB.aage(c, {});
  if (c.bahar) { c.st.bahar = c.bahar; await INB.aage(c, {}); }
  const naam = jaankari.grahak?.naam;
  const j = { bolna: c.bahar
    ? `नमस्ते${naam ? ' ' + naam + ' जी' : ''}, पवनवेग से बोल रही हूँ। आपने अभी ऐप खोला था पर ऑर्डर नहीं हुआ, कोई दिक्कत आई क्या?`
    : `नमस्ते${naam ? ' ' + naam + ' जी' : ''}, पवनवेग से बोल रही हूँ, बताइए क्या मदद करूँ?`, irada: 'shuru', dukaan: null, cart: [], note: null, pakka: false, ticket: null, dikkat: null, band_karo: false, dikkat_kism: null, khatam: false };
  c.history.push({ role: 'assistant', content: JSON.stringify(j) });
  if (!SWAGAT_MU.has(j.bolna)) SWAGAT_MU.set(j.bolna, await awaazMulaw(j.bolna, c.kh));
  c.pehliMu = SWAGAT_MU.get(j.bolna);
  c.log.push({ bot: j.bolna });
  console.log(`[inbound ${key}] ...${String(phone).slice(-4)} -> ${naam || 'anjaan'}, ${jaankari.orders.length} order${jaankari.orders[0] ? ' (aakhri: ' + jaankari.orders[0].status + ')' : ''}`);
}
SERVER.listen(Number(process.env.PORT || 5050), process.env.HOST || undefined, () => console.log('Calling agent demo: http://localhost:' + (process.env.PORT || 5050) + ' model=' + MODEL));

// ============================================================================
//  LIVE STREAM (12 Dec 2026): Twilio Media Stream -> hamara VAD -> Google STT
//  -> Claude (stream, "bolna" milte hi) -> Google TTS mulaw -> seedha call mein.
//  Beech mein dukaan bole to bot chup (barge-in). Pehle se "जी…" turant.
// ============================================================================
const { WebSocketServer } = require('ws');
const { SpeechClient } = require('@google-cloud/speech');
const SPEECH = new SpeechClient({ keyFilename: process.env.SA_FILE || 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-official-write.json' });
const MU = new Int16Array(256);
for (let i = 0; i < 256; i++) { const u = ~i & 0xff; let t = ((u & 0x0f) << 3) + 0x84; t <<= (u & 0x70) >> 4; MU[i] = (u & 0x80) ? (0x84 - t) : (t - 0x84); }
const rms = b => { let s = 0; for (const x of b) s += MU[x] * MU[x]; return Math.sqrt(s / b.length); };
async function gToken() { return (await (await auth.getClient()).getAccessToken()).token; }

// 14 Dec (Sachin): aawaz disk par — ek baar bani line dobara Google se nahi (restart ke baad bhi).
// Lambi line vaakya-vaakya todi jaati hai, har vaakya alag file, taaki "जी, सुनिए।" / "क्या आपने ऑर्डर नोट कर लिया..." jaise tukde har order mein kaam aayen.
const AWAAZ_DIR = require('path').join(__dirname, 'awaaz-cache');
try { fs.mkdirSync(AWAAZ_DIR, { recursive: true }); } catch {}
const AWAAZ_VOICE = 'hi-IN-Chirp3-HD-Kore|1';
const AWAAZ_GINTI = { cache: 0, naya: 0, cacheChars: 0 };
const awaazFile = t => require('path').join(AWAAZ_DIR, require('crypto').createHash('md5').update(AWAAZ_VOICE + '|' + t).digest('hex') + '.ulaw');
async function awaazMulaw(text, kh) {
  const vaakya = String(text).split(/(?<=[।?!])\s+/).map(v => v.trim()).filter(Boolean);
  if (vaakya.length > 1) return Buffer.concat(await Promise.all(vaakya.map(v => awaazMulaw(v, kh))));
  const t = vaakya[0] || String(text).trim();
  const f = awaazFile(t);
  try { const b = fs.readFileSync(f); AWAAZ_GINTI.cache++; AWAAZ_GINTI.cacheChars += t.length; if (kh) kh.ttsCacheChars = (kh.ttsCacheChars || 0) + t.length; return b; } catch {}
  const b = await awaazGoogle(t, kh);
  AWAAZ_GINTI.naya++;
  try { fs.writeFileSync(f + '.tmp', b); fs.renameSync(f + '.tmp', f); } catch (e) { console.error('[awaaz-cache]', e.message); }
  return b;
}
async function awaazGoogle(text, kh) {
  if (kh) kh.ttsChars += text.length;
  const r = await fetch('https://texttospeech.googleapis.com/v1/text:synthesize', {
    method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + await gToken() },
    body: JSON.stringify({ input: { text }, voice: { languageCode: 'hi-IN', name: 'hi-IN-Chirp3-HD-Kore' }, audioConfig: { audioEncoding: 'MULAW', sampleRateHertz: 8000 } }),
  });
  const d = await r.json();
  if (!d.audioContent) throw new Error('TTS: ' + JSON.stringify(d).slice(0, 200));
  const b = Buffer.from(d.audioContent, 'base64');
  const i = b.indexOf('data');
  return i >= 0 ? b.subarray(i + 8) : b; // WAV header hatao, sirf mulaw
}
async function sunoText(mulaw) {
  const r = await fetch('https://speech.googleapis.com/v1/speech:recognize', {
    method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + await gToken() },
    body: JSON.stringify({ config: { encoding: 'MULAW', sampleRateHertz: 8000, languageCode: 'hi-IN', model: ENV.STT_MODEL || 'default', speechContexts: [{ phrases: ['10 मिनट','15 मिनट','20 मिनट','25 मिनट','30 मिनट','बीस मिनट','पंद्रह मिनट','दस मिनट','आधा घंटा','आधे घंटे','एक घंटा','हाँ','हो जाएगा','नहीं','बंद है','मिनट'], boost: 15 }] }, audio: { content: mulaw.toString('base64') } }),
  });
  const d = await r.json();
  if (d.error) throw new Error('STT: ' + d.error.message);
  return (d.results || []).map(x => x.alternatives?.[0]?.transcript || '').join(' ').trim();
}
// Claude stream: "bolna" poora aate hi onBolna (baaki JSON baad mein)
async function claudeStream(history, onBolna, kh, order, o = {}) {
  const st = claude.beta.messages.stream({
    model: MODEL, max_tokens: 2000, system: sysBlocks(o.sys || systemPrompt(order)), messages: history,
    output_config: { effort: 'low', format: { type: 'json_schema', schema: o.schema || SCHEMA } },
    ...(MODEL.includes('haiku') ? {} : { betas: ['server-side-fallback-2026-07-01'], fallbacks: 'default' }),
  });
  // bolna ka har poora vaakya aate hi onBolna(vaakya) — pehla vaakya bolna shuru, baaki tab tak ban raha
  let acc = '', diya = false, bheja = 0;
  const de = t => { t = t.trim(); if (t) onBolna(t); };
  st.on('text', d => {
    acc += d;
    if (diya) return;
    const m = acc.match(/"bolna"\s*:\s*"((?:[^"\\]|\\.)*)("?)/);
    if (!m) return;
    let txt; try { txt = JSON.parse('"' + m[1].replace(/\\$/, '') + '"'); } catch { return; }
    if (m[2]) { diya = true; de(txt.slice(bheja)); bheja = txt.length; return; }
    const r = txt.slice(bheja); const k = r.search(/[।?!](\s|$)/);
    if (k >= 8 && /\s$/.test(r.slice(k + 1, k + 2) || '') ) { de(r.slice(0, k + 1)); bheja += k + 1; }
  });
  const msg = await st.finalMessage();
  if (msg.stop_reason === 'refusal') throw new Error('Claude ne mana kiya');
  if (kh) { kh.claudeIn += msg.usage.input_tokens; kh.claudeOut += msg.usage.output_tokens; kh.cacheRead = (kh.cacheRead || 0) + (msg.usage.cache_read_input_tokens || 0); kh.cacheLikha = (kh.cacheLikha || 0) + (msg.usage.cache_creation_input_tokens || 0); }
  const j = JSON.parse(msg.content.filter(b => b.type === 'text').map(b => b.text).join(''));
  if (!diya) de(String(j.bolna).slice(bheja));
  return j;
}
const JI_MU = { buf: null };
awaazMulaw('जी…').then(b => { JI_MU.buf = b; }).catch(e => console.error('[ji-mu]', e.message));
// Jaldi jawab ki awaaz pehle se (jaldi.js) — aam jawab bina Claude/TTS ke ~0.3s mein
const JALDI = require('./jaldi');
// Har call ke baad khud ki jaanch + dukaan ki aadat yaad rakhna (seekh.js)
const SEEKH = require('./seekh')({ claude, ENV, model: MODEL });
const JALDI_AUDIO = new Map();
(async () => {
  for (const line of JALDI.SAARI_LINE) {
    try { JALDI_AUDIO.set(line, await awaazMulaw(line)); } catch (e) { console.error('[jaldi]', line, e.message); }
  }
  console.log(`[jaldi] ${JALDI_AUDIO.size}/${JALDI.SAARI_LINE.length} awaaz taiyar | cache se ${AWAAZ_GINTI.cache}, Google se ${AWAAZ_GINTI.naya}`);
})();

// 14 Dec (Sachin): order call pehle chhota intro + ijaazat, phir order (Dada Ji ne seedha order sun kar kaata tha)
const ORDER_INTRO = 'नमस्ते, मैं पवनवेग से बोल रही हूँ। आपके यहाँ एक नया ऑर्डर आया है, बताऊँ?';
let INTRO_MU = null;
setTimeout(() => awaazMulaw(ORDER_INTRO).then(b => { INTRO_MU = b; console.log('[intro] awaaz taiyar'); }).catch(e => console.error('[intro]', e.message)), 3000);
async function twilioCallLive(to, via = 'twilio', order = null, onKhatam = null) {
  // Asli dukaan number sirf Firestore pehredaar ki order-call par (FS_ASLI=1), baaki sab test number tak
  if (!TEST_NUMBER.includes(to) && !(ENV.FS_ASLI === '1' && order?.asliDukaan && /^\+91[6-9]\d{9}$/.test(to))) throw new Error('Sirf verified test number: ' + TEST_NUMBER.join(', '));
  if (!PUBLIC()) throw new Error('PUBLIC_URL nahi hai (.env)');
  if (via === 'vobiz' && !(VB.id && VB.token)) throw new Error('VOBIZ_AUTH_ID / VOBIZ_AUTH_TOKEN .env mein nahi');
  const key = 'L' + Date.now();
  const c = { via, order: order || DEMO_ORDER, onKhatam, history: [{ role: 'user', content: '(The restaurant owner picked up the phone and said: "हैलो?")' }], log: [], khaali: 0, live: true, kh: naiKharcha(), introBaaki: ENV.ORDER_INTRO !== '0' && !!INTRO_MU };
  CALLS.set(key, c);
  const t0 = Date.now();
  let j = await claudeSeJawab(c.history, c.kh, c.order); // pehli line dial se pehle taiyar
  // 14 Dec Maharaja (3): pehli line mein Claude ne khud ko sudhara ("मैहराज... नहीं, मैं फिर से बोलती हूँ") aur wahi dukaan ko suna diya.
  // Pehli line jaanch lo; kharab ho to ek baar dobara banwao.
  const pehliKharab = (t) => !t || (t.match(/सुनिए/g) || []).length > 1 || !JALDI.vaakyaThik(t) || !/(लिख|नोट कर) लिया/.test(t) || /[A-Za-z]/.test(t) || JALDI.gintiGalat(c.order, t) || /बोल रही|पवनवेग|नमस्ते|मैं /.test(t) || !/का ऑर्डर।/.test(t) || t.length > 260; // 16 Dec: pehli line mein khud ka parichay = intro dohraya gaya // 16 Dec: English akshar / kul ginti galat = dobara banwao
  for (let k = 0; k < 3 && pehliKharab(j.bolna); k++) { console.log(`[live ${key}] pehli line kharab, dobara: ${String(j.bolna).slice(0, 120)}`); j = await claudeSeJawab(c.history, c.kh, c.order); }
  if (pehliKharab(j.bolna)) { // 4 baar bhi kharab -> kharab vaakya kaat kar bacha hua (aakhri 'सुनिए' se)
    const t = String(j.bolna || ''); const i = t.lastIndexOf('जी, सुनिए');
    j.bolna = (i > 0 ? t.slice(i) : t).split(/(?<=[।?!])\s*/).filter(v => JALDI.vaakyaThik(v) && !/बोल रही|पवनवेग|नमस्ते/.test(v)).join(' ');
    if (!/(लिख|नोट कर) लिया/.test(j.bolna)) j.bolna += ' क्या आपने ऑर्डर लिख लिया?';
    console.log(`[live ${key}] pehli line saaf ki: ${j.bolna}`);
  }
  j.bolna = String(j.bolna).replace(/नोट कर लिया/g, 'लिख लिया'); // 16 Dec: "नोट" English lagta tha
  if (ENV.JAANCH_OFF !== '1') try {
    const tj = Date.now();
    const jn = await pehliJaancho(c.order, j.bolna, c.kh);
    if (/[A-Za-z]/.test(j.bolna) && jn.sahi) { jn.sahi = false; jn.galti = 'English akshar'; } // Hindi awaaz English akshar bigaad kar padhti hai
    if (jn.sahi) console.log(`[live ${key}] ✅ pehli line jaanchi — sahi (${Date.now() - tj}ms)`);
    else {
      console.log(`[live ${key}] ❌ pehli line mein galti: ${jn.galti} | purani: ${j.bolna}`);
      const nayi = String(jn.sahi_line || '').replace(/नोट कर लिया/g, 'लिख लिया');
      if (nayi && !pehliKharab(nayi)) { j.bolna = nayi; console.log(`[live ${key}] ✅ sudhaari: ${nayi} (${Date.now() - tj}ms)`); }
      else console.log(`[live ${key}] sudhaar bhi theek nahi laga, purani hi rakhi`);
    }
  } catch (e) { console.log(`[live ${key}] jaanch nahi hui: ${e.message}`); }
  c.history.push({ role: 'assistant', content: JSON.stringify(j) });
  // 14 Dec coach (Rithik): intro mein dukaan ka naam — "नमस्ते, मैं पवनवेग की ऑर्डर असिस्टेंट बोल रही हूँ, <दुकान> के लिए एक ऑर्डर है, क्या मैं ऑर्डर बताऊँ?"
  // Dukaan ka Hindi naam Claude ki pehli line se ("जी, सुनिए। <दुकान>, ...")
  const naamH = (String(j.bolna).match(/([^,।?]{2,40}?)\s*का ऑर्डर।/) || [])[1]?.replace(/^\s*(जी,?\s*)?(सुनिए।?\s*)?/, ''); // 16 Dec: sirf "<X> का ऑर्डर" se — pehle pehla tukda uthata tha ("मैं पवनवेग से बोल रही हूँ" naam ban gaya)
  // 16 Dec (Aditi ki shikayat): "ऑर्डर असिस्टेंट" English lagta tha -> "पवनवेग से बोल रही हूँ"
  if (naamH && !/[A-Za-z]/.test(naamH)) c.dukaanH = naamH.trim();
  c.introText = naamH && JALDI.vaakyaThik(naamH) && !/बोल रही|पवनवेग|नमस्ते|मैं /.test(naamH) ? `नमस्ते, मैं पवनवेग से बोल रही हूँ, ${naamH.trim()} के लिए एक ऑर्डर है, बताऊँ?` : ORDER_INTRO;
  const [pm, im] = await Promise.all([awaazMulaw(j.bolna, c.kh), c.introBaaki ? awaazMulaw(c.introText, c.kh).catch(() => null) : null]);
  c.pehliMu = pm; c.introMu = im || INTRO_MU; if (!im) c.introText = ORDER_INTRO;
  // 14 Dec (Rithik): har item ka jawab pehle se — "रोटी कितनी है" par us item ka vaakya turant (cache se, Claude nahi)
  try {
    const vk = String(j.bolna).split(/(?<=[।?!])\s+/).map(v => v.trim()).filter(v => v && !/सुनिए|का ऑर्डर।$|(लिख|नोट कर) लिया/.test(v));
    const bufs = await Promise.all(vk.map(v => awaazMulaw(v, c.kh)));
    c.itemVaakya = vk.map((v, i) => ({ v, buf: bufs[i] }));
    c.orderShabd = JALDI.orderShabdNikalo(vk);
    c.sttShabd = [...new Set([...vk.map(v => v.replace(/[।?!]/g, '').trim()), ...c.orderShabd, 'लिख लिया', 'कर लिया', 'रुको', 'एक मिनट', 'कब तक', 'धीरे', 'कितना है', 'नहीं है', 'खत्म', 'सादी', 'बटर'])].slice(0, 400);
    const nq = 'क्या आपने ऑर्डर लिख लिया?';
    c.noteSawaalMu = await awaazMulaw(nq, c.kh);
  } catch (e) { console.log(`[live ${key}] item awaaz nahi bani: ${e.message}`); }
  c.log.push({ bot: j.bolna, faisla: j.faisla, ms: Date.now() - t0 });
  if (via === 'vobiz') {
    const r = await fetch(`https://api.vobiz.ai/api/v1/Account/${VB.id}/Call/`, {
      method: 'POST', headers: vbHead(),
      body: JSON.stringify({
        from: VB.from, to: to.replace(/^\+/, ''),
        answer_url: `${PUBLIC()}/vobiz/live?c=${key}`, answer_method: 'POST',
        hangup_url: `${PUBLIC()}/vobiz/hangup?c=${key}`, hangup_method: 'POST',
        ring_timeout: 30, time_limit: 180,
      }),
    });
    const d = await r.json().catch(() => ({}));
    if (!r.ok) throw new Error('Vobiz: ' + r.status + ' ' + (d.message || d.error || JSON.stringify(d)));
    c.callId = d.request_uuid;
    return { key, via, status: d.message, uuid: d.request_uuid };
  }
  const r = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${TW.sid}/Calls.json`, {
    method: 'POST', body: new URLSearchParams({ To: to, From: TW.from, Url: `${PUBLIC()}/twilio/live?c=${key}`, Method: 'POST' }),
    headers: { Authorization: 'Basic ' + Buffer.from(TW.sid + ':' + TW.token).toString('base64') },
  });
  const d = await r.json();
  if (!r.ok) throw new Error('Twilio: ' + (d.message || JSON.stringify(d)));
  return { key, status: d.status };
}
async function callKaato(callSid, via) {
  if (via === 'vobiz') return fetch(`https://api.vobiz.ai/api/v1/Account/${VB.id}/Call/${callSid}/`, { method: 'DELETE', headers: vbHead() }).catch(() => {});
  await fetch(`https://api.twilio.com/2010-04-01/Accounts/${TW.sid}/Calls/${callSid}.json`, {
    method: 'POST', body: new URLSearchParams({ Status: 'completed' }),
    headers: { Authorization: 'Basic ' + Buffer.from(TW.sid + ':' + TW.token).toString('base64') },
  }).catch(() => {});
}

// Har baat ki awaaz call-audio/ mein (jaanch ke liye, mulaw WAV)
let awaazN = 0;
function awaazSave(key, mu, tag) {
  try {
    const dir = path.join(__dirname, 'call-audio'); fs.mkdirSync(dir, { recursive: true });
    const h = Buffer.alloc(44); h.write('RIFF', 0); h.writeUInt32LE(36 + mu.length, 4); h.write('WAVEfmt ', 8);
    h.writeUInt32LE(16, 16); h.writeUInt16LE(7, 20); h.writeUInt16LE(1, 22); h.writeUInt32LE(8000, 24); h.writeUInt32LE(8000, 28);
    h.writeUInt16LE(1, 32); h.writeUInt16LE(8, 34); h.write('data', 36); h.writeUInt32LE(mu.length, 40);
    fs.writeFileSync(path.join(dir, `${key}-${String(++awaazN).padStart(2, '0')}-${tag}.wav`), Buffer.concat([h, mu]));
  } catch (e) { console.error('[awaazSave]', e.message); }
}
const wss = new WebSocketServer({ server: SERVER, path: '/media' });
// Kitni call abhi chal rahi — Vobiz trial number ek baar mein ek hi call (12 Dec: grahak call ke beech dukaan-call 0s NO_ANSWER)
let CHALU_CALL = 0;
wss.on('connection', (ws, req) => {
  CHALU_CALL++; console.log('[ws] juda', req.url);
  let sid = null, callSid = null, key = null, c = null;
  const qKey = new URL(req.url, 'http://x').searchParams.get('c');
  let vobiz = false, bandHua = false;
  let bolRaha = false, pending = null, markN = 0;
  let inSpeech = false, speechMs = 0, silMs = 0, noise = 200, busy = false;
  let frames = [], preroll = [], baadMein = [];
  const send = o => { if (ws.readyState === 1) ws.send(JSON.stringify(o)); };
  const L = (...a) => console.log(`[live ${key}]`, ...a);
  let bolShuru = 0, bolSec = 0;
  function play(buf) {
    if (!buf || !buf.length) return;
    if (!bolRaha) { bolShuru = Date.now(); bolSec = 0; }
    bolSec += buf.length / 8000;
    bolRaha = true;
    pending = 'm' + (++markN);
    if (vobiz) {
      // 60ms tukde (480 byte mulaw) — barge-in jaldi rukta hai
      for (let i = 0; i < buf.length; i += 480) send({ event: 'playAudio', streamId: sid, media: { contentType: 'audio/x-mulaw', sampleRate: 8000, payload: buf.subarray(i, i + 480).toString('base64') } });
      send({ event: 'checkpoint', streamId: sid, name: pending });
      return;
    }
    for (let i = 0; i < buf.length; i += 1600) send({ event: 'media', streamSid: sid, media: { payload: buf.subarray(i, i + 1600).toString('base64') } });
    send({ event: 'mark', streamSid: sid, mark: { name: pending } });
  }
  function pehlaBolo() { if (!c || !c.pehlaBaaki) return; c.pehlaBaaki = false; clearTimeout(c.pehlaTimer); if (c.introBaaki) { play(c.introMu || INTRO_MU); c.log.unshift({ bot: c.introText || ORDER_INTRO, intro: true }); return; } Promise.resolve(c.taiyar).then(() => play(c.pehliMu), e => L('inbound taiyari', e.message)); }
  function chup() {
    if (bolRaha && c && bolSec > 0) { const suna = Math.min(1, (Date.now() - bolShuru) / 1000 / bolSec); if (suna < 0.9) c.katGaya = Math.round(suna * 100); }
    if (c) c.chupHua = Date.now();
    send(vobiz ? { event: 'clearAudio', streamId: sid } : { event: 'clear', streamSid: sid }); bolRaha = false; pending = null; }
  function band() {
    if (bandHua) return; bandHua = true; CHALU_CALL = Math.max(0, CHALU_CALL - 1); if (c) c.bandHo = true;
    if (sttStream) sttStream.end();
    const sec = c?.shuru ? Math.round((Date.now() - c.shuru) / 1000) : 0;
    if (c?.onKhatam) { try { c.onKhatam({ faisla: c.faisla || null, sec, log: c.log, khatamItems: c.khatamItems || [], key }); } catch (e) { L('onKhatam', e.message); } }
    if (c) { c.kharcha = kharchaRs(c.kh, sec, vobiz ? 'vobiz' : 'twilio'); if (c.parichay) { fs.appendFileSync(__dirname + '/parichay-calls.jsonl', JSON.stringify({ kab: new Date().toISOString(), key, to: c.to, dukaan: c.parichay.dukaan, vendorID: c.parichay.vendorID, sec, kharcha: c.kharcha.kul, abhyas: c.parichay.abhyas || null, abhyas_jawab: c.parichay.abhyas_jawab || null, number_save: c.parichay.number_save ?? null, dikkat: c.parichay.dikkat || null, coachSeekh: c.parichay.coach ? c.parichay.seekh : undefined, baat: c.history.slice(1).map(m => m.role === 'user' ? 'DUKAAN: ' + m.content : 'BOT: ' + (() => { try { return JSON.parse(m.content).bolna; } catch { return m.content; } })()) }) + '\n'); L(`PARICHAY band — ${sec}s ₹${c.kharcha.kul} | abhyas ${c.parichay.abhyas} | dikkat ${c.parichay.dikkat || '-'}`); } else if (!c.inbound) SEEKH.callKeBaad({ key, order: c.order, history: c.history, faisla: c.faisla, sec, kharcha: c.kharcha }); else fs.appendFileSync(__dirname + '/inbound-calls.jsonl', JSON.stringify({ kab: new Date().toISOString(), key, phone: String(c.phone).slice(-4), naam: c.jaankari?.grahak?.naam, sec, ticket: !!c.ticketBana, kharcha: c.kharcha?.kul, bahar: c.bahar ? { kaaran: c.bahar.kaaran, to: c.bahar.to, screen: c.bahar.screen } : undefined, dikkat: c.dikkat || undefined, dikkatKism: c.dikkatKism || undefined, bandKaro: c.bandKaro || undefined, baat: c.history.slice(1).map(m => m.role === 'user' ? 'GRAHAK: ' + m.content : 'BOT: ' + (() => { try { return JSON.parse(m.content).bolna; } catch { return m.content; } })()) }) + '\n'); L(`band — ${sec}s, kharcha ₹${c.kharcha.kul} (${vobiz ? 'vobiz' : 'twilio'} ${c.kharcha.twilio}, claude ${c.kharcha.claude}, sunna ${c.kharcha.stt}, bolna ${c.kharcha.tts}, aawaz cache se ${c.kh.ttsCacheChars || 0}/${(c.kh.ttsCacheChars || 0) + c.kh.ttsChars} akshar muft) | claude tokens ${c.kh.claudeIn}/${c.kh.claudeOut}, stt ${c.kh.sttSec.toFixed(1)}s`); }
  }

  // Bolte-bolte text (Google streaming): har nayi baat par saaf
  let sttStream = null, finals = [], interim = '', sttStart = 0, gen = 0, bandGen = -1;
  function sttShuru() {
    sttStart = Date.now();
    const st = sttStream = SPEECH.streamingRecognize({
      config: { encoding: 'MULAW', sampleRateHertz: 8000, languageCode: 'hi-IN', model: ENV.STT_MODEL || 'default', speechContexts: [{ phrases: ['10 मिनट','15 मिनट','20 मिनट','25 मिनट','30 मिनट','बीस मिनट','पंद्रह मिनट','दस मिनट','आधा घंटा','आधे घंटे','एक घंटा','हाँ','हो जाएगा','नहीं','बंद है','मिनट'], boost: 15 },
        // 16 Dec (Sachin: keyboard jaisa andaaza): is order ke item + aam jawab pehle se batao, Google wahi shabd behtar pakadta hai. Band: STT_SHABD_OFF=1
        ...(c?.sttShabd?.length && ENV.STT_SHABD_OFF !== '1' ? [{ phrases: c.sttShabd, boost: 10 }] : [])] },
      interimResults: true,
    }).on('data', d => {
      const r = d.results?.[0]; if (!r) return;
      const t = (r.alternatives?.[0]?.transcript || '').trim();
      // Jis baat ka text le liya (bandGen), uske baad aaya pakka text phenko
      if (r.isFinal) { if (t && gen !== bandGen) finals.push(t); interim = ''; } else if (gen !== bandGen) interim = t;
      // Bot bol raha ho aur dukaan ke SHABD aa gaye -> turant chup. Goonj/shor se shabd nahi bante, isliye usse nahi rukta.
      if (bolRaha && t && gen !== bandGen && !JALDI.sirfHunkaara(t)) { L(`dukaan boli "${t}" — bot chup`); chup(); }
    }).on('error', e => { if (!/OUT_OF_RANGE|exceeded|Audio Timeout/i.test(e.message)) L('stt stream:', e.message); if (sttStream === st) sttStream = null; })
      .on('end', () => { if (sttStream === st) sttStream = null; });
  }
  const abhiKaText = () => [...finals, interim].join(' ').replace(/\s+/g, ' ').trim();
  async function streamText(audio) {
    // VAD ne chup pakdi: stream ka text turant; khaali ho to thoda ruko, phir REST
    // Google ka pakka (final) text aane tak ruko — max 450ms, warna jo hai wahi
    for (let i = 0; i < 15 && (interim || !finals.length); i++) await new Promise(r => setTimeout(r, 30));
    const t = abhiKaText();
    finals = []; interim = ''; bandGen = gen;
    return t || await sunoText(audio);
  }

  async function turn(audio) {
    busy = true;
    const t0 = Date.now();
    try {
      const kachcha = await streamText(audio);
      // 14 Dec Maharaja: Paytm/PhonePe speaker ki awaaz ("पेटीएम 40 प्राप्त हुए") dukaan ki baat nahi — hatao
      let text = String(kachcha || '').replace(/(पेटीएम|पेटम|paytm|फोन ?पे|phonepe|गूगल ?पे|भीम)[^।?!]*?(प्राप्त|प्राप्ति|रिसीव|received)\s*(हुए|हुआ|हुई)?/gi, ' ').replace(/\s+/g, ' ').trim();
      const t1 = Date.now();
      L(`dukaan: "${text}"${text !== kachcha ? ` (payment speaker hataya: "${kachcha}")` : ''} (stt ${t1 - t0}ms)`);
      // 16 Dec (Sachin): galat suna shabd -> sahi (शादी->सादी, बाल->दाल jab order mein दाल ho). Band: SUDHAAR_OFF=1
      if (!c.inbound && !c.parichay && ENV.SUDHAAR_OFF !== '1' && text) { const sd = JALDI.sudhaaro(text, c.orderShabd || []); if (sd.badla.length) { L(`sudhaar: ${sd.badla.join(', ')} -> "${sd.text}"`); text = sd.text; } }
      c.log.push({ dukaan: text });
      // Khaali text = bot ki apni goonj ya peeche ka shor. Uspar kuch mat bolo, bas sunte raho.
      if (!text) {
        c.khaali++;
        L(`khaali awaaz (goonj/shor) — andekha, sunte rahe (${c.khaali})`);
        if (c.khaali >= 10) { c.faisla = { faisla: 'callback', wajah: 'jawab nahi aaya' }; c.khatam = true; callKaato(callSid, vobiz ? 'vobiz' : 'twilio'); }
        return;
      }
      c.khaali = 0;
      const orderCall = !c.inbound && !c.parichay && ENV.JALDI_OFF !== '1';
      // 16 Dec Aditi: hold ke beech dukaan apne staff se bolti hai — us par bot chup. Bot se baat ho to hold khatam.
      if (orderCall && c.holdTak) {
        if (!JALDI.wapasAaye(text) && !JALDI.samjho(text, c.stage || 'order')) { L(`hold mein peeche ki baat — andekha: "${text}"`); return; }
        c.holdTak = null; L('hold khatam — dukaan wapas aayi');
      }
      c.poochha = 0; // dukaan boli = line chalu hai; "आवाज़ आ रही है?" ki ginti naye sire se
      // 16 Dec Aditi: "एक दो मिनट चालू रखना" -> ek line bolo aur sach mein 2 minute tak chup raho
      const rukoBuf = JALDI_AUDIO.get(JALDI.RUKO_LINE);
      if (orderCall && ENV.RUKO_OFF !== '1' && c.stage !== 'baad' && c.stage !== 'khatam' && rukoBuf && JALDI.rukoKaha(text)) {
        c.holdTak = Date.now() + Number(ENV.HOLD_MS || 120000);
        play(rukoBuf);
        if (!c.introBaaki) { // intro ke baad ruko kaha to order abhi suna hi nahi — wapas aane par introBaaki wala raasta order sunayega
          c.history.push({ role: 'user', content: text });
          c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: JALDI.RUKO_LINE, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false }) });
        }
        c.log.push({ bot: JALDI.RUKO_LINE, faisla: 'abhi_nahi', ms: Date.now() - t0, jaldi: true });
        L(`RUKO -> "${JALDI.RUKO_LINE}" (${Math.round(Number(ENV.HOLD_MS || 120000) / 1000)}s tak rukenge)`);
        return;
      }
      // Aam jawab (haan / nahi / minute / wajah) -> niyam + pehle se bani awaaz, Claude nahi
      if (c.stage === 'baad' && /^(ठीक है|ठीक|हां|हाँ|जी|ओके|ok|धन्यवाद|थैंक यू|थैंक्यू|चलो|रखो|हां जी|बाय|नमस्ते|[\s,।?!.])+$/i.test(text)) {
        L('aakhri "ठीक है" — call kaat rahe'); c.khatam = true; callKaato(callSid, vobiz ? 'vobiz' : 'twilio'); return;
      }
      if (c.introBaaki) {
        c.introBaaki = false;
        c.history[0] = { role: 'user', content: `(The restaurant owner picked up. You said a short intro: "${c.introText || ORDER_INTRO}" and they replied: "${text}". Now you read the order.)` };
        play(c.pehliMu);
        c.log.push({ bot: JSON.parse(c.history[1].content).bolna, ms: Date.now() - t0, jaldi: true });
        L(`INTRO ka jawab "${text}" -> ab order`);
        return;
      }
      // 14 Dec test: "9 बजे तक हो जाएगा" -> seedha accept (ghadi ka time), Claude nahi
      const ga = (!c.inbound && !c.parichay && c.stage !== 'baad' && c.stage !== 'khatam' && ENV.JALDI_OFF !== '1') ? JALDI.ghadiAccept(text) : null;
      if (ga) {
        c.introBaaki = false;
        const buf = await awaazMulaw(ga.bolna, c.kh);
        play(buf);
        c.history.push({ role: 'user', content: text });
        c.history.push({ role: 'assistant', content: JSON.stringify(ga) });
        c.log.push({ bot: ga.bolna, faisla: ga.faisla, minute: ga.minute, ms: Date.now() - t0, jaldi: true });
        L(`GHADI ${Date.now() - t0}ms -> accept ${ga.minute} | ${ga.bolna}`);
        c.stage = JALDI.agla(c.stage || 'order', ga); c.faisla = ga; c.khatam = true;
        return;
      }
      // 14 Dec (Rithik): ek item ka sawaal ("रोटी कितनी है", "दाल कौन सी") -> sirf us item ka pehle se bana vaakya + adhoora sawaal
      if (!c.inbound && !c.parichay && c.itemVaakya?.length && c.stage !== 'baad' && c.stage !== 'khatam' && ENV.JALDI_OFF !== '1'
        && /(कितनी|कितने|कितना|कौन|कौनसी|कैसी|क्या\s*(है|हैं)|(है|हैं)\s*क्या|वाली|बताओ|बताइए|बोलो)/.test(text) && !/(नहीं|नही|खत्म|ख़त्म|खतम|टाइम|देर|लेट|लगेगा|मिनट|घंटा|कैंसल)/.test(text)) {
        const shabd = text.split(/[\s,।?!-]+/).filter(w => w.length >= 3 && !/^(कितनी|कितने|कितना|कौन|कौनसी|कैसी|क्या|है|हैं|वाली|वाला|वाले|बताओ|बताइए|बोलो|और|में|को|का|की|के|ऑर्डर|आर्डर|हां|जी)$/.test(w));
        const mile = c.itemVaakya.filter(x => shabd.some(w => x.v.includes(w)));
        if (mile.length && mile.length < c.itemVaakya.length + 1) {
          const noteBaaki = !c.stage; // abhi "नोट कर लिया?" ka jawab nahi mila
          const aakhri = noteBaaki ? c.noteSawaalMu : JALDI_AUDIO.get(JALDI.HO_JAYEGA_POOCHHO);
          const line = mile.map(x => x.v).join(' ') + ' ' + (noteBaaki ? 'क्या आपने ऑर्डर लिख लिया?' : JALDI.HO_JAYEGA_POOCHHO);
          if (aakhri && JI_MU.buf) {
            play(Buffer.concat([JI_MU.buf, ...mile.map(x => x.buf), aakhri]));
            c.history.push({ role: 'user', content: text });
            c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: 'जी, ' + line, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false }) });
            c.log.push({ bot: 'जी, ' + line, faisla: 'abhi_nahi', ms: Date.now() - t0, jaldi: true });
            L(`ITEM ${Date.now() - t0}ms -> ${line}`);
            return;
          }
        }
      }
      // 16 Dec (Sachin ki test call): "मेरी बात सुनो" -> "जी, बोलिए।" aur chup, unki baat suno. Band: SUNO_OFF=1
      if (orderCall && ENV.SUNO_OFF !== '1' && c.stage !== 'baad' && c.stage !== 'khatam' && JALDI.sunoKaha(text)) {
        const sb = JALDI_AUDIO.get(JALDI.SUNO_LINE);
        if (sb) {
          play(sb);
          c.history.push({ role: 'user', content: text });
          c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: JALDI.SUNO_LINE, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false }) });
          c.log.push({ bot: JALDI.SUNO_LINE, faisla: 'abhi_nahi', ms: Date.now() - t0, jaldi: true });
          L(`SUNO -> "${JALDI.SUNO_LINE}"`);
          return;
        }
      }
      // 16 Dec (Sachin ki test call): "एक-एक करके धीरे बोलो" / "कितना है" -> har item alag, beech mein ~0.9 sec chup
      if (orderCall && ENV.DHEERE_OFF !== '1' && c.stage !== 'baad' && c.stage !== 'khatam' && !c.introBaaki && c.itemVaakya?.length && JI_MU.buf && (c.dheere || 0) < 2 && JALDI.dheereSunao(text)) {
        const noteBaaki = !c.stage;
        const aakhri = noteBaaki ? c.noteSawaalMu : JALDI_AUDIO.get(JALDI.HO_JAYEGA_POOCHHO);
        if (aakhri) {
          c.dheere = (c.dheere || 0) + 1;
          const chupBuf = ms => Buffer.alloc(Math.round(ms * 8), 0xFF); // mulaw 8kHz chuppi
          const parts = [JI_MU.buf, chupBuf(500)];
          for (const x of c.itemVaakya) parts.push(x.buf, chupBuf(900));
          parts.push(aakhri);
          play(Buffer.concat(parts));
          const line = 'जी। ' + c.itemVaakya.map(x => x.v).join(' ') + ' ' + (noteBaaki ? 'क्या आपने ऑर्डर लिख लिया?' : JALDI.HO_JAYEGA_POOCHHO);
          c.history.push({ role: 'user', content: text });
          c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: line, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false }) });
          c.log.push({ bot: line, faisla: 'abhi_nahi', ms: Date.now() - t0, jaldi: true });
          L(`DHEERE ${Date.now() - t0}ms -> har item alag | ${line}`);
          return;
        }
      }
      // 16 Dec (Sachin ki test call): "कब तक करना है?" -> "जी, पैंतीस मिनट में। ऑर्डर हो जाएगा?" turant
      if (orderCall && c.stage !== 'baad' && c.stage !== 'khatam' && !c.introBaaki && JALDI.kabTak(text) && !JALDI.samjho(text, c.stage || 'order')) {
        const kb = JALDI_AUDIO.get(JALDI.KAB_TAK_JAWAB);
        if (kb) {
          play(kb);
          c.history.push({ role: 'user', content: text });
          c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: JALDI.KAB_TAK_JAWAB, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false }) });
          c.log.push({ bot: JALDI.KAB_TAK_JAWAB, faisla: 'abhi_nahi', ms: Date.now() - t0, jaldi: true });
          if (!c.stage) c.stage = 'order';
          L(`KAB TAK -> "${JALDI.KAB_TAK_JAWAB}"`);
          return;
        }
      }
      // 14 Dec Maharaja (3): "isko lene kaun aa raha hai" -> seedha jawab, order dobara nahi
      if (!c.inbound && !c.parichay && c.stage !== 'baad' && c.stage !== 'khatam' && ENV.JALDI_OFF !== '1' && JALDI.leneKaun(text) && !JALDI.samjho(text, c.stage || 'order')) {
        const samay = c.stage === 'samay';
        const line = samay ? JALDI.LENE_JAWAB_SAMAY : JALDI.LENE_JAWAB;
        const buf = JALDI_AUDIO.get(line);
        if (buf) {
          if (c.introBaaki) c.introBaaki = false;
          play(buf);
          c.history.push({ role: 'user', content: text });
          c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: line, faisla: samay ? 'accept' : 'abhi_nahi', minute: null, wajah: null, khatam: false }) });
          c.log.push({ bot: line, faisla: 'abhi_nahi', ms: Date.now() - t0, jaldi: true });
          if (!c.stage) c.stage = 'order';
          L(`LENE KAUN -> "${line}"`);
          return;
        }
      }
      // 14 Dec Dada Ji: dukaan sirf "हेलो" bolti rahi, bot poora order dohrata raha, dukaan ne kaat diya
      // -> pehle "हेलो? आवाज़ आ रही है?" poochho; agle jawab par (faisla na ho to) order dobara
      const awaazBuf = JALDI_AUDIO.get(JALDI.AWAAZ_AA_RAHI);
      // 14 Dec Maharaja (2): baad ke stage mein bhi "हेलो" par Claude poora order 4 baar dohrata raha -> har stage par pehli baar chhota sawaal
      if (!c.inbound && !c.parichay && c.stage && c.stage !== 'baad' && c.stage !== 'khatam' && ENV.JALDI_OFF !== '1' && awaazBuf && !c.awaazPoochha && /^(हेलो|हैलो|हलो|hello|हेलो हेलो|[\s,।?!.])+$/i.test(text)) {
        c.awaazPoochha = 1;
        play(awaazBuf);
        c.history.push({ role: 'user', content: text });
        c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: JALDI.AWAAZ_AA_RAHI, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false }) });
        c.log.push({ bot: JALDI.AWAAZ_AA_RAHI, faisla: 'abhi_nahi', ms: Date.now() - t0, jaldi: true });
        L(`HELLO (stage ${c.stage}) -> "आवाज़ आ रही है?"`);
        return;
      }
      if (!c.inbound && !c.parichay && !c.stage && c.pehliMu && ENV.JALDI_OFF !== '1' && awaazBuf) {
        if (!c.awaazPoochha && /^(हेलो|हैलो|हलो|hello|अरे|हां हेलो|हेलो हेलो|[\s,।?!.])+$/i.test(text)) {
          c.awaazPoochha = 1; c.awaazKeBaad = true;
          play(awaazBuf);
          c.history.push({ role: 'user', content: text });
          c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: JALDI.AWAAZ_AA_RAHI, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false }) });
          c.log.push({ bot: JALDI.AWAAZ_AA_RAHI, faisla: 'abhi_nahi', ms: Date.now() - t0, jaldi: true });
          L(`HELLO ${Date.now() - t0}ms -> "आवाज़ आ रही है?"`);
          return;
        }
        if (c.awaazKeBaad) {
          c.awaazKeBaad = false;
          if (!JALDI.samjho(text, 'order') && !/(नहीं|नही|कैंसल|cancel|बंद)/.test(text)) {
            const pehli = JSON.parse(c.history[1].content);
            c.dohraya = (c.dohraya || 0) + 1;
            play(c.pehliMu);
            c.history.push({ role: 'user', content: text });
            c.history.push({ role: 'assistant', content: JSON.stringify(pehli) });
            c.log.push({ bot: pehli.bolna, faisla: pehli.faisla, ms: Date.now() - t0, jaldi: true });
            L(`HELLO ke baad ${Date.now() - t0}ms -> order dobara`);
            return;
          }
        }
      }
      // 14 Dec: stage 'note' — "नोट कर लिया, या मैं दोहराऊँ?" ka jawab
      if (!c.inbound && !c.parichay && !c.stage && c.pehliMu && ENV.JALDI_OFF !== '1') {
        const n = JALDI.noteSamjho(text);
        const pehli = JSON.parse(c.history[1].content);
        if (n === 'dohrao' && (c.dohraya || 0) < 2) {
          c.dohraya = (c.dohraya || 0) + 1;
          play(c.pehliMu);
          c.history.push({ role: 'user', content: text });
          c.history.push({ role: 'assistant', content: JSON.stringify(pehli) });
          c.log.push({ bot: pehli.bolna, faisla: pehli.faisla, ms: Date.now() - t0, jaldi: true });
          L(`NOTE ${Date.now() - t0}ms -> order dobara (${c.dohraya})`);
          return;
        }
        const nBuf = JALDI_AUDIO.get(JALDI.HO_JAYEGA_POOCHHO);
        if (n === 'noted' && nBuf) {
          play(nBuf);
          const jj = { bolna: JALDI.HO_JAYEGA_POOCHHO, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false };
          c.history.push({ role: 'user', content: text });
          c.history.push({ role: 'assistant', content: JSON.stringify(jj) });
          c.log.push({ bot: jj.bolna, faisla: jj.faisla, ms: Date.now() - t0, jaldi: true });
          L(`NOTE ${Date.now() - t0}ms -> note hua, "हो जाएगा?"`);
          c.stage = 'order';
          return;
        }
        if (n === 'dohrao') c.stage = 'order'; // 2 baar dohra chuke — ab Claude sambhale
      }
      // Shuru mein "हेलो / क्या / हां बोलो" = order suna hi nahi -> wahi pehli line (pehle se bani) turant dobara
      const pichhla = (() => { try { return JSON.parse(c.history[c.history.length - 1].content).bolna; } catch { return ''; } })();
      if (!c.inbound && !c.parichay && (c.stage || 'order') === 'order' && c.pehliMu && pichhla === JSON.parse(c.history[1].content).bolna && JALDI.dohraoKya(text) && (c.dohraya || 0) < 2) {
        c.dohraya = (c.dohraya || 0) + 1;
        play(c.pehliMu);
        const pehli = JSON.parse(c.history[1].content);
        c.history.push({ role: 'user', content: text });
        c.history.push({ role: 'assistant', content: JSON.stringify(pehli) });
        c.log.push({ bot: pehli.bolna, faisla: pehli.faisla, ms: Date.now() - t0, jaldi: true });
        L(`JALDI ${Date.now() - t0}ms -> order dobara | ${pehli.bolna}`);
        return;
      }
      const jj = (ENV.JALDI_OFF === '1' || c.inbound || c.parichay) ? null : JALDI.samjho(text, c.stage || 'order', { hoJayegaPoochha: /हो जाएगा\?$/.test(String(pichhla).trim()) });
      const jBuf = jj && JALDI_AUDIO.get(jj.bolna);
      if (jBuf) {
        play(jBuf);
        c.history.push({ role: 'user', content: text });
        c.history.push({ role: 'assistant', content: JSON.stringify(jj) });
        c.log.push({ bot: jj.bolna, faisla: jj.faisla, minute: jj.minute, wajah: jj.wajah, ms: Date.now() - t0, jaldi: true });
        L(`JALDI ${Date.now() - t0}ms (stt ${t1 - t0}) -> ${jj.faisla} ${jj.minute || ''} | ${jj.bolna}`);
        c.stage = JALDI.agla(c.stage || 'order', jj);
        if (jj.khatam) { c.faisla = jj; c.khatam = true; }
        return;
      }
      if (c.inbound) { await c.taiyar; try { const d = await INB.dukaanPakdo(c, text); if (d) L(`dukaan pakdi (server): ${d}`); } catch (e) { L('dukaanPakdo', e.message); } }
      play(JI_MU.buf); // asli baat pakki hui — ab "जी…"
      const note = c.katGaya != null ? `(Your previous line was cut off — they heard only about the first ${c.katGaya}% of it.) ` : '';
      c.katGaya = null;
      c.history.push({ role: 'user', content: note + text });
      // Vaakya-vaakya awaaz: pehla vaakya taiyar hote hi bolo, agla uske peeche (beech mein grahak bole to baaki chhod do)
      let tBolna = 0, t2 = 0, katar = Promise.resolve(); const tShuru = Date.now();
      const kate = [];
      const j = await claudeStream(c.history, b => {
        if (c.dukaanH && c.order?.dukaan && /[A-Za-z]/.test(b)) b = b.split(c.order.dukaan).join(c.dukaanH); // 16 Dec: "ऑर्डर Gupshup Corner Cafe का है"
        if (!c.inbound && !c.parichay && (!JALDI.vaakyaThik(b) || (/(कितना समय|कितने मिनट|कितनी देर|कब तक|टाइम कितना|कितना टाइम)/.test(b) && !JALDI.derKiBaat(text)))) { kate.push(b); L(`🚫 vaakya roka: ${b}`); return; }
        if (!tBolna) tBolna = Date.now();
        const p = awaazMulaw(b, c.kh).catch(e => { L('tts', e.message); return null; });
        katar = katar.then(async () => { const buf = await p; if ((c.chupHua || 0) > tShuru) return; if (!t2) t2 = Date.now(); play(buf); });
      }, c.kh, c.order, c.inbound ? { sys: c.sys, schema: INB.SCHEMA } : c.parichay ? { sys: c.sys, schema: c.schema || PARICHAY.SCHEMA } : {});
      await katar;
      if (!c.inbound && !c.parichay && j.faisla === 'accept') {
        j.minute = JALDI.FIX_MINUTE;
        if (!j.khatam && !(JALDI.derKiBaat(text) && /कितना टाइम|कितना समय/.test(j.bolna))) { // Claude ne accept ke baad kuch poochha — time nahi poochhna, yahin khatam (der wali baat chhod kar)
          j.khatam = true;
          if (kate.length || !tBolna) { const tb = JALDI_AUDIO.get(JALDI.THEEK_DHANYAVAD); if (tb) { await katar; play(tb); } j.bolna = JALDI.THEEK_DHANYAVAD; kate.length = 0; }
        }
      }
      if (kate.length) { for (const k of kate) j.bolna = String(j.bolna).replace(k, '').trim(); if (!tBolna) { const fb = JALDI_AUDIO.get(JALDI.HO_JAYEGA_POOCHHO); if (fb) { play(fb); tBolna = t2 = Date.now(); } j.bolna = (j.bolna ? j.bolna + ' ' : '') + JALDI.HO_JAYEGA_POOCHHO; } }
      c.history.push({ role: 'assistant', content: JSON.stringify(c.inbound || c.parichay ? j : { bolna: j.bolna, faisla: j.faisla, minute: j.minute, wajah: j.wajah, khatam: j.khatam }) });
      c.log.push({ bot: j.bolna, faisla: j.faisla, minute: j.minute, wajah: j.wajah, ms: t2 - t0 });
      L(`${t2 - t0}ms (stt ${t1 - t0}, claude->bolna ${tBolna - t1}, tts ${t2 - tBolna}) -> ${j.faisla} | ${j.bolna}`);
      if (c.inbound) { try { const n = await INB.aage(c, j); if (c.st?.dukaanNaam) L(`cart: ${c.st.dukaanNaam} | ${c.st.cart.map(l => l.ginti + 'x' + l.naam + (l.vikalp ? '(' + l.vikalp + ')' : '')).join(', ')} = ₹${c.st.total}${c.st.galti?.length ? ' | galti: ' + c.st.galti.join('; ') : ''}`); if (n) L(`📦 PHONE ORDER pakka (draft ${n.id}) ${n.dukaan} ₹${n.khaanaKul}`); } catch (e) { L('aage galti', e.message); } }
      if (c.parichay?.coach && j.seekh) { c.parichay.seekh.push(j.seekh); c.sys = c.sysMool + `\n\nLESSONS CONFIRMED IN THIS CALL — apply them from the VERY NEXT round, they override everything above:\n${c.parichay.seekh.map((x, i) => (i + 1) + '. ' + x).join('\n')}`; fs.appendFileSync(__dirname + '/coach-seekh.jsonl', JSON.stringify({ kab: new Date().toISOString(), key, seekh: j.seekh }) + '\n'); L(`📝 COACH SEEKH: ${j.seekh}`); }
      if (c.parichay) { for (const k of ['abhyas', 'abhyas_jawab', 'number_save', 'dikkat']) if (j[k] != null) c.parichay[k] = j[k]; if (j.khatam) { c.khatam = true; c.faisla = { faisla: 'parichay', khatam: true }; } }
      if (c.bahar) { if (j.dikkat) c.dikkat = j.dikkat; if (j.dikkat_kism) c.dikkatKism = j.dikkat_kism; if (j.band_karo) c.bandKaro = true; }
      if (c.inbound && j.ticket?.banao && !c.ticketBana) { c.ticketBana = true; INB.ticketBanao({ phone: c.phone, j: c.jaankari, t: j.ticket }).then(id => L(`ticket bana ${id} — ${j.ticket.wajah}`)).catch(e => L('ticket nahi bana', e.message)); }
      if (j.khatam) { const fixed = JALDI.samayYaad(c.history.filter(m => m.role === 'user').map(m => String(m.content)), j); if (fixed.minute !== j.minute) L(`samay yaad: Claude ${j.minute} -> dukaan ne bola ${fixed.minute}`); Object.assign(j, fixed); }
      c.stage = JALDI.agla(c.stage || 'order', j);
      // Call ke aakhir mein sirf sawaal ka jawab diya (abhi_nahi) to pehle wala pakka faisla mat mitao
      if (!c.inbound && Array.isArray(j.khatam_items) && j.khatam_items.length) c.khatamItems = [...new Set([...(c.khatamItems || []), ...j.khatam_items])];
      if (j.khatam) { c.faisla = j.faisla === 'abhi_nahi' && c.faisla ? { ...c.faisla } : j; c.khatam = true; }
    } catch (e) { L('error', e.message); }
    finally {
      busy = false;
      // Bot soch raha tha tab dukaan ne jo bola, wo phenko mat — ab suno
      if (baadMein.length && !c.khatam) { const a = Buffer.concat(baadMein); baadMein = []; turn(a); }
    }
  }

  ws.on('close', band);
  ws.on('message', raw => {
    let d; try { d = JSON.parse(raw); } catch { return; }
    if (d.event === 'start') {
      vobiz = !!d.start.streamId;
      if (vobiz) { sid = d.start.streamId; callSid = d.start.callId; key = qKey; }
      else { sid = d.start.streamSid; callSid = d.start.callSid; key = d.start.customParameters?.c; }
      c = CALLS.get(key);
      L('juda', vobiz ? 'vobiz ' + JSON.stringify(d.start.mediaFormat) : 'twilio');
      if (!c) { ws.close(); return; }
      c.shuru = Date.now();
      if (!c.kh) c.kh = naiKharcha();
      // Insaan jaisa: phone uthane wala pehle "हेलो" bolta hai — use bolne do, phir order (max 1.5s ruko)
      c.pehlaBaaki = true; c.chupMs = 0; c.poochha = 0;
      c.pehlaTimer = setTimeout(pehlaBolo, c.inbound ? 300 : Number(ENV.OPEN_WAIT_MS || 1500));
    } else if (d.event === 'media' && c) {
      const f = Buffer.from(d.media.payload, 'base64');
      const lv = rms(f), th = Math.max(500, noise * 3);
      if (lv > th) {
        speechMs += 20; silMs = 0;
        if (!inSpeech && speechMs >= 120) {
          inSpeech = true; frames = preroll.slice(); gen++; finals = []; interim = ''; c.chupMs = 0;
          if (c.pehlaBaaki) clearTimeout(c.pehlaTimer);
          if (c.kaatTimer) { clearTimeout(c.kaatTimer); c.kaatTimer = null; c.khatam = false; c.stage = 'baad'; L('kaatne se pehle dukaan boli — call chalu, sun rahe'); }
          // Google ko sirf ab se (baat shuru) audio — chup/bot ke waqt ka paisa nahi
          if (sttStream) sttStream.end();
          sttShuru();
          for (const p of frames) sttStream.write(p);
        }
        // Sirf zor par rokna goonj se bhi ruk jaata tha — ab shabd se rukta hai (upar STT mein). Bahut lambi awaaz par hi yahan.
        if (bolRaha && speechMs >= Number(ENV.BARGE_MS || 1500)) { L('lambi awaaz — bot chup'); chup(); }
      } else if (inSpeech) silMs += 20;
      else {
        speechMs = 0; noise = noise * 0.97 + lv * 0.03;
        if (!bolRaha && !busy && !c.pehlaBaaki && !c.khatam) {
          c.chupMs += 20;
          // 16 Dec Aditi: dukaan ne "ruko" kaha — hold ke waqt tak chuppi ginti nahi
          if (c.holdTak && Date.now() < c.holdTak) c.chupMs = 0;
          else if (c.holdTak) { c.holdTak = null; c.poochha = 0; c.chupMs = Number(ENV.CHUP_POOCHHO_MS || 6000); L('hold ka samay poora — ab poochhenge'); }
          if (c.introBaaki && !c.holdTak && c.chupMs >= 3000) { c.introBaaki = false; c.chupMs = 0; L('intro ke baad chup 3s — ab order'); play(c.pehliMu); }
          // 16 Dec Aditi: order sunane ke baad dukaan likh rahi hoti hai — 6 nahi, 12 sec chuppi tak ruko
          const chupHad = c.chupMs >= Number(ENV.CHUP_POOCHHO_MS || 6000) && (c.chupMs >= Number(ENV.CHUP_LIKHNE_MS || 12000) || !(() => { try { return /लिख लिया\?$|नोट कर लिया\?$/.test(JSON.parse(c.history[c.history.length - 1].content).bolna.trim()); } catch { return false; } })());
          if (chupHad) {
            L(`chup ${Math.round(c.chupMs / 1000)}s`);
            c.chupMs = 0;
            if (!c.poochha) {
              c.poochha = 1; L('chup — "आवाज़ आ रही है?"'); play(JALDI_AUDIO.get(JALDI.AWAAZ_AA_RAHI));
              // history mein bhi, taaki agla "हाँ" (awaaz aa rahi hai) ko order ki haan na samjha jaaye
              if (c.history.length >= 2) { c.history.push({ role: 'user', content: '(चुप्पी)' }); c.history.push({ role: 'assistant', content: JSON.stringify({ bolna: JALDI.AWAAZ_AA_RAHI, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false }) }); }
            }
            else { L('phir chup — baad mein call'); c.faisla = { bolna: JALDI.BAAD_MEIN, faisla: 'callback', minute: null, wajah: 'dukaan ne jawab nahi diya', khatam: true }; c.khatam = true; play(JALDI_AUDIO.get(JALDI.BAAD_MEIN)); }
          }
        }
      }
      if (inSpeech) { frames.push(f); if (sttStream) sttStream.write(f); }
      else { preroll.push(f); if (preroll.length > 15) preroll.shift(); }
      if (inSpeech && silMs >= Number(ENV.CHUP_MS || 500) && !(silMs < Number(ENV.ADHOORA_MS || 1100) && JALDI.adhooraLagta(abhiKaText()))) {
        inSpeech = false; speechMs = 0; silMs = 0;
        const audio = Buffer.concat(frames); frames = [];
        c.kh.sttSec += audio.length / 8000;
        if (sttStream) { sttStream.end(); sttStream = null; } // end karte hi Google pakka text jaldi deta hai
        const ms = Math.round(audio.length / 8);
        awaazSave(key, audio, busy ? 'busy' : 'turn');
        if (c.khatam) return;
        if (c.pehlaBaaki) { L(`pehla "हेलो" (${ms}ms) — ab order`); bandGen = gen; finals = []; interim = ''; pehlaBolo(); return; }
        if (busy) { baadMein.push(audio); L(`busy mein bole (${ms}ms) — line mein rakha`); return; }
        L(`baat ${ms}ms`);
        turn(audio);
      }
    } else if (d.event === 'mark' || d.event === 'playedStream') {
      const nm = d.event === 'mark' ? d.mark?.name : d.name;
      if (nm === pending) {
        bolRaha = false;
        if (c?.khatam && !busy && !c.kaatTimer) {
          // Insaan "धन्यवाद" bol kar turant phone nahi patakta — dukaan ka aakhri sawaal sunne ko thoda ruko
          c.kaatTimer = setTimeout(() => { L('khatam — call kaat rahe'); callKaato(callSid, vobiz ? 'vobiz' : 'twilio'); }, Number(ENV.KAATNE_SE_PEHLE_MS || 1500));
        }
      }
    } else if (d.event === 'stop') band();
  });
});
