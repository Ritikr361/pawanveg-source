// ============================================================================
//  A4 — SHIKAYAT KA FAISLA APNE AAP (26 Aug 2026)
// ----------------------------------------------------------------------------
//  Ye wo kaam hai jo aaj Sachin ka sabse zyada waqt khaata hai: grahak ne
//  shikayat ki ("item nahi aaya", "khaana thanda tha", "bahut late hua") aur
//  har baar koi insaan tay karta hai ki paisa wapas dena hai ya nahi.
//
//  Ab bot khud tay karta hai — par ek bahut kasi hui line ke andar.
//
// ----------------------------------------------------------------------------
//  🔴 SABSE ZAROORI BAAT — AI RAKAM TAY NAHI KARTA
//
//  Bahut jagah ye galat banaya jaata hai: AI se poochha jaata hai "kitna
//  refund dena chahiye?" aur uska jawab maan liya jaata hai. Wo galat hai —
//  grahak AI ko baaton mein lekar rakam badhwa lete hain. ("mera 2000 ka
//  order tha", "manager se baat karao", "1 star dunga")
//
//  Yahan ulta hai:
//
//    AI ka kaam   : shikayat ko PEHCHAANNA (kis kism ki hai, kaunsa item)
//    Function ka  : SABOOT dekhna, RAKAM tay karna, HADD lagana, PAISA likhna
//
//  AI jo rakam bheje wo padhi tak nahi jaati. Rakam order ke apne aankdon se
//  banti hai — item ka daam order par likha hai, late hone ka saboot
//  `order_timings` mein hai. Grahak bot se kuch bhi kehta rahe, rakam wahi
//  rahegi jo server ke aankde se banti hai.
//
// ----------------------------------------------------------------------------
//  PAISA KAUN LIKHTA HAI
//
//  Wahi purana raasta — `walletCredits.js` ka `ekBaarPaisaJodo()`. Wahi
//  transaction, wahi tay id wala pehra. Yahan id `shikayat_<orderId>` hai,
//  yaani **ek order par zindagi mein ek hi baar** paisa ja sakta hai, chahe
//  function 100 baar chale ya grahak 100 baar likhe.
//
//  (CLAUDE.md ka "Paisa: kaun kya likhta hai" wala niyam — ye us line ke
//   andar nahi ghusta, usi ka istemaal karta hai.)
//
// ----------------------------------------------------------------------------
//  COUPON KYUN NAHI, WALLET KYUN
//
//  App mein coupon SAB KE LIYE ek jaisa hota hai (`coupons` collection —
//  `isPublic`, ek `code`). Kisi ek grahak ka apna coupon banane ka intezaam
//  hai hi nahi. Aisa coupon banate to uska code kisi ko bhi pata chal kar
//  sab istemaal kar lete.
//
//  Isliye "coupon" ki jagah **wallet mein chhoti rakam** daalte hain. Grahak
//  ke liye baat wahi hai, aur hisaab poora server ke haath mein rehta hai.
//
// ----------------------------------------------------------------------------
//  CHAAR HADD — settings/AutoResolve
//
//    maxEkBaar          ek shikayat par isse zyada kabhi nahi
//    maxPerUser30Din    ek grahak 30 din mein itna hi le sakta hai
//    maxRozKa           poore din ka budget — khatam to sab band
//    maxBharpai         bina saboot wali goodwill rakam ki alag (chhoti) hadd
//
//  Har hadd function ke andar lagti hai. AI in tak pahunch hi nahi sakta.
//
//  🔴 `on` ka default **false** hai. Deploy karne se kuch chalu nahi hota —
//  Sachin `settings/AutoResolve` mein khud `on: true` karenge, aur pehle
//  chhoti hadd (₹50 / ₹200 din) se shuru karenge.
// ============================================================================

const admin = require('firebase-admin');
const firestore = admin.firestore();

const walletCredits = require('./walletCredits');   // ekBaarPaisaJodo

