// ============================================================================
//  WALLET — ab poora SERVER par
// ----------------------------------------------------------------------------
//  PEHLE KYA THA (aur kyun ye sabse badi khaami thi):
//
//  Grahak ka balance `users/{uid}` document ke `wallet_amount` field mein hota
//  hai. Aur Firestore ke niyam har aadmi ko apna document likhne dete hain —
//  ye zaroori hai, warna wo apna naam/phone/pata hi na badal paye.
//
//  Usi ijaazat se wo apna BALANCE bhi likh sakta tha. Yaani koi bhi grahak
//  apne phone se apne wallet mein 10 lakh rupaye daal sakta tha. Ye kaagzi
//  khatra nahi tha — `test-wallet-suraksha.js` ye kar ke dikha chuka hai.
//
//  Ise seedha niyam se band nahi kiya ja sakta tha, kyunki app KHUD chaar
//  jagah wallet likhta tha (top-up, gift card, order ka paisa, redeem).
//  Taala pehle lagate to app chup-chaap toot jaata.
//
//  AB: wo chaaron kaam yahan aa gaye hain. App ab wallet ko HAATH BHI NAHI
//  LAGATA — sirf ye function bulata hai. Isliye ab niyam mein `wallet_amount`
//  par taala lag sakta hai.
//
// ----------------------------------------------------------------------------
//  SABSE ZAROORI BAAT — TOP-UP MEIN RAKAM APP SE NAHI LETE
//
//  App kehta "maine 500 ka payment kiya" aur hum 500 daal dete — to kuch bhi
//  nahi badalta, wahi purani khaami rehti (app jhooth bol sakta hai).
//
//  Isliye do kadam hote hain:
//    1. Razorpay ka SIGNATURE jaanchte hain — isse pata chalta hai ki payment
//       sach mein hamare Razorpay account ka hai (signature sirf secret se
//       ban sakta hai, aur secret sirf server ke paas hai).
//    2. Phir RAZORPAY SE KHUD poochte hain ki us payment ki rakam kitni thi
//       aur wo "captured" (paisa sach mein mila) hai ya nahi.
//
//  Rakam hamesha Razorpay ke jawab se aati hai, app se kabhi nahi.
//
// ----------------------------------------------------------------------------
//  SECRET KAHAN SE AATA HAI
//
//  `functions/.env` se — RAZORPAY_KEY aur RAZORPAY_SECRET.
//  (Wahi jodi jo panel ke .env mein hai.) Ye file git mein nahi jaati.
//
// ----------------------------------------------------------------------------
//  DO BAAR PAISA NA JAYE — har jagah TAY id
//
//  Har len-den ki wallet entry ka id pehle se tay hota hai:
//     top-up   -> topup_<razorpay_payment_id>
//     order    -> spend_<orderId>
//     redeem   -> giftredeem_<giftId>
//     gift buy -> giftbuy_<giftId>
//
//  Transaction ke andar pehle dekhte hain ki wo entry pehle se hai ya nahi.
//  Network gadbadaye aur app dobara bhej de, ya function do baar chal jaye —
//  paisa ek hi baar hilega. (Wahi tarika jo refund.js mein hai.)
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const crypto = require('crypto');
const firestore = admin.firestore();

const REGION = 'asia-south1';

/** Chhoti madad — shart poori na ho to saaf error bhejo */
function must(cond, code, msg) {
    if (!cond) throw new functions.https.HttpsError(code, msg);
}

function loginChahiye(context) {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Pehle app mein login karein.');
    return context.auth.uid;
}

/**
 * Wallet mein paisa JODO — ek hi baar.
 *
 * @returns {'ho-gaya'|'pehle-ho-chuka'|'aadmi-nahi-mila'}
 */
async function paisaJodo({ uid, rakam, walletDocId, extra }) {
    const walletRef = firestore.collection('wallet').doc(walletDocId);
    const userRef = firestore.collection('users').doc(String(uid));

    return firestore.runTransaction(async (t) => {
        // Pehle saara padhna, phir likhna — Firestore ka niyam
        const w = await t.get(walletRef);
        if (w.exists) return 'pehle-ho-chuka';

        const u = await t.get(userRef);
        if (!u.exists) return 'aadmi-nahi-mila';

        const abhi = Number((u.data() || {}).wallet_amount || 0);
        t.update(userRef, { wallet_amount: (isFinite(abhi) ? abhi : 0) + rakam });

        t.set(walletRef, Object.assign({
            id: walletDocId,
            user_id: String(uid),
            amount: rakam,
            isTopUp: true,
            payment_status: 'success',
            transactionUser: 'user',
            date: admin.firestore.Timestamp.now(),
        }, extra));

        return 'ho-gaya';
    });
}

/**
 * Wallet se paisa KAATO — ek hi baar, aur utna hi jitna sach mein hai.
 *
 * @returns {'ho-gaya'|'pehle-ho-chuka'|'aadmi-nahi-mila'|'paisa-kam-hai'}
 */
