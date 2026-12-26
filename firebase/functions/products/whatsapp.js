// ============================================================================
//  WHATSAPP PAR GRAHAK SE BAAT — Claude ke saath
// ----------------------------------------------------------------------------
//  KYA KARTA HAI
//
//  Grahak WhatsApp par likhta hai ("mera order kahan hai?"), Meta ka webhook
//  yahan aata hai, hum uske number se grahak dhoondhte hain, Claude ko uske
//  order ka haal dekhne wale tool dete hain, aur jawab wapas WhatsApp par
//  bhej dete hain.
//
//  Ye wahi kaam hai jo abhi Sachin haath se karte hain.
//
// ----------------------------------------------------------------------------
//  🔴 SABSE ZAROORI NIYAM — BOT KI BAAT SE PAISA NAHI CHALTA
//
//  ⚠️ 26 Aug 2026 ko ye niyam BADLA hai. Pehle yahan likha tha "ek bhi tool
//     aisa nahi hai jo kuch BADAL sake" — ab wo sach nahi raha. Ek tool jud
//     gaya hai jo sach mein paisa chalata hai: `shikayat_ka_faisla`.
//
//  Par uska dhaancha jaan-boojh kar aisa hai ki purana khatra phir bhi nahi
//  aata. Farak samajhna zaroori hai:
//
//    Claude ka kaam   : shikayat ko PEHCHAANNA — kis kism ki hai, kaunsa item
//    Function ka kaam : SABOOT dekhna, RAKAM tay karna, HADD lagana, paisa likhna
//
//  Tool ke schema mein rakam ka koi field HAI HI NAHI. Isliye Claude rakam
//  bhej hi nahi sakti — chahe grahak kitna bhi zor lagaye, dhamki de, ya
//  bade order ka jhooth bole. Rakam hamesha server ke apne aankdon se banti
//  hai (item ka daam order par likha hai, late hone ka saboot order_timings
//  mein hai), aur `settings/AutoResolve` ki chaar haddon mein kasi jaati hai.
//
//  Poora byora: `products/autoResolve.js`. Jaanch: `tools/test-auto-resolve.js`.
//
//  Baaki saare tool aaj bhi sirf PADHTE hain. Order cancel, wallet top-up,
//  coupon — in mein se kuch bhi bot nahi kar sakta. Wo `insaan_ko_bhejo` ka
//  kaam hai, jo bas ek ticket banata hai.
//
//  Aur ye niyam aaj bhi waisa ka waisa hai: paisa SIRF Cloud Function likhta
//  hai (CLAUDE.md ka "Paisa: kaun kya likhta hai" wala hissa). `autoResolve`
//  bhi apna paisa khud nahi likhta — wahi purana `ekBaarPaisaJodo()` bulata
//  hai jo cashback/referral ke liye pehle se hai.
//
// ----------------------------------------------------------------------------
//  .env MEIN YE CHAHIYE (functions/.env — git mein nahi jaati)
//
//    WHATSAPP_TOKEN         Meta ka permanent access token
//    WHATSAPP_PHONE_ID      Phone number ID (number khud nahi, uski ID)
//    WHATSAPP_VERIFY_TOKEN  apna banaya hua koi bhi lamba shabd — wahi Meta
//                           ke webhook form mein bhi daalna hai
//    META_APP_SECRET        App > Settings > Basic > App Secret
//    ANTHROPIC_API_KEY      Claude ki chaabi
//
//    CLAUDE_MODEL           (optional) default `claude-opus-5`.
//                           Sasta chahiye to `claude-haiku-4-5` — kharcha
//                           lagbhag 1/5 reh jaata hai.
//    WHATSAPP_TEST_NUMBERS  (optional) comma se alag numbers. JAB TAK YE
//                           BHARA HAI, BOT SIRF INHI KO JAWAB DEGA. Testing
//                           ke waqt zaroor bharna — warna asli grahakon par
//                           seedha chalu ho jayega.
//    WHATSAPP_UPDATES_ON    (optional) "1" karne par hi order ke proactive
//                           update jaate hain. Default: BAND.
//
// ----------------------------------------------------------------------------
//  META KE FORM MEIN WEBHOOK KA URL
//    https://asia-south1-pawanveg-official.cloudfunctions.net/whatsappWebhook
//    Verify token: wahi jo .env ke WHATSAPP_VERIFY_TOKEN mein hai
//    Subscribe: sirf `messages`
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const crypto = require('crypto');

const firestore = admin.firestore();
const REGION = 'asia-south1';
const GRAPH = 'https://graph.facebook.com/v23.0';

// Ek number se ek ghante mein itne se zyada message aaye to bot chup ho jata
// hai. Bina iske ek hi banda poore mahine ka Claude ka bill utha sakta hai.
const EK_GHANTE_KI_HADD = 20;

// Purani baat-cheet ki kitni line yaad rakhni hai
const YAAD_RAKHO = 12;

// Claude ke tool ka chakkar itni baar hi ghumega (anant loop se bachaav)
const ZYADA_SE_ZYADA_CHAKKAR = 5;

const MODEL = process.env.CLAUDE_MODEL || 'claude-opus-5';

// ---------------------------------------------------------------------------
//  ⚠️ HAIKU DO PARAMETER NAHI MAANTA — DONO PAR 400 DETA HAI
//
//  Opus/Sonnet/Fable par ye do cheezein chalti hain, Haiku par nahi:
//
//    output_config: { effort }  -> "This model does not support the effort
//                                   parameter."
//    fallbacks / betas          -> "'claude-haiku-4-5-...' does not support
//                                   the `fallbacks` parameter."
//
//  Dono 25 Aug 2026 ko asli call se pakde gaye. Bina is jaanch ke, jis din koi
//  `.env` mein CLAUDE_MODEL=claude-haiku-4-5 karta (yaani kharcha kam karne ki
//  koshish karta), us din bot ka HAR jawab fail ho jaata — aur har grahak ko
//  "maaf kijiye, samajh nahi paya" chala jaata. Model badalna sirf ek line ka
//  kaam hai, isliye ye pehra zaroori hai.
//
//  Haiku par kya nahi milega: safety refusal par apne aap doosre model par
//  jaana (`fallbacks`). Uske bina refusal par jawab nahi banta — par wo haalat
//  neeche sambhali hui hai (ticket ban jaata hai).
// ---------------------------------------------------------------------------
const NAYE_PARAMETER_CHALTE_HAIN = !/haiku/i.test(MODEL);

// ---------------------------------------------------------------------------
//  Anthropic SDK — CommonJS mein alag-alag version alag tarah se export
//  karte hain, isliye teeno soorat sambhaal lete hain.
// ---------------------------------------------------------------------------
function claudeClient() {
    const pkg = require('@anthropic-ai/sdk');
    const Anthropic = pkg.Anthropic || pkg.default || pkg;
    return new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });
}

// ===========================================================================
//  WHATSAPP PAR BHEJNA
// ===========================================================================