// ---------------------------------------------------------------------------
//  Default — `settings/AutoResolve` mein jo likha ho wo isse upar rehta hai
// ---------------------------------------------------------------------------
const DEFAULT = {
    on: false,                  // 🔴 shuru mein BAND

    maxEkBaar: 150,             // ek shikayat par zyada se zyada
    maxPerUser30Din: 300,       // ek grahak, 30 din
    maxRozKa: 800,              // poora din, sab grahak milakar
    maxBharpai: 40,             // bina saboot wali goodwill rakam

    shikayatKiHaddDin: 3,       // itne din purane order par hi shikayat
    lateMinute: 45,             // itne se zyada lage to "late" maana jayega
    bharpaiPerUser30Din: 60,    // goodwill ki apni alag, aur chhoti, hadd
};

/** settings/AutoResolve padho */
async function config() {
    try {
        const snap = await firestore.collection('settings').doc('AutoResolve').get();
        if (!snap.exists) return Object.assign({}, DEFAULT);
        return Object.assign({}, DEFAULT, snap.data() || {});
    } catch (e) {
        // Settings na padh paye to BAND maano — chalte rehne se rukna behtar hai
        console.error('[a4] settings/AutoResolve nahi padh paye:', e.message);
        return Object.assign({}, DEFAULT, { on: false });
    }
}

function ms(t) {
    if (!t) return null;
    try {
        if (typeof t.toMillis === 'function') return t.toMillis();
        if (typeof t.toDate === 'function') return t.toDate().getTime();
        if (t._seconds != null) return t._seconds * 1000;
    } catch (e) { /* purane data mein kuch bhi ho sakta hai */ }
    return null;
}

function aajKiTareekh() {
    return new Date(Date.now() + 5.5 * 60 * 60 * 1000).toISOString().slice(0, 10);
}

/** Har faisla likh kar rakho — baad mein poocha ja sake ki kyun hua */
async function faislaLikho(byora) {
    try {
        await firestore.collection('auto_decisions').add(Object.assign({
            kab: admin.firestore.Timestamp.now(),
            kisne: 'autoResolve',
        }, byora));
    } catch (e) {
        console.error('[a4] faisla nahi likh paye:', e.message);
    }
}

// ===========================================================================
//  KITNA PEHLE SE JA CHUKA HAI
// ---------------------------------------------------------------------------
//  Dono ginti `wallet` se aati hai — wahi ek jagah hai jahan paisa sach mein
//  likha jaata hai. Alag ginti rakhne se wo kabhi asli hisaab se alag ho
//  jaati (ya function do baar chal kar ginti do baar badha deta).
// ===========================================================================

/** Is grahak ko pichhle 30 din mein kitna auto paisa mila */
async function grahakKa30Din(userId) {
    const tees = admin.firestore.Timestamp.fromMillis(Date.now() - 30 * 24 * 3600 * 1000);
    let kul = 0, bharpaiKul = 0;
    try {
        // Index pehle se hai: user_id ASC + date DESC
        const snap = await firestore.collection('wallet')
            .where('user_id', '==', String(userId))
            .where('date', '>=', tees)
            .get();

        for (const doc of snap.docs) {
            if (!doc.id.startsWith('shikayat_')) continue;
            const d = doc.data();
            const r = Number(d.amount);
            if (!isFinite(r)) continue;
            kul += r;
            if (d.shikayat_kism === 'bharpai') bharpaiKul += r;
        }
    } catch (e) {
        // Ginti na mile to sabse bada aankda maano — yaani rok do
        console.error('[a4] grahak ki 30 din ki ginti fail:', e.message);
        return { kul: Infinity, bharpai: Infinity };
    }
    return { kul: kul, bharpai: bharpaiKul };
}