async function paisaKaato({ uid, rakam, walletDocId, extra }) {
    const walletRef = firestore.collection('wallet').doc(walletDocId);
    const userRef = firestore.collection('users').doc(String(uid));

    return firestore.runTransaction(async (t) => {
        const w = await t.get(walletRef);
        if (w.exists) return 'pehle-ho-chuka';

        const u = await t.get(userRef);
        if (!u.exists) return 'aadmi-nahi-mila';

        const abhi = Number((u.data() || {}).wallet_amount || 0);
        const balance = isFinite(abhi) ? abhi : 0;

        // Balance ki jaanch TRANSACTION ke andar hai — isliye do kharidari ek
        // saath bhi ho jayein to balance minus mein nahi ja sakta.
        if (balance + 0.001 < rakam) return 'paisa-kam-hai';

        t.update(userRef, { wallet_amount: balance - rakam });

        t.set(walletRef, Object.assign({
            id: walletDocId,
            user_id: String(uid),
            amount: rakam,
            isTopUp: false,
            payment_status: 'success',
            transactionUser: 'user',
            date: admin.firestore.Timestamp.now(),
        }, extra));

        return 'ho-gaya';
    });
}

/**
 * Top-up se pehle: ye Razorpay payment kisi aur kaam mein to nahi laga?
 * Laga ho to HttpsError phekta hai.
 */
async function topupKeLiyeKhaaliHai(uid, razorpayOrderId, paymentId, rupaye) {
    const mana = (kyun) => {
        console.warn(`[topup] 🔴 ${uid}: payment ${paymentId} top-up mein NAHI — ${kyun}`);
        throw new functions.https.HttpsError('failed-precondition',
            'Ye payment pehle hi kisi aur kaam mein lag chuka hai.');
    };

    const rescue = await firestore.collection('wallet').doc(`rescue_${paymentId}`).get();
    if (rescue.exists) mana('sweeper pehle hi wallet mein daal chuka (rescue_)');

    const refund = await firestore.collection('wallet')
        .where('razorpayOrderId', '==', razorpayOrderId).limit(1).get();
    if (!refund.empty) mana('isi payment ka refund ho chuka');

    const p = await firestore.collection('razorpay_intents').doc(razorpayOrderId).get();
    const parchi = p.exists ? (p.data() || {}) : {};
    if (parchi.orderId) mana(`parchi order ${parchi.orderId} se judi hai`);
    if (['order-mil-gaya', 'wallet-mein-daala', 'gift-card-tha'].includes(parchi.natija)) mana(`parchi ka natija ${parchi.natija}`);
    if (parchi.kaam === 'giftcard') mana('parchi gift card ki hai');

    // Usi payment se khaane ka order bana? Order payment ke kuch second baad
    // banta hai — isliye parchi se 1 min pehle se 15 min baad tak ka
    // razorpay order, usi rakam ka.
    const kabMs = parchi.createdAt && parchi.createdAt.toDate ? parchi.createdAt.toDate().getTime() : Date.now();
    const q = await firestore.collection('restaurant_orders')
        .where('authorID', '==', String(uid))
        .orderBy('createdAt', 'desc')
        .limit(15)
        .get();
    for (const d of q.docs) {
        const o = d.data() || {};
        const t = o.createdAt && o.createdAt.toDate ? o.createdAt.toDate().getTime() : 0;
        if (!t || t < kabMs - 60 * 1000 || t > kabMs + 15 * 60 * 1000) continue;
        if (!/razor/i.test(String(o.payment_method || ''))) continue;
        if (Math.abs(Number(o.totalAmount) - rupaye) > 1) continue;
        mana(`usi waqt usi rakam ka khaane ka order ${d.id} bana hai`);
    }
}

