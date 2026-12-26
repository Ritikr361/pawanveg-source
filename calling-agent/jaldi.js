// ---------------------------------------------------------------------------
//  Jaldi jawab (12 Dec): call ka dhaancha hamesha ek jaisa hai —
//    order bataya -> "haan" -> samay poochho -> minute -> khatam
//                 -> "nahi" -> wajah poochho -> khatam
//  In aam jawab ke liye Claude (1.3–1.7s) + TTS (0.5–0.9s) ka intezaar bekaar
//  hai. Yahan seedha niyam se pehchaan, aur awaaz pehle se bani rakhi hai
//  (server.js JALDI_AUDIO) -> jawab ~0.3s mein.
//  Jo saaf samajh na aaye (haan+nahi dono, 202 jaisa galat number, sawaal,
//  "hello") -> null -> Claude hi sambhalega. Shak ho to Claude.
// ---------------------------------------------------------------------------
const HAAN = /(^|\s)(हां|हाँ|हा|जी हां|जी हाँ|हो जाएगा|हो जायेगा|हो जाएगी|हो जायेगी|हो जाएंगे|बन जाएगा|बन जायेगा|बन जाएगी|बन जायेगी|कर देंगे|बना देंगे|ठीक है|ओके|ok|okay|yes)(\s|$|[।,.!?])/i;
const NAHI = /(नहीं|नही|नहि|(^|\s)ना(\s|$)|मना|कैंसल|कैंसिल|cancel|बंद|no(\s|$))/i;
// 17 Dec (Bharat Restaurant ki asli call): dukaan ne "बस इतना ही ना" (= bas itna hi hai na?) kaha, bot ne "ना" ko
// mana samjha aur order CANCEL kar diya. Vaakya ke aakhir ka "ना" sawaal hai ("सही है ना?"), mana nahi.
// Aur "इतना ही / और कुछ / बस यही" = dukaan order mila rahi hai. Aisi baat par tez faisla nahi — Claude sambhale.
const NA_SAWAAL = /(^|\s)(ही|है|हैं|हे|इतना|इतने|इतनी|यही|वही|बस|सही|ठीक|था|थी|न)\s+ना[\s?।.!,]*$/;
const MILA_RAHE = /(इतना ही|इतनी ही|इतने ही|बस इतना|बस इतने|बस यही|यही है|और कुछ|और कोई|और भी कुछ|सिर्फ इतना|सिर्फ़ इतना)/;
const milaRahe = t => { const s = String(t || '').trim(); return !!s && (NA_SAWAAL.test(s) || MILA_RAHE.test(s)) && !/(नहीं|नही|नहि|मना|कैंसल|कैंसिल|cancel|बंद|खत्म|ख़त्म|खतम)/i.test(s); };
const SAWAAL = /(\?|क्या|कौन|कितने का|कहाँ|कहां|फिर से|दोबारा|हेलो|हैलो|hello|बोलो|बोलिए|बोलिये|बताओ|बताइए|बताइये|सुनाओ|सुनो|कहो|कहिए|हां जी|जी बोल|कितनी|कौन सी|कौनसी|हाफ या फुल|हाफ कि फुल)/i;
// Order maanne ke PAKKE shabd. Sirf "हां" / "जी" / "ok" nahi — "हां बोलो" = "haan batao",
// order maanna nahi (12 Dec live call mein yahi galti hui). Akela "हां" -> Claude.
const PAKKA_HAAN = /(भेज दो|भेजो|भिजवा दो|चलेगा|बना दो|कर दो|ले लो|लगा दो|हो जाएगा|हो जायेगा|हो जाएगी|हो जायेगी|हो जाएंगे|बन जाएगा|बन जायेगा|बन जाएगी|बन जायेगी|कर देंगे|बना देंगे|बना दूंगा|कर दूंगा|ले लेंगे|ले लिया|एक्सेप्ट|accept)/i;

const SHABD = { 'पाँच': 5, 'पांच': 5, 'दस': 10, 'पंद्रह': 15, 'पन्द्रह': 15, 'बीस': 20, 'पच्चीस': 25, 'तीस': 30, 'पैंतीस': 35, 'चालीस': 40, 'पैंतालीस': 45, 'पचास': 50, 'साठ': 60 };
const BOLO = { 5: 'पाँच', 10: 'दस', 15: 'पंद्रह', 20: 'बीस', 25: 'पच्चीस', 30: 'तीस', 35: 'पैंतीस', 40: 'चालीस', 45: 'पैंतालीस', 50: 'पचास', 55: 'पचपन', 60: 'साठ', 70: 'सत्तर', 75: 'पचहत्तर', 80: 'अस्सी', 90: 'नब्बे' };
const MIN = 5, MAX = 90;
const SAMAY_SHABD = /(मिनट|मिनिट|मिनिट्स|min|घंट|घण्ट)/i;
const VIKALP_SHABD = /(बटर|सादी|सादा|शादी|प्लेन|दाल|हाफ|फुल|खट्टी|मीठी|चरकी|चरखी|तीखा|मसाला|प्याज|पैक|थाली|रोटी|सब्ज़ी|सब्जी)/;
const KHATAM = /(खत्म|ख़त्म|खतम|नहीं है|नही है|नहीं मिलेगा|उपलब्ध नहीं|मेन्यू में नहीं|मेनू में नहीं|नहीं बनेगा|नहीं बन पाएगा|छोड़ दो|छोड़ दीजिए|नहीं बनता)/;
const BAAD = /(बाद में|देर बाद|बाद फोन|बाद कॉल|फिर से (फोन|कॉल)|थोड़ी देर|भीड़|फ्री होकर|busy|बिज़ी|बिजी)/i;