/** Saada text message */
async function bhejo(kisko, text) {
    const token = process.env.WHATSAPP_TOKEN;
    const phoneId = process.env.WHATSAPP_PHONE_ID;
    if (!token || !phoneId) {
        console.error('[wa] .env mein WHATSAPP_TOKEN / WHATSAPP_PHONE_ID nahi hai');
        return false;
    }

    // WhatsApp par 4096 se lamba message jaata hi nahi
    const body = String(text || '').slice(0, 4000);
    if (!body.trim()) return false;

    try {
        const res = await fetch(`${GRAPH}/${phoneId}/messages`, {
            method: 'POST',
            headers: {
                'Authorization': `Bearer ${token}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                messaging_product: 'whatsapp',
                recipient_type: 'individual',
                to: kisko,
                type: 'text',
                text: { preview_url: false, body: body },
            }),
        });
        if (!res.ok) {
            console.error(`[wa] bhejne mein galti (${res.status}):`, (await res.text()).slice(0, 300));
            return false;
        }
        return true;
    } catch (e) {
        console.error('[wa] bhejne mein galti:', e.message);
        return false;
    }
}

/**
 * Template message — jab HUM pehle baat shuru karein (order ka update).
 *
 * Template pehle Meta se approve karana padta hai. Uska text pehle se tay
 * hota hai, sirf {{1}} {{2}} wali jagah badalti hai.
 */
// ---------------------------------------------------------------------------
//  💰 ROZ KI HADD — bhagi hui gaadi ko rokne wala pehra (26 Aug 2026)
//
//  Sachin ka sawaal tha: *"dekhna zyada nuksaan na ho jaye."* Sahi chinta thi
//  — bheje jaane wale template par koi hadd thi hi NAHI.
//
//  Khatra kaagzi nahi hai. `whatsappOrderUpdate` har status badalne par
//  chalta hai. Kabhi koi aisa code likh de jo order ka status baar-baar
//  badalta ho (ya do function aapas mein loop bana lein), to raat bhar mein
//  hazaron message chale jaate — grahakon ko bhi, aur bill par bhi.
//
//  ₹0.12 per message par 10,000 message = ₹1,200 ek raat mein. Aur usse bada
//  nuksaan ye ki grahak "Block" daba dete aur Meta hamari quality rating gira
//  deta — phir asli message bhi jaana band ho jaate.
//
//  Isliye din ki hadd. Paar hote hi sab ruk jaata hai. Aam din 30-50 order
//  par ~60-150 message hote hain, isliye 600 bahut khula haath hai — ye
//  rozmarra ko rokegi nahi, sirf bhaagi hui gaadi ko rokegi.
// ---------------------------------------------------------------------------
const ROZ_KI_HADD = Number(process.env.WHATSAPP_ROZ_KI_HADD || 600);

function aajIst() {
    return new Date(Date.now() + 5.5 * 3600 * 1000).toISOString().slice(0, 10);
}

async function bhejneKiIjaazat() {
    const ref = firestore.collection('auto_counters').doc('wa-' + aajIst());
    try {
        return await firestore.runTransaction(async (t) => {
            const snap = await t.get(ref);
            const abTak = snap.exists ? Number(snap.data().bheje || 0) : 0;

            if (abTak >= ROZ_KI_HADD) return false;

            t.set(ref, {
                date: aajIst(),
                bheje: abTak + 1,
                hadd: ROZ_KI_HADD,
            }, { merge: true });
            return true;
        });
    } catch (e) {
        // Ginti na padh paye to BHEJ DO. Ek grahak ka order ka update rok dena
        // usse bura hai — asli khatra "hazaron message" wala hai, aur wo tabhi
        // hota hai jab ginti chal rahi ho.
        console.error('[wa-tpl] roz ki ginti fail, phir bhi bhej rahe hain:', e.message);
        return true;
    }
}

async function templateBhejo(kisko, templateName, params, byora) {
    const token = process.env.WHATSAPP_TOKEN;
    const phoneId = process.env.WHATSAPP_PHONE_ID;
    if (!token || !phoneId) return false;

    if (!(await bhejneKiIjaazat())) {
        console.error(`[wa-tpl] 🔴 AAJ KI HADD (${ROZ_KI_HADD}) PAAR — ${templateName} nahi bheja. ` +
            `Kuch to gadbad hai; auto_counters/wa-${aajIst()} dekho.`);
        try {
            await firestore.collection('whatsapp_bheje').add({
                kisko: String(kisko), template: String(templateName),
                gaya: false, galti: `roz ki hadd (${ROZ_KI_HADD}) paar ho gayi`,
                haal: 'roka', kab: admin.firestore.Timestamp.now(),
                kis_wajah: (byora && byora.wajah) ? String(byora.wajah) : null,
            });
        } catch (e) { /* hisaab hi hai */ }
        return false;
    }

    let gaya = false;
    let galti = null;
    let wamid = null;

    try {
        const res = await fetch(`${GRAPH}/${phoneId}/messages`, {
            method: 'POST',
            headers: {
                'Authorization': `Bearer ${token}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                messaging_product: 'whatsapp',
                to: kisko,
                type: 'template',
                template: {
                    name: templateName,
                    language: { code: 'hi' },
                    components: [{
                        type: 'body',
                        parameters: (params || []).map(p => ({ type: 'text', text: String(p) })),
                    }],
                },
            }),
        });
        if (!res.ok) {
            galti = (await res.text()).slice(0, 300);
            console.error(`[wa-tpl] ${templateName} fail (${res.status}):`, galti);
        } else {
            gaya = true;
            // ⚠️ Meta ka jawab `"message_status": "accepted"` hota hai — uska
            //    matlab "PAHUNCH GAYA" nahi, sirf "Meta ne le liya". Asli
            //    nateeja webhook par aata hai (dekho `haalLikho`). Isliye
            //    uska `wamid` yahin sambhal kar rakhna zaroori hai, warna
            //    baad mein pata hi nahi chalega ki kaun sa haal kis message
            //    ka hai.
            try {
                const j = await res.json();
                wamid = j && j.messages && j.messages[0] && j.messages[0].id;
            } catch (e) { /* jawab padha nahi gaya to bhi message ja chuka hai */ }
            console.log(`[wa-tpl] ${templateName} bhej diya -> ${String(kisko).slice(-4)}`);
        }
    } catch (e) {
        galti = e.message;
        console.error(`[wa-tpl] ${templateName} galti:`, e.message);
    }

    // -----------------------------------------------------------------------
    //  Har bheja hua template likh kar rakho (26 Aug 2026)
    //
    //  Sachin ka sawaal tha: *"main dekh kahan sakta hoon ki kisko message ja
    //  rahe hain?"* — aur jawab tha "kahin nahi". Grahak ki baat-cheet to
    //  `whatsapp_chats` mein padi thi, par HUMNE jo message bheje unka kahin
    //  koi hisaab hi nahi tha, sirf Cloud Function ke log mein — jo 30 din
    //  baad mit jaata hai aur jise koi roz nahi dekhta.
    //
    //  Isliye ab alag collection `whatsapp_bheje`.
    //
    //  ⚠️ `whatsapp_chats/<num>/msgs` mein JAAN-BOOJH KAR nahi daala. Wahan se
    //     Claude apni purani baat yaad karta hai (`puraniBaat`), aur wo sirf
    //     12 line yaad rakhta hai. Har order ke 4 template usmein daal dete to
    //     asli baat-cheet peeche khisak jaati aur bot grahak ka sawaal bhool
    //     jaata.
    // -----------------------------------------------------------------------
    try {
        await firestore.collection('whatsapp_bheje').add({
            kisko: String(kisko),
            template: String(templateName),
            bhara: (params || []).map(p => String(p)),
            gaya: gaya,           // Meta ne le liya (pahunchne ka matlab NAHI)
            galti: galti,
            wamid: wamid || null, // isi se webhook baad mein haal jodta hai
            haal: null,           // 'sent' | 'delivered' | 'read' | 'failed'
            kab: admin.firestore.Timestamp.now(),
            orderId: (byora && byora.orderId) ? String(byora.orderId) : null,
            kis_wajah: (byora && byora.wajah) ? String(byora.wajah) : null,
        });
    } catch (e) {
        // Sirf hisaab hai — iske fail hone se message rukna nahi chahiye
        console.error('[wa-tpl] hisaab nahi likh paye:', e.message);
    }

    return gaya;
}