// ============================================================================
//  1. TOP-UP — Razorpay se paisa daalna
// ============================================================================
exports.walletTopUp = functions.region(REGION).https.onCall(async (data, context) => {
    const uid = loginChahiye(context);

    const orderId = data && data.razorpay_order_id;
    const paymentId = data && data.razorpay_payment_id;
    const signature = data && data.razorpay_signature;
    must(orderId && paymentId && signature, 'invalid-argument',
        'Payment ki poori jaankari nahi mili.');

    const key = process.env.RAZORPAY_KEY;
    const secret = process.env.RAZORPAY_SECRET;
    must(key && secret, 'failed-precondition',
        'Razorpay server par set nahi hai. Admin se kahein.');

    // ---- Kadam 1: signature jaancho ----
    // Razorpay ka tarika: HMAC-SHA256("<order_id>|<payment_id>", secret)
    const expected = crypto.createHmac('sha256', secret)
        .update(`${orderId}|${paymentId}`)
        .digest('hex');

    const a = Buffer.from(expected, 'utf8');
    const b = Buffer.from(String(signature), 'utf8');
    // timingSafeEqual lambai alag hone par phekta hai, isliye pehle lambai dekho
    const signatureTheekHai = a.length === b.length && crypto.timingSafeEqual(a, b);
    if (!signatureTheekHai) {
        console.warn(`[topup] ${uid}: signature galat (payment ${paymentId})`);
        throw new functions.https.HttpsError('permission-denied',
            'Payment ki pehchaan galat hai.');
    }

    // ---- Kadam 2: RAKAM Razorpay se poocho, app se nahi ----
    let payment;
    try {
        const auth = Buffer.from(`${key}:${secret}`).toString('base64');
        const res = await fetch(
            `https://api.razorpay.com/v1/payments/${encodeURIComponent(paymentId)}`,
            { headers: { Authorization: `Basic ${auth}` } });
        must(res.ok, 'internal', `Razorpay se jawab nahi mila (${res.status})`);
        payment = await res.json();
    } catch (e) {
        console.error(`[topup] ${uid}: Razorpay se baat nahi ho payi - ${e.message}`);
        throw new functions.https.HttpsError('unavailable',
            'Razorpay se baat nahi ho payi. Thodi der baad dekhein — paisa kata hai to apne aap aa jayega.');
    }

    must(payment.order_id === orderId, 'permission-denied',
        'Payment aur order mel nahi khate.');
    must(payment.status === 'captured', 'failed-precondition',
        `Payment abhi poora nahi hua (${payment.status}).`);
    must(String(payment.currency || 'INR').toUpperCase() === 'INR', 'failed-precondition',
        'Sirf rupaye (INR) ka payment liya jaata hai.');

    const rupaye = Number(payment.amount) / 100;   // Razorpay paise mein deta hai
    must(isFinite(rupaye) && rupaye > 0, 'failed-precondition', 'Rakam theek nahi hai.');

    // ---- Kadam 2.5 (4 Oct 2026): ye payment KISI AUR KAAM ka to nahi? ----
    //
    // App khaana, gift card aur top-up — teeno ke liye ek hi Razorpay raasta
    // use karta hai, aur signature + payment_id grahak ke phone par hote hain.
    // Pehle koi bhi KHAANE ke payment ki wahi teen cheezein yahan bhej kar
    // wallet mein dobara utna paisa le sakta tha. Ya payment ko sweeper ke
    // `rescue_` se wallet mein aane deta, phir yahan se dobara.
    // Isliye: parchi pehle kisi kaam mein lag chuki ho, ya usi payment ka
    // khaane ka order bana ho, to top-up NAHI.
    await topupKeLiyeKhaaliHai(uid, String(orderId), String(paymentId), rupaye);

    // ---- Kadam 3: wallet mein daalo (ek hi baar) ----
    const kya = await paisaJodo({
        uid,
        rakam: rupaye,
        walletDocId: `topup_${paymentId}`,
        extra: {
            payment_method: 'Razorpay',
            note: 'Wallet Top-up',
            razorpay_payment_id: String(paymentId),
            razorpay_order_id: String(orderId),
        },
    });

    if (kya === 'aadmi-nahi-mila') {
        console.error(`[topup] ${uid}: user record nahi mila — paisa NAHI daala (payment ${paymentId})`);
        throw new functions.https.HttpsError('not-found', 'Aapka account nahi mila.');
    }

    // Parchi par nishaan — sweeper aur refund.js dono isse "top-up tha" samjhte hain
    try {
        await firestore.collection('razorpay_intents').doc(String(orderId)).set({
            kaam: 'topup', status: 'nipat-gayi', natija: 'wallet-topup-tha', paymentId: String(paymentId),
        }, { merge: true });
    } catch (e) {
        console.error(`[topup] ${uid}: parchi par nishaan nahi laga - ${e.message}`);
    }

    console.log(`[topup] ${uid}: ${rupaye} -> ${kya} (payment ${paymentId})`);
    return { success: true, amount: rupaye, pehleHoChuka: kya === 'pehle-ho-chuka' };
});

// ============================================================================
//  2. ORDER KA PAISA WALLET SE KAATNA
// ----------------------------------------------------------------------------
//  Rakam ORDER se padhte hain, app se nahi.
//  Aur pakka karte hain ki order isi grahak ka hai.
// ============================================================================
exports.walletSpendForOrder = functions.region(REGION).https.onCall(async (data, context) => {
    const uid = loginChahiye(context);
    const orderId = data && data.orderId;
    must(orderId && typeof orderId === 'string', 'invalid-argument', 'orderId chahiye.');

    const orderRef = firestore.collection('restaurant_orders').doc(orderId);
    const walletRef = firestore.collection('wallet').doc(`spend_${orderId}`);
    const userRef = firestore.collection('users').doc(String(uid));

    // ========================================================================
    //  12 Dec 2026 jaanch (A3): order bhi TRANSACTION ke andar padhte hain
    // ------------------------------------------------------------------------
    //  `walletOrderPehredaar` bina kate paise wale wallet order ko 3 min baad
    //  cancel kar deta hai — wo bhi `spend_` aur order ko transaction mein
    //  padh kar. Dono ek hi doc padhte hain, isliye ek saath nahi chal sakte:
    //  ya paisa kata aur order chalu raha, ya order cancel hua aur paisa nahi
    //  kata. Cancel ho chuke order par paisa kabhi nahi katega (warna
    //  refund.js ne pehle hi "spend_ nahi" dekh kar refund chhod diya hota).
    // ========================================================================
    let rakam = 0;
    const kya = await firestore.runTransaction(async (t) => {
        const w = await t.get(walletRef);
        if (w.exists) {
            rakam = Number((w.data() || {}).amount) || 0;
            return 'pehle-ho-chuka';
        }
        const o = await t.get(orderRef);
        if (!o.exists) return 'order-nahi-mila';
        const order = o.data() || {};
        if (String(order.authorID || '') !== uid) return 'order-aapka-nahi';
        if (String(order.payment_method || '').toLowerCase() !== 'wallet') return 'wallet-order-nahi';
        if (['Order Cancelled', 'Order Rejected', 'Order Completed'].includes(order.status)) return 'order-khatam';

        rakam = Number(order.totalAmount);
        if (!(isFinite(rakam) && rakam > 0)) return 'rakam-galat';

        const u = await t.get(userRef);
        if (!u.exists) return 'aadmi-nahi-mila';
        const abhi = Number((u.data() || {}).wallet_amount || 0);
        const balance = isFinite(abhi) ? abhi : 0;
        if (balance + 0.001 < rakam) return 'paisa-kam-hai';

        t.update(userRef, { wallet_amount: balance - rakam });
        t.set(walletRef, {
            id: `spend_${orderId}`,
            user_id: String(uid),
            amount: rakam,
            isTopUp: false,
            payment_status: 'success',
            transactionUser: 'user',
            order_id: String(orderId),
            payment_method: 'Wallet',
            note: 'Order Amount debited',
            date: admin.firestore.Timestamp.now(),
        });
        return 'ho-gaya';
    });

    const galti = {
        'order-nahi-mila': ['not-found', 'Order nahi mila.'],
        'order-aapka-nahi': ['permission-denied', 'Ye order aapka nahi hai.'],
        'wallet-order-nahi': ['failed-precondition', 'Ye order wallet se nahi hai.'],
        'order-khatam': ['failed-precondition', 'Ye order cancel/poora ho chuka hai.'],
        'rakam-galat': ['failed-precondition', 'Order ki rakam theek nahi hai.'],
        'aadmi-nahi-mila': ['not-found', 'Aapka account nahi mila.'],
        'paisa-kam-hai': ['failed-precondition', 'Wallet mein itna paisa nahi hai.'],
    }[kya];
    if (galti) throw new functions.https.HttpsError(galti[0], galti[1]);

    console.log(`[spend] ${uid}: order ${orderId} ka ${rakam} -> ${kya}`);
    return { success: true, amount: rakam, pehleHoChuka: kya === 'pehle-ho-chuka' };
});

