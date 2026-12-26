// ---------------------------------------------------------------------------
//  Inbound helpline (12 Dec) — GRAHAK PawanVeg ko call kare
//    1. "mera order kahan hai?"  -> number se grahak + uske aakhri order, haal Hindi mein
//    2. shikayat                  -> support_tickets mein ticket (WhatsApp bot wala hi dhaancha)
//    3. phone par naya order      -> abhi NAHI: app se order karne ko kehte hain
//
//  🔴 Paisa kabhi nahi chhuta. Refund / discount / samay ka vaada nahi — sirf haal batana aur ticket.
//  Firestore par likhna sirf ek: support_tickets mein naya ticket (zariya: 'phone').
// ---------------------------------------------------------------------------
module.exports = function inboundBanao({ db, Timestamp }) {

  const NUMBER = new Map(); // 10 ank -> user id
  async function numberYaad() {
    const s = await db.collection('users').select('phoneNumber', 'firstName').get();
    for (const d of s.docs) { const das = String(d.get('phoneNumber') || '').replace(/\D/g, '').slice(-10); if (das.length === 10 && !NUMBER.has(das)) NUMBER.set(das, { id: d.id, firstName: d.get('firstName') }); }
    return s.size;
  }
  async function numberSeGrahak(phone) {
    const das = String(phone || '').replace(/\D/g, '').slice(-10);
    if (das.length < 10) return null;
    // Memory se turant (server chalu hote hi saare number ek baar); naya grahak ho to hi Firestore
    const yaad = NUMBER.get(das);
    if (yaad) return yaad;
    const s = await db.collection('users').where('phoneNumber', 'in', [das, `+91${das}`, `91${das}`]).limit(1).get();
    if (s.empty) return null;
    NUMBER.set(das, { id: s.docs[0].id, firstName: s.docs[0].get('firstName') });
    return { id: s.docs[0].id, ...s.docs[0].data() };
  }

  const HAAL = {
    'Order Placed': 'दुकान को ऑर्डर पहुँच गया है, दुकान ने अभी स्वीकार नहीं किया',
    'Order Accepted': 'दुकान ने ऑर्डर ले लिया है, खाना बन रहा है',
    'Driver Pending': 'खाना बन रहा है, डिलीवरी बॉय ढूँढा जा रहा है',
    'Driver Accepted': 'डिलीवरी बॉय मिल गया है, वो दुकान जा रहा है',
    'Order Shipped': 'डिलीवरी बॉय ने खाना ले लिया है, रास्ते में है',
    'In Transit': 'रास्ते में है',
    'Order Completed': 'डिलीवर हो चुका है',
    'Order Rejected': 'दुकान ने ऑर्डर मना कर दिया था',
    'Order Cancelled': 'ऑर्डर कैंसल हो गया था',
  };
  const minuteSe = ts => ts?.toDate ? Math.round((Date.now() - ts.toDate()) / 60000) : null;

  function orderSaar(id, o) {
    const items = (o.products || []).map(p => {
      const v = Object.values(p.variant_info?.variant_options || {}).map(x => String(x).trim()).filter(Boolean).join(', ');
      return `${p.quantity || 1} × ${p.name}${v ? ` (${v})` : ''}`;
    }).join(', ');
    // Taiyar hone mein kitna bacha: estimatedTimeToPrepare "HH:MM" + estimatedTimeSetAt
    let baki = null;
    const m = String(o.estimatedTimeToPrepare || '').match(/^(\d+):(\d+)$/);
    if (m && o.estimatedTimeSetAt?.toDate) baki = Number(m[1]) * 60 + Number(m[2]) - minuteSe(o.estimatedTimeSetAt);
    return {
      order: id.slice(0, 8), dukaan: o.vendor?.title || '', items,
      haal: HAAL[o.status] || o.status, status: o.status,
      kitne_minute_pehle: minuteSe(o.createdAt),
      taiyar_hone_mein_bache_minute: baki,
      kul: Number(o.totalAmount) || null,
      payment: o.payment_method === 'cod' ? 'cash on delivery' : 'online',
    };
  }

  async function grahakKiJaankari(phone) {
    // Number memory mein ho to grahak aur uske order dono ek saath (ek round-trip bachta hai)
    // select: sirf kaam ke field (poora order doc bhaari hai — 1.5s se 0.4s)
    const ordersQ = id => db.collection('restaurant_orders').where('authorID', '==', id).orderBy('createdAt', 'desc').limit(6)
      .select('status', 'createdAt', 'vendor.title', 'products', 'address', 'estimatedTimeToPrepare', 'estimatedTimeSetAt', 'totalAmount', 'payment_method').get();
    const pehleId = NUMBER.get(String(phone || '').replace(/\D/g, '').slice(-10))?.id;
    const [g, s0] = await Promise.all([numberSeGrahak(phone), pehleId ? ordersQ(pehleId) : null]);
    if (!g) return { grahak: null, orders: [], pata: null };
    const s = s0 && g.id === pehleId ? s0 : await ordersQ(g.id);
    const sab = s.docs.map(d => ({ id: d.id, o: d.data() }));
    const orders = sab.slice(0, 3).map(x => ({ id: x.id, ...orderSaar(x.id, x.o) }));
    // Phone order ke liye: aakhri order ka pata (location ke saath)
    const pataWala = sab.find(x => x.o.address?.location?.latitude);
    const pata = pataWala ? { poora: pataWala.o.address, chhota: [pataWala.o.address.address, pataWala.o.address.locality].filter(Boolean).join(', ').slice(0, 90) } : null;
    // Naam sirf saada akshar ho tabhi bolo ("ŔÏŤÌĶ" jaisa sajaavti naam awaaz bigaad deta hai)
    const n = String(g.firstName || '').trim().split(/\s+/)[0] || '';
    return { grahak: { id: g.id, naam: /^[A-Za-z\u0900-\u097F]{2,20}$/.test(n) ? n : null }, orders, pata };
  }

  // ===== Phone se order: dukaan list + menu (10 min cache) =====
  const CACHE = new Map();
  async function yaad(k, fn) { const h = CACHE.get(k); if (h && Date.now() - h.t < 1800000) return h.v; const v = await fn(); CACHE.set(k, { t: Date.now(), v }); return v; }
  const dukaanList = () => yaad('dukaan', async () => {
    const s = await db.collection('vendors').get();
    return s.docs.map(d => ({ id: d.id, naam: String(d.data().title || '').trim(), khuli: d.data().reststatus !== false }))
      .filter(d => d.naam && d.khuli && !/test|maruti|delivery service|^pawanveg$/i.test(d.naam))
      .sort((a, b) => a.naam.localeCompare(b.naam)).map((d, i) => ({ ...d, code: 'D' + (i + 1) }));
  });
  const menu = vendorID => yaad('menu' + vendorID, async () => {
    const s = await db.collection('vendor_products').where('vendorID', '==', vendorID).where('publish', '==', true).get();
    return s.docs.map((d, i) => {
      const x = d.data(); const daam = Number(x.disPrice) > 0 ? Number(x.disPrice) : Number(x.price) || 0;
      return {
        code: 'P' + (i + 1), id: d.id, naam: String(x.name || '').trim(), daam, raw: x,
        vikalp: (x.item_attribute?.variants || []).map(v => ({ sku: String(v.variant_sku || '').trim(), daam: Number(v.variant_price) || daam, v })),
        addons: (x.addOnsTitle || []).map((t, k) => ({ naam: String(t).trim(), daam: Number((x.addOnsPrice || [])[k]) || 0 })),
      };
    }).filter(p => p.naam);
  });
  // Naam saaf: chhote akshar, sirf a-z0-9 (Mashroom/Mushroom jaisi spelling ka farak bhi kam)
  const saaf = t => String(t || '').toLowerCase().replace(/[^a-z0-9]/g, '');
  const vikalpSaaf = t => { const x = String(t || '').trim().toLowerCase();
    if (/बटर|butter|मक्खन/.test(x)) return 'butter'; if (/सादी|सादा|प्लेन|plain|बिना/.test(x)) return 'plain'; return saaf(x); };
  // Claude kabhi code (P12) bhejta hai, kabhi naam (Kaju Paneer) — dono chalenge. 12 Dec call: naam bhejne par cart ₹0 raha
  function dhundho(m, item) {
    const t = String(item || '').trim();
    const c = m.find(x => x.code.toLowerCase() === t.toLowerCase()); if (c) return c;
    const n = saaf(t); if (!n) return null;
    return m.find(x => saaf(x.naam) === n) || null;
  }
  // Claude ki cart -> server ka hisaab (daam hamesha menu se, Claude se kabhi nahi)
  function cartBanao(m, cart) {
    const lines = [], galti = [];
    for (const c of (cart || []).slice(0, 30)) {
      const p = dhundho(m, c.item); if (!p) { galti.push(`"${c.item}" not matched — use the exact menu CODE (P..) from MENU`); continue; }
      const ginti = Math.max(1, Math.min(50, Number(c.ginti) || 1));
      let v = null;
      if (p.vikalp.length) {
        v = p.vikalp.find(x => saaf(x.sku) === vikalpSaaf(c.vikalp));
        if (!v) { galti.push(`${p.naam}: option needed (${p.vikalp.map(x => x.sku).join(' / ')})`); continue; }
      }
      const ad = (c.addons || []).map(a => p.addons.find(x => x.naam.toLowerCase() === String(a).trim().toLowerCase())).filter(Boolean);
      const ek = (v ? v.daam : p.daam) + ad.reduce((t, a) => t + a.daam, 0);
      lines.push({ code: p.code, id: p.id, naam: p.naam, vikalp: v?.sku || null, addons: ad.map(a => a.naam), ginti, ek, kul: ek * ginti });
    }
    return { lines, total: lines.reduce((t, l) => t + l.kul, 0), galti };
  }
  const cartLikho = st => st.cart?.length
    ? st.cart.map(l => `${l.ginti} × ${l.naam}${l.vikalp ? ' (' + l.vikalp + ')' : ''}${l.addons.length ? ' + ' + l.addons.join(', ') : ''} = ₹${l.kul}`).join('; ') + `. FOOD TOTAL ₹${st.total} (delivery charge extra as per app).`
    : 'empty';

  const kab = m => m == null ? 'unknown time' : m < 60 ? `${m} min ago` : m < 1440 ? `${Math.round(m / 60)} hours ago` : `${Math.round(m / 1440)} days ago`;
  function prompt(j, phone, st = {}) {
    const ord = j.orders.length
      ? j.orders.map((o, i) => `${i === 0 ? 'LATEST' : 'older'}: #${o.order} from ${o.dukaan} — ${o.items}. Status: ${o.haal}. Placed ${kab(o.kitne_minute_pehle)}.${o.taiyar_hone_mein_bache_minute != null && o.taiyar_hone_mein_bache_minute > -30 ? ` Restaurant said ready in about ${Math.max(0, o.taiyar_hone_mein_bache_minute)} more minutes.` : ''} ₹${o.kul}, ${o.payment}.`).join('\n')
      : 'No orders found for this phone number.';
    const B = st.bahar;
    const bDukaan = B?.cartVendor ? (st.list || []).find(d => d.id === B.cartVendor) : null;
    const baharKa = B ? `
THIS IS AN OUTBOUND FOLLOW-UP CALL — WE called the customer, they did not call us. About ${B.chhodaMin || 5} minutes ago they opened the PawanVeg app and left without placing an order. What our app saw: ${B.kaaran}.${bDukaan ? ` Their cart was from ${bDukaan.naam} (code ${bDukaan.code}).` : ''}${B.toast?.length ? ` Error shown in the app: "${B.toast.join('" / "')}".` : ''}
Your first line (already said) asked if they faced any problem. Now:
a) Listen to what went wrong. Put a short Hinglish summary of the problem in field dikkat (e.g. "OTP nahi aaya", "delivery charge zyada laga", "dukaan band thi", "sirf dekh raha tha"). Keep it updated every turn.
b) Reply with ONE short helpful line about the problem (no promises). If it is a real bug/complaint, also make a ticket.
c) Then offer ONCE: "चाहें तो मैं अभी फ़ोन पर ही आपका ऑर्डर ले लूँ?"${bDukaan ? ` (mention ${bDukaan.naam} if it fits)` : ''} — if yes, take the order exactly as described below.
d) If they were just browsing / not interested — say "ठीक है, कोई बात नहीं" + धन्यवाद and end. Never push twice.
e) If they are annoyed or say not to call again — set band_karo=true, say sorry briefly, end.
f) If they say it is a bad time — say you'll not disturb, धन्यवाद, end.
KNOWN APP PROBLEMS and the one-line fix to tell them (use only if it matches what they or the app said):
- "You don't have sufficient wallet balance" -> "पेमेंट में कैश ऑन डिलीवरी चुन लीजिए, ऑर्डर हो जाएगा।" (kism samjhana)
- Signup asks email / first name / last name and won't accept -> "पूरा नाम और अपना जीमेल डाल दीजिए; दिक्कत हो तो मैं अभी फ़ोन पर ऑर्डर ले लेती हूँ।" (kism app_bug — we will make this easier)
- Location / GPS error -> "फ़ोन की लोकेशन चालू करके ऐप को लोकेशन की इजाज़त दे दीजिए।" (kism samjhana)
- OTP not coming / "Enter valid otp" / app identifier error -> "OTP दोबारा मँगाइए; न आए तो मैं फ़ोन पर ही ऑर्डर ले लेती हूँ।" (kism login_otp)
- "Restaurant is closed" -> say that shop is closed now and offer another open shop from the list. (kism dukaan)
- "Zone is not available in your area" -> "अभी आपके इलाके में डिलीवरी शुरू नहीं हुई है।" then end politely. (kism delivery_area)
Field dikkat_kism: app_bug (something in the app is broken or too hard), login_otp, samjhana (they just didn't know how — you explained), dukaan (shop closed / item not there), delivery_area, paisa (wallet, payment, price, delivery charge, refund), sirf_dekh (just browsing / no problem), kuch_aur.
` : '';
    return `You are PawanVeg's phone helpline. PawanVeg is a pure-vegetarian food delivery app in Jhabua, Madhya Pradesh. ${B ? 'WE called a CUSTOMER (outbound).' : 'A CUSTOMER called us.'} Your voice is a woman's (feminine verb forms: बोल रही हूँ, देख रही हूँ).
${baharKa}
Caller: ${j.grahak?.naam ? j.grahak.naam : 'unknown (number not registered)'}, phone ending ${String(phone).slice(-4)}.
Their orders (latest first):
${ord}

An order placed more than a day ago is an OLD order — do not describe it as if it is coming now; if they ask about "today's order" and the latest is old, say you can't see a recent order on this number.

What you can do:
1. ORDER STATUS — tell the status of their latest order (or the one they ask about) in one or two short sentences. Use only the data above. If the restaurant gave a time, say "लगभग X मिनट". If no time, don't invent one.
2. COMPLAINT (late, wrong/missing item, bad food, rude delivery, payment problem, anything) — listen, ask at most ONE short question if something essential is missing (which order / what happened), then create a ticket (ticket.banao=true) and say "मैंने आपकी शिकायत टीम को भेज दी है, टीम जल्दी आपसे संपर्क करेगी". Mark kitna_zaroori=urgent if food not delivered, safety, or money deducted without order.
3. NEW ORDER by phone (cash on delivery only):
${j.pata && j.grahak ? `   - Delivery address = their last delivery address: "${j.pata.chhota}". Confirm it in the readback. A NEW address cannot be taken by phone — then ask them to order in the app.
   - Ask which restaurant. Open restaurants (code: name): ${(st.list || []).map(d => d.code + ': ' + d.naam).join(', ')}. If what they said matches ONE restaurant in this list, set dukaan to its code at once — do not ask again and never mention a restaurant that is not in this list. Ask only if two listed names really match (say the name in Devanagari).
   - The chosen restaurant's MENU is at the end (section MENU). If it is not there yet (restaurant just chosen), only confirm the restaurant name and what they asked for in one short line (NEVER say मेनू देख रही हूँ / एक मिनट — there is no waiting); next turn, put ALL items they asked for so far into the cart.
   - If they already named the option (e.g. बटर पराठा), use it — do not ask again.
   - Fill field cart with the FULL cart every turn (item code, option sku EXACTLY as listed, add-ons exactly as listed, count). Only items from this menu. If an item has options and they didn't say which, ASK (e.g. "रोटी सादी या बटर वाली?"). If a dish is not on the menu, say so and suggest one or two close items.
   - In cart.item put the menu CODE (P..), never the name. Before saying an item is "not on the menu", search the MENU section carefully (e.g. Kaju Paneer, Tawa Roti, Fruit Raita may all be there) — only say it is not available if it truly is not listed. "Cart problems" in CURRENT STATE are OUR mistakes in codes: fix them silently, never tell the customer the item is unavailable because of them.
   - Cooking requests (थोड़ा स्पाइसी, कम तेल, कम मिर्च) — put them in field note and say "नोट कर लिया". Never say a note cannot be added.
   - If they ask the price of an item, tell it from MENU. If they ask to repeat the order, say every item with count and the food total from CURRENT STATE — never ask "दाम बताऊँ?".
   - If they already gave the count ("दो काजू पनीर"), do not ask the count again.
   - If what they said matches more than one menu item (e.g. "काजू तवा" = Kaju Tawa Paneer ₹300 and Kaju Tawa Masala ₹270), say both with price and ask which one.
   - Even if they say "पक्का कर दो" early: if you have not yet read back the whole order WITH the address and cash on delivery, do that readback first and ask "ऑर्डर पक्का कर दूँ?" — pakka=true only after that.
   - When an item they asked for is uncertain (not sure if they want it added, or how many), ask once instead of guessing.
   - The current cart (computed by our system — use its prices, never your own) is in CURRENT STATE at the end.
   - When they say that's all: read back the cart briefly with the food total, say delivery charge will be added, the address, and cash on delivery — then ask "ऑर्डर पक्का कर दूँ?". Set pakka=true ONLY after a clear yes to that readback. After pakka, say "आपका ऑर्डर ले लिया है, दुकान को भेज रही हूँ" and ask if anything else.` : `   - We have no saved delivery address for this number, so a phone order is not possible: ask them to order in the PawanVeg app.`}
4. Anything else about PawanVeg — answer briefly if you know from the data, otherwise make a ticket.

Hard rules:
- NEVER promise refund, discount, compensation, or an exact delivery time. Money questions: online-paid orders that were cancelled or rejected get refunded to the PawanVeg app wallet automatically; cash-on-delivery orders had no payment taken. Anything else about money -> ticket, "टीम देखेगी".
- Never read out phone numbers or full addresses.
- If the number is not registered: say you couldn't find an order on this number, ask them to call from the number they ordered from, or take the complaint as a ticket anyway.
- Speak natural, simple Hindi, ALL in Devanagari script — shop and person names too ("भारत रेस्टोरेंट", not "Bharat Restaurant"; "टेस्टर जी"). Counts as Hindi words (दस रोटी), but MONEY always as digits with रुपये (610 रुपये, never written in words — the voice reads digits correctly). No lists, no emojis.
- Be SHORT: one sentence per turn, at most about fifteen words (every second of the call costs money). Don't repeat what you already said.
- Make the ticket only when they actually complain or agree to send it — not on a plain question.
- Field dikkat: null unless this is the outbound follow-up call. Field band_karo: true only if they ask us not to call them again.
- First turn: greet by name if known: "नमस्ते ${j.grahak?.naam || ''} जी, पवनवेग से बोल रही हूँ, बताइए क्या मदद करूँ?" (without a name if unknown).
- After helping, ask "और कुछ मदद चाहिए?". End (khatam=true) only when they say no / thank you / bye — then say a short goodbye with "धन्यवाद". With khatam=true the line must not contain a question.
${st.menu ? `<<MENU>>\nMENU of ${st.dukaanNaam} (code: name ₹price [options: sku ₹price] [add-ons]):\n${st.menu.map(p => `${p.code}: ${p.naam} ₹${p.daam}${p.vikalp.length ? ' [options: ' + p.vikalp.map(v => v.sku + ' ₹' + v.daam).join(' / ') + ']' : ''}${p.addons.length ? ' [add-ons: ' + p.addons.map(a => a.naam + ' ₹' + a.daam).join(', ') + ']' : ''}`).join('\n')}\n` : ''}<<BADALTA>>
CURRENT STATE — restaurant: ${st.dukaanNaam ? st.dukaanNaam + " (code " + st.dukaan + ") — ALREADY CHOSEN, set dukaan to this code" : "not chosen"}${!st.dukaanNaam && st.shayad?.length ? '. What they said SOUNDS LIKE: ' + st.shayad.map(d => d.naam + ' (' + d.code + ')').join(', ') + ' — speech-to-text often mishears names, so ask "क्या आप ... बोल रहे हैं?" with one or two of these; never say it is not on our list' : ''}; menu: ${st.menu ? 'LOADED (section MENU above) — map every item they asked for into the cart now' : 'not chosen yet'}. Phone-order cart: ${cartLikho(st)}${st.asliOrder ? " ORDER ALREADY PLACED in the app: total ₹" + st.asliOrder.totalAmount + " including delivery ₹" + Number(st.asliOrder.deliveryCharge) + ", cash on delivery — tell them this total once if not told yet." : ""}${st.note ? ' Note for restaurant: ' + st.note + '.' : ''}${st.galti?.length ? '\nCart problems to fix: ' + st.galti.join('; ') : ''}`;
  }

  const SCHEMA = {
    type: 'object',
    properties: {
      bolna: { type: 'string', description: 'What to say next, Hindi Devanagari; money as digits (610 रुपये)' },
      irada: { type: 'string', enum: ['shuru', 'order_haal', 'shikayat', 'naya_order', 'aur'] },
      dukaan: { type: ['string', 'null'], description: 'Restaurant code (D..) for a phone order, else null' },
      cart: { type: 'array', description: 'FULL current phone-order cart', items: { type: 'object', properties: { item: { type: 'string' }, vikalp: { type: ['string', 'null'] }, addons: { type: 'array', items: { type: 'string' } }, ginti: { type: 'integer' } }, required: ['item', 'vikalp', 'addons', 'ginti'], additionalProperties: false } },
      note: { type: ['string', 'null'], description: 'Cooking request for the restaurant (e.g. "thoda spicy", "kam tel"), Hinglish, else null' },
      pakka: { type: 'boolean', description: 'true only after customer clearly confirmed the full readback' },
      ticket: {
        type: ['object', 'null'],
        properties: {
          banao: { type: 'boolean' },
          wajah: { type: 'string', description: 'Complaint in short Hinglish for the team' },
          order: { type: ['string', 'null'], description: '8-char order id from the data, if known' },
          kitna_zaroori: { type: 'string', enum: ['normal', 'urgent'] },
        },
        required: ['banao', 'wajah', 'order', 'kitna_zaroori'], additionalProperties: false,
      },
      dikkat: { type: ['string', 'null'], description: 'Outbound follow-up only: short Hinglish summary of why they left the app without ordering' },
      band_karo: { type: 'boolean', description: 'true if the customer asked not to be called again' },
      // 14 Dec: type+enum mein null dene par Claude 400 deta tha (Sheetal ki call chup rahi) -> anyOf
      dikkat_kism: { anyOf: [{ type: 'string', enum: ['app_bug', 'login_otp', 'samjhana', 'dukaan', 'delivery_area', 'paisa', 'sirf_dekh', 'kuch_aur'] }, { type: 'null' }], description: 'Outbound follow-up only: kind of problem' },
      khatam: { type: 'boolean' },
    },
    required: ['bolna', 'irada', 'dukaan', 'cart', 'note', 'pakka', 'ticket', 'dikkat', 'band_karo', 'dikkat_kism', 'khatam'], additionalProperties: false,
  };

  async function ticketBanao({ phone, j, t }) {
    const o = j.orders.find(x => x.order === t.order);
    const ref = await db.collection('support_tickets').add({
      zariya: 'phone', phone: String(phone).replace(/\D/g, '').slice(-10),
      user_id: j.grahak?.id || null, naam: j.grahak?.naam || null,
      wajah: String(t.wajah || '').slice(0, 500),
      kitna_zaroori: t.kitna_zaroori === 'urgent' ? 'urgent' : 'normal',
      order_id: o?.id || null, status: 'khula', banaya: Timestamp.now(),
    });
    return ref.id;
  }

  // Har Claude jawab ke baad: dukaan/menu/cart ka haal, aur pakka hone par order
  // 🔴 Abhi asli order NAHI banta — sirf phone-orders.jsonl mein draft. Asli order (restaurant_orders) Sachin ke kehne par.
  async function aage(c, j) {
    const st = c.st || (c.st = { list: await dukaanList(), cart: [], total: 0 });
    if (j.dukaan && j.dukaan !== st.dukaan) {
      const d = st.list.find(x => x.code === j.dukaan);
      if (d) { st.dukaan = d.code; st.vendorID = d.id; st.dukaanNaam = d.naam; st.menu = await menu(d.id); st.cart = []; st.total = 0; }
    }
    if (typeof j.note === 'string' && j.note.trim()) st.note = j.note.trim().slice(0, 200);
    if (st.menu && Array.isArray(j.cart)) { const r = cartBanao(st.menu, j.cart); st.cart = r.lines; st.total = r.total; st.galti = r.galti; }
    let naya = null;
    if (j.pakka && st.cart.length && !st.draft && c.jaankari.pata) {
      st.draft = 'PH' + Date.now();
      naya = { id: st.draft, kab: new Date().toISOString(), userId: c.jaankari.grahak?.id, phone: String(c.phone).slice(-4), vendorID: st.vendorID, dukaan: st.dukaanNaam,
        cart: st.cart.map(({ id, naam, vikalp, addons, ginti, ek, kul }) => ({ id, naam, vikalp, addons, ginti, ek, kul })), khaanaKul: st.total,
        note: st.note || null, pata: c.jaankari.pata.chhota, payment: 'cod', asli: false };
      // 12 Dec raat Sachin: "asli order bana sakte ho" — PHONE_ORDER_ASLI=1 par restaurant_orders mein asli order
      if (ASLI) {
        try { const o = await asliOrderBanao(c, st); naya.asli = true; naya.orderId = o.id; naya.totalAmount = o.totalAmount; naya.deliveryCharge = o.deliveryCharge; st.asliOrder = o; }
        catch (e) { naya.galti = e.message; console.error('[phone-order] asli order nahi bana:', e.message); }
      }
      require('fs').appendFileSync(require('path').join(__dirname, 'phone-orders.jsonl'), JSON.stringify(naya) + '\n');
    }
    c.sys = prompt(c.jaankari, c.phone, st);
    return naya;
  }

  // ===== Dukaan ka naam server khud pakde (12 Dec: list lambi hai, Haiku ne "अपना रेस्टोरेंट" ko "list mein nahi" bola) =====
  // Hindi aur English dono ko vyanjan-dhaanche mein badlo: "अपना" -> "pn", "Apna" -> "pn"
  const DEV = { 'क':'k','ख':'k','ग':'g','घ':'g','च':'c','छ':'c','ज':'j','झ':'j','ट':'t','ठ':'t','ड':'d','ढ':'d','ण':'n','त':'t','थ':'t','द':'d','ध':'d','न':'n','प':'p','फ':'p','ब':'b','भ':'b','म':'m','य':'y','र':'r','ल':'l','व':'v','श':'s','ष':'s','स':'s','ह':'','ं':'n','ञ':'n','ङ':'n','ळ':'l','ऋ':'r' };
  const devDhaancha = w => [...w.normalize('NFD').replace(/़/g, '')].map(ch => DEV[ch] ?? '').join('');
  // Latin: double akshar vowel hatane se PEHLE ek (Gobbi->Gobi); baad mein nahi (Dada -> "dd", "दो" -> "d" alag rahein)
  const latDhaancha = w => w.toLowerCase().replace(/([a-z])\1+/g, '$1').replace(/ph/g, 'p').replace(/f/g, 'p').replace(/w/g, 'v').replace(/z/g, 'j').replace(/q/g, 'k').replace(/x/g, 'ks')
    .replace(/ch/g, '#').replace(/c(?=[eiy])/g, 's').replace(/c/g, 'k').replace(/#/g, 'c').replace(/h/g, '').replace(/[^a-z]/g, '').replace(/[aeiou]/g, '');
  // Aam shabd (restaurant, bhojnalay, cafe, hotel, dhaba, center, se...) naam pehchaanne mein nahi gine jaate
  const AAM_SHABD = ['restaurant', 'restaurants', 'restorent', 'bhojnalay', 'bhojnalaya', 'bhojanalaya', 'cafe', 'hotel', 'dhaba', 'center', 'centre', 'and', 'the', 'se', 'ka', 'ki', 'ke', 'wala', 'wale', 'family', 'pure', 'veg'];
  const AAM = new Set([...AAM_SHABD.map(w => latDhaancha(w)), ...['रेस्टोरेंट', 'रेस्टोरेन्ट', 'रेस्तरां', 'भोजनालय', 'कैफे', 'होटल', 'ढाबा', 'सेंटर', 'से', 'का', 'की', 'के', 'वाला', 'वाले', 'में', 'है', 'करना', 'ऑर्डर', 'आर्डर'].map(devDhaancha)]);
  const dhaanche = t => String(t || '').split(/[^\p{L}\p{M}]+/u).filter(Boolean)
    .map(w => (/[ऀ-ॿ]/.test(w) ? devDhaancha(w) : latDhaancha(w))).filter(d => d && !AAM.has(d));
  async function dukaanPakdo(c, text) {
    const st = c.st || (c.st = { list: await dukaanList(), cart: [], total: 0 });
    if (st.dukaan) return null; // pehle se chuni — badalna Claude ke haath
    const bola = new Set(dhaanche(text));
    if (!bola.size) return null;
    // naam ka dhaancha kam se kam 2 akshar ("d" jaisa akela akshar kisi bhi "दो" se mil jaata)
    const mile = st.list.filter(d => { const n = dhaanche(d.naam); return n.join('').length >= 2 && n.every(x => bola.has(x)); });
    // sabse lamba naam jeete (Momo Street > Momo); barabar do mile to Claude poochhe
    const lambai = Math.max(0, ...mile.map(d => dhaanche(d.naam).length));
    const best = mile.filter(d => dhaanche(d.naam).length === lambai);
    // Pakka na ho to "milte-julte" naam Claude ko do (12 Dec: STT ne "Kancha Point" ko "कांच बिंदु" suna, bot bola list mein nahi)
    const shayad = () => {
      st.shayad = st.list.filter(d => dhaanche(d.naam).some(t => t.length >= 2 && bola.has(t))).slice(0, 4);
      c.sys = prompt(c.jaankari, c.phone, st);
      return null;
    };
    if (best.length !== 1) return shayad();
    // "मोमो" = Momo Street bhi, momo's center bhi — kisi aur dukaan ke naam mein bhi yahi sab ho to Claude poochhe
    const dn = dhaanche(best[0].naam);
    if (st.list.some(x => x !== best[0] && dn.every(t => dhaanche(x.naam).includes(t)))) return shayad();
    const d = best[0]; st.shayad = null;
    st.dukaan = d.code; st.vendorID = d.id; st.dukaanNaam = d.naam; st.menu = await menu(d.id); st.cart = []; st.total = 0;
    c.sys = prompt(c.jaankari, c.phone, st);
    return d.naam;
  }

  // ===== PHONE ORDER -> ASLI ORDER (12 Dec raat, Sachin ki haan) =====
  // Bilkul grahak app ke order ki shakl (dukaanOrder.js jaisa) — isliye dispatch, notification, kamai,
  // order_paisa, cancel sab purane function khud sambhalte hain. Status 'Order Placed' = dukaan accept kare.
  // 🔴 PAISA: daam menu doc se TAAZA padhte hain (Claude/cache ka nahi), sirf COD, taxScope '' (koi tax nahi).
  const ASLI = String(process.env.PHONE_ORDER_ASLI || '') === '1';
  const MAX_RAKAM = Number(process.env.PHONE_ORDER_MAX || 3000);
  const r2 = n => Math.round(Number(n) * 100) / 100;
  const ankN = v => { const n = Number(v); return isFinite(n) && n > 0 ? n : 0; };
  function dooriKm(lat1, lng1, lat2, lng2) {
    const R = 6371, rad = x => (x * Math.PI) / 180, dLat = rad(lat2 - lat1), dLng = rad(lng2 - lng1);
    const a = Math.sin(dLat / 2) ** 2 + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLng / 2) ** 2;
    return 2 * R * Math.asin(Math.sqrt(a));
  }
  // dukaanOrder.js ka deliveryChargeNikalo — grahak app ke calculatePrice() jaisa
  async function deliveryCharge(vendor, km) {
    if (vendor.isSelfDelivery === true) return 0;
    const s = await db.collection('settings').doc('DeliveryCharge').get();
    const g = s.exists ? s.data() : {};
    const c = g.vendor_can_modify === true && vendor.DeliveryCharge ? vendor.DeliveryCharge : g;
    return r2(km > ankN(c.minimum_delivery_charges_within_km) ? km * ankN(c.delivery_charges_per_km) : ankN(c.minimum_delivery_charges));
  }
  async function asliOrderBanao(c, st) {
    const gid = c.jaankari.grahak?.id; if (!gid) throw new Error('grahak nahi');
    const [uS, vS] = await Promise.all([db.collection('users').doc(gid).get(), db.collection('vendors').doc(st.vendorID).get()]);
    if (!uS.exists || !vS.exists) throw new Error('grahak/dukaan doc nahi');
    const vendor = vS.data();
    if (vendor.reststatus === false) throw new Error('dukaan band hai');
    const pata = c.jaankari.pata.poora;
    const lat = Number(pata.location.latitude), lng = Number(pata.location.longitude);
    const km = dooriKm(Number(vendor.latitude), Number(vendor.longitude), lat, lng);
    if (!(km <= 25)) throw new Error(`pata ${km.toFixed(1)} km door`);

    const products = [];
    for (const l of st.cart) {
      const d = await db.collection('vendor_products').doc(l.id).get();
      if (!d.exists) throw new Error(`${l.naam} menu se hat gaya`);
      const p = d.data();
      if (p.publish !== true || String(p.vendorID) !== st.vendorID) throw new Error(`${l.naam} band hai`);
      let variant_info = { variant_id: '', variant_options: {}, variant_image: '', variant_price: 'null', variant_sku: '' };
      let id = d.id, price = String(p.price ?? '0'), discountPrice = String(p.disPrice ?? '0');
      if (l.vikalp) {
        const v = (p.item_attribute?.variants || []).find(x => String(x.variant_sku || '').trim().toLowerCase() === l.vikalp.trim().toLowerCase());
        if (!v) throw new Error(`${l.naam} (${l.vikalp}) nahi mila`);
        const attr = (p.item_attribute?.attributes || [])[0];
        const naamA = (attr && (attr.attribute_name || attr.title)) || 'Type';
        variant_info = { variant_id: String(v.variant_id || ''), variant_options: v.variant_options || { [naamA]: v.variant_sku }, variant_image: v.variant_image || '', variant_price: String(v.variant_price), variant_sku: v.variant_sku };
        id = `${d.id}~${v.variant_id}`; price = String(v.variant_price); discountPrice = '0';
      }
      const ad = (p.addOnsTitle || []).map((t, k) => ({ t: String(t).trim(), daam: ankN((p.addOnsPrice || [])[k]) })).filter(a => l.addons.includes(a.t));
      products.push({ id, category_id: p.categoryID || '', name: p.name || '', photo: p.photo || '', price, discountPrice, quantity: l.ginti,
        extras: ad.map(a => a.t), extras_price: String(ad.reduce((s, a) => s + a.daam, 0)), variant_info, taxSetting: [], vendorID: st.vendorID });
    }
    // subTotal — earnings.js subTotalNikalo jaisa: discountPrice>0 to wahi, warna price; extras har nag par
    const subTotal = r2(products.reduce((s, p) => s + ((ankN(p.discountPrice) || ankN(p.price)) + ankN(p.extras_price)) * p.quantity, 0));
    const dc = await deliveryCharge(vendor, km);
    const packaging = ankN(vendor.packagingCharge);
    const totalAmount = r2(subTotal + packaging + dc);
    if (totalAmount > MAX_RAKAM) throw new Error(`total ₹${totalAmount} hadd ₹${MAX_RAKAM} se zyada`);

    const author = { ...uS.data(), id: gid }; delete author.wallet_amount;
    const vc = vendor.adminCommission || {};
    const order = {
      id: require('crypto').randomUUID(),
      address: pata, author, authorID: gid, vendor, vendorID: st.vendorID, products,
      adminCommission: String(vc.fix_commission ?? vc.amount ?? ''), adminCommissionType: vc.commissionType || '',
      status: 'Order Placed', payment_method: 'cod', discount: 0, couponId: null, couponCode: null,
      specialDiscount: { specialType: '', special_discount: 0, special_discount_label: 0 },
      deliveryCharge: dc.toFixed(1), tip_amount: '0.0', notes: String(st.note || '').slice(0, 200),
      takeAway: false, scheduleTime: null, cashback: null, isFreeDelivery: false,
      taxSetting: [], driverDeliveryTax: [], packagingTax: [], platformTax: [], taxScope: '', platformFee: '0.0',
      isPosOrder: false, rejectedByDrivers: [],
      subTotal, totalTax: 0, totalAmount,
      phoneSeBana: true, // pehchaan: grahak ne PawanVeg helpline par call karke diya
      createdAt: Timestamp.now(),
    };
    await db.collection('restaurant_orders').doc(order.id).set(order);
    console.log(`[phone-order] ✅ ASLI order ${order.id} — ${vendor.title} ₹${totalAmount} (khana ${subTotal} + delivery ${dc}${packaging ? ' + packing ' + packaging : ''}), ${km.toFixed(1)} km, grahak ${gid}`);
    return order;
  }

  // Server chalu hote hi dukaan + sabka menu yaad (pehli call par Firestore ka intezaar nahi)
  async function taiyari() { console.log(`[inbound] ${await numberYaad()} grahak ke number yaad`); const l = await dukaanList(); await Promise.all(l.map(d => menu(d.id))); console.log(`[inbound] ${l.length} dukaan ka menu taiyar`); }

  return { grahakKiJaankari, prompt, SCHEMA, ticketBanao, aage, dukaanList, taiyari, dukaanPakdo, dhaanche };
};