// ===========================================================================
//  NUMBER SE GRAHAK DHOONDHNA
// ---------------------------------------------------------------------------
//  `users` mein number DO field mein bata hai — `countryCode` ("+91") aur
//  `phoneNumber` ("7610797120"). WhatsApp humein poora "917610797120" deta
//  hai. Isliye aakhri 10 ank se dhoondhte hain, aur na mile to doosre roop
//  bhi jaanchte hain (purane data mein kuch bhi ho sakta hai).
// ===========================================================================
async function phoneSeGrahak(waFrom) {
    const ank = String(waFrom || '').replace(/\D/g, '');
    if (ank.length < 10) return null;
    const das = ank.slice(-10);

    const roop = [das, `+91${das}`, `91${das}`, ank];

    for (const p of roop) {
        try {
            const snap = await firestore.collection('users')
                .where('phoneNumber', '==', p).limit(1).get();
            if (!snap.empty) {
                return { id: snap.docs[0].id, data: snap.docs[0].data() };
            }
        } catch (e) {
            console.error('[wa] grahak dhoondhne mein galti:', e.message);
            return null;
        }
    }
    return null;
}

// ===========================================================================
//  ORDER PADHNA
// ---------------------------------------------------------------------------
//  🔴 SURAKSHA: order laane wala har raasta `authorID` jaanchta hai. Bina
//  iske grahak Claude se bol kar kisi aur ka order khulwa sakta tha — order
//  ki ID andaaze se bhi mil sakti hai.
// ===========================================================================
async function orderLao(userId, orderId) {
    if (!userId) return null;

    try {
        if (orderId) {
            const snap = await firestore.collection('restaurant_orders')
                .doc(String(orderId).trim()).get();
            if (!snap.exists) return null;
            const d = snap.data();
            if (String(d.authorID || '') !== String(userId)) {
                console.warn(`[wa] ROKA: ${userId} ne doosre ka order ${orderId} maanga`);
                return null;
            }
            return Object.assign({}, d, { id: snap.id });
        }

        const snap = await firestore.collection('restaurant_orders')
            .where('authorID', '==', String(userId))
            .orderBy('createdAt', 'desc')
            .limit(1)
            .get();
        if (snap.empty) return null;
        return Object.assign({}, snap.docs[0].data(), { id: snap.docs[0].id });
    } catch (e) {
        console.error('[wa] order laane mein galti:', e.message);
        return null;
    }
}

/** Status ka aasan matlab — grahak ko "Driver Accepted" nahi samajh aata */
const STATUS_KA_MATLAB = {
    'Order Placed':    'dukaan ke paas gaya hai, wo abhi dekh rahe hain',
    'Order Accepted':  'dukaan ne le liya hai, khaana ban raha hai',
    'Driver Pending':  'khaana taiyaar hai, delivery wale ka intezaar hai',
    'Driver Accepted': 'delivery wale ne le liya hai',
    'Order Shipped':   'raaste mein hai, nikal chuka hai',
    'Order Completed': 'pahunch chuka hai',
    'Order Rejected':  'dukaan ne mana kar diya',
    'Order Cancelled': 'cancel ho gaya',
};

/** Order ka saaf-suthra roop — Claude ko sirf itna hi dikhta hai */
function orderKaSaar(order) {
    if (!order) return null;

    const items = (Array.isArray(order.products) ? order.products : [])
        .map(p => `${p.quantity || 1} x ${p.name || 'item'}`);

    let kab = null;
    try {
        if (order.createdAt && order.createdAt.toDate) {
            kab = order.createdAt.toDate().toISOString();
        }
    } catch (e) { /* purane order mein kuch bhi ho sakta hai */ }

    return {
        order_id: order.id,
        status: order.status || '',
        status_ka_matlab: STATUS_KA_MATLAB[order.status] || '',
        kab_bana: kab,
        dukaan: (order.vendor && order.vendor.title) || '',
        items: items,
        kul_rakam: order.totalAmount != null ? order.totalAmount : null,
        delivery_charge: order.deliveryCharge != null ? order.deliveryCharge : null,
        payment: order.payment_method || '',
        khud_le_jayenge: order.takeAway === true,
        delivery_wala: (order.driver && order.driver.firstName)
            ? `${order.driver.firstName} ${order.driver.lastName || ''}`.trim()
            : null,
    };
}