// ============================================================================
//  3. GIFT CARD REDEEM
// ----------------------------------------------------------------------------
//  PEHLE YE POORA APP MEIN THA — aur `gift_purchases` har logged-in aadmi ke
//  liye khuli thi. Matlab koi bhi SAARE gift card ke code aur pin padh sakta
//  tha, aur unhe apne wallet mein redeem kar sakta tha.
//
//  Ab code/pin ki jaanch aur paisa dono yahan hote hain, ek transaction mein —
//  isliye ek card do baar redeem nahi ho sakta.
// ============================================================================
exports.giftCardRedeem = functions.region(REGION).https.onCall(async (data, context) => {
    const uid = loginChahiye(context);
    const giftCode = String((data && data.giftCode) || '').trim();
    const giftPin = String((data && data.giftPin) || '').trim();
    must(giftCode && giftPin, 'invalid-argument', 'Gift code aur pin dono chahiye.');

    const found = await firestore.collection('gift_purchases')
        .where('giftCode', '==', giftCode).limit(1).get();
    must(!found.empty, 'not-found', 'Ye gift code theek nahi hai.');

    const giftRef = found.docs[0].ref;
    const gift = found.docs[0].data() || {};

    // Pin galat ho to aage badhne ki zaroorat hi nahi
    must(String(gift.giftPin || '') === giftPin, 'permission-denied', 'Gift pin galat hai.');

    const expire = gift.expireDate;
    if (expire && typeof expire.toDate === 'function') {
        must(expire.toDate().getTime() > Date.now(), 'failed-precondition',
            'Is gift card ki tareekh nikal chuki hai.');
    }

    const rakam = Number(gift.price);
    must(isFinite(rakam) && rakam > 0, 'failed-precondition', 'Gift card ki rakam theek nahi hai.');

    const giftId = String(gift.id || found.docs[0].id);
    const walletRef = firestore.collection('wallet').doc(`giftredeem_${giftId}`);
    const userRef = firestore.collection('users').doc(uid);

    const kya = await firestore.runTransaction(async (t) => {
        // ---- pehle saara padhna ----
        const w = await t.get(walletRef);
        if (w.exists) return 'pehle-ho-chuka';

        const g = await t.get(giftRef);
        if (!g.exists) return 'card-nahi-mila';
        if ((g.data() || {}).redeem === true) return 'pehle-ho-chuka';

        const u = await t.get(userRef);
        if (!u.exists) return 'aadmi-nahi-mila';

        // ---- ab likhna ----
        const abhi = Number((u.data() || {}).wallet_amount || 0);
        t.update(userRef, { wallet_amount: (isFinite(abhi) ? abhi : 0) + rakam });

        // Card ko "redeem ho chuka" nishaan lagao — usi transaction mein,
        // isliye do phone se ek saath redeem karne par bhi ek hi chalega
        t.update(giftRef, { redeem: true, redeemedBy: uid, redeemedAt: admin.firestore.Timestamp.now() });

        t.set(walletRef, {
            id: `giftredeem_${giftId}`,
            user_id: uid,
            amount: rakam,
            isTopUp: true,
            payment_method: 'Wallet',
            payment_status: 'success',
            transactionUser: 'user',
            note: 'Gift Voucher',
            date: admin.firestore.Timestamp.now(),
        });

        return 'ho-gaya';
    });

    if (kya === 'pehle-ho-chuka') {
        throw new functions.https.HttpsError('already-exists', 'Ye gift card pehle hi redeem ho chuka hai.');
    }
    if (kya === 'aadmi-nahi-mila') {
        throw new functions.https.HttpsError('not-found', 'Aapka account nahi mila.');
    }
    if (kya === 'card-nahi-mila') {
        throw new functions.https.HttpsError('not-found', 'Gift card nahi mila.');
    }

    console.log(`[giftredeem] ${uid}: ${rakam} (card ${giftId})`);
    return { success: true, amount: rakam };
});