// Text se minute: "20 25 मिनट" -> 25 (bada), "आधा घंटा" -> 30. Galat (202) -> null
function minuteNikalo(t) {
  const mil = [];
  if (/आधा घंटा|आधे घंटे|आधा घण्टा|half an hour/i.test(t)) mil.push(30);
  if (/पौन(ा|े)? घंट/i.test(t)) mil.push(45);
  if (/(^|\s)(एक|1) घंट/i.test(t)) mil.push(60);
  if (/डेढ़ घंट/i.test(t)) mil.push(90);
  for (const [w, n] of Object.entries(SHABD)) if (t.includes(w)) mil.push(n);
  const ank = (t.match(/\d+/g) || []).map(Number);
  if (ank.some(n => n > MAX)) return null;          // 202 / 2025 jaisa — STT ka galat number
  mil.push(...ank.filter(n => n >= MIN));
  if (!mil.length) return null;
  const m = Math.max(...mil);
  return m >= MIN && m <= MAX ? m : null;
}
// Bolne ke liye 5 ke guna mein (22 -> 25): pehle se bani awaaz mil jaati hai
const gol = m => { let r = Math.ceil(m / 5) * 5; while (!BOLO[r] && r < MAX) r += 5; return BOLO[r] ? r : 90; };

const SAMAY_POOCHHO = 'कितना समय लगेगा?';
const WAJAH_POOCHHO = 'क्या वजह है?';
const CANCEL_THEEK = 'ठीक है, ऑर्डर कैंसल कर रहे हैं। धन्यवाद।';
// 14 Dec (Sachin): time nahi poochhna, har order 35 min — accept par sirf "ठीक है, धन्यवाद।"
const FIX_MINUTE = 35;
// 14 Dec (Rithik): 35 min se zyada der = order hold, grahak se poochh kar call back
// 16 Dec (Aditi ki shikayat: "bot English bolta hai"): कस्टमर/कंफर्म/कॉल बैक ki jagah saral Hindi
const HOLD_LINE = 'ठीक है, मैं एक बार पूछकर आपको दोबारा फ़ोन करती हूँ।';
const holdKaro = m => ({ bolna: HOLD_LINE, faisla: 'item_khatam', minute: null, wajah: `der: ${m} min`, khatam: true, khatam_items: [] });
// 14 Dec (Rithik): "time lagega" ke saare jawab pehle se bane (Claude ka intezaar nahi)
const DER_POOCHHO = 'कितना टाइम लगेगा?';
const DER_THEEK = 'ठीक है, कोई बात नहीं, करवा दीजिए, मैं ऑर्डर पक्का कर देती हूँ।';
const derKiBaat = t => /(टाइम लगेगा|टाइम लगे|समय लगेगा|देर|लेट|late|time|थोड़ा रुक|रुकना पड़ेगा|वेट)/i.test(String(t || ''));
const THEEK_DHANYAVAD = 'ठीक है, धन्यवाद।';
// Asli calls (16 Dec): "हां कर लिया", "हो जाए", "हां हो" — STT ne aakhri shabd kaata, matlab haan hi tha
const HAAN_ADHOORA = /^(हां|हाँ|जी|ओके|यस)?\s*(मैं\s*)?(कर लिया|कर लिए|कर दिया|हो जाए|हो|हो गया|ठीक है कर दो)(\s*(जी|भाई|मैडम|सर))?[\s,।?!.]*$/i;
const SIRF_HAAN = /^(?=.*[^\s,।?!.])(हां|हाँ|हा|जी|ओके|ok|okay|yes|यस|ठीक है|ठीक|बिल्कुल|[\s,।?!.])+$/i;
// 16 Dec Aditi: "एक दो मिनट चालू रखना" — bot 6 sec baad hi "आवाज़ आ रही है?" poochh kar call kaat deta tha.
// Dukaan 'ruko' bole to bot ek line bol kar sach mein rukta hai (server.js: HOLD_MS, 2 minute).
const RUKO_LINE = 'जी, ठीक है, मैं लाइन पर हूँ।';
const RUKO = /(चालू रख|होल्ड|hold|रुको|रुकिए|रुकिये|रुक जाओ|रुक जाइए|रुक जाइये|जरा रुक|ज़रा रुक|एक मिनट|1 मिनट|दो मिनट|2 मिनट|एक सेकंड|एक सेकेंड|वेट करो|वेट कीजिए|wait|लाइन पर रह)/i;
const rukoKaha = text => { const t = String(text || '').trim(); return !!t && t.length <= 60 && RUKO.test(t) && !PAKKA_HAAN.test(t) && !NAHI.test(t) && !BAAD.test(t) && !/(लगेगा|लगेंगे|लगेगी|रुकना पड़|में हो|में बन|में दे)/.test(t); };
// Hold ke beech dukaan apne staff se baat karti hai ("भैया दो रोटी लगाओ") — uspar bot nahi bolta. Sirf jab bot se baat ho:
const WAPAS_AAYE = /(हां|हाँ|हा|जी|हेलो|हैलो|हलो|hello|बोल|बता|सुना|ओके|ok|yes|यस|लिख|नोट|ठीक|हो जाएगा|हो जायेगा|बन जाएगा|नहीं|नही|कैंसल|मिनट)/i;
const wapasAaye = t => WAPAS_AAYE.test(String(t || ''));
// 16 Dec Sachin ki test call: "एक-एक करके बोलो धीरे-धीरे" par bot ne wahi line usi raftaar se dohra di,
// aur akele "कितना है" (= kitne item) par paise ki baat ki. Dono = har item alag, beech mein thehraav.
const DHEERE = /(धीरे|एक-एक|एक एक करके|एक एक कर|आराम से|रुक-रुक|रुक रुक|स्लो|slow|जल्दी मत|इतना जल्दी|फास्ट मत)/i;
const SIRF_KITNA = /^(कितना|कितने|कितनी)(\s*(है|हैं|हे|हां|आइटम|आइटम है|आइटम हैं|सामान है))?(\s*(भाई|जी|यार))?[\s,।?!.]*$/;
const dheereSunao = t => { const s = String(t || '').trim(); return !!s && s.length <= 60 && (DHEERE.test(s) || SIRF_KITNA.test(s)) && !PAKKA_HAAN.test(s) && !NAHI.test(s); };
const acceptLine = m => THEEK_DHANYAVAD;

