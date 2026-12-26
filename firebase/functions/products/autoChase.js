// ============================================================================
//  AUTO-PILOT — order ka apne aap peecha (26 Aug 2026)
// ----------------------------------------------------------------------------
//  KYA KARTA HAI
//
//  Do kaam jo aaj tak Sachin phone karke karte the, ab har minute apne aap
//  hote hain:
//
//    A2. Dukaan ne order accept nahi kiya
//        3 min  -> dukaan ko yaad dilao
//        6 min  -> dobara, aur tez
//        8 min  -> order apne aap cancel (paisa refund.js apne aap wapas karta hai)
//
//    A3. Dukaan ne accept kar liya, par koi driver nahi mil raha
//        5 min  -> GRAHAK ko sach batao ("khaana taiyaar hai, partner dhoondh rahe hain")
//        8 min  -> saare khaali driver ko ek saath bulao + dukaan ko batao
//       12 min  -> grahak ko dobara sach batao + roz ki report mein nishaan
//
//  Sabse badi baat A3 mein grahak ko batana hai. Aaj ke zyadatar phone isi
//  wajah se aate hain — order latka hai aur grahak ko kuch pata nahi.
//
// ----------------------------------------------------------------------------
//  🔴 YE FUNCTION PAISA KHUD NAHI CHHUTA
//
//  Cancel karte waqt ye sirf order ka `status` badalta hai. Paisa wapas karne
//  ka kaam `products/refund.js` karta hai — jo pehle se hai, jiska `refund_<id>`
//  wala dohra-refund ka pehra bhi pehle se hai. Wahi ek jagah paisa likhti hai.
//
//  Wajah wahi hai jo CLAUDE.md ke "Paisa: kaun kya likhta hai" mein likhi hai.
//  Naya function us line ke andar nahi ghusta.
//
// ----------------------------------------------------------------------------
//  ORDER PAR KYA LIKHTE HAIN, AUR KYA NAHI
//
//  Har baar ka hisaab (kaun sa nudge kab gaya) ALAG collection `order_chase`
//  mein jaata hai — order par nahi. Wajah wahi hai jo `orderTimings.js` mein
//  likhi hai: order par ek bhi field likhte hi uspar lage SAARE function
//  dobara jag jaate hain (dispatch, notification, refund, whatsapp).
//
//  Order par sirf ek hi baar likhte hain — cancel karte waqt. Aur wo
//  jaan-boojh kar, kyunki wahi baaki sab (refund, notification, WhatsApp)
//  chalata hai.
//
// ----------------------------------------------------------------------------
//  BAND KARNE KE TEEN SWITCH (teeno alag-alag kaam karte hain)
//
//    1. functions/.env         AUTO_PILOT_OFF=1      -> sab kuch band, turant
//    2. settings/AutoPilot     { on: false }         -> panel se band
//    3. settings/AutoPilot     { cancelKaro: false } -> peecha chalta rahega,
//                                                       par cancel nahi karega
//
//  Teesra sabse kaam ka hai: shuru mein CANCEL BAND rakho, sirf nudge chalne
//  do. Do-teen din dekh lo ki sahi order pakad raha hai, phir cancel kholo.
//
// ----------------------------------------------------------------------------
//  ROZ KI HADD — ek bug 1,500 grahakon tak na chala jaye
//
//  `auto_counters/<date>` mein ginti chalti hai. Din ki hadd paar hoti hi sab
//  ruk jaata hai aur Sachin ko ek WhatsApp chala jaata hai. Ye us din ke liye
//  hai jab koi purana data ya galat query 200 order ek saath utha laaye.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const notif = require('./orderNotifications');   // pushRaw, getToken
const whatsapp = require('./whatsapp');           // wa.bhejo, wa.templateBhejo

const REGION = 'asia-south1';