// ============================================================================
//  4. GIFT CARD WALLET SE KHAREEDNA
// ----------------------------------------------------------------------------
//  Code aur PIN ab SERVER banata hai. Pehle app `Random()` se banata tha —
//  wo andaza lagane layak hota hai, aur app khud paisa kaate bina bhi card
//  bana sakta tha.
// ============================================================================
function nayaAnk(kitne) {
    // crypto se — app wale Random() se nahi
    let s = '';
    while (s.length < kitne) s += String(crypto.randomInt(1, 10));
    return s;
}

exports.giftCardBuyWithWallet = functions.region(REGION).https.onCall(async (data, context) => {
    const uid = loginChahiye(context);
    const giftCardId = String((data && data.giftCardId) || '').trim();
    const rakam = Number(data && data.amount);
    must(giftCardId, 'invalid-argument', 'Kaunsa gift card, ye batana zaroori hai.');
    must(isFinite(rakam) && rakam > 0, 'invalid-argument', 'Rakam theek nahi hai.');

    // Gift card ki apni settings admin banata hai — expiry wahin se aati hai
    const cardSnap = await firestore.collection('gift_cards').doc(giftCardId).get();
    must(cardSnap.exists, 'not-found', 'Ye gift card maujood nahi hai.');
    const card = cardSnap.data() || {};

    const din = parseInt(card.expiryDay, 10);
    const expireAt = admin.firestore.Timestamp.fromMillis(
        Date.now() + (isFinite(din) && din > 0 ? din : 2) * 24 * 60 * 60 * 1000);

    const giftId = firestore.collection('gift_purchases').doc().id;

    const kya = await paisaKaato({
        uid,
        rakam,
        walletDocId: `giftbuy_${giftId}`,
        extra: {
            order_id: giftId,
            payment_method: 'Wallet',
            note: 'Gift card purchase amount debited',
        },
    });

    if (kya === 'paisa-kam-hai') {
        throw new functions.https.HttpsError('failed-precondition', 'Wallet mein itna paisa nahi hai.');
    }
    if (kya === 'aadmi-nahi-mila') {
        throw new functions.https.HttpsError('not-found', 'Aapka account nahi mila.');
    }

    // Paisa kat gaya, ab card banao
    const giftCode = nayaAnk(16);
    const giftPin = nayaAnk(6);
    await firestore.collection('gift_purchases').doc(giftId).set({
        id: giftId,
        userid: uid,
        giftCardId: giftCardId,
        // 12 Dec 2026: app ka GiftCardsOrderModel `price`/`giftId` ko TEXT
        // padhta hai — number dene par history screen par type error aata tha
        giftId: giftCardId,
        giftTitle: String(card.title || ''),
        message: String((data && data.message) || '').slice(0, 500),
        price: String(rakam),
        giftCode: giftCode,
        giftPin: giftPin,
        redeem: false,
        paymentType: 'Wallet',
        createdDate: admin.firestore.Timestamp.now(),
        expireDate: expireAt,
    });

    console.log(`[giftbuy] ${uid}: ${rakam} (card ${giftId})`);
    return { success: true, giftId, giftCode, giftPin, amount: rakam };
});