// stage: 'order' (poochha "ho jayega?"), 'time' (samay poochha), 'wajah' (wajah poochhi)
function samjho(text, stage, opt = {}) {
  const t = String(text || '').trim();
  if (!t) return null;
  if (milaRahe(t)) return null; // 17 Dec: "बस इतना ही ना" = order mila rahe hain, mana nahi -> Claude
  // 16 Dec Aditi: bot ne "ऑर्डर हो जाएगा?" poochha, dukaan ne "ओके" bola, bot ne wahi sawaal dobara poochha.
  // Is sawaal ke jawab mein akela हाँ / जी / ओके / यस / ठीक है = haan. ("हाँ बोलो" jaisa nahi — wo SIRF_HAAN mein aata hi nahi)
  if (stage === 'order' && opt.hoJayegaPoochha && (SIRF_HAAN.test(t) || HAAN_ADHOORA.test(t)) && !NAHI.test(t) && !BAAD.test(t) && !KHATAM.test(t)) return { bolna: THEEK_DHANYAVAD, faisla: 'accept', minute: FIX_MINUTE, wajah: null, khatam: true };
  // "baad mein phone karo" / "abhi bheed hai" = CALLBACK, mana nahi -> Claude
  if (BAAD.test(t)) return null;
  // 14 Dec test: "9 बजे तक हो जाएगा" ko JALDI ne 9 minute -> "दस मिनट" samjha. Ghadi ka time = Claude (wo "नौ बजे तक" dohrata hai, samayYaad minute theek karta hai)
  if (/(\d{1,2}\s*[:.]\s*\d{2})|बजे|बज\s|साढ़े|सवा|पौने/.test(t)) return null;
  // "रोटी में टाइम लगेगा" (bina number) -> "कितना टाइम लगेगा?" — vikalp shabd (रोटी/दाल) se pehle pakdo
  if (stage === 'order' && derKiBaat(t) && !KHATAM.test(t) && !NAHI.test(t) && !SAWAAL.test(t) && !/\d|मिनट|घंट/.test(t)) return { bolna: DER_POOCHHO, faisla: 'abhi_nahi', minute: null, wajah: null, khatam: false };
  // "मटर पनीर खत्म है" = ITEM_KHATAM — kaunsa item, ye Claude hi pakde
  if (stage !== 'wajah' && KHATAM.test(t)) return null;
  // Item ke vikalp ki baat ("ये रोटी सादी?", "दाल कौन सी") — call kaatne se pehle jawab chahiye -> Claude
  if (stage !== 'wajah' && VIKALP_SHABD.test(t)) return null;
  // Order wale sawaal par dukaan item dohra sakti hai ("दस तंदूरी...") -> wahan sirf "मिनट/घंटा" ke saath wala number samay hai
  const m = stage === 'order' && !SAMAY_SHABD.test(t) ? null : minuteNikalo(t);
  const haan = HAAN.test(t), nahi = NAHI.test(t);
  if (haan && nahi) return null;                    // "nahi nahi ho jayega" — Claude samjhe
  if (/\d/.test(t) && m === null && (stage === 'time' || haan)) return null; // galat number -> Claude poochhe "बीस मिनट?"

  if (stage === 'order') {
    if (nahi && !SAWAAL.test(t)) return { bolna: WAJAH_POOCHHO, faisla: 'reject', minute: null, wajah: null, khatam: false };
    if (m && m > FIX_MINUTE && !SAWAAL.test(t)) return holdKaro(m);
    if (m && (PAKKA_HAAN.test(t) || haan) && !SAWAAL.test(t)) { return { bolna: THEEK_DHANYAVAD, faisla: 'accept', minute: FIX_MINUTE, wajah: null, khatam: true }; }
    if (PAKKA_HAAN.test(t) && !SAWAAL.test(t)) return { bolna: THEEK_DHANYAVAD, faisla: 'accept', minute: FIX_MINUTE, wajah: null, khatam: true };
    return null;
  }
  if (stage === 'time') {
    if (nahi || SAWAAL.test(t)) return null;            // "कौन सी दाल? 20 मिनट" — pehle sawaal ka jawab Claude de                          // samay ke beech "nahi" — Claude
    if (m && m > FIX_MINUTE) return holdKaro(m);
    if (m) { return { bolna: DER_THEEK, faisla: 'accept', minute: FIX_MINUTE, wajah: null, khatam: true }; }
    return null;
  }
  if (stage === 'wajah') {
    if (haan) return null;                          // man badla? Claude
    if (SAWAAL.test(t) && t.length < 12) return null;
    return { bolna: CANCEL_THEEK, faisla: 'reject', minute: null, wajah: t, khatam: true };
  }
  return null;
}
// Jawab ke baad agla stage
function agla(stage, j) {
  if (j.khatam) return 'khatam';
  if (j.bolna === DER_POOCHHO) return 'time';
  if (j.faisla === 'item_khatam') return 'item'; // kaunsa item khatam — wajah Claude hi sambhale, tez raasta nahi
  if (/(मिनट|समय)/.test(j.bolna || '') && /\?/.test(j.bolna || '') && j.faisla !== 'reject') return 'time'; // Claude ne samay poochha
  if (j.faisla === 'accept' && !j.minute) return 'time';
  if (j.faisla === 'reject') return 'wajah';
  return stage;
}
// Insaan jaisa: bot bolte waqt dukaan ka "हां / जी / हेलो / अच्छा" = sun rahe hain (hunkaara), rokne ka ishaara nahi
const HUNKAARA = /^(हां|हाँ|हा|जी|हेलो|हैलो|हलो|hello|अच्छा|हम्म|हूं|हूँ|ओके|ok|okay|बोलो|हां जी|जी हां|[\s,।?!.])+$/i;
const sirfHunkaara = t => !!String(t || '').trim() && HUNKAARA.test(String(t).trim());
// Semantic end-of-turn (LiveKit/OpenAI semantic VAD jaisa, sasta roop): baat adhoori lage to thoda aur ruko
// "20 ..." / "हां लेकिन ..." / "अभी तो ..." -> dukaan ka vaakya abhi poora nahi hua
const ADHOORA = /(और|लेकिन|पर|तो|मतलब|कि|वो|अभी|एक|से|में|का|की|के|जो|या|बस|देखो|सुनो|रुको|अं|उम्म|\d)$/;
const adhooraLagta = t => { const s = String(t || '').trim().replace(/[,।.?!]+$/, ''); return !!s && ADHOORA.test(s); };
const AWAAZ_AA_RAHI = 'हेलो? आवाज़ आ रही है?';
const BAAD_MEIN = 'ठीक है, थोड़ी देर में फिर कॉल करती हूँ।';
// 14 Dec: order ke baad "क्या आपने ऑर्डर नोट कर लिया?" — stage 'note'
const HO_JAYEGA_POOCHHO = 'जी, ऑर्डर हो जाएगा?';
const DOHRAO_MAANG = /(दोहरा|दोबारा|फिर से|फिरसे|रिपीट|repeat|एक बार और|एक बार फिर|समझ नहीं|समझ नही|सुनाई नहीं|सुनाई नही|नोट नहीं|नोट नही|लिखा नहीं|लिखा नही|धीरे|क्या बोल|क्या कहा)/i;
const NOTE_HUA = /(^|\s)(हां|हाँ|हा|जी|जी हां|जी हाँ|हां जी|ठीक है|ठीक|ओके|ok|okay|yes|यस|नोट|लिख लिया|लिख दिया|लिखवा दिया|लिख लिए|कर लिया|कर लिए|हो गया|हो चुका|ले लिया|समझ गया|समझ गए|आ गया)(\s|$|[।,.!?])/i;
const SIRF_NAHI = /^(नहीं|नही|ना|नो|no|नहीं जी|जी नहीं|[\s,।?!.])+$/i;
const SUNAAO = /(बोलिए|बोलिये|बोलो|बताओ|बताइए|बताइये|क्या (आर्डर|ऑर्डर|order)|(आर्डर|ऑर्डर) क्या|कौन सा (आर्डर|ऑर्डर)|कौनसा (आर्डर|ऑर्डर))/i;
const SIRF_HELLO = /^(हेलो|हैलो|हलो|hello|क्या|कौन|बोलो|बोलिए|हां बोलो|जी बोलिए|नमस्ते|राम राम|[\s,।?!.])+$/i;
// 'dohrao' = order phir sunao | 'noted' = "हो जाएगा?" poochho | null = seedha faisla / Claude
function noteSamjho(text) {
  const t = String(text || '').trim();
  if (!t) return null;
  if (DOHRAO_MAANG.test(t) || SIRF_NAHI.test(t) || SIRF_HELLO.test(t)) return 'dohrao';
  if (samjho(t, 'order')) return null;            // "हो जाएगा 20 मिनट" / "कैंसल" — seedha faisla
  // 14 Dec Maharaja: "हां बोलिए क्या आर्डर है" ko "noted" maan liya tha — dukaan ne order suna hi nahi
  if (SUNAAO.test(t) && !/(हो जाएगा|हो जायेगा|हो जाएगी|हो जायेगी|बन जाएगा|बन जाएगी|कर देंगे|कर देते)/.test(t)) return 'dohrao';
  if (BAAD.test(t) || KHATAM.test(t) || VIKALP_SHABD.test(t) || NAHI.test(t)) return null; // Claude
  if (NOTE_HUA.test(t) && t.length <= 40) return 'noted';
  return null;
}
// 14 Dec Maharaja (3): dukaan ne 3 baar poochha "isko lene kaun aa raha hai", bot order dohrata raha -> dukaan ne kaat diya
const LENE_KAUN = /((कौन|किसको|कब|कोई).{0,25}(लेने|ले जाने|ले जाएगा|ले जायेगा|लेके|आ रहा|आ रही|आएगा|आयेगा|आवेगा|भेज)|राइडर|rider|डिलीवरी (बॉय|वाला|वाले|पार्टनर)|लड़का कब|बंदा कब|पिकअप|pickup)/i;
const LENE_JAWAB = 'जी, पवनवेग का डिलीवरी पार्टनर आकर ले जाएगा। ऑर्डर हो जाएगा?';
const LENE_JAWAB_SAMAY = 'जी, पवनवेग का डिलीवरी पार्टनर आकर ले जाएगा। धन्यवाद।';
const leneKaun = t => LENE_KAUN.test(String(t || ''));
// 16 Dec test call (Sachin): "कब तक करना है यह" — bot ne jawab hi nahi diya. Har order 35 minute ka hai.
const KAB_TAK = /(कब तक|कितनी देर में|कितने टाइम में|कितने समय में|कितने बजे तक|कब देना|कब चाहिए|कब तक चाहिए|कब तक करना|कब तक बनाना|टाइम कितना है)/;
const KAB_TAK_JAWAB = 'जी, पैंतीस मिनट में। ऑर्डर हो जाएगा?';
// 16 Dec Sachin ki test call: "नहीं नहीं, मेरी बात सुनो" par bot ne baat suni hi nahi, apna sawaal poochhta raha
const SUNO = /(मेरी बात सुन|बात तो सुन|बात सुनो|बात सुनिए|बात सुनिये|पहले सुनो|पहले सुनिए|सुनो तो|सुनिए तो|एक बात बताओ|एक बात सुन|रुको सुनो|सुनो सुनो)/;
const SUNO_LINE = 'जी, बोलिए।';
const sunoKaha = t => { const s = String(t || '').trim(); return !!s && s.length <= 60 && SUNO.test(s) && !PAKKA_HAAN.test(s); };
const kabTak = t => KAB_TAK.test(String(t || '')) && !NAHI.test(String(t || ''));
// Claude ki line mein ye kabhi dukaan ko nahi sunana: khud ko sudharna, grahak ki jaankari, payment
const MANA_VAAKYA = /(फिर से बोलती|फिरसे बोलती|मैं फिर से|नहीं,? मैं|गलती से|सॉरी,? मैंने गलत|\.\.\.|…|पेमेंट|कैश|ऑनलाइन पे|पता|जिला|ज़िला|मोबाइल|फ़ोन नंबर|फोन नंबर|ग्राहक(?! ने)(?! की डिटेल)(?! का नोट)(?! की नोट)(?! ने लिखा)|डिलीवरी\s+\S+\s+(के|को) लिए)/i;
const vaakyaThik = v => !MANA_VAAKYA.test(String(v || ''));
const SAARI_LINE = [SUNO_LINE, KAB_TAK_JAWAB, RUKO_LINE, DER_POOCHHO, DER_THEEK, HOLD_LINE, LENE_JAWAB, LENE_JAWAB_SAMAY, HO_JAYEGA_POOCHHO, AWAAZ_AA_RAHI, BAAD_MEIN, SAMAY_POOCHHO, WAJAH_POOCHHO, CANCEL_THEEK, ...Object.keys(BOLO).map(n => acceptLine(Number(n)))];

