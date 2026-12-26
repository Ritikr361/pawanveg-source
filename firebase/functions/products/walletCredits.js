// ============================================================================
//  Order poora hone par grahak ko cashback aur referral ka paisa
// ----------------------------------------------------------------------------
//  PEHLE KYA THA:
//  Ye dono kaam DRIVER ke app se hote the (deliver_order_controller.dart).
//  Driver "Deliver" dabata, aur uska phone grahak ke wallet mein paisa daalta.
//
//  Teen dikkatein:
//    1. Driver ke phone ka net chala jaye, app band ho jaye, ya wo screen se
//       hat jaye - to grahak ka cashback kabhi aata hi nahi tha. Kisi ko pata
//       bhi nahi chalta.
//    2. Suraksha - paisa banane ka kaam kisi ke phone ke haath mein nahi hona
//       chahiye.
//    3. Restaurant app bhi takeaway par yahi kaam alag se karta tha - yaani
//       ek hi cheez do jagah likhi hui thi.
//
//  AB: ye Cloud Function karta hai. Order "Order Completed" hote hi apne aap
//  chalta hai - chahe order driver ne poora kiya ho, dukaan ne (takeaway), ya
//  panel se.
//
// ----------------------------------------------------------------------------
//  DO BAAR PAISA NA JAYE
//
//  Dono entry ka id TAY hai - `cashback_<orderId>` aur `referral_<orderId>`.
//  Transaction ke andar pehle dekhte hain ki wo entry pehle se hai ya nahi.
//  Function chahe 100 baar chale, paisa ek hi baar jayega.
//
//  (Wahi tarika jo refund.js mein hai - dono jagah ek jaisa rakha hai.)
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();
// Seedha modular import — emulator ka admin-proxy `admin.firestore.Timestamp` nahi deta
const { Timestamp } = require('firebase-admin/firestore');

/**
 * Ek baar paisa jodo - aur pakka karo ki dobara na jude.
 *
 * @param {string} walletDocId  tay id, jaise `cashback_ORDER123`
 * @param {string} userId       kiske wallet mein
 * @param {number} rakam        kitna
 * @param {object} extra        wallet entry ke baaki field
 * @returns {string} 'ho-gaya' | 'pehle-ho-chuka' | 'aadmi-nahi-mila'
 */
// ============================================================================
//  🔴 4 Oct 2026 — CASHBACK KI RAKAM SERVER KHUD TAY KARTA HAI
// ----------------------------------------------------------------------------
//  Pehle `order.cashback.cashbackValue` jitna seedha de diya jaata tha — aur wo
//  rakam grahak ka APP likhta hai. Badla hua app ya seedha Firestore se koi
//  `cashbackValue: 5000` likh deta to 5000 mil jaate.
//
//  Ab asli offer (`cashback/<id>`) padh kar wahi jaanch hoti hai jo app
//  karta hai (cart_controller.dart -> getCashback): offer chalu ho, tareekh ke
//  andar ho, kam se kam khareed poori ho, payment aur grahak mel khayein.
//  Phir hadd: Percent ho to subtotal ka utna %, Fixed ho to utni rakam, aur
//  `maximumDiscount` se upar kabhi nahi. Grahak ko dono mein jo KAM ho.
//  Offer mile hi nahi to 0.
// ============================================================================
function ank(v) { const n = Number(v); return isFinite(n) ? n : 0; }

/** Is grahak ko is offer ka cashback kitne ORDER par sach mein mila (ye order chhod kar) */
async function cashbackKitniBaarMila(uid, cashbackId, isOrderKo) {
    const orderIds = new Set();
    // Nayi entry (12 Dec ke baad) par cashbackId likha hota hai
    const w = await firestore.collection('wallet')
        .where('user_id', '==', uid)
        .where('cashbackId', '==', cashbackId)
        .limit(200)
        .get();
    for (const d of w.docs) {
        const oid = String((d.data() || {}).order_id || '');
        if (oid && oid !== isOrderKo) orderIds.add(oid);
    }
    // Purani entry: app ki `cashback_redeem` list + kya us order par sach mein mila
    const r = await firestore.collection('cashback_redeem')
        .where('userId', '==', uid)
        .where('cashbackId', '==', cashbackId)
        .limit(200)
        .get();
    for (const d of r.docs) {
        const oid = String((d.data() || {}).orderId || '');
        if (!oid || oid === isOrderKo || orderIds.has(oid)) continue;
        const mila = await firestore.collection('wallet').doc(`cashback_${oid}`).get();
        if (mila.exists) orderIds.add(oid);
    }
    return orderIds.size;
}