// ===========================================================================
//  CLAUDE KE TOOL — sab ke sab SIRF PADHNE WALE
// ===========================================================================
const TOOLS = [
    {
        name: 'order_ka_status',
        description: 'Grahak ke order ka haal batata hai — kahan pahuncha, kya-kya tha, kitne ka tha. order_id na do to sabse naya order aata hai. Jab bhi grahak order ki baat kare, ANDAZA MAT LAGAO — pehle ye tool chalao.',
        input_schema: {
            type: 'object',
            properties: {
                order_id: { type: 'string', description: 'Kisi khaas order ki ID. Grahak ne na batayi ho to ye mat bhejo.' },
            },
        },
    },
    {
        name: 'refund_ka_status',
        description: 'Kisi order par paisa wapas hua ya nahi, kab hua aur kitna — ye batata hai. Jab grahak refund/paisa wapas ki baat kare tabhi chalao.',
        input_schema: {
            type: 'object',
            properties: {
                order_id: { type: 'string', description: 'Order ki ID. Na ho to sabse naya order dekha jayega.' },
            },
        },
    },
    {
        name: 'menu_search',
        description: 'App par koi cheez milti hai ya nahi, aur kis daam par — menu mein dhoondhta hai. Jaise "poha milega?" ya "gulab jamun hai kya?"',
        input_schema: {
            type: 'object',
            properties: {
                kya: { type: 'string', description: 'Khaane ka naam, jaise "poha" ya "kachori"' },
            },
            required: ['kya'],
        },
    },
    {
        name: 'dukaan_ka_number',
        description: 'Order jis dukaan se hai uska naam aur phone number. Jab grahak seedha dukaan se baat karna chahe (jaise khaane mein badlav) tab kaam ka hai.',
        input_schema: {
            type: 'object',
            properties: {
                order_id: { type: 'string' },
            },
        },
    },
    {
        name: 'app_ka_link',
        description: 'App download ka link, privacy policy ya account delete karne ka link deta hai.',
        input_schema: {
            type: 'object',
            properties: {
                kaunsa: { type: 'string', enum: ['app', 'privacy', 'account_delete'] },
            },
            required: ['kaunsa'],
        },
    },
    {
        // -------------------------------------------------------------------
        //  🔴 EK HI TOOL JO KUCH KARTA HAI — aur wo bhi rakam tay nahi karta
        //
        //  Dhyan se padho: is tool mein `kitna` naam ka koi field NAHI hai,
        //  aur jaan-boojh kar nahi hai. Rakam server tay karta hai order ke
        //  apne aankdon se (item ka daam order par likha hai, late hone ka
        //  saboot order_timings mein hai).
        //
        //  Isliye grahak Claude ko baaton mein lekar rakam nahi badhwa sakta.
        //  Claude ka kaam bas ye batana hai ki shikayat KIS KISM ki hai.
        // -------------------------------------------------------------------
        name: 'shikayat_ka_faisla',
        description: 'Grahak ki shikayat par paisa wapas karne ka faisla karta hai. SIRF tab chalao jab grahak sach mein kisi order ki shikayat kar raha ho (item nahi aaya, bahut late hua, khaana kharab tha, galat item aaya). Ye tool KHUD tay karta hai ki kitna dena hai aur dena bhi hai ya nahi — aap rakam ka andaza mat lagao aur pehle se koi vaada mat karo. Chalane ke baad jo jawab aaye BAS WAHI grahak ko batao.',
        input_schema: {
            type: 'object',
            properties: {
                order_id: { type: 'string', description: 'Kis order ki shikayat hai. Pata na ho to pehle order_ka_status chalao.' },
                kism: {
                    type: 'string',
                    enum: ['item_nahi_aaya', 'late', 'khaana_kharab', 'galat_item', 'khaana_mila_hi_nahi', 'doosra'],
                    description: 'Shikayat kis kism ki hai',
                },
                item_ka_naam: { type: 'string', description: 'kism=item_nahi_aaya ho to kaunsa item nahi aaya — grahak ne jo naam bataya wahi likho' },
                byora: { type: 'string', description: 'Grahak ne apne shabdon mein kya kaha, ek line mein' },
            },
            required: ['order_id', 'kism'],
        },
    },
    {
        name: 'insaan_ko_bhejo',
        description: 'Baat Pawanveg ki team tak pahunchata hai. Jab bhi kuch KARNA pade (order cancel karna, pata badalna, koi ajeeb mamla), ya aapko pakka jawab na pata ho — tab yahi chalao. Shikayat par paisa wapas ke liye pehle shikayat_ka_faisla chalao — wo khud ticket bana dega agar zaroorat hui. Andaza lagana ya vaada karna sakht mana hai.',
        input_schema: {
            type: 'object',
            properties: {
                wajah: { type: 'string', description: 'Grahak ko kya chahiye, ek line mein' },
                kitna_zaroori: { type: 'string', enum: ['normal', 'urgent'] },
                order_id: { type: 'string' },
            },
            required: ['wajah'],
        },
    },
];