// Sirf salaam/sawaal, koi faisla nahi: "हेलो", "क्या", "हां बोलो", "फिर से बोलो" -> order dobara sunao
const DOHRAO = /^(हेलो|हैलो|हलो|hello|हां|हाँ|हा|जी|हां जी|जी हां|क्या|कौन|हां बोलो|बोलो|जी बोलिए|बोलिए|हां बताओ|बताओ|क्या बोल|क्या बोला|क्या बोलो|फिर से बोलो|दोबारा बोलो|क्या क्या|क्या-क्या|सुनाओ|नमस्ते|राम राम|जय श्री राम|[\s,।?!.])+$/i;
const dohraoKya = t => { const s = String(t || '').trim(); return !!s && s.length <= 40 && DOHRAO.test(s.replace(/[-]/g, ' ')) && !PAKKA_HAAN.test(s) && !NAHI.test(s); };
// Dukaan ne samay saaf bola tha ("बीस पच्चीस मिनट") par beech mein sawaal aa gaya aur Claude aakhir mein 20 (default) maan gaya
// -> jo minute dukaan ne "मिनट/घंटा" ke saath bola, wahi sach (aakhri wala). Claude ka minute dukaan ke bole hue mein ho to wahi.
// 14 Dec Bharat call se seekha: dukaan "6:20 tak" (ghadi ka time) bolti hai, minute nahi.
// Abhi ke IST time se minute nikaalo. Shaam ko "6" = 18 baje.
function ghadiSeMinute(t, now = Date.now()) {
  const m = [...String(t).matchAll(/(\d{1,2})\s*[:.]\s*(\d{2})|(\d{1,2})\s*बजे/g)].pop();
  if (!m) return null;
  const h = Number(m[1] ?? m[3]), mi = Number(m[2] ?? 0);
  if (h > 23 || mi > 59) return null;
  const ist = new Date(now + 5.5 * 3600e3), abhi = ist.getUTCHours() * 60 + ist.getUTCMinutes();
  let lakshya = h * 60 + mi;
  if (h <= 12 && lakshya < abhi) lakshya += 12 * 60;
  const d = lakshya - abhi;
  return d >= MIN && d <= 120 ? Math.min(d, MAX) : null;
}
// 14 Dec test: "9 बजे तक हो जाएगा" = accept, ghadi ke time se minute; bot "ठीक है, नौ बजे तक। धन्यवाद।" (Claude 2/3 baar dobara "हो जाएगा?" poochhta tha)
const GHANTA = ['', 'एक', 'दो', 'तीन', 'चार', 'पाँच', 'छह', 'सात', 'आठ', 'नौ', 'दस', 'ग्यारह', 'बारह'];
function ghadiAccept(text, now = Date.now()) {
  const t = String(text || '');
  if (NAHI.test(t) || BAAD.test(t) || KHATAM.test(t) || /साढ़े|सवा|पौने|\d\s*[:.]\s*\d/.test(t)) return null;
  if (!/(हो जाएगा|हो जायेगा|हो जाएगी|हो जायेगी|दे देंगे|दे दूंगा|बन जाएगा|बन जाएगी|बना देंगे|भेज देंगे|तैयार|रेडी|ready)/i.test(t)) return null;
  const m = t.match(/(\d{1,2})\s*बजे/); if (!m) return null;
  const h = Number(m[1]), minute = ghadiSeMinute(t, now);
  if (!minute || h < 1 || h > 12) return null;
  if (minute > FIX_MINUTE) return holdKaro(minute);
  return { bolna: THEEK_DHANYAVAD, faisla: 'accept', minute: FIX_MINUTE, wajah: null, khatam: true };
}
function samayYaad(dukaanKiBaatein, j, now = Date.now()) {
  if (!j || j.faisla !== 'accept' && j.faisla !== 'item_khatam') return j;
  const bole = dukaanKiBaatein.map(t => ghadiSeMinute(t, now) || (SAMAY_SHABD.test(t) ? minuteNikalo(t) : null)).filter(Boolean);
  if (!bole.length || bole.includes(j.minute)) return j;
  const m = gol(bole[bole.length - 1]);
  return { ...j, minute: m, bolna: j.bolna.replace(/(बीस|पच्चीस|तीस|पंद्रह|दस|चालीस|पैंतालीस|साठ) मिनट/, `${BOLO[m]} मिनट`) };
}
// ---------------------------------------------------------------------------
// 16 Dec (Sachin): "keyboard DEC likhne par December sujhata hai" — STT ke galat sune shabd sudhaaro.
// (1) Pakki list: asli calls mein Google ne yahi galat suna. (2) Order ke shabd se 1 akshar ka fark = order wala shabd.
// ---------------------------------------------------------------------------
const GALAT_SUNA = [[/शादी/g, 'सादी'], [/रोती/g, 'रोटी'], [/इटली/g, 'इडली'], [/एटम/g, 'आइटम'], [/दलबाती/g, 'दाल बाटी'], [/दाल बाती/g, 'दाल बाटी'], [/आर्डर/g, 'ऑर्डर'],
  [/हो जाए(?![गंग])(?=[\s,।?!.]|$)/g, 'हो जाएगा']];