// ---------------------------------------------------------------------------
//  Default — `settings/AutoPilot` mein jo likha ho wo isse upar rehta hai
// ---------------------------------------------------------------------------
const DEFAULT = {
    on: true,                 // master switch
    cancelKaro: false,        // 🔴 shuru mein BAND. Do-teen din dekh kar kholna.

    // A2 — dukaan accept nahi kar rahi (minute mein, order bane se)
    dukaanNudge1Min: 3,
    dukaanNudge2Min: 6,
    dukaanCancelMin: 8,

    // A3 — driver nahi mil raha (minute mein, dukaan ke accept karne se)
    driverBatao1Min: 5,
    driverBroadcastMin: 8,
    driverChetavniMin: 12,

    // Bachav
    rozKiHadd: 300,           // ek din mein itne se zyada auto message nahi
    puranaChhodoGhante: 24,   // isse purana order chhod do (kabhi mat chhedo)
    ekBaarMeinKitne: 60,      // ek chakkar mein itne order hi dekho

    // WhatsApp template ke naam — Meta se approve hone ke baad hi bharna.
    // Khaali chhodo to sirf app ka notification jaata hai (wo abhi bhi chalta hai).
    dukaanRukaTemplate: '',
    grahakIntezaarTemplate: '',
};

/** settings/AutoPilot padho — na mile to default */
async function config() {
    try {
        const snap = await firestore.collection('settings').doc('AutoPilot').get();
        if (!snap.exists) return Object.assign({}, DEFAULT);
        return Object.assign({}, DEFAULT, snap.data() || {});
    } catch (e) {
        console.error('[auto] settings/AutoPilot nahi padh paye:', e.message);
        return Object.assign({}, DEFAULT);
    }
}

/** aaj ki tareekh — IST mein, kyunki din IST se ginte hain */
function aajKiTareekh() {
    const ist = new Date(Date.now() + (5.5 * 60 * 60 * 1000));
    return ist.toISOString().slice(0, 10);
}

// ---------------------------------------------------------------------------
//  Roz ki ginti — hadd paar to sab ruk jaata hai
// ---------------------------------------------------------------------------
async function haddSeBaahar(cfg) {
    const ref = firestore.collection('auto_counters').doc(aajKiTareekh());
    try {
        const snap = await ref.get();
        const bheje = snap.exists ? Number(snap.data().bheje || 0) : 0;
        return bheje >= Number(cfg.rozKiHadd || DEFAULT.rozKiHadd);
    } catch (e) {
        // Ginti na padh paye to ruk jao — chalte rehne se rukna behtar hai
        console.error('[auto] roz ki ginti nahi padh paye, ruk rahe hain:', e.message);
        return true;
    }
}

async function gintiBadhao(kitne) {
    const ref = firestore.collection('auto_counters').doc(aajKiTareekh());
    try {
        await ref.set({
            date: aajKiTareekh(),
            bheje: admin.firestore.FieldValue.increment(kitne || 1),
        }, { merge: true });
    } catch (e) {
        console.error('[auto] ginti nahi badha paye:', e.message);
    }
}

// ---------------------------------------------------------------------------
//  Har faisla likh kar rakho — baad mein poocha ja sake ki kyun hua
// ---------------------------------------------------------------------------
async function faislaLikho(orderId, kaam, byora) {
    try {
        await firestore.collection('auto_decisions').add(Object.assign({
            orderId: String(orderId || ''),
            kaam: String(kaam),
            kab: admin.firestore.Timestamp.now(),
            kisne: 'autoChase',
        }, byora || {}));
    } catch (e) {
        // Sirf hisaab-kitaab hai — iske fail hone se asli kaam nahi rukna chahiye
        console.error('[auto] faisla nahi likh paye:', e.message);
    }
}

/** order_chase ka record */
async function chaseLao(orderId) {
    try {
        const snap = await firestore.collection('order_chase').doc(String(orderId)).get();
        return snap.exists ? (snap.data() || {}) : {};
    } catch (e) {
        console.error(`[auto] chase ${orderId} nahi padh paye:`, e.message);
        return null;   // null = pata nahi. Aise mein kuch mat karo.
    }
}