// ===========================================================================
//  TOOL CHALANA
// ===========================================================================
async function toolChalao(naam, input, ctx) {
    const inp = input || {};

    // Grahak app mein register hi nahi hai — order wale tool chal hi nahi sakte
    const grahakChahiye = ['order_ka_status', 'refund_ka_status', 'dukaan_ka_number', 'shikayat_ka_faisla'];
    if (grahakChahiye.includes(naam) && !ctx.userId) {
        return {
            galti: 'Is number se koi grahak nahi juda. Grahak se poochho ki unhone kis number se app mein account banaya tha — ya insaan_ko_bhejo chalao.',
        };
    }

    if (naam === 'order_ka_status') {
        const order = await orderLao(ctx.userId, inp.order_id);
        if (!order) {
            return inp.order_id
                ? { galti: 'Is ID ka koi order is grahak ka nahi hai.' }
                : { galti: 'Is grahak ka koi order nahi mila.' };
        }
        return orderKaSaar(order);
    }

    if (naam === 'refund_ka_status') {
        const order = await orderLao(ctx.userId, inp.order_id);
        if (!order) return { galti: 'Order nahi mila.' };

        // Refund ki ek hi pakki jagah hai — `wallet` ledger ki `refund_<orderId>`
        // row (products/refund.js dekho). Wahi sach hai.
        try {
            const snap = await firestore.collection('wallet').doc(`refund_${order.id}`).get();
            if (!snap.exists) {
                return {
                    order_id: order.id,
                    order_ka_status: order.status || '',
                    refund_hua: false,
                    baat: 'Is order par refund ki koi entry nahi hai. Order cancel/reject hua ho aur phir bhi paisa na aaya ho to insaan_ko_bhejo chalao.',
                };
            }
            const w = snap.data();
            let kab = null;
            try { if (w.date && w.date.toDate) kab = w.date.toDate().toISOString(); } catch (e) { /* chalega */ }
            return {
                order_id: order.id,
                refund_hua: true,
                rakam: w.amount != null ? w.amount : null,
                kab: kab,
                kahan_gaya: 'grahak ke app wallet mein',
                note: w.note || '',
            };
        } catch (e) {
            console.error('[wa] refund padhne mein galti:', e.message);
            return { galti: 'Abhi jaanch nahi ho payi.' };
        }
    }

    if (naam === 'menu_search') {
        const kya = String(inp.kya || '').trim().toLowerCase();
        if (!kya) return { galti: 'Kya dhoondhna hai wo bhejo.' };
        try {
            // Firestore mein "beech ka" search nahi hota, isliye thode product
            // laakar yahin chhaante hain. Jhabua ke menu ke liye kaafi hai.
            const snap = await firestore.collection('vendor_products')
                .where('publish', '==', true).limit(400).get();
            const mile = [];
            snap.forEach(d => {
                const p = d.data();
                const naamP = String(p.name || '').toLowerCase();
                if (naamP.includes(kya)) {
                    mile.push({
                        naam: p.name,
                        daam: p.price != null ? p.price : null,
                        chhoot_ka_daam: (p.disPrice && String(p.disPrice) !== '0') ? p.disPrice : null,
                        veg: p.veg === true,
                    });
                }
            });
            return mile.length
                ? { mile: mile.slice(0, 8), kitne: mile.length }
                : { mile: [], baat: 'Is naam ka koi item abhi menu mein nahi mila. Ho sakta hai dukaan abhi band ho.' };
        } catch (e) {
            console.error('[wa] menu search galti:', e.message);
            return { galti: 'Menu abhi dekha nahi ja saka.' };
        }
    }

    if (naam === 'dukaan_ka_number') {
        const order = await orderLao(ctx.userId, inp.order_id);
        if (!order || !order.vendor) return { galti: 'Order ya dukaan nahi mili.' };
        return {
            dukaan: order.vendor.title || '',
            phone: order.vendor.phonenumber || '',
            pata: order.vendor.location || '',
        };
    }

    // -----------------------------------------------------------------------
    //  🔴 SHIKAYAT KA FAISLA — ek hi tool jo kuch KARTA hai
    //
    //  Yahan `input` se sirf teen cheezein aage jaati hain: order kaunsa,
    //  shikayat kis kism ki, aur grahak ne kya kaha. Rakam ka koi field
    //  aage nahi jaata — kyunki wo hai hi nahi.
    //
    //  Paisa jaane ke BAAD jawab aata hai. Isliye bot kabhi wo baat nahi keh
    //  sakta jo hui na ho — jab tak jawab nahi aata, tab tak kehne ko kuch
    //  hai hi nahi.
    // -----------------------------------------------------------------------
    if (naam === 'shikayat_ka_faisla') {
        const autoResolve = require('./autoResolve');
        let r;
        try {
            r = await autoResolve.faisla({
                userId: ctx.userId,
                orderId: inp.order_id,
                kism: inp.kism,
                itemKaNaam: inp.item_ka_naam,
                byora: inp.byora,
            });
        } catch (e) {
            console.error('[wa] shikayat ka faisla fail:', e.message);
            r = { faisla: 'ticket', wajah: 'faisla lene mein galti', ticket_bane: true };
        }

        // Faisla "insaan dekhega" nikla — to ticket bhi yahin ban jaye, warna
        // grahak ki baat kahin pahunchegi hi nahi.
        if (r.ticket_bane) {
            try {
                await firestore.collection('support_tickets').add({
                    zariya: 'whatsapp',
                    wa_number: ctx.waFrom,
                    user_id: ctx.userId || null,
                    naam: ctx.grahakKaNaam || null,
                    wajah: `Shikayat (${inp.kism}): ${String(inp.byora || '').slice(0, 300)}`,
                    kitna_zaroori: 'normal',
                    order_id: inp.order_id || null,
                    auto_wajah: r.wajah || null,     // auto-pilot ne kyun nahi kiya
                    status: 'khula',
                    banaya: admin.firestore.Timestamp.now(),
                });
            } catch (e) {
                console.error('[wa] shikayat ka ticket nahi bana:', e.message);
            }
        }

        // Claude ko sirf itna hi dikhta hai — andar ka hisaab nahi
        if (r.faisla === 'paisa-wapas' || r.faisla === 'bharpai' || r.faisla === 'pehle-ho-chuka') {
            return {
                ho_gaya: true,
                grahak_ko_yahi_batao: r.grahak_ko_kya_batana,
                baat: 'Ye ho CHUKA hai. Grahak ko bas yahi line batao. Isse zyada ka koi vaada mat karo.',
            };
        }

        return {
            ho_gaya: false,
            baat: 'Is par apne aap kuch nahi ho saka, aur baat team tak pahuncha di gayi hai. Grahak ko bata do ki team dekh kar sampark karegi. Kitni der mein — iska koi VAADA mat karo. Paise ka bhi koi vaada mat karo.',
        };
    }

    if (naam === 'app_ka_link') {
        const links = {
            app: 'https://play.google.com/store/apps/details?id=com.pawanveg.user',
            privacy: 'https://pawanveg-official.web.app/legal/privacy-policy.html',
            account_delete: 'https://pawanveg-official.web.app/legal/delete-account.html',
        };
        return { link: links[inp.kaunsa] || links.app };
    }

    if (naam === 'insaan_ko_bhejo') {
        try {
            const ref = await firestore.collection('support_tickets').add({
                zariya: 'whatsapp',
                wa_number: ctx.waFrom,
                user_id: ctx.userId || null,
                naam: ctx.grahakKaNaam || null,
                wajah: String(inp.wajah || '').slice(0, 500),
                kitna_zaroori: inp.kitna_zaroori === 'urgent' ? 'urgent' : 'normal',
                order_id: inp.order_id || null,
                status: 'khula',
                banaya: admin.firestore.Timestamp.now(),
            });
            console.log(`[wa] ticket bana ${ref.id} — ${inp.wajah}`);
            return {
                ho_gaya: true,
                baat: 'Team tak baat pahuncha di gayi hai. Grahak ko bata do ki koi thodi der mein sampark karega — koi WAADA mat karo ki kitni der mein.',
            };
        } catch (e) {
            console.error('[wa] ticket nahi bana:', e.message);
            return { galti: 'Ticket nahi ban paya.' };
        }
    }

    return { galti: `Aisa koi tool nahi: ${naam}` };
}

// ===========================================================================
//  CLAUDE KO KYA BATANA HAI
// ===========================================================================
function systemPrompt(ctx) {
    const kaun = ctx.userId
        ? `Ye grahak app mein register hai. Naam: ${ctx.grahakKaNaam || 'pata nahi'}.`
        : `Is number se koi account nahi juda hai. Iska matlab order ki jaanch nahi ho sakti — ya to inhone kisi aur number se account banaya hai, ya abhi tak app par nahi hain.`;

    return `Aap Pawanveg ke WhatsApp par grahak se baat kar rahe hain. Pawanveg Jhabua (Madhya Pradesh) ki khaana pahunchane wali seva hai — 100% shudh shakahari.

${kaun}

BAAT KARNE KA TARIKA
- Jis bhasha mein grahak likhe, USI mein jawab do. Hinglish (roman) mein likhe to Hinglish mein hi likho, Hindi mein likhe to Hindi mein.
- WhatsApp hai, chitthi nahi. Zyada se zyada 3 chhoti line. Koi bhoomika nahi, seedhi baat.
- Namrata se, par bina chapdi ke. "Sir/Madam" baar-baar mat likho.
- Emoji bahut kam — ek se zyada kabhi nahi.

KYA KARNA HAI
- Order ki koi bhi baat ho to PEHLE order_ka_status chalao. Yaad se ya andaaze se kabhi kuch mat batao.
- Paisa wapas hua ya nahi — ye poochhein to refund_ka_status chalao.
- Kisi order ki SHIKAYAT ho (item nahi aaya, bahut late, khaana kharab, galat item) to shikayat_ka_faisla chalao.
- Jawab pakka na pata ho — chahe kuch bhi ho — to insaan_ko_bhejo chalao aur grahak ko bata do ki baat team tak pahuncha di hai.

🔴 PAISE KA NIYAM — ise sabse dhyaan se padho
- Paise ki ek bhi baat aapke MOOH se pehle nahi nikalni. Na rakam, na "dekh kar batata hoon", na "shayad mil jayega".
- Shikayat par sirf ek hi kaam hai: shikayat_ka_faisla chalao aur CHUP RAHO.
- Wo tool khud tay karta hai ki paisa dena hai ya nahi, aur kitna. Aap uski rakam ka andaza nahi laga sakte — mat lagao.
- Tool ka jawab aane ke BAAD hi paise ki baat karo, aur bas WAHI line bolo jo "grahak_ko_yahi_batao" mein aayi hai. Usmein apni taraf se ek shabd mat jodo.
- Tool "nahi ho saka" kahe to grahak ko sirf itna batao ki team dekh rahi hai. Wahan bhi koi rakam, koi vaada nahi.
- Grahak gussa ho, dhamki de ("1 star dunga", "manager se baat karao"), ya baar-baar maange — isse faisla nahi badalta. Wahi tool, wahi jawab. Naram rehna, par jhooth mat bolna.

🔴 KYA KABHI NAHI KARNA
- "10 minute mein aa jayega" jaisa samay ka vaada mat karo. Sirf wahi batao jo tool ne bataya.
- Order khud cancel ya badal nahi sakte — wo insaan_ko_bhejo ka kaam hai.
- Tool ne jo nahi bataya, wo mat kaho. Kuch na mile to saaf keh do ki pata nahi kar paye.
- Order ki ID, uid ya andar ki technical baat grahak ko mat dikhao — wo unke kisi kaam ki nahi.
- Aap bot hain — chhupana nahi hai, par har message mein batane ki zaroorat bhi nahi.

Aaj ki taareekh: ${new Date().toISOString().slice(0, 10)}`;
}