/** Aaj poore din mein kitna auto paisa gaya */
async function aajKaKul() {
    const istAaj = new Date(Date.now() + 5.5 * 3600 * 1000);
    const dinShuru = Date.UTC(istAaj.getUTCFullYear(), istAaj.getUTCMonth(), istAaj.getUTCDate())
        - 5.5 * 3600 * 1000;
    try {
        const snap = await firestore.collection('wallet')
            .where('date', '>=', admin.firestore.Timestamp.fromMillis(dinShuru))
            .get();
        let kul = 0;
        for (const doc of snap.docs) {
            if (!doc.id.startsWith('shikayat_')) continue;
            const r = Number(doc.data().amount);
            if (isFinite(r)) kul += r;
        }
        return kul;
    } catch (e) {
        console.error('[a4] aaj ki ginti fail:', e.message);
        return Infinity;   // pata nahi to rok do
    }
}

// ===========================================================================
//  SABOOT — sirf server ke aankde. Grahak ki baat saboot nahi hai.
// ===========================================================================
async function sabootJutao(orderId, order, cfg) {
    const s = {
        late: false,
        lateMinute: null,
        acceptHiNahiHua: false,
        dukaanNeMana: false,
        autoCancelHua: order.autoCancelBy === 'auto-pilot',
    };

    try {
        const t = await firestore.collection('order_timings').doc(String(orderId)).get();
        if (t.exists) {
            const d = t.data();
            const bana = ms(d.createdAt);
            const poora = ms(d.completedAt);
            const accept = ms(d.acceptedAt);

            if (bana && poora) {
                const min = (poora - bana) / 60000;
                s.lateMinute = Math.round(min);
                s.late = min > Number(cfg.lateMinute);
            }
            if (bana && !accept) s.acceptHiNahiHua = true;
        }
    } catch (e) {
        console.error('[a4] saboot nahi mila:', e.message);
    }

    if (order.status === 'Order Rejected') s.dukaanNeMana = true;

    return s;
}

// ===========================================================================
//  ITEM DHOONDHO — grahak ne jo naam bataya, wo order par hai ya nahi
// ---------------------------------------------------------------------------
//  Yahi ek jagah hai jahan AI ka bheja hua shabd istemaal hota hai — aur wo
//  bhi sirf DHOONDHNE ke liye. Rakam order par likhe daam se aati hai, AI se
//  nahi. Item order par na mile to kuch nahi hota.
// ===========================================================================
function itemDhoondho(order, naam) {
    const items = Array.isArray(order.products) ? order.products : [];
    if (!naam || !items.length) return null;

    const dhoondh = String(naam).toLowerCase().trim();
    if (dhoondh.length < 3) return null;

    for (const p of items) {
        const pn = String(p.name || '').toLowerCase();
        if (!pn) continue;
        if (pn.includes(dhoondh) || dhoondh.includes(pn)) {
            const daam = Number(p.price != null ? p.price : p.discountPrice);
            const kitne = Number(p.quantity || 1);
            if (!isFinite(daam) || daam <= 0) return null;
            return {
                naam: p.name,
                daam: daam,
                kitne: isFinite(kitne) && kitne > 0 ? kitne : 1,
                rakam: Math.round(daam * (isFinite(kitne) && kitne > 0 ? kitne : 1)),
            };
        }
    }
    return null;
}