// ============================================================================
//  5. DRIVER KA WITHDRAW — paisa nikalne ki request
// ----------------------------------------------------------------------------
//  🔴 PEHLE KYA HOTA THA — aur ye PAISA KHA JAATA THA
//
//  App do kaam alag-alag karta tha (`wallet_screen.dart`):
//
//      await FireStoreUtils.withdrawWalletAmount(...);   // driver_payouts
//      await FireStoreUtils.updateUserWallet("-100");    // wallet_amount
//
//  Pehla kaam niyam ke kaaran ROK diya jaata hai (client `driver_payouts` par
//  likh hi nahi sakta), par uski galti `catchError` **nigal jaata tha** aur
//  uska `bool` jawab **kabhi jaancha hi nahi jaata tha**. Isliye code seedha
//  doosri line par pahunch kar **balance kaat deta tha**.
//
//  Nateeja (23 Aug 2026 ko sach mein hua): driver ka ₹1 wallet se gaya,
//  request kahin bani hi nahi, history mein bhi kuch nahi. Paisa gaayab.
//
// ----------------------------------------------------------------------------
//  AB — teeno kaam EK HI TRANSACTION mein
//
//      1. balance ghatao        (users.wallet_amount)
//      2. request banao         (driver_payouts, paymentStatus: 'Pending')
//      3. history mein entry    (wallet)
//
//  Teeno saath honge ya koi nahi hoga. Beech mein kuch fail hua to Firestore
//  sab wapas kar deta hai — paisa kabhi bina request ke nahi katega.
//
//  Balance ki jaanch bhi transaction ke ANDAR hai, isliye driver do request
//  ek saath bhej de to bhi balance minus mein nahi ja sakta.
//
//  `requestId` app bhejta hai aur wahi document ki id banti hai — dobara wahi
//  request aane par 'pehle-ho-chuka' lautta hai, do baar paisa nahi katta.
//
//  ⚠️ Paisa REQUEST ke waqt hi kat jaata hai (jaisa pehle ka design tha).
//     Admin request reject kare to paisa WAPAS karna padega — uske liye alag
//     kaam banana baaki hai.
// ============================================================================
exports.driverWithdrawRequest = functions.region(REGION).https.onCall(async (data, context) => {
    const uid = loginChahiye(context);

    const rakam = Number(data && data.amount);
    must(isFinite(rakam) && rakam > 0, 'invalid-argument', 'Rakam theek nahi hai.');

    const requestId = String((data && data.requestId) || '').trim();
    must(requestId.length >= 8, 'invalid-argument', 'Request ki pehchan nahi mili.');

    const tareeka = String((data && data.withdrawMethod) || 'bank').trim() || 'bank';
    const note = String((data && data.note) || '').trim();

    const payoutRef = firestore.collection('driver_payouts').doc(requestId);
    const walletRef = firestore.collection('wallet').doc(`withdraw_${requestId}`);
    const userRef = firestore.collection('users').doc(String(uid));

    const kya = await firestore.runTransaction(async (t) => {
        // Pehle saara padhna, phir likhna — Firestore ka niyam
        const p = await t.get(payoutRef);
        if (p.exists) return 'pehle-ho-chuka';

        const u = await t.get(userRef);
        if (!u.exists) return 'aadmi-nahi-mila';

        // 4 Oct 2026: sirf driver. Pehle koi bhi login wala (grahak/dukaan)
        // apne wallet ka refund/cashback "driver payout" bana kar cash maang
        // sakta tha. Dukaan ka driver (`vendorID` wala) bhi nahi — uska
        // hisaab dukaan ke saath hota hai, app use wallet dikhata hi nahi.
        const ud = u.data() || {};
        if (String(ud.role || '') !== 'driver') return 'driver-nahi';
        if (ud.vendorID) return 'dukaan-ka-driver';

        const abhi = Number(ud.wallet_amount || 0);
        const balance = isFinite(abhi) ? abhi : 0;
        if (balance + 0.001 < rakam) return 'paisa-kam-hai';

        t.update(userRef, { wallet_amount: balance - rakam });

        t.set(payoutRef, {
            id: requestId,
            driverID: String(uid),
            amount: rakam,
            paymentStatus: 'Pending',
            withdrawMethod: tareeka,
            note: note,
            adminNote: null,
            paidDate: admin.firestore.Timestamp.now(),
        });

        // `amount` PLUS mein rakha jaata hai aur `isTopUp: false` se ghatna
        // dikhaya jaata hai — wahi tarika jo `paisaKaato()` mein hai. App
        // apne aap minus ka nishaan laga kar dikhata hai.
        t.set(walletRef, {
            id: `withdraw_${requestId}`,
            user_id: String(uid),
            amount: rakam,
            isTopUp: false,
            payment_status: 'success',
            payment_method: tareeka,
            transactionUser: 'driver',
            note: 'Withdrawal request',
            payout_request_id: requestId,
            date: admin.firestore.Timestamp.now(),
        });

        return 'ho-gaya';
    });

    if (kya === 'aadmi-nahi-mila') {
        throw new functions.https.HttpsError('not-found', 'Aapka khaata nahi mila.');
    }
    if (kya === 'paisa-kam-hai') {
        throw new functions.https.HttpsError('failed-precondition',
            'Wallet mein itna paisa nahi hai.');
    }
    if (kya === 'driver-nahi' || kya === 'dukaan-ka-driver') {
        console.warn(`[withdraw] 🔴 ${uid}: ${kya} — request mana`);
        throw new functions.https.HttpsError('permission-denied',
            'Ye suvidha sirf PawanVeg ke delivery partner ke liye hai.');
    }

    console.log(`[withdraw] ${uid}: ${rakam} ki request ${requestId} -> ${kya}`);
    return { status: kya, requestId, amount: rakam };
});

// ============================================================================
//  6. GIFT CARD RAZORPAY SE (12 Dec 2026 jaanch, B2)
// ----------------------------------------------------------------------------
//  Pehle app khud `gift_purchases` likhta tha — rules use mana karte hain
//  (sirf admin). Nateeja: grahak ka paisa Razorpay par kata, card bana hi
//  nahi, aur 20 min baad `paymentSweeper` wo paisa wallet mein daal deta.
//
//  Ab top-up jaisa hi: signature jaancho, RAKAM Razorpay se poocho (app se
//  nahi), aur card ek hi baar — id `rzp_<paymentId>`. Parchi par
//  `natija: 'gift-card-tha'` lagta hai, isliye sweeper ise "paisa gum" nahi
//  maanta aur top-up/refund mein ye payment dobara nahi lagta.
//
//  Input : { razorpay_order_id, razorpay_payment_id, razorpay_signature,
//            giftCardId, message? }
//  Output: { success, giftId, giftCode, giftPin, amount, pehleHoChuka }
// ============================================================================
async function razorpayPaymentPakka(uid, rOrderId, paymentId, signature, kaam) {
    const key = process.env.RAZORPAY_KEY;
    const secret = process.env.RAZORPAY_SECRET;
    must(key && secret, 'failed-precondition', 'Razorpay server par set nahi hai. Admin se kahein.');

    const expected = crypto.createHmac('sha256', secret).update(`${rOrderId}|${paymentId}`).digest('hex');
    const a = Buffer.from(expected, 'utf8');
    const b = Buffer.from(String(signature), 'utf8');
    if (!(a.length === b.length && crypto.timingSafeEqual(a, b))) {
        console.warn(`[${kaam}] ${uid}: signature galat (payment ${paymentId})`);
        throw new functions.https.HttpsError('permission-denied', 'Payment ki pehchaan galat hai.');
    }

    let payment;
    try {
        const auth = Buffer.from(`${key}:${secret}`).toString('base64');
        const res = await fetch(`https://api.razorpay.com/v1/payments/${encodeURIComponent(paymentId)}`,
            { headers: { Authorization: `Basic ${auth}` } });
        must(res.ok, 'internal', `Razorpay se jawab nahi mila (${res.status})`);
        payment = await res.json();
    } catch (e) {
        if (e instanceof functions.https.HttpsError) throw e;
        console.error(`[${kaam}] ${uid}: Razorpay se baat nahi ho payi - ${e.message}`);
        throw new functions.https.HttpsError('unavailable',
            'Razorpay se baat nahi ho payi. Thodi der baad dekhein — paisa kata hai to apne aap aa jayega.');
    }
    must(payment.order_id === rOrderId, 'permission-denied', 'Payment aur order mel nahi khate.');
    must(payment.status === 'captured', 'failed-precondition', `Payment abhi poora nahi hua (${payment.status}).`);
    must(String(payment.currency || 'INR').toUpperCase() === 'INR', 'failed-precondition', 'Sirf rupaye (INR) ka payment liya jaata hai.');
    const rupaye = Number(payment.amount) / 100;
    must(isFinite(rupaye) && rupaye > 0, 'failed-precondition', 'Rakam theek nahi hai.');
    return rupaye;
}