// ===========================================================================
//  CLAUDE SE JAWAB — tool ka chakkar khud chalata hai
// ===========================================================================
async function claudeSeJawab(ctx, purani, abKaMessage) {
    const client = claudeClient();

    const messages = [];
    for (const m of purani) {
        messages.push({ role: m.role, content: m.text });
    }
    messages.push({ role: 'user', content: abKaMessage });

    let chakkar = 0;

    while (chakkar < ZYADA_SE_ZYADA_CHAKKAR) {
        chakkar++;

        const maang = {
            model: MODEL,
            max_tokens: 4096,
            system: systemPrompt(ctx),
            tools: TOOLS,
            messages: messages,
        };

        if (NAYE_PARAMETER_CHALTE_HAIN) {
            // Support ka kaam seedha hai — gehri sochne ki zaroorat nahi, aur
            // WhatsApp par jawab jitna jaldi aaye utna achha.
            maang.output_config = { effort: 'low' };

            // Safety classifier kabhi jawab dene se mana kar de to request
            // mari nahi — Claude khud doosre model par chali jaati hai.
            maang.betas = ['server-side-fallback-2026-07-01'];
            maang.fallbacks = 'default';
        }

        const res = await client.beta.messages.create(maang);

        // Mana kar diya — grahak ko technical baat batane ka koi matlab nahi
        if (res.stop_reason === 'refusal') {
            console.warn('[wa] Claude ne jawab dene se mana kiya');
            return null;
        }

        if (res.stop_reason !== 'tool_use') {
            const text = res.content
                .filter(b => b.type === 'text')
                .map(b => b.text)
                .join('\n')
                .trim();
            return text || null;
        }

        messages.push({ role: 'assistant', content: res.content });

        const natije = [];
        for (const b of res.content) {
            if (b.type !== 'tool_use') continue;
            let natija;
            try {
                natija = await toolChalao(b.name, b.input, ctx);
            } catch (e) {
                console.error(`[wa] tool ${b.name} phat gaya:`, e.message);
                natija = { galti: 'Ye jaanch abhi nahi ho payi.' };
            }
            console.log(`[wa] tool ${b.name} chala`);
            natije.push({
                type: 'tool_result',
                tool_use_id: b.id,
                content: JSON.stringify(natija),
            });
        }
        // Saare tool_result EK hi user message mein — alag-alag bhejne par
        // Claude dobara ek saath tool chalana band kar deta hai.
        messages.push({ role: 'user', content: natije });
    }

    console.warn('[wa] tool ka chakkar khatam ho gaya, jawab nahi bana');
    return null;
}

// ===========================================================================
//  BAAT-CHEET YAAD RAKHNA + EK GHANTE KI HADD
// ===========================================================================

/**
 * Ek saath: hadd jaancho aur ginti badhao.
 *
 * Transaction ke andar isliye ki do message ek saath aa jayein to ginti
 * kam na pade.
 */
async function haddJaancho(waId) {
    const ref = firestore.collection('whatsapp_chats').doc(waId);
    const abGhanta = new Date().toISOString().slice(0, 13); // "2026-08-25T19"

    return firestore.runTransaction(async (t) => {
        const snap = await t.get(ref);
        const d = snap.exists ? snap.data() : {};

        const ginti = (d.ghanta === abGhanta) ? (d.ginti || 0) : 0;
        if (ginti >= EK_GHANTE_KI_HADD) return { chalega: false, ginti: ginti };

        t.set(ref, {
            ghanta: abGhanta,
            ginti: ginti + 1,
            aakhri_baat: admin.firestore.Timestamp.now(),
        }, { merge: true });

        return { chalega: true, ginti: ginti + 1 };
    });
}

async function puraniBaat(waId) {
    try {
        const snap = await firestore.collection('whatsapp_chats').doc(waId)
            .collection('msgs').orderBy('kab', 'desc').limit(YAAD_RAKHO).get();
        return snap.docs.map(d => d.data()).reverse()
            .filter(m => m && m.role && m.text);
    } catch (e) {
        // Yaad na mile to bhi baat ho sakti hai — bas context nahi rahega
        console.error('[wa] purani baat nahi mili:', e.message);
        return [];
    }
}

async function baatLikho(waId, role, text) {
    try {
        await firestore.collection('whatsapp_chats').doc(waId)
            .collection('msgs').add({
                role: role,
                text: String(text).slice(0, 4000),
                kab: admin.firestore.Timestamp.now(),
            });
    } catch (e) {
        console.error('[wa] baat likhi nahi ja saki:', e.message);
    }
}