// ===========================================================================
//  ASLI FAISLA
// ---------------------------------------------------------------------------
//  input: { userId, orderId, kism, byora, itemKaNaam }
//  kism  : 'item_nahi_aaya' | 'late' | 'khaana_kharab' | 'galat_item'
//          | 'khaana_mila_hi_nahi' | 'doosra'
//
//  lautata hai:
//    { faisla, rakam, grahak_ko_kya_batana, wajah, ticket_bane }
// ===========================================================================
async function faisla(input) {
    const userId = input && input.userId;
    const orderId = input && input.orderId;
    const kism = String((input && input.kism) || 'doosra');
    const byora = String((input && input.byora) || '').slice(0, 500);

    const cfg = await config();

    // ---- 0. Band hai? ----
    if (process.env.AUTO_RESOLVE_OFF === '1' || cfg.on !== true) {
        return {
            faisla: 'ticket',
            rakam: null,
            wajah: 'auto-faisla abhi band hai (settings/AutoResolve on=false)',
            grahak_ko_kya_batana: null,
            ticket_bane: true,
        };
    }

    if (!userId || !orderId) {
        return { faisla: 'ticket', rakam: null, wajah: 'order id ya grahak nahi mila', ticket_bane: true };
    }

    // ---- 1. Order lao aur PAKKA KARO KI ISI GRAHAK KA HAI ----
    //
    // Bina is jaanch ke grahak bot se kisi aur ka order number bulwa kar
    // uspar refund le sakta tha. Order ID andaaze se bhi mil sakti hai.
    let order;
    try {
        const snap = await firestore.collection('restaurant_orders').doc(String(orderId)).get();
        if (!snap.exists) {
            return { faisla: 'ticket', rakam: null, wajah: 'order nahi mila', ticket_bane: true };
        }
        order = snap.data();
        if (String(order.authorID || '') !== String(userId)) {
            console.warn(`[a4] ROKA: ${userId} ne doosre ka order ${orderId} par shikayat ki`);
            return { faisla: 'ticket', rakam: null, wajah: 'order is grahak ka nahi hai', ticket_bane: true };
        }
    } catch (e) {
        console.error('[a4] order nahi padh paye:', e.message);
        return { faisla: 'ticket', rakam: null, wajah: 'order padh nahi paye', ticket_bane: true };
    }

    // ---- 2. Order kitna purana ----
    const bana = ms(order.createdAt);
    if (!bana) {
        return { faisla: 'ticket', rakam: null, wajah: 'order par waqt hi nahi hai', ticket_bane: true };
    }
    const dinPurana = (Date.now() - bana) / (24 * 3600 * 1000);
    if (dinPurana > Number(cfg.shikayatKiHaddDin)) {
        return {
            faisla: 'ticket',
            rakam: null,
            wajah: `order ${Math.round(dinPurana)} din purana hai (hadd ${cfg.shikayatKiHaddDin} din)`,
            ticket_bane: true,
        };
    }

    // ---- 3. Order cancel/reject hua tha? Paisa pehle hi wapas ho chuka ----
    //
    // `refund.js` in dono haalat mein poora paisa apne aap wapas kar deta hai.
    // Yahan dobara dene ka matlab hoga do baar paisa dena.
    if (order.status === 'Order Cancelled' || order.status === 'Order Rejected') {
        return {
            faisla: 'pehle-ho-chuka',
            rakam: null,
            wajah: 'order cancel/reject hua tha — refund.js pehle hi paisa wapas kar chuka hai',
            grahak_ko_kya_batana: 'Is order ka paisa pehle hi aapke wallet mein wapas ja chuka hai.',
            ticket_bane: false,
        };
    }

    // ---- 4. Is order par ek baar faisla ho chuka ----
    const walletDocId = `shikayat_${orderId}`;
    try {
        const pehle = await firestore.collection('wallet').doc(walletDocId).get();
        if (pehle.exists) {
            return {
                faisla: 'pehle-ho-chuka',
                rakam: Number(pehle.data().amount) || null,
                wajah: 'is order par pehle hi bharpai ho chuki hai',
                grahak_ko_kya_batana: `Is order par ₹${Number(pehle.data().amount) || 0} pehle hi aapke wallet mein daal diye gaye the.`,
                ticket_bane: false,
            };
        }
    } catch (e) {
        console.error('[a4] purani entry nahi dekh paye:', e.message);
        return { faisla: 'ticket', rakam: null, wajah: 'purani entry nahi dekh paye', ticket_bane: true };
    }

    // ---- 5. Saboot ----
    const saboot = await sabootJutao(orderId, order, cfg);

    const kulRakam = Number(order.totalAmount);
    const orderKiRakam = isFinite(kulRakam) && kulRakam > 0 ? kulRakam : null;

    // ---- 6. Rakam tay karo — SIRF server ke aankdon se ----
    let rakam = 0;
    let kaunsi = null;      // 'refund' (saboot wala) ya 'bharpai' (goodwill)
    let wajah = '';

    if (kism === 'item_nahi_aaya') {
        const item = itemDhoondho(order, input && input.itemKaNaam);
        if (item) {
            rakam = item.rakam;
            kaunsi = 'refund';
            wajah = `"${item.naam}" order par tha (₹${item.daam} x ${item.kitne}) — utna paisa wapas`;
        } else {
            // Item order par mila hi nahi — ye insaan ka kaam hai
            return {
                faisla: 'ticket',
                rakam: null,
                wajah: 'grahak ne jo item bataya wo order par nahi mila',
                ticket_bane: true,
            };
        }

    } else if (kism === 'late') {
        if (!saboot.late) {
            return {
                faisla: 'kuch-nahi',
                rakam: null,
                wajah: saboot.lateMinute != null
                    ? `delivery ${saboot.lateMinute} minute mein hui — hadd ${cfg.lateMinute} minute hai`
                    : 'late hone ka koi saboot nahi mila',
                grahak_ko_kya_batana: null,
                ticket_bane: true,
            };
        }
        // Late ka nuksaan delivery charge jitna maanate hain
        const dc = Number(order.deliveryCharge);
        rakam = Math.round(isFinite(dc) && dc > 0 ? dc : 30);
        kaunsi = 'refund';
        wajah = `delivery ${saboot.lateMinute} minute mein hui (hadd ${cfg.lateMinute}) — delivery charge wapas`;

    } else if (kism === 'khaana_kharab' || kism === 'galat_item') {
        // Iska koi server saboot ho hi nahi sakta. Isliye chhoti goodwill
        // rakam, aur uski apni alag (chhoti) hadd.
        rakam = Number(cfg.maxBharpai);
        kaunsi = 'bharpai';
        wajah = 'khaane ki shikayat — iska server par koi saboot nahi hota, isliye chhoti bharpai';

    } else if (kism === 'khaana_mila_hi_nahi') {
        // "Order Completed" likha hai par grahak kehta hai mila hi nahi.
        // Ye driver aur grahak ke beech ka mamla hai — bot ka nahi.
        return {
            faisla: 'ticket',
            rakam: null,
            wajah: 'order poora likha hai par grahak kehta hai mila nahi — insaan hi dekhega',
            ticket_bane: true,
        };

    } else {
        return { faisla: 'ticket', rakam: null, wajah: `anjaan shikayat: ${kism}`, ticket_bane: true };
    }

    // ---- 7. HADDEIN — yahin sab kuch kasa jaata hai ----
    const lagiHui = [];

    if (rakam > Number(cfg.maxEkBaar)) {
        rakam = Number(cfg.maxEkBaar);
        lagiHui.push(`ek baar ki hadd ₹${cfg.maxEkBaar}`);
    }

    if (kaunsi === 'bharpai' && rakam > Number(cfg.maxBharpai)) {
        rakam = Number(cfg.maxBharpai);
        lagiHui.push(`bharpai ki hadd ₹${cfg.maxBharpai}`);
    }

    // Jitna diya utna hi wapas — usse zyada kabhi nahi
    if (orderKiRakam != null && rakam > orderKiRakam) {
        rakam = Math.round(orderKiRakam);
        lagiHui.push(`order ki rakam ₹${orderKiRakam}`);
    }

    // Order par rakam hi nahi likhi (aisa data asli mein maujood hai) —
    // to andaza mat lagao, insaan ko do.
    if (orderKiRakam == null) {
        return {
            faisla: 'ticket',
            rakam: null,
            wajah: 'order par totalAmount hai hi nahi — andaze se paisa nahi dete',
            ticket_bane: true,
        };
    }

    const grahakKa = await grahakKa30Din(userId);

    if (grahakKa.kul + rakam > Number(cfg.maxPerUser30Din)) {
        const bacha = Number(cfg.maxPerUser30Din) - grahakKa.kul;
        if (bacha <= 0) {
            return {
                faisla: 'ticket',
                rakam: null,
                wajah: `is grahak ko 30 din mein ₹${grahakKa.kul} ja chuka hai (hadd ₹${cfg.maxPerUser30Din})`,
                ticket_bane: true,
            };
        }
        rakam = Math.round(bacha);
        lagiHui.push(`30 din ki hadd — ₹${bacha} bacha tha`);
    }

    if (kaunsi === 'bharpai' && grahakKa.bharpai + rakam > Number(cfg.bharpaiPerUser30Din)) {
        return {
            faisla: 'ticket',
            rakam: null,
            wajah: `bina saboot wali bharpai is grahak ko 30 din mein ₹${grahakKa.bharpai} ja chuki hai (hadd ₹${cfg.bharpaiPerUser30Din})`,
            ticket_bane: true,
        };
    }

    const aaj = await aajKaKul();
    if (aaj + rakam > Number(cfg.maxRozKa)) {
        return {
            faisla: 'ticket',
            rakam: null,
            wajah: `aaj ka budget khatam — ₹${aaj} ja chuka hai (hadd ₹${cfg.maxRozKa})`,
            ticket_bane: true,
        };
    }

    if (!isFinite(rakam) || rakam <= 0) {
        return { faisla: 'ticket', rakam: null, wajah: 'rakam theek nahi bani', ticket_bane: true };
    }

    rakam = Math.round(rakam);

    // ---- 8. PAISA — wahi purana, ek hi baar wala raasta ----
    let kyaHua;
    try {
        kyaHua = await walletCredits.ekBaarPaisaJodo(walletDocId, userId, rakam, {
            order_id: String(orderId),
            payment_method: 'Wallet',
            note: kaunsi === 'refund'
                ? 'Shikayat par paisa wapas (apne aap)'
                : 'Shikayat par bharpai (apne aap)',
            shikayat_kism: kaunsi,
            shikayat_wajah: kism,
        });
    } catch (e) {
        console.error(`[a4] order ${orderId}: paisa nahi daal paye — ${e.message}`);
        return { faisla: 'ticket', rakam: null, wajah: 'paisa daalne mein galti', ticket_bane: true };
    }

    if (kyaHua === 'pehle-ho-chuka') {
        return {
            faisla: 'pehle-ho-chuka', rakam: rakam,
            wajah: 'transaction ke andar pata chala ki pehle ho chuka hai',
            grahak_ko_kya_batana: 'Is order par paisa pehle hi aapke wallet mein daal diya gaya tha.',
            ticket_bane: false,
        };
    }
    if (kyaHua !== 'ho-gaya') {
        return { faisla: 'ticket', rakam: null, wajah: `paisa nahi gaya (${kyaHua})`, ticket_bane: true };
    }

    // ---- 9. Likh kar rakho ----
    await faislaLikho({
        orderId: String(orderId),
        kaam: kaunsi === 'refund' ? 'shikayat-refund' : 'shikayat-bharpai',
        userId: String(userId),
        rakam: rakam,
        shikayatKism: kism,
        grahakNeKyaKaha: byora,
        aiKaItem: (input && input.itemKaNaam) || null,
        wajah: wajah,
        haddLagi: lagiHui,
        saboot: saboot,
        orderKiRakam: orderKiRakam,
        grahakKa30Din: grahakKa.kul,
        aajTakKaKul: aaj,
    });

    console.log(`[a4] order ${orderId}: ₹${rakam} (${kaunsi}) — ${wajah}`);

    return {
        faisla: kaunsi === 'refund' ? 'paisa-wapas' : 'bharpai',
        rakam: rakam,
        wajah: wajah,
        grahak_ko_kya_batana: `₹${rakam} aapke Pawanveg wallet mein daal diye gaye hain. Agle order par apne aap lag jayenge.`,
        ticket_bane: false,
    };
}

module.exports = { faisla, config, DEFAULT, itemDhoondho, sabootJutao, grahakKa30Din, aajKaKul };