async function chaseLikho(orderId, patch) {
    await firestore.collection('order_chase').doc(String(orderId)).set(
        Object.assign({ orderId: String(orderId) }, patch), { merge: true });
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

/** kitne minute ho gaye */
function minute(kabSe) {
    if (!kabSe) return null;
    return (Date.now() - kabSe) / 60000;
}

/** grahak ka WhatsApp number order par jama hota hai */
function grahakKaNumber(order) {
    const a = (order && order.author) || {};
    const ank = String(a.phoneNumber || '').replace(/\D/g, '');
    return ank.length >= 10 ? ('91' + ank.slice(-10)) : null;
}

function dukaanKaNumber(order) {
    const v = (order && order.vendor) || {};
    const ank = String(v.phonenumber || v.phoneNumber || '').replace(/\D/g, '');
    return ank.length >= 10 ? ('91' + ank.slice(-10)) : null;
}

// ---------------------------------------------------------------------------
//  Ek message bhejna — app ka notification pakka, WhatsApp tabhi jab
//  template approve ho chuka ho.
//
//  App ka notification MUFT hai aur abhi chalta hai. WhatsApp template ke
//  paise lagte hain aur Meta se approve hona padta hai — isliye uska naam
//  settings mein khaali ho to chup-chaap chhod dete hain, kuch todte nahi.
// ---------------------------------------------------------------------------
async function batao(userId, title, body, orderId, waNumber, templateName, waParams) {
    let gaya = false;

    try {
        const token = await notif.getToken(userId);
        if (token) {
            gaya = await notif.pushRaw(token, title, body, { orderId: orderId, type: 'auto_pilot' });
        }
    } catch (e) {
        console.error('[auto] notification fail:', e.message);
    }

    if (templateName && waNumber && process.env.WHATSAPP_UPDATES_ON === '1') {
        try {
            await whatsapp.wa.templateBhejo(waNumber, templateName, waParams || []);
            gaya = true;
        } catch (e) {
            console.error('[auto] WhatsApp template fail:', e.message);
        }
    }

    return gaya;
}

// ===========================================================================
//  A2 — DUKAAN NE ACCEPT NAHI KIYA
// ===========================================================================
async function dukaanKaPeecha(cfg) {
    // ----------------------------------------------------------------------
    //  NAYA ORDER PEHLE — `orderBy(createdAt, desc)` yahan bahut zaroori hai
    //
    //  26 Aug ko jaanch mein pakda: "Order Placed" par 10 order MAHINON se
    //  atke pade hain (koi 200 din purana). Bina order lagaye Firestore jo
    //  marzi 60 utha laata tha — aur wo purane hi upar aa jaate the. Yaani
    //  ek din agar aise 60 purane order jama ho gaye, to AAJ ka asli ruka
    //  hua order is list mein aata hi nahi — aur uska peecha kabhi hota hi
    //  nahi. Chup-chaap, bina kisi error ke.
    //
    //  Naye pehle laane se ye khatra khatam. Aur kyunki list naye se purane
    //  ke kram mein hai, pehla purana order milte hi aage dekhne ki zaroorat
    //  hi nahi — isliye neeche `break` hai (`continue` nahi).
    //
    //  Index pehle se maujood hai (status ASC + createdAt DESC) — naya index
    //  banane ki zaroorat nahi.
    // ----------------------------------------------------------------------
    //
    //  💰 `createdAt` ki chhaant KHARCHE ke liye hai, sirf safai ke liye nahi.
    //
    //  Bina iske ye query har minute 60 order padhti thi — aur wo 60 wahi
    //  MARE HUE purane order hote the (95+ pade hain). Din bhar mein
    //  ~260,000 bekaar read = ~₹400/mahina, sirf ek hi kachre ko baar-baar
    //  padhne ke liye.
    //
    //  Ab sirf pichhle 24 ghante ke order aate hain — 5-10 doc per minute.
    //  Wahi index chalta hai (status ASC + createdAt DESC), naya nahi chahiye.
    //
    const puraneSe = admin.firestore.Timestamp.fromMillis(
        Date.now() - Number(cfg.puranaChhodoGhante || 24) * 3600 * 1000);

    const snap = await firestore.collection('restaurant_orders')
        .where('status', '==', 'Order Placed')
        .where('createdAt', '>=', puraneSe)
        .orderBy('createdAt', 'desc')
        .limit(Number(cfg.ekBaarMeinKitne || DEFAULT.ekBaarMeinKitne))
        .get();

    if (snap.empty) return { dekha: 0, kiya: 0 };

    let kiya = 0;

    for (const doc of snap.docs) {
        const order = doc.data();
        const orderId = doc.id;

        const banaKab = ms(order.createdAt);
        if (!banaKab) continue;                       // waqt hi nahi — chhod do

        const umr = minute(banaKab);

        // Purana order — kabhi mat chhedo. 3 mahine purana "Order Placed"
        // ab cancel karne ka koi matlab nahi, aur grahak ko notification
        // jaana to bilkul galat hoga. (Asli data mein aise 10 order pade
        // hain — sabse purana 200 din se.)
        //
        // List naye se purane ke kram mein hai, isliye yahin ruk jaana hai —
        // iske aage sab isse bhi purane hain.
        if (umr > Number(cfg.puranaChhodoGhante || 24) * 60) break;

        const chase = await chaseLao(orderId);
        if (chase === null) continue;                 // padh hi nahi paye

        const vendorUserId = order.vendor ? order.vendor.author : null;
        const dukaanNaam = (order.vendor && order.vendor.title) || 'dukaan';

        // ---- 8 minute — cancel ----
        if (umr >= Number(cfg.dukaanCancelMin) && !chase.cancelledAt) {
            if (cfg.cancelKaro !== true) {
                // Cancel band hai — par ek hi baar likho, warna har minute likhega
                if (!chase.cancelRokaAt) {
                    await chaseLikho(orderId, { cancelRokaAt: admin.firestore.Timestamp.now() });
                    await faislaLikho(orderId, 'cancel-roka', {
                        wajah: 'settings/AutoPilot mein cancelKaro abhi false hai',
                        umrMinute: Math.round(umr),
                        dukaan: dukaanNaam,
                    });
                    console.log(`[auto] order ${orderId}: ${Math.round(umr)} min se ruka hai, par cancel band hai`);
                }
                continue;
            }

            const hua = await cancelKaro(doc.ref, orderId, umr, dukaanNaam);
            if (hua) {
                await chaseLikho(orderId, { cancelledAt: admin.firestore.Timestamp.now() });
                kiya++;
            }
            continue;
        }

        // ---- 6 minute — doosri baar ----
        if (umr >= Number(cfg.dukaanNudge2Min) && !chase.nudge2At) {
            await batao(
                vendorUserId,
                '🔴 Order abhi tak accept nahi hua',
                `Order #${orderId.slice(-6)} ${Math.round(umr)} minute se ruka hai. Abhi accept kijiye, warna apne aap cancel ho jayega.`,
                orderId,
                dukaanKaNumber(order),
                cfg.dukaanRukaTemplate,
                [String(Math.round(umr))],
            );
            await chaseLikho(orderId, { nudge2At: admin.firestore.Timestamp.now() });
            await faislaLikho(orderId, 'dukaan-nudge-2', { umrMinute: Math.round(umr), dukaan: dukaanNaam });
            kiya++;
            continue;
        }

        // ---- 3 minute — pehli baar ----
        if (umr >= Number(cfg.dukaanNudge1Min) && !chase.nudge1At) {
            await batao(
                vendorUserId,
                'Naya order ruka hua hai',
                `Order #${orderId.slice(-6)} ka intezaar ho raha hai. Ek baar dekh lijiye.`,
                orderId,
                dukaanKaNumber(order),
                cfg.dukaanRukaTemplate,
                [String(Math.round(umr))],
            );
            await chaseLikho(orderId, {
                nudge1At: admin.firestore.Timestamp.now(),
                vendorID: String(order.vendorID || ''),
                authorID: String(order.authorID || ''),
            });
            await faislaLikho(orderId, 'dukaan-nudge-1', { umrMinute: Math.round(umr), dukaan: dukaanNaam });
            kiya++;
        }
    }

    return { dekha: snap.size, kiya: kiya };
}

// ---------------------------------------------------------------------------
//  Cancel — transaction ke andar, kyunki dukaan THEEK USI PAL accept kar
//  sakti hai. Bina transaction ke hum uske accept kiye hue order ko cancel
//  kar denge, aur khaana ban chuka hoga.
// ---------------------------------------------------------------------------
async function cancelKaro(ref, orderId, umr, dukaanNaam) {
    try {
        const kyaHua = await firestore.runTransaction(async (t) => {
            const snap = await t.get(ref);
            if (!snap.exists) return 'order-nahi-hai';

            const ab = snap.data();
            if (ab.status !== 'Order Placed') return 'aage-badh-chuka';

            t.update(ref, {
                status: 'Order Cancelled',
                autoCancelBy: 'auto-pilot',
                autoCancelReason: `Dukaan ne ${Math.round(umr)} minute mein accept nahi kiya`,
                autoCancelAt: admin.firestore.Timestamp.now(),
            });
            return 'ho-gaya';
        });

        if (kyaHua !== 'ho-gaya') {
            console.log(`[auto] order ${orderId}: cancel nahi kiya (${kyaHua})`);
            return false;
        }

        console.log(`[auto] order ${orderId}: ${Math.round(umr)} min mein accept nahi hua — cancel kar diya`);
        await faislaLikho(orderId, 'auto-cancel', {
            umrMinute: Math.round(umr),
            dukaan: dukaanNaam,
            wajah: 'dukaan ne accept nahi kiya',
            // Paisa hum wapas NAHI karte — refund.js status dekh kar khud karta hai
            paisaKisne: 'refund.js (status badalne par apne aap)',
        });
        return true;
    } catch (e) {
        console.error(`[auto] order ${orderId} cancel fail:`, e.message);
        return false;
    }
}

// ===========================================================================
//  A3 — DUKAAN NE ACCEPT KAR LIYA, PAR DRIVER NAHI MIL RAHA
// ---------------------------------------------------------------------------
//  Yahan order CANCEL NAHI karte. Khaana ban chuka hai — cancel karne se
//  dukaan ka nuksaan hota hai. Sahi kaam hai grahak ko sach batana aur zyada
//  driver bulana.
// ===========================================================================
async function driverKiSeedhi(cfg) {
    let dekha = 0, kiya = 0;

    // Wahi chhaant jo upar hai — naye pehle, aur purane Firestore se laate hi
    // nahi (kharche ki wajah upar `dukaanKaPeecha` mein likhi hai).
    const puraneSe = admin.firestore.Timestamp.fromMillis(
        Date.now() - Number(cfg.puranaChhodoGhante || 24) * 3600 * 1000);

    for (const status of ['Order Accepted', 'Driver Pending']) {
        const snap = await firestore.collection('restaurant_orders')
            .where('status', '==', status)
            .where('createdAt', '>=', puraneSe)
            .orderBy('createdAt', 'desc')
            .limit(Number(cfg.ekBaarMeinKitne || DEFAULT.ekBaarMeinKitne))
            .get();

        dekha += snap.size;

        for (const doc of snap.docs) {
            const order = doc.data();
            const orderId = doc.id;

            const banaKab = ms(order.createdAt);
            // Naye se purane ke kram mein hai — pehla purana milte hi ruk jao
            if (banaKab && minute(banaKab) > Number(cfg.puranaChhodoGhante || 24) * 60) break;

            // Khud le jaane wale order mein driver ki zaroorat hi nahi
            if (order.takeAway === true) continue;

            const chase = await chaseLao(orderId);
            if (chase === null) continue;

            // Ghadi kab se chale — dukaan ne accept kab kiya, wo `order_timings`
            // mein likha hai. Na mile to pehli baar dekhne ka waqt.
            let shuru = null;
            try {
                const tSnap = await firestore.collection('order_timings').doc(orderId).get();
                if (tSnap.exists) shuru = ms(tSnap.data().acceptedAt);
            } catch (e) { /* report ka data hai, na mile to chalta hai */ }

            if (!shuru) shuru = ms(chase.driverGhadiShuruAt);
            if (!shuru) {
                // Pehli baar dekha — ghadi ab shuru karo, is chakkar mein kuch nahi
                await chaseLikho(orderId, { driverGhadiShuruAt: admin.firestore.Timestamp.now() });
                continue;
            }

            const umr = minute(shuru);
            const grahakId = order.authorID;
            const waNumber = grahakKaNumber(order);

            // ---- 12 minute — grahak ko dobara sach batao ----
            if (umr >= Number(cfg.driverChetavniMin) && !chase.chetavniAt) {
                await batao(
                    grahakId,
                    'Aapke order mein thodi der',
                    'Delivery partner dhoondhne mein waqt lag raha hai. Hum lage hue hain. Baat karni ho to WhatsApp par likhiye.',
                    orderId,
                    waNumber,
                    cfg.grahakIntezaarTemplate,
                    [String(Math.round(umr))],
                );
                await chaseLikho(orderId, {
                    chetavniAt: admin.firestore.Timestamp.now(),
                    dhyaanDo: true,          // roz ki report isi nishaan ko ginti hai
                });
                await faislaLikho(orderId, 'driver-chetavni', { umrMinute: Math.round(umr) });
                kiya++;
                continue;
            }

            // ---- 8 minute — sab khaali driver ko ek saath bulao ----
            if (umr >= Number(cfg.driverBroadcastMin) && !chase.broadcastAt) {
                const kitne = await sabDriverKoBulao(order, orderId);
                await batao(
                    order.vendor ? order.vendor.author : null,
                    'Driver ka intezaar hai',
                    `Order #${orderId.slice(-6)} taiyaar hai par driver nahi mil raha. ${kitne} driver ko bula liya hai.`,
                    orderId,
                    null, null, null,
                );
                await chaseLikho(orderId, { broadcastAt: admin.firestore.Timestamp.now(), broadcastKitne: kitne });
                await faislaLikho(orderId, 'driver-broadcast', { umrMinute: Math.round(umr), kitneDriver: kitne });
                kiya++;
                continue;
            }

            // ---- 5 minute — grahak ko pehli baar batao ----
            if (umr >= Number(cfg.driverBatao1Min) && !chase.batao1At) {
                await batao(
                    grahakId,
                    'Khaana taiyaar ho raha hai',
                    'Aapka khaana ban raha hai. Delivery partner dhoondhe ja rahe hain — thoda samay lag sakta hai.',
                    orderId,
                    waNumber,
                    cfg.grahakIntezaarTemplate,
                    [String(Math.round(umr))],
                );
                await chaseLikho(orderId, { batao1At: admin.firestore.Timestamp.now() });
                await faislaLikho(orderId, 'grahak-ko-bataya', { umrMinute: Math.round(umr) });
                kiya++;
            }
        }
    }

    return { dekha: dekha, kiya: kiya };
}

// ---------------------------------------------------------------------------
//  Sab khaali driver ko ek saath bulao
//
//  DHYAN: ye kisi driver ko order ASSIGN nahi karta. Sirf notification bhejta
//  hai — "app kholo, order pada hai". Assign karne ka kaam `deliveryDispatch`
//  ka hai, aur usmein zone/radius/deposit ka poora hisaab hai. Us line ko
//  chhedna nahi hai; ye sirf driver ko jagata hai taaki wo app khole aur
//  dispatch use dhoondh sake.
// ---------------------------------------------------------------------------
// Dispatch wali hi hadd (`settings/DriverNearBy.minimumDepositToRideAccept`,
// na ho to 0). Padh na paaye to null — tab koi chhanti nahi, taaki setting
// ki gadbad se driver bulana hi band na ho jaye.
async function walletKiHadd() {
    try {
        const s = await firestore.collection('settings').doc('DriverNearBy').get();
        const v = s.exists ? s.data().minimumDepositToRideAccept : undefined;
        const n = parseInt(v === undefined ? 0 : v, 10);
        return Number.isNaN(n) ? 0 : n;
    } catch (e) {
        console.error('[auto] wallet ki hadd nahi padh paaye:', e.message);
        return null;
    }
}

// Hadd se neeche wale driver ko "cash jama karo" — din mein EK hi baar.
// Nishaan `auto_counters/walletyaad-<date>-<uid>` par (users doc par nahi —
// us par likhne se driver app aur driverListSaaf jaag jaate). Transaction se,
// taaki do order ek saath atke hon to bhi do baar na jaye.
async function walletYaadDilao(uid, driver, hadd) {
    try {
        const ref = firestore.collection('auto_counters').doc(`walletyaad-${aajKiTareekh()}-${uid}`);
        const pehliBaar = await firestore.runTransaction(async (t) => {
            const s = await t.get(ref);
            if (s.exists) return false;
            t.set(ref, { uid: uid, wallet: Number(driver.wallet_amount) || 0, hadd: hadd, at: admin.firestore.FieldValue.serverTimestamp() });
            return true;
        });
        if (!pehliBaar) return false;

        const wallet = Math.floor(Number(driver.wallet_amount) || 0);
        const kitna = Math.ceil(hadd - (Number(driver.wallet_amount) || 0));
        return await notif.pushRaw(
            driver.fcmToken,
            'Wallet hadd se neeche — naye order nahi milenge',
            `Aapka wallet ₹${wallet} hai. Order milne ke liye kam se kam ₹${kitna} cash company mein jama karein.`,
            { type: 'driver_wallet_yaad' },
        );
    } catch (e) {
        console.error('[auto] wallet yaad fail:', uid, e.message);
        return false;
    }
}

async function sabDriverKoBulao(order, orderId) {
    let bheje = 0;
    try {
        const snap = await firestore.collection('users')
            .where('role', '==', 'driver')
            .where('isActive', '==', true)
            .limit(50)
            .get();

        const dukaan = (order.vendor && order.vendor.title) || 'dukaan';
        const rejected = Array.isArray(order.rejectedByDrivers) ? order.rejectedByDrivers : [];
        const hadd = await walletKiHadd();

        for (const d of snap.docs) {
            const driver = d.data();

            // Kisi ek dukaan ka apna driver — usse mat bulao
            if (driver.vendorID) continue;
            // Jo pehle mana kar chuka hai
            if (rejected.indexOf(d.id) !== -1) continue;
            // Jo pehle se kisi order par hai
            if (Array.isArray(driver.inProgressOrderID) && driver.inProgressOrderID.length > 0) continue;
            if (!driver.fcmToken) continue;
            // 14 Oct 2026: jiska wallet dispatch ki hadd (minimumDepositToRideAccept)
            // se neeche hai, dispatch use order deta hi nahi. Use bulane par wo app
            // kholta tha aur order khaali milta tha — isliye bulao mat, bas din mein
            // ek baar bata do ki order kyun nahi aa rahe.
            if (hadd !== null && !(Number(driver.wallet_amount) >= hadd)) {
                await walletYaadDilao(d.id, driver, hadd);
                continue;
            }

            const gaya = await notif.pushRaw(
                driver.fcmToken,
                'Order pada hai — koi driver nahi mila',
                `${dukaan} se ek order taiyaar hai. App kholiye.`,
                { orderId: orderId, type: 'driver_help' },
            );
            if (gaya) bheje++;
        }
    } catch (e) {
        console.error('[auto] driver broadcast fail:', e.message);
    }
    return bheje;
}

// ===========================================================================
//  HAR MINUTE CHALNE WALA FUNCTION
// ===========================================================================
exports.orderChaseSweeper = functions
    .region(REGION)
    .pubsub
    .schedule('every 1 minutes')
    .timeZone('Asia/Kolkata')
    .onRun(async () => {
        // Switch 1 — .env se, turant, bina deploy ke bhi (env badal kar deploy)
        if (process.env.AUTO_PILOT_OFF === '1') {
            console.log('[auto] AUTO_PILOT_OFF=1 hai — kuch nahi kiya');
            return null;
        }

        const cfg = await config();

        // Switch 2 — panel/Firestore se
        if (cfg.on !== true) {
            console.log('[auto] settings/AutoPilot mein on=false hai — kuch nahi kiya');
            return null;
        }

        // Roz ki hadd
        if (await haddSeBaahar(cfg)) {
            console.log('[auto] aaj ki hadd paar ho chuki hai — ruk gaye');
            return null;
        }

        let a2 = { dekha: 0, kiya: 0 }, a3 = { dekha: 0, kiya: 0 };

        try {
            a2 = await dukaanKaPeecha(cfg);
        } catch (e) {
            console.error('[auto] dukaan ka peecha fail:', e.message);
        }

        try {
            a3 = await driverKiSeedhi(cfg);
        } catch (e) {
            console.error('[auto] driver ki seedhi fail:', e.message);
        }

        const kul = a2.kiya + a3.kiya;
        if (kul > 0) {
            await gintiBadhao(kul);
            console.log(`[auto] ${kul} kaam kiye (dukaan: ${a2.kiya}, driver: ${a3.kiya})`);
        }

        return null;
    });

// ===========================================================================
//  Sirf jaanch ke liye — index.js se export nahi hota, isliye deploy par
//  iska koi asar nahi. Faayda: test asli code chalata hai, uski nakal nahi.
// ===========================================================================
exports._jaanch = {
    DEFAULT, config, dukaanKaPeecha, driverKiSeedhi, cancelKaro,
    sabDriverKoBulao, haddSeBaahar, ms, minute, grahakKaNumber, dukaanKaNumber,
};