const AAM_SHABD = new Set('हां हाँ हैं है जी कर कौन कौनसी कितना कितनी कितने बोल बोलो बोलिए सुनो लिया दिया जाएगा मगर अगर फिर मैं हम आप वाला वाली वाले इसको उसको किसको भेज दोनों सबको बाद पहले अभी कभी नहीं नही ठीक बात रात साथ हाथ यार भाई मैडम'.split(' '));
function lev(a, b) { const A = [...a], B = [...b]; if (Math.abs(A.length - B.length) > 1) return 9; let p = Array.from({ length: B.length + 1 }, (_, i) => i); for (let i = 1; i <= A.length; i++) { const q = [i]; for (let j = 1; j <= B.length; j++) q[j] = Math.min(p[j] + 1, q[j - 1] + 1, p[j - 1] + (A[i - 1] === B[j - 1] ? 0 : 1)); p = q; } return p[B.length]; }
// orderShabd: is call ke order ke Devanagari shabd (server.js c.orderShabd)
function sudhaaro(text, orderShabd = []) {
  let t = String(text || ''); const badla = [];
  for (const [re, sahi] of GALAT_SUNA) t = t.replace(re, m => { if (m !== sahi) badla.push(`${m}->${sahi}`); return sahi; });
  const shabd = new Set(orderShabd.filter(w => [...w].length >= 3));
  if (shabd.size) t = t.split(/(\s+)/).map(w => {
    const saaf = w.replace(/[,।?!.]/g, '');
    if ([...saaf].length < 3 || shabd.has(saaf) || AAM_SHABD.has(saaf) || /\d|[A-Za-z]/.test(saaf)) return w;
    const mile = [...shabd].filter(x => lev(saaf, x) === 1);
    if (mile.length !== 1) return w;
    badla.push(`${saaf}->${mile[0]}`); return w.replace(saaf, mile[0]);
  }).join('');
  return { text: t, badla };
}
const orderShabdNikalo = lines => [...new Set(lines.join(' ').split(/[\s,।?!.-]+/).filter(w => [...w].length >= 3 && !AAM_SHABD.has(w) && !/\d|[A-Za-z]/.test(w)))];
// 16 Dec: ginti ki jaanch code se (AI jaanch 8 mein 4-6 baar hi pakadti thi). Har item-vaakya ki shuruaat ki ginti jodo,
// order ki kul ginti se milao. Koi vaakya ginti se shuru na ho to null (pata nahi) — tab ye jaanch kuch nahi rokti.
const GINTI = { 'एक': 1, 'दो': 2, 'तीन': 3, 'चार': 4, 'पाँच': 5, 'पांच': 5, 'छह': 6, 'छः': 6, 'छे': 6, 'सात': 7, 'आठ': 8, 'नौ': 9, 'दस': 10, 'ग्यारह': 11, 'बारह': 12, 'तेरह': 13, 'चौदह': 14, 'पंद्रह': 15, 'सोलह': 16, 'सत्रह': 17, 'अठारह': 18, 'उन्नीस': 19, 'बीस': 20, 'पच्चीस': 25, 'तीस': 30 };
function lineKiGinti(line) {
  const vk = String(line || '').split(/(?<=[।?!])\s*/).map(v => v.trim()).filter(v => v && !/सुनिए|का ऑर्डर।$|लिख लिया|नोट कर लिया|\?$/.test(v));
  if (!vk.length) return null;
  let kul = 0;
  for (const v of vk) { const w = v.replace(/^(पहला|दूसरा|तीसरा|चौथा|पाँचवाँ|पांचवां)[,،]?\s*/, '').split(/[\s,]+/)[0]; const n = GINTI[w] ?? (/^\d+$/.test(w) ? Number(w) : null); if (n == null) return null; kul += n; }
  return kul;
}
const gintiGalat = (order, line) => { const l = lineKiGinti(line); if (l == null || !order?.items?.length) return false; return l !== order.items.reduce((s, i) => s + (Number(i.ginti) || 0), 0); };
module.exports = { milaRahe, gintiGalat, lineKiGinti, SUNO_LINE, sunoKaha, sudhaaro, orderShabdNikalo, dheereSunao, KAB_TAK_JAWAB, kabTak, RUKO_LINE, rukoKaha, wapasAaye, DER_POOCHHO, HOLD_LINE, derKiBaat, FIX_MINUTE, THEEK_DHANYAVAD, ghadiAccept, leneKaun, LENE_JAWAB, LENE_JAWAB_SAMAY, vaakyaThik, ghadiSeMinute, noteSamjho, HO_JAYEGA_POOCHHO, samayYaad, adhooraLagta, samjho, agla, minuteNikalo, dohraoKya, sirfHunkaara, AWAAZ_AA_RAHI, BAAD_MEIN, SAARI_LINE };