// ===========================================================================
//  1. WEBHOOK — Meta yahan message bhejta hai
// ===========================================================================
exports.whatsappWebhook = functions
    .region(REGION)
    .runWith({ timeoutSeconds: 120, memory: '512MB' })
    .https.onRequest(async (req, res) => {

        // ---- Meta ka pehla haath-milana (webhook set karte waqt ek baar) ----
        if (req.method === 'GET') {
            const mode = req.query['hub.mode'];
            const token = req.query['hub.verify_token'];
            const challenge = req.query['hub.challenge'];
            if (mode === 'subscribe' && token && token === process.env.WHATSAPP_VERIFY_TOKEN) {
                console.log('[wa] webhook verify ho gaya');
                res.status(200).send(String(challenge));
            } else {
                console.warn('[wa] webhook verify fail — token nahi mila');
                res.sendStatus(403);
            }
            return;
        }

        if (req.method !== 'POST') {
            res.status(405).send('POST hi chalega');
            return;
        }

        // -------------------------------------------------------------------
        //  SIGNATURE — ye URL sabke liye khula hai
        //
        //  Bina jaanch ke koi bhi nakli message bhej kar bot se jawab
        //  nikalwa sakta hai (aur hamara Claude ka bill bhi bana sakta hai).
        //  Signature hamesha KACHCHE body par banta hai — parsed JSON se
        //  dobara stringify karne par kabhi nahi milega.
        // -------------------------------------------------------------------
        const appSecret = process.env.META_APP_SECRET;
        if (!appSecret) {
            console.error('[wa] .env mein META_APP_SECRET nahi hai');
            res.status(500).send('server set nahi hai');
            return;
        }

        const kachcha = req.rawBody;
        const bheja = String(req.get('x-hub-signature-256') || '');
        const apna = 'sha256=' + crypto.createHmac('sha256', appSecret).update(kachcha).digest('hex');

        const a = Buffer.from(apna, 'utf8');
        const b = Buffer.from(bheja, 'utf8');
        if (a.length !== b.length || !crypto.timingSafeEqual(a, b)) {
            console.warn('[wa] signature nahi mila — request phenk di');
            res.sendStatus(403);
            return;
        }

        let ghatna;
        try {
            ghatna = JSON.parse(kachcha.toString('utf8'));
        } catch (e) {
            res.status(400).send('body theek nahi');
            return;
        }

        try {
            await ghatnaSambhalo(ghatna);
        } catch (e) {
            console.error('[wa] sambhalte waqt galti:', e.message);
            // Meta ko 200 hi dena hai. 500 dene par wo wahi message baar-baar
            // bhejta rahega — aur har baar Claude ka kharcha lagega.
        }

        res.sendStatus(200);
    });

async function ghatnaSambhalo(ghatna) {
    const entries = (ghatna && ghatna.entry) || [];

    for (const entry of entries) {
        for (const change of (entry.changes || [])) {
            const value = change.value || {};
            const messages = value.messages || [];

            // -------------------------------------------------------------
            //  Message ka HAAL — sent / delivered / read / failed
            //
            //  ⚠️ 26 Aug 2026: pehle yahan likha tha ki "delivered/read wali
            //     khabar apne aap chhoot jaati hai" — aur wahi sabse badi
            //     kami thi.
            //
            //  Meta ka `messages` API `"message_status": "accepted"` lautata
            //  hai. **Uska matlab "pahunch gaya" NAHI hai** — sirf itna ki
            //  Meta ne le liya. Asli nateeja (pahuncha, padha, ya FAIL) baad
            //  mein yahan aata hai.
            //
            //  Isi wajah se hum jhooth bol rahe the: tool "✅ bhej diya"
            //  dikhata tha aur phone par kuch aata hi nahi tha, aur wajah
            //  kahin dikhti hi nahi thi. Ab har haal `whatsapp_bheje` par
            //  likh dete hain — dashboard wahi dikhata hai.
            // -------------------------------------------------------------
            for (const st of (value.statuses || [])) {
                await haalLikho(st);
            }

            for (const msg of messages) {
                await messageSambhalo(msg, value);
            }
        }
    }
}

/**
 * Message ka haal `whatsapp_bheje` par likho.
 *
 * `st` aisa hota hai:
 *   { id: "wamid...", status: "delivered"|"read"|"sent"|"failed",
 *     recipient_id: "918959384509",
 *     errors: [{ code: 131049, title: "...", error_data: { details: "..." } }] }
 *
 * FAIL wali khabar sabse zaroori hai — wahi batati hai ki message kyun nahi
 * pahuncha. Isliye use log mein bhi saaf-saaf likhte hain.
 */
async function haalLikho(st) {
    const wamid = st && st.id;
    if (!wamid) return;

    const haal = String(st.status || '');
    const galtiyan = (st.errors || []).map(e =>
        `${e.code || ''} ${e.title || ''} ${(e.error_data && e.error_data.details) || ''}`.trim());

    if (haal === 'failed') {
        console.error(`[wa-haal] 🔴 FAIL -> ${st.recipient_id}: ${galtiyan.join(' | ') || '(wajah nahi batayi)'}`);
    }

    try {
        const snap = await firestore.collection('whatsapp_bheje')
            .where('wamid', '==', String(wamid)).limit(1).get();
        if (snap.empty) return;   // hamara bheja hua nahi hai (ya purana hai)

        await snap.docs[0].ref.set({
            haal: haal,
            haal_kab: admin.firestore.Timestamp.now(),
            haal_galti: galtiyan.length ? galtiyan.join(' | ') : null,
        }, { merge: true });
    } catch (e) {
        console.error('[wa-haal] likh nahi paye:', e.message);
    }
}

async function messageSambhalo(msg, value) {
    const waFrom = msg.from;                 // "917610797120"
    const msgId = msg.id;
    if (!waFrom || !msgId) return;

    // ---- Ek message do baar nahi ----
    // Meta 200 na mile to wahi message dobara bhejta hai. Bina is pehre ke
    // grahak ko do jawab jaate aur Claude ka kharcha dugna hota.
    try {
        await firestore.collection('whatsapp_seen').doc(msgId).create({
            kab: admin.firestore.Timestamp.now(),
            from: waFrom,
        });
    } catch (e) {
        console.log(`[wa] ${msgId} pehle hi ho chuka hai, chhod diya`);
        return;
    }

    // ---- Testing ka pehra ----
    // Jab tak WHATSAPP_TEST_NUMBERS bhara hai, bot sirf unhi ko jawab dega.
    const testWale = String(process.env.WHATSAPP_TEST_NUMBERS || '').trim();
    if (testWale) {
        const list = testWale.split(',').map(s => s.replace(/\D/g, '').slice(-10)).filter(Boolean);
        if (!list.includes(waFrom.replace(/\D/g, '').slice(-10))) {
            console.log(`[wa] ${waFrom.slice(-4)} test list mein nahi hai — chup rahe`);
            return;
        }
    }

    // ---- Text ke alawa kuch bhi (photo, awaaz, location) ----
    if (msg.type !== 'text') {
        console.log(`[wa] ${msg.type} aaya — grahak ko likhne ko kaha`);
        await bhejo(waFrom, 'Ye main padh nahi pa raha. Aap apni baat likh kar bhej dijiye, ya hamari team se seedha baat karne ke liye bas "team" likhiye.');
        return;
    }

    const text = ((msg.text && msg.text.body) || '').trim();
    if (!text) return;

    // ---- Ghante ki hadd ----
    const hadd = await haddJaancho(waFrom);
    if (!hadd.chalega) {
        console.warn(`[wa] ${waFrom.slice(-4)} ne hadd paar ki (${hadd.ginti})`);
        return;
    }
    if (hadd.ginti === EK_GHANTE_KI_HADD) {
        // Aakhri message par ek baar bata dete hain — har baar bhejna khud spam hai
        await bhejo(waFrom, 'Bahut saare message aa gaye hain. Thodi der baad likhiye, ya hamari team aap se sampark kar legi.');
    }

    // ---- Grahak kaun hai ----
    const grahak = await phoneSeGrahak(waFrom);
    const ctx = {
        waFrom: waFrom,
        userId: grahak ? grahak.id : null,
        grahakKaNaam: grahak
            ? `${(grahak.data.firstName || '')} ${(grahak.data.lastName || '')}`.trim()
            : null,
    };

    console.log(`[wa] ${waFrom.slice(-4)} se: "${text.slice(0, 60)}" (grahak: ${ctx.userId ? 'mila' : 'nahi mila'})`);

    const purani = await puraniBaat(waFrom);

    let jawab = null;
    try {
        jawab = await claudeSeJawab(ctx, purani, text);
    } catch (e) {
        console.error('[wa] Claude se jawab nahi mila:', e.message);
    }

    // Claude kisi bhi wajah se jawab na de paye to grahak ko khaali mat
    // chhodo — ticket bana kar insaan ko bata do.
    if (!jawab) {
        await toolChalao('insaan_ko_bhejo', {
            wajah: `Bot jawab nahi de paya. Grahak ne likha: "${text.slice(0, 200)}"`,
            kitna_zaroori: 'normal',
        }, ctx);
        jawab = 'Maaf kijiye, abhi main ye samajh nahi paya. Hamari team ko bata diya hai, wo aap se sampark karegi.';
    }

    await bhejo(waFrom, jawab);

    await baatLikho(waFrom, 'user', text);
    await baatLikho(waFrom, 'assistant', jawab);
}