async function cashbackKiSahiRakam(order, cb) {
    const maanga = ank(cb.cashbackValue);
    if (!cb.id || !(maanga > 0)) return 0;

    const snap = await firestore.collection('cashback').doc(String(cb.id)).get();
    if (!snap.exists) return 0;
    const offer = snap.data() || {};
    if (offer.isEnabled === false) return 0;

    const kab = order.createdAt && order.createdAt.toDate ? order.createdAt.toDate().getTime() : Date.now();
    const shuru = offer.startDate && offer.startDate.toDate ? offer.startDate.toDate().getTime() : null;
    const ant = offer.endDate && offer.endDate.toDate ? offer.endDate.toDate().getTime() : null;
    if (shuru === null || ant === null || kab < shuru || kab > ant) return 0;

    // Subtotal wahi jo app ne dikhaya (order.subTotal); na ho to products se
    let subTotal = ank(order.subTotal);
    if (!(subTotal > 0)) {
        for (const p of order.products || []) {
            const daam = ank(p.discountPrice) > 0 ? ank(p.discountPrice) : ank(p.price);
            subTotal += (daam + ank(p.extras_price)) * ank(p.quantity);
        }
    }
    if (subTotal < ank(offer.minumumPurchaseAmount)) return 0;   // spelling field ki hi aisi hai

    const payment = String(order.payment_method || '');
    if (offer.allPayment !== true && !(offer.paymentMethods || []).includes(payment)) return 0;
    if (offer.allCustomer !== true && !(offer.customerIds || []).includes(String(order.authorID))) return 0;

    // 12 Dec 2026 jaanch (B7): `redeemLimit` ab server par bhi. Pehle sirf
    // app ginta tha — aur wo `cashback_redeem` ki entry order BANTE waqt
    // likhta hai, cancel hue order ki bhi. Yahan sirf wo gine jaate hain jin
    // par cashback sach mein DIYA gaya (`wallet/cashback_<orderId>` hai),
    // yaani poore hue order. App jaisa hi: limit 0/khaali = offer laagu nahi.
    const limit = Math.floor(ank(offer.redeemLimit));
    if (!(limit > 0)) return 0;
    const pehleMile = await cashbackKitniBaarMila(String(order.authorID), String(cb.id), String(order.id || ''));
    if (pehleMile >= limit) {
        console.error(`[credits] 🔴 order ${order.id}: grahak ${order.authorID} ko offer ${cb.id} ` +
            `${pehleMile} baar mil chuka (hadd ${limit}) — cashback nahi`);
        return 0;
    }

    let hadd = 0;
    if (offer.cashbackType === 'Percent') hadd = (ank(offer.cashbackAmount) / 100) * subTotal;
    else if (offer.cashbackType === 'Fixed') hadd = ank(offer.cashbackAmount);
    if (offer.maximumDiscount != null && ank(offer.maximumDiscount) >= 0) {
        hadd = Math.min(hadd, ank(offer.maximumDiscount));
    }

    return Math.round(Math.max(0, Math.min(maanga, hadd)) * 100) / 100;
}

async function ekBaarPaisaJodo(walletDocId, userId, rakam, extra) {
    const walletRef = firestore.collection('wallet').doc(walletDocId);
    const userRef = firestore.collection('users').doc(String(userId));

    return await firestore.runTransaction(async (t) => {
        // Pehle saara padhna, phir likhna - Firestore ka niyam
        const walletSnap = await t.get(walletRef);
        if (walletSnap.exists) return 'pehle-ho-chuka';

        const userSnap = await t.get(userRef);
        if (!userSnap.exists) return 'aadmi-nahi-mila';

        const abhi = Number((userSnap.data() || {}).wallet_amount || 0);
        t.update(userRef, { wallet_amount: (isFinite(abhi) ? abhi : 0) + rakam });

        t.set(walletRef, Object.assign({
            id: walletDocId,
            user_id: String(userId),
            amount: rakam,
            isTopUp: true,
            payment_status: 'success',
            transactionUser: 'user',
            date: Timestamp.now(),
        }, extra));

        return 'ho-gaya';
    });
}