// node jaldi.js -> apni jaanch
if (require.main === module) {
  const T = [
    ['order', 'रोटी में टाइम लगेगा', 'abhi_nahi', null, false],
    ['order', 'थोड़ा लेट होगा', 'abhi_nahi', null, false],
    ['time', 'बीस मिनट', 'accept', 35, true],
    ['order', 'हां 50 मिनट में हो जाएगा', 'item_khatam', null, true],
    ['time', 'एक घंटा लगेगा', 'item_khatam', null, true],
    ['time', 'आधा घंटा', 'accept', 35, true],
    ['samay', '9 बजे तक हो जाएगा', null, null, true],
    ['order', 'हां साढ़े आठ तक दे देंगे', null, null, true],
    ['order', 'हां हो जाएगा', 'accept', 35, true],
    ['order', 'हां हो जाएगा हो जाएगा', 'accept', 35, true],
    ['order', 'हां हो जाएगी', 'accept', 35, true], // 14 Dec Apna Restaurant
    ['order', 'हां 20 मिनट में हो जाएगा', 'accept', 35, true],
    ['order', 'नहीं हो पाएगा', 'reject', null, false],
    ['order', 'नहीं नहीं हो जाएगा', null],
    ['order', 'क्या-क्या फिर से बोलो', null],
    ['order', 'हेलो', null],
    ['order', 'हां क्या बोला', null],
    ['order', 'हां बोलो', null],
    ['order', 'हां', null],
    ['order', 'जी बताइए', null],
    ['order', 'ठीक है', null],
    ['order', '20 मिनट', null],
    ['order', 'ठीक है हो जाएगा', 'accept', 35, true],
    ['order', 'भेज दो अभी भेज दो', 'accept', 35, true],
    ['order', 'हां ठीक है 20 मिनट', 'accept', 35, true],
    ['order', 'चलेगा 15 मिनट में', 'accept', 35, true],
    ['order', 'हां, हो जाएगा। दस तंदू', 'accept', 35, true],
    ['order', 'अभी बहुत भीड़ है, थोड़ी देर बाद फोन करो। ऑर्डर अभी नहीं ले सकता।', null],
    ['wajah', 'अभी भीड़ है आधे घंटे बाद फोन करो', null],
    ['time', 'दाल कौन सी चाहिए 20 मिनट लगेंगे', null],
    ['order', 'बटर वाली कितनी है', null],
    ['order', 'दस रोटी बन जाएगा, पर मटर पनीर आज खत्म हो गया है', null],
    ['time', '20 25 मिनट लगेंगे तो यह रोटी शादी मटर में', null],
    ['time', '20 मिनट लगेंगे', 'accept', 35, true],
    ['time', '20 25 मिनट लगेंगे', 'accept', 35, true],
    ['time', '20 से 25 मिनट लगेंगे', 'accept', 35, true],
    ['time', 'आधा घंटा लगेगा', 'accept', 35, true],
    ['time', 'बीस मिनट', 'accept', 35, true],
    ['time', '202 मिनट लगेंगे', null],
    ['time', '22 मिनट', 'accept', 35, true],
    ['time', 'पता नहीं', null],
    ['time', 'हां', null],
    ['wajah', 'माल खत्म हो गया', 'reject', null, true],
    ['wajah', 'दुकान बंद है', 'reject', null, true],
    ['wajah', 'नहीं नहीं हो जाएगा', null],
    // 17 Dec Bharat Restaurant: ye mana NAHI hai
    ['order', 'बस इतना ही ना', null],
    ['order', 'इतना ही ना', null],
    ['wajah', 'इतना ही ना एक आलू छोले और कुछ', null],
    ['order', 'एक आलू छोले और', null],
    ['order', 'सही है ना', null],
    ['order', 'बस यही है', null],
    ['order', 'इतना ही है ना हो जाएगा', null],
    // asli mana ab bhi mana
    ['order', 'ना', 'reject', null, false],
    ['order', 'ना ना नहीं होगा', 'reject', null, false],
    ['order', 'नहीं बस इतना नहीं बनेगा', null], // 'नहीं बनेगा' = KHATAM -> Claude (pehle se aisa hi)
    ['wajah', 'आज बंद है', 'reject', null, true],
  ];
  let f = 0;
  for (const [st, txt, fa, mi, kh] of T) {
    const r = samjho(txt, st);
    const ok = fa === null ? r === null : r && r.faisla === fa && r.minute === mi && r.khatam === kh;
    if (!ok) f++;
    console.log(ok ? 'PASS' : 'FAIL', st.padEnd(5), txt.padEnd(28), '->', r ? `${r.faisla} ${r.minute} ${r.khatam} | ${r.bolna}` : 'Claude');
  }
  // 16 Dec: "ऑर्डर हो जाएगा?" poochhne ke BAAD ke jawab
  for (const [txt, fa] of [['ओके', 'accept'], ['ओके।', 'accept'], ['जी', 'accept'], ['हां जी', 'accept'], ['यस', 'accept'], ['ठीक है', 'accept'], ['हां ठीक है', 'accept'], ['यस हो जाएगा आपका ऑर्डर', 'accept'],
      ['हां बोलो', null], ['हां बोलिए बोलिए', null], ['नहीं', 'reject'], ['ओके पर रोटी नहीं है', null], ['हेलो', null], ['क्या', null], ['', null]]) {
    const r = samjho(txt, 'order', { hoJayegaPoochha: true });
    const ok = fa === null ? r === null : r && r.faisla === fa; if (!ok) f++;
    console.log(ok ? 'PASS' : 'FAIL', 'hojayega?', txt.padEnd(24), '->', r ? `${r.faisla} ${r.minute} | ${r.bolna}` : 'Claude');
  }
  // bina "हो जाएगा?" poochhe akela "ओके" ab bhi Claude ke paas (12 Dec wala niyam nahi tootna chahiye)
  { const r = samjho('ओके', 'order'); const ok = r === null; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'order', 'ओके (bina poochhe)'.padEnd(24), '->', r ? r.faisla : 'Claude'); }
  // 16 Dec: ruko pehchaan
  for (const [txt, want] of [['एक दो मिनट चालू रखना', true], ['एक मिनट', true], ['रुको जरा', true], ['होल्ड करो', true], ['दो मिनट रुकिए', true], ['थोड़ा रुको', true], ['एक मिनट रुको भैया', true],
      ['एक मिनट में हो जाएगा', false], ['20 मिनट लगेगा', false], ['थोड़ा रुकना पड़ेगा', false], ['बाद में फोन करो', false], ['नहीं रुको मत', false], ['हां हो जाएगा', false], ['हेलो', false]]) {
    const ok = rukoKaha(txt) === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'ruko', txt.padEnd(24), rukoKaha(txt));
  }
  // 16 Dec: galat sune shabd ka sudhaar (asli calls ki baatein)
  const os = orderShabdNikalo(['दो तवा रोटी सादी।', 'एक दाल तड़का।', 'एक दाल बाटी।', 'दो इडली वड़ा।', 'एक मटर पनीर।']);
  for (const [txt, want] of [['बाल कौन सी', 'दाल कौन सी'], ['20 25 मिनट लगेंगे तो यह रोटी शादी मटर में', '20 25 मिनट लगेंगे तो यह रोटी सादी मटर में'], ['हां रोटी अपने वो सिंपल रोती है', 'हां रोटी अपने वो सिंपल रोटी है'],
      ['नोट कर लिया पर बट इटली इटली बड़ा नहीं', 'नोट कर लिया पर बट इडली इडली वड़ा नहीं'], ['एक-एक करके एटम बोलो', 'एक-एक करके आइटम बोलो'], ['हां अरे एक दलबाती और दो रोटी', 'हां अरे एक दाल बाटी और दो रोटी'],
      ['हो जाए', 'हो जाएगा'], ['हो जाएगा', 'हो जाएगा'], ['हां बोलिए क्या आर्डर है', 'हां बोलिए क्या ऑर्डर है'], ['हां ठीक है मगर टाइम लगेगा', 'हां ठीक है मगर टाइम लगेगा'], ['कौन लेने आ रहा है', 'कौन लेने आ रहा है'], ['रात को भेज दो', 'रात को भेज दो']]) {
    const r = sudhaaro(txt, os).text; const ok = r === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'sudhaar', txt.padEnd(30), '->', r);
  }
  // 16 Dec: asli calls mein "likh liya" ke roop
  for (const [txt, want] of [['हां वो तो लिखवा दिया', 'noted'], ['आर्डर नोट हो चुका है आपका', 'noted'], ['हां कर लिए', 'noted'], ['जी मैं कर लिया', 'noted'], ['कर कर लिया कर लिया', 'noted'], ['ओके नोट कर लिया जी', 'noted'], ['अभी तो नोट नहीं कर', null], ['वापस से बताइए', 'dohrao']]) {
    const r = noteSamjho(txt); const ok = want === null ? r !== 'noted' : r === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'note', txt.padEnd(28), '->', r);
  }
  for (const [txt, fa] of [['हां कर लिया', 'accept'], ['हो जाए', 'accept'], ['हां हो', 'accept'], ['कर दिया', 'accept'], ['हां ठीक है कर दो', 'accept'], ['हां हो जाएगा नहीं अभी नहीं होगा अभी', null], ['हो जाएगा मैं', 'accept']]) {
    const r = samjho(sudhaaro(txt).text, 'order', { hoJayegaPoochha: true }); const ok = fa === null ? r === null : r && r.faisla === fa; if (!ok) f++;
    console.log(ok ? 'PASS' : 'FAIL', 'hojayega?2', txt.padEnd(24), '->', r ? r.faisla : 'Claude');
  }
  { const o = { items: [{ ginti: 4 }, { ginti: 1 }] };
    for (const [line, want] of [['जी, सुनिए। अदिति रेस्टोरेंट का ऑर्डर। तीन बटर तवा रोटी। तीन सादी तवा रोटी। एक दाल तड़का। क्या आपने ऑर्डर लिख लिया?', true],
        ['जी, सुनिए। अदिति रेस्टोरेंट का ऑर्डर। चार तवा रोटी बटर वाली। एक दाल तड़का। क्या आपने ऑर्डर लिख लिया?', false],
        ['जी, सुनिए। अदिति रेस्टोरेंट का ऑर्डर। दो बटर तवा रोटी। दो बटर तवा रोटी। एक दाल तड़का। क्या आपने ऑर्डर लिख लिया?', false],
        ['जी, सुनिए। अदिति रेस्टोरेंट का ऑर्डर। तवा रोटी चार। एक दाल तड़का। क्या आपने ऑर्डर लिख लिया?', false],
        ['जी, सुनिए। अदिति रेस्टोरेंट का ऑर्डर। पहला, चार तवा रोटी। दूसरा, दो दाल तड़का। क्या आपने ऑर्डर लिख लिया?', true]]) {
      const ok = gintiGalat(o, line) === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'ginti', String(lineKiGinti(line)).padEnd(5), line.slice(30, 80));
    } }
  for (const [txt, want] of [['नहीं नहीं नहीं नहीं मेरी बात सुनो अभी नहीं', true], ['भैया बात तो सुनो', true], ['एक बात बताओ', true], ['सुनिए तो', true], ['हां हो जाएगा बात सुनो', false], ['हेलो', false], ['सुनाओ ऑर्डर', false]]) {
    const ok = sunoKaha(txt) === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'suno', txt.padEnd(24), sunoKaha(txt));
  }
  for (const [txt, want] of [['एक-एक करके बोलो धीरे-धीरे यार', true], ['कितना है', true], ['कितने हैं भाई', true], ['धीरे बोलो', true], ['आराम से बताओ', true],
      ['आलू पराठे कितने हैं', false], ['कितना टाइम लगेगा', false], ['हो जाएगा धीरे से भेज दो', false], ['नहीं धीरे नहीं', false], ['कितने का है', false]]) {
    const ok = dheereSunao(txt) === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'dheere', txt.padEnd(24), dheereSunao(txt));
  }
  for (const [txt, want] of [['हां ठीक है कब तक करना है यह', true], ['कितनी देर में चाहिए', true], ['कब तक देना है', true], ['नहीं कब तक भी नहीं होगा', false], ['हां हो जाएगा', false]]) {
    const ok = kabTak(txt) === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'kabtak', txt.padEnd(24), kabTak(txt));
  }
  for (const [txt, want] of [['हां बोलिए', true], ['हेलो', true], ['हां लिख लिया', true], ['भैया दो रोटी लगाओ', false], ['अरे पानी देना', false]]) {
    const ok = wapasAaye(txt) === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'wapas', txt.padEnd(24), wapasAaye(txt));
  }
  for (const [t, want] of [['हेलो', true], ['क्या बोल', true], ['हां बोलो', true], ['क्या-क्या फिर से बोलो', true], ['नमस्ते बताओ', true], ['हां हो जाएगा', false], ['नहीं', false], ['20 मिनट', false], ['भेज दो', false]]) {
    const ok = dohraoKya(t) === want; if (!ok) f++; console.log(ok ? 'PASS' : 'FAIL', 'dohrao', t.padEnd(24), dohraoKya(t));
  }
  console.log(f ? `\n${f} FAIL` : `\nsab pass (${T.length} + 16 Dec ke naye)`); process.exit(f ? 1 : 0);
}