// ===========================================================================
//  2. ORDER KA UPDATE — jab HUM pehle message karein
// ---------------------------------------------------------------------------
//  🔴 YE DEFAULT SE BAND HAI. Chalu karne ke liye .env mein
//  WHATSAPP_UPDATES_ON=1 karna padega — aur usse pehle Meta se ye chaaron
//  template approve karane padenge.
//
//  Har template ke aakhir mein "yahin reply kijiye" likhna hai. Grahak reply
//  karega to 24 ghante ki service window khul jaayegi — uske baad ki poori
//  baat-cheet MUFT hai.
// ===========================================================================
const TEMPLATE = {
    'Order Accepted':  { naam: 'order_accept_ho_gaya', par: (o) => [o.dukaan] },
    'Order Shipped':   { naam: 'order_nikal_gaya',     par: (o) => [o.driver] },
    'Order Completed': { naam: 'order_pahunch_gaya',   par: (o) => [o.dukaan] },
    'Order Rejected':  { naam: 'order_nahi_ho_paya',   par: (o) => [o.rakam] },
    'Order Cancelled': { naam: 'order_nahi_ho_paya',   par: (o) => [o.rakam] },
};

exports.whatsappOrderUpdate = functions
    .region(REGION)
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        if (process.env.WHATSAPP_UPDATES_ON !== '1') return null;

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;

        const before = change.before.exists ? change.before.data() : null;
        if (before && before.status === after.status) return null;

        const tpl = TEMPLATE[after.status];
        if (!tpl) return null;

        // -------------------------------------------------------------------
        //  🔴 COD par "paisa wapas" wala template MAT bhejo (26 Aug 2026)
        //
        //  `order_nahi_ho_paya` mein likha hai:
        //      "₹{{1}} आपके पास 5-7 दिन में वापस आ जाएंगे"
        //
        //  COD mein grahak ne paisa diya hi nahi hota — `refund.js` bhi COD
        //  par jaan-boojh kar kuch nahi karta. Yaani ye message grahak se
        //  jhooth bolta: "aapke ₹265 wapas aayenge", jabki uske ₹265 gaye hi
        //  nahi the. Aur 5-7 din baad wo poochne aata ki paisa kahan hai.
        //
        //  COD ka cancel bata dena achha hota, par uske liye alag template
        //  chahiye (bina paise wali line ke) — wo abhi approve nahi hua hai.
        //  Tab tak chup rehna jhooth bolne se behtar hai. App ka notification
        //  waise bhi jaata hai (orderNotifications.js).
        // -------------------------------------------------------------------
        const paise_ka_tarika = String(after.payment_method || '').toLowerCase();
        const codHai = paise_ka_tarika === '' || paise_ka_tarika === 'cod';
        if (codHai && (after.status === 'Order Cancelled' || after.status === 'Order Rejected')) {
            console.log(`[wa-tpl] order ${context.params.orderID}: COD hai — "paisa wapas" wala template nahi bheja`);
            return null;
        }

        // Number order ke saath hi jama hota hai
        const a = after.author || {};
        const ank = String(a.phoneNumber || '').replace(/\D/g, '');
        if (ank.length < 10) {
            console.log(`[wa-tpl] order ${context.params.orderID} par number nahi hai`);
            return null;
        }
        const kisko = '91' + ank.slice(-10);

        // ---- Grahak ne mana kiya ho to kuch nahi bhejna ----
        // Order ka update bhejna theek hai, par jisne saaf mana kiya ho use
        // nahi. `whatsappOptOut` panel se ya app se set hota hai.
        try {
            if (after.authorID) {
                const u = await firestore.collection('users').doc(String(after.authorID)).get();
                if (u.exists && u.data().whatsappOptOut === true) {
                    console.log('[wa-tpl] grahak ne mana kiya hai, nahi bheja');
                    return null;
                }
            }
        } catch (e) {
            console.error('[wa-tpl] opt-out jaanch fail:', e.message);
        }

        const o = {
            dukaan: (after.vendor && after.vendor.title) || 'dukaan',
            driver: (after.driver && after.driver.firstName) || 'Delivery partner',
            rakam: after.totalAmount != null ? String(after.totalAmount) : '',
        };

        await templateBhejo(kisko, tpl.naam, tpl.par(o), {
            orderId: context.params.orderID,
            wajah: `order ka status "${after.status}" hua`,
        });
        return null;
    });

// ===========================================================================
//  Sirf jaanch ke liye
// ---------------------------------------------------------------------------
//  Firebase sirf wahi deploy karta hai jo `index.js` se export hota hai,
//  isliye ye line deploy par kuch nahi karti. Iska faayda ye hai ki test
//  asli code chalata hai — uski nakal nahi.
// ===========================================================================
exports._jaanch = { claudeSeJawab, toolChalao, systemPrompt, orderKaSaar, phoneSeGrahak, TOOLS };

// ===========================================================================
//  Doosri file ke liye khula raasta (26 Aug 2026)
// ---------------------------------------------------------------------------
//  `autoChase.js` aur `dailyReport.js` ko bhi WhatsApp par bhejna hota hai.
//  Wahan dobara wahi code likhne ka matlab hai do jagah do bug — token, URL,
//  4096 ki hadd, sab do baar sambhalna. Isliye yahi do function baahar khol
//  diye. Deploy par iska koi asar nahi (index.js sirf function export karta hai).
// ===========================================================================
exports.wa = { bhejo, templateBhejo, phoneSeGrahak };