exports.onOrderCompleted = functions
    .region('asia-south1')
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        // 🔴 THOK-KAAM KA TAALA — dekho earnings.js
        if (process.env.THOK_BAND === '1') {
            // Chup mat raho. 27 Aug 2026 ko ye taala live par chadha reh gaya
            // tha aur 5 din tak 21 dukaano ki kamai, cashback aur saare order
            // notification band rahe — bina kisi nishaan ke. Ab har baar log
            // mein cheekhta hai, taaki dobara chhupa na rahe.
            console.error(`[THOK_BAND] 🔴 TAALA ABHI LAGA HUA HAI — cashback aur referral band hai. .env mein THOK_BAND=0 karke deploy karo.`);
            return null;
        }

        const orderId = context.params.orderID;

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;
        const before = change.before.exists ? change.before.data() : null;

        if (after.status !== 'Order Completed') return null;
        // Status sach mein badla ho tabhi - warna har chhote update par chalega
        if (before && before.status === after.status) return null;

        const customerId = after.authorID;
        if (!customerId) {
            console.error(`[credits] order ${orderId}: authorID hai hi nahi`);
            return null;
        }

        // ================= 1) CASHBACK =================
        try {
            const cb = after.cashback || {};
            const cbRakam = await cashbackKiSahiRakam(Object.assign({ id: orderId }, after), cb);
            if (ank(cb.cashbackValue) > 0 && cbRakam !== ank(cb.cashbackValue)) {
                console.error(`[credits] 🔴 order ${orderId}: app ne cashback ${cb.cashbackValue} likha, ` +
                    `offer ${cb.id} ke hisaab se ${cbRakam} banta hai — ${cbRakam} hi diya`);
            }
            if (cb.id && cbRakam > 0) {
                const kya = await ekBaarPaisaJodo(
                    `cashback_${orderId}`, customerId, cbRakam,
                    {
                        order_id: orderId,
                        cashbackId: String(cb.id),
                        payment_method: 'Cashback Amount',
                        note: 'Cashback Amount',
                    }
                );
                console.log(`[credits] order ${orderId}: cashback ${cbRakam} -> ${kya}`);
            }
        } catch (e) {
            console.error(`[credits] order ${orderId}: cashback fail - ${e.message}`);
        }

        // ================= 2) REFERRAL =================
        // Sirf grahak ke PEHLE order par. Wahi niyam jo app mein tha:
        // is grahak ke kul order gin kar dekho, ek hi ho to pehla hai.
        //
        // Dukaan ka banaya order (dukaanOrder.js) grahak ne khud nahi diya —
        // us par referral nahi, warna dukaan naye number daal kar paisa dila sakti.
        if (after.dukaanNeBanaya === true) return null;
        try {
            const kulOrder = await firestore.collection('restaurant_orders')
                .where('authorID', '==', customerId).limit(2).get();

            if (kulOrder.size !== 1) return null;   // pehla order nahi hai

            const refSnap = await firestore.collection('referral').doc(String(customerId)).get();
            if (!refSnap.exists) return null;

            const referralBy = (refSnap.data() || {}).referralBy;
            if (!referralBy || String(referralBy).trim() === '') return null;

            // 4 Oct 2026: khud ko referral nahi, aur bulane wala asli grahak ho
            // (uska apna referral record ho — signup par sabka banta hai).
            if (String(referralBy) === String(customerId)) {
                console.error(`[credits] 🔴 order ${orderId}: grahak ne khud ko referralBy likha — referral nahi diya`);
                return null;
            }
            const bulaneWala = await firestore.collection('referral').doc(String(referralBy)).get();
            if (!bulaneWala.exists) {
                console.error(`[credits] 🔴 order ${orderId}: referralBy ${referralBy} ka referral record nahi — referral nahi diya`);
                return null;
            }

            const setSnap = await firestore.collection('settings').doc('referral_amount').get();
            const refRakam = Number((setSnap.data() || {}).referralAmount);
            if (!isFinite(refRakam) || refRakam <= 0) {
                console.log(`[credits] order ${orderId}: referral ki rakam 0 hai, kuch nahi diya`);
                return null;
            }

            const kya = await ekBaarPaisaJodo(
                `referral_${orderId}`, referralBy, refRakam,
                {
                    order_id: orderId,
                    payment_method: 'Referral Amount',
                    note: `Aapke bulaye grahak ne apna pehla order poora kiya (#${orderId})`,
                }
            );
            console.log(`[credits] order ${orderId}: referral ${refRakam} -> ${referralBy} -> ${kya}`);
        } catch (e) {
            console.error(`[credits] order ${orderId}: referral fail - ${e.message}`);
        }

        return null;
    });

// ---------------------------------------------------------------------------
//  `autoResolve.js` (shikayat ka faisla) bhi yahi raasta istemaal karta hai.
//
//  Jaan-boojh kar wahi function — dobara likhne ka matlab hota do jagah do
//  hisaab, aur paise ke kaam mein wo sabse bada khatra hai. Wahan id
//  `shikayat_<orderId>` hoti hai, isliye ek order par ek hi baar paisa
//  ja sakta hai.
//
//  Deploy par iska koi asar nahi — `index.js` sirf function export karta hai.
// ---------------------------------------------------------------------------
exports.ekBaarPaisaJodo = ekBaarPaisaJodo;
exports._jaanch = { cashbackKiSahiRakam, cashbackKitniBaarMila };