exports.giftCardBuyWithRazorpay = functions.region(REGION).https.onCall(async (data, context) => {
    const uid = loginChahiye(context);
    const rOrderId = String((data && data.razorpay_order_id) || '').trim();
    const paymentId = String((data && data.razorpay_payment_id) || '').trim();
    const signature = String((data && data.razorpay_signature) || '').trim();
    const giftCardId = String((data && data.giftCardId) || '').trim();
    must(rOrderId && paymentId && signature, 'invalid-argument', 'Payment ki poori jaankari nahi mili.');
    must(giftCardId, 'invalid-argument', 'Kaunsa gift card, ye batana zaroori hai.');

    const giftId = `rzp_${paymentId}`;
    const giftRef = firestore.collection('gift_purchases').doc(giftId);

    // Dobara bulaya (net gaya tha) — wahi card lautao
    const pehle = await giftRef.get();
    if (pehle.exists) {
        const g = pehle.data() || {};
        must(String(g.userid || '') === uid, 'permission-denied', 'Ye payment aapka nahi hai.');
        return { success: true, giftId, giftCode: g.giftCode, giftPin: g.giftPin, amount: Number(g.price) || 0, pehleHoChuka: true };
    }

    const rupaye = await razorpayPaymentPakka(uid, rOrderId, paymentId, signature, 'giftrzp');

    const cardSnap = await firestore.collection('gift_cards').doc(giftCardId).get();
    must(cardSnap.exists, 'not-found', 'Ye gift card maujood nahi hai.');
    const card = cardSnap.data() || {};
    const din = parseInt(card.expiryDay, 10);
    const expireAt = admin.firestore.Timestamp.fromMillis(
        Date.now() + (isFinite(din) && din > 0 ? din : 2) * 24 * 60 * 60 * 1000);

    const parchiRef = firestore.collection('razorpay_intents').doc(rOrderId);
    const giftCode = nayaAnk(16);
    const giftPin = nayaAnk(6);

    const kya = await firestore.runTransaction(async (t) => {
        const g = await t.get(giftRef);
        if (g.exists) return 'pehle-ho-chuka';
        const p = await t.get(parchiRef);
        const parchi = p.exists ? (p.data() || {}) : null;
        // Parchi isi grahak ki honi chahiye, aur kisi aur kaam mein na lagi ho
        if (parchi) {
            if (parchi.uid && String(parchi.uid) !== uid) return 'kisi-aur-ki';
            if (parchi.orderId) return 'pehle-kaam-mein';
            if (['wallet-topup-tha', 'wallet-mein-daala', 'order-mil-gaya'].includes(parchi.natija)) return 'pehle-kaam-mein';
        }
        const topup = await t.get(firestore.collection('wallet').doc(`topup_${paymentId}`));
        if (topup.exists) return 'pehle-kaam-mein';
        const rescue = await t.get(firestore.collection('wallet').doc(`rescue_${paymentId}`));
        if (rescue.exists) return 'pehle-kaam-mein';

        t.set(giftRef, {
            id: giftId,
            userid: uid,
            giftCardId,
            giftId: giftCardId,
            giftTitle: String(card.title || ''),
            message: String((data && data.message) || '').slice(0, 500),
            price: String(rupaye),
            giftCode,
            giftPin,
            redeem: false,
            paymentType: 'razorpay',
            razorpay_payment_id: paymentId,
            razorpay_order_id: rOrderId,
            createdDate: admin.firestore.Timestamp.now(),
            expireDate: expireAt,
        });
        t.set(parchiRef, {
            uid, razorpayOrderId: rOrderId, kaam: 'giftcard', status: 'nipat-gayi',
            natija: 'gift-card-tha', paymentId, giftId,
            settledAt: admin.firestore.Timestamp.now(),
        }, { merge: true });
        return 'ho-gaya';
    });

    if (kya === 'kisi-aur-ki') throw new functions.https.HttpsError('permission-denied', 'Ye payment aapka nahi hai.');
    if (kya === 'pehle-kaam-mein') {
        console.warn(`[giftrzp] 🔴 ${uid}: payment ${paymentId} pehle hi kisi kaam mein laga — card nahi`);
        throw new functions.https.HttpsError('failed-precondition', 'Ye payment pehle hi kisi aur kaam mein lag chuka hai.');
    }
    const g = (await giftRef.get()).data() || {};
    console.log(`[giftrzp] ${uid}: ${rupaye} -> ${kya} (card ${giftId})`);
    return { success: true, giftId, giftCode: g.giftCode, giftPin: g.giftPin, amount: rupaye, pehleHoChuka: kya === 'pehle-ho-chuka' };
});

// ============================================================================
//  7. DUKAAN KA WITHDRAW (12 Dec 2026 jaanch, C3)
// ----------------------------------------------------------------------------
//  Dukaan app `payouts` khud likhta tha (rules mana karte) aur phir bhi "ho
//  gaya" + email dikhata tha; balance ki jaanch bhi nahi. Ab bilkul
//  `driverWithdrawRequest` jaisa — ek transaction: balance ghatao, `payouts`
//  mein 'Pending' request, `wallet` mein entry. `requestId` se dohra click
//  ek hi baar.
//
//  Sirf DUKAAN KA MALIK (vendors/<vendorID>.author == uid) — employee login
//  nahi. Paisa malik ke `users.wallet_amount` se (kamai wahin jama hoti hai).
//
//  Input : { amount, requestId (>= 8 akshar, har button-press par naya),
//            withdrawMethod?, note? }
//  Output: { status: 'ho-gaya'|'pehle-ho-chuka', requestId, amount }
// ============================================================================
exports.vendorWithdrawRequest = functions.region(REGION).https.onCall(async (data, context) => {
    const uid = loginChahiye(context);

    const rakam = Math.round(Number(data && data.amount) * 100) / 100;
    must(isFinite(rakam) && rakam > 0, 'invalid-argument', 'Rakam theek nahi hai.');

    const requestId = String((data && data.requestId) || '').trim();
    must(requestId.length >= 8 && requestId.length <= 80 && /^[A-Za-z0-9_-]+$/.test(requestId),
        'invalid-argument', 'Request ki pehchan nahi mili.');

    const tareeka = String((data && data.withdrawMethod) || 'bank').trim().slice(0, 30) || 'bank';
    const note = String((data && data.note) || '').trim().slice(0, 500);

    const payoutRef = firestore.collection('payouts').doc(requestId);
    const walletRef = firestore.collection('wallet').doc(`withdraw_${requestId}`);
    const userRef = firestore.collection('users').doc(String(uid));

    let vendorID = '';
    const kya = await firestore.runTransaction(async (t) => {
        const p = await t.get(payoutRef);
        if (p.exists) {
            return String((p.data() || {}).requestedBy || '') === uid ? 'pehle-ho-chuka' : 'id-kisi-aur-ki';
        }

        const u = await t.get(userRef);
        if (!u.exists) return 'aadmi-nahi-mila';
        const ud = u.data() || {};
        vendorID = String(ud.vendorID || '');
        if (String(ud.role || '') !== 'vendor' || !vendorID) return 'dukaan-nahi';

        const v = await t.get(firestore.collection('vendors').doc(vendorID));
        if (!v.exists || String((v.data() || {}).author || '') !== uid) return 'malik-nahi';

        const abhi = Number(ud.wallet_amount || 0);
        const balance = isFinite(abhi) ? abhi : 0;
        if (balance + 0.001 < rakam) return 'paisa-kam-hai';

        t.update(userRef, { wallet_amount: balance - rakam });
        t.set(payoutRef, {
            id: requestId,
            vendorID,                 // dukaan ka id — app/panel isi se list banate hain
            requestedBy: String(uid),
            amount: rakam,
            paymentStatus: 'Pending',
            withdrawMethod: tareeka,
            note,
            adminNote: null,
            paidDate: admin.firestore.Timestamp.now(),
        });
        t.set(walletRef, {
            id: `withdraw_${requestId}`,
            user_id: String(uid),
            amount: rakam,
            isTopUp: false,
            payment_status: 'success',
            payment_method: tareeka,
            transactionUser: 'vendor',
            note: 'Withdrawal request',
            payout_request_id: requestId,
            date: admin.firestore.Timestamp.now(),
        });
        return 'ho-gaya';
    });

    const galti = {
        'id-kisi-aur-ki': ['already-exists', 'Request ki pehchan dobara bhejein.'],
        'aadmi-nahi-mila': ['not-found', 'Aapka khaata nahi mila.'],
        'dukaan-nahi': ['permission-denied', 'Ye suvidha sirf dukaan ke liye hai.'],
        'malik-nahi': ['permission-denied', 'Paisa sirf dukaan ka malik nikal sakta hai.'],
        'paisa-kam-hai': ['failed-precondition', 'Wallet mein itna paisa nahi hai.'],
    }[kya];
    if (galti) {
        console.warn(`[vwithdraw] ${uid}: ${kya}`);
        throw new functions.https.HttpsError(galti[0], galti[1]);
    }

    console.log(`[vwithdraw] ${uid} (dukaan ${vendorID}): ${rakam} ki request ${requestId} -> ${kya}`);
    return { status: kya, requestId, amount: rakam };
});

// ---------------------------------------------------------------------------
//  paisaJodo baahar bhi chahiye — `paymentGuard.js` ka pehredaar ise istemaal
//  karta hai jab payment ho jaye par order na bane. Wahan bhi wahi transaction
//  aur wahi "ek hi baar" wala niyam chalna chahiye, isliye nayi copy banane ke
//  bajay yahi wala nikaal diya.
// ---------------------------------------------------------------------------
exports.paisaJodo = paisaJodo;
