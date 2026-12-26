// ============================================================================
//  Order reject/cancel hone par grahak ka paisa wapas
// ----------------------------------------------------------------------------
//  PEHLE KYA THA:
//  Refund dukaan ke APP se hota tha - app khud `wallet` mein entry daalta aur
//  grahak ke `users` document par `wallet_amount` badal deta tha.
//
//  Do wajah se ye galat tha:
//    1. Suraksha - agar app paise ka hisaab likh sakta hai, to koi bhi apna
//       wallet jitna marzi bada kar sakta hai. Isi wajah se Firestore ke niyam
//       ab `wallet` aur doosre ka `users` likhna rokte hain. Yaani app se
//       refund ab hota hi nahi tha - dukaan reject karti, grahak ka paisa
//       kahin nahi jaata, aur kisi ko error tak nahi dikhta.
//    2. Bharosa - app beech mein band ho jaye, net chala jaye, ya dukaan wala
//       screen se hat jaye to aadha kaam hokar ruk jaata tha.
//
//  AB: ye Cloud Function karta hai. Ye Firestore par nazar rakhta hai aur
//  order "Order Rejected" ya "Order Cancelled" hote hi apne aap chalta hai -
//  chahe app us waqt band ho, phone switch off ho, ya order panel se cancel
//  hua ho.
//
// ----------------------------------------------------------------------------
//  KITNA PAISA WAPAS? -> `order.totalAmount`
//
//  Yahi wo rakam hai jo grahak ko checkout par DIKHI thi aur jo usne di.
//  Ye order banate waqt usi par jama kar di jaati hai (cart_controller.dart).
//
//  App ka purana code ye rakam poore hisaab se DOBARA banata tha - subtotal,
//  har tarah ka tax, discount, delivery, tip, platform fee. Wahi lamba hisaab
//  yahan JS mein dobara likhna sabse bada khatra hota: do jagah do hisaab, aur
//  kabhi bhi ek doosre se alag ho jaate. Jo liya wahi wapas - isse saaf aur
//  sahi kuch nahi.
//
// ----------------------------------------------------------------------------
//  DUKAAN KA WALLET JAAN-BOOJH KAR NAHI CHHEDTE
//
//  Purana app cancel par dukaan ka wallet GHATA deta tha. Par dukaan ko us
//  order ka paisa MILA HI NAHI HOTA - `restaurantVendorWalletSet()` sirf
//  "Order Completed" par chalta hai. Yaani wo purana code dukaan ka wallet
//  bina wajah minus mein le jaata tha.
//
//  (Us purane code mein ek aur galti thi: wo `getCurrentUid()` - yaani jo
//   abhi login hai - ka wallet ghatata tha. Employee login ho to uska wallet
//   ghat jaata, dukaan ka nahi.)
//
// ----------------------------------------------------------------------------
//  DO BAAR REFUND NA HO - ISKA POORA INTEZAAM
//
//  Cloud Function ek hi badlaav par ek se zyada baar chal sakta hai (Google
//  khud dobara koshish karta hai). Paise ke kaam mein ye sabse khatarnaak
//  cheez hai.
//
//  Isliye wallet entry ka id TAY hai: `refund_<orderId>`. Transaction ke andar
//  pehle dekhte hain ki wo entry pehle se hai ya nahi. Hai to kuch nahi karte.
//  Ek order ka refund ek hi baar ho sakta hai - chahe function 100 baar chale.
//
//  ORDER par kuch nahi likhte (jaise `refundDone`) - jaan-boojh kar. Order par
//  likhte hi baaki saare function (dispatch, notification) dobara jag jaate,
//  aur ek chhoti si galti se aapas mein loop ban sakta hai.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();
// Seedha modular import — emulator ka admin-proxy `admin.firestore.Timestamp` nahi deta
const { Timestamp } = require('firebase-admin/firestore');

/** In haalat mein paisa wapas jaata hai */
const REFUND_WALE_STATUS = ['Order Rejected', 'Order Cancelled'];

// ============================================================================
//  🔴 4 Oct 2026 — PAISA SACH MEIN AAYA THA? (refund se pehle saboot)
// ----------------------------------------------------------------------------
//  Pehle yahan sirf `payment_method` aur `totalAmount` dekhe jaate the — dono
//  order par APP likhta hai. Do raaste khule the:
//
//   1. Wallet order: grahak ne "Wallet" chuna, order bana, par wallet se paisa
//      katna FAIL hua (balance kam / net gaya). App khud order cancel kar
//      deta hai (cart_controller.dart) — aur yahan bina kate paise ka POORA
//      refund chala jaata tha. Muft ka paisa, normal app se hi.
//   2. Koi bhi "razorpay" likh kar bina payment order bana de, phir cancel
//      kare — `totalAmount` jitna wallet mein.
//
//  Ab refund tabhi jab paise ka SABOOT mile, aur rakam saboot se zyada nahi:
//     wallet   -> `wallet/spend_<orderId>` (walletSpendForOrder ki entry)
//     razorpay -> usi grahak ki `razorpay_intents` parchi, usi rakam ki,
//                 order ke aas-paas ki, jiska paisa sach mein aaya ho
//                 (shak ho to Razorpay se khud poochte hain)
//     UPI QR   -> `door_payments` mein us order ka `paid` record
//  Saboot na mile to refund NAHI — log mein cheekh kar haath se dekhne ko.
//  Asli grahak ka paisa phir bhi nahi dubta: Razorpay ka bina-order paisa
//  `paymentSweeper` pakad leta hai.
// ============================================================================
const PARCHI_PEECHE_MS = 3 * 60 * 60 * 1000;   // order se 3 ghante pehle tak ki parchi
const PARCHI_AAGE_MS = 15 * 60 * 1000;         // ghadi ka farak

async function paiseKaSaboot(orderId, order, rakam) {
    const tareeka = String(order.payment_method || '').toLowerCase();

    if (tareeka === 'wallet') {
        const s = await firestore.collection('wallet').doc(`spend_${orderId}`).get();
        if (!s.exists) return { ok: false, kyun: 'wallet se paisa kata hi nahi tha (spend_ entry nahi)' };
        const kata = Math.abs(Number((s.data() || {}).amount || 0));
        if (!(kata > 0)) return { ok: false, kyun: 'spend_ entry mein rakam nahi' };
        return { ok: true, rakam: Math.min(rakam, kata), saboot: `spend_${orderId}` };
    }

    if (/razor/.test(tareeka)) {
        const banaMs = order.createdAt && order.createdAt.toDate ? order.createdAt.toDate().getTime() : 0;

        // 11 Oct 2026 audit: dukaan ne item hataya ho (`orderItemRemoval.js`)
        // to `totalAmount` ghat chuka hai aur farak `itemhatao_` se pehle hi
        // wapas ja chuka hai — par Razorpay ki parchi PURANI (poori) rakam ki
        // hai. Sirf `totalAmount` se milaate to parchi kabhi nahi milti aur
        // bacha hua paisa chup-chaap atak jaata.
        // (12 Dec: order par `hataayeGayeItem` dukaan ka set() mita deta hai —
        //  isliye `itemhatao_` entry seedha dekhte hain.)
        let pehleWapas = 0;
        const h = await firestore.collection('wallet').doc(`itemhatao_${orderId}`).get();
        if (h.exists) pehleWapas = Math.abs(Number((h.data() || {}).amount || 0)) || 0;

        const bekaarNatija = ['paisa-aaya-hi-nahi', 'wallet-topup-tha', 'wallet-mein-daala', 'uid-nahi-tha', 'gift-card-tha'];

        // Payment sach mein aaya? Kitna? (paise mein)
        const capturedPaise = async (p) => {
            if (p.status === 'paisa-aaya' && Number(p.payeGaye) > 0) return Number(p.payeGaye);
            // Webhook/sweeper ne Razorpay se pakka karke 'paisa-aaya' lagaya —
            // Razorpay order ki poori rakam hi capture hoti hai (parchi.paise
            // server ne khud likhi thi, app ne nahi)
            if (p.status === 'paisa-aaya' && Number(p.paise) > 0) return Number(p.paise);
            try {
                const { _jaanch } = require('./paymentGuard');
                const pay = await _jaanch.capturedPaymentDhoondo(p.razorpayOrderId);
                return pay ? Number(pay.amount) || 0 : 0;
            } catch (e) {
                console.error(`[refund] order ${orderId}: Razorpay se nahi pooch paye - ${e.message}`);
                throw e;   // Google dobara chalayega — refund atkega nahi
            }
        };

        // ====================================================================
        //  🔴 12 Dec 2026 jaanch (A4): PEHLE PAKKI ID
        // --------------------------------------------------------------------
        //  Order bante hi `orderPaisa.js` uski parchi (razorpay_intents) is
        //  order se jod deta hai — naya app order par `razorpay_order_id` +
        //  `razorpay_payment_id` + signature likhta hai, purane app ke liye
        //  andaze se. Juda hua ho to wahi parchi, aur kisi doosre order ka
        //  payment yahan kabhi nahi aa sakta.
        //  Rakam: jo order par hai, par CAPTURE se zyada kabhi nahi.
        // ====================================================================
        let copy = null;
        try {
            copy = await require('./orderPaisa').copyPadho(orderId);
        } catch (e) {
            console.error(`[refund] order ${orderId}: order_paisa nahi padh paye - ${e.message}`);
            throw e;
        }
        const judiParchi = copy && copy.razorpay && ['jud-gaya', 'pehle-se-isi-ki'].includes(copy.razorpay.judi)
            ? String(copy.razorpay.razorpayOrderId) : null;

        if (judiParchi) {
            const ps = await firestore.collection('razorpay_intents').doc(judiParchi).get();
            const p = ps.exists ? (ps.data() || {}) : null;
            if (!p) return { ok: false, kyun: `judi parchi ${judiParchi} gayab hai` };
            if (p.orderId && p.orderId !== orderId) return { ok: false, kyun: `parchi ${judiParchi} order ${p.orderId} ki hai` };
            if (bekaarNatija.includes(p.natija)) return { ok: false, kyun: `parchi ka paisa pehle hi ${p.natija}` };
            const paise = await capturedPaise(p);
            if (!(paise > 0)) return { ok: false, kyun: `parchi ${judiParchi} ka paisa aaya hi nahi` };
            const bacha = paise / 100 - pehleWapas;
            const wapas = Math.round(Math.min(rakam, bacha) * 100) / 100;
            if (!(wapas > 0)) return { ok: false, kyun: `capture ₹${paise / 100} mein se kuch nahi bacha (pehle ₹${pehleWapas} wapas)` };
            return { ok: true, rakam: wapas, saboot: 'razorpay', razorpayOrderId: judiParchi, parchiJodo: true };
        }

        // ---- Purana order / bina copy: andaza, par parchi PAKKI karni hogi ----
        if (!banaMs) return { ok: false, kyun: 'order par createdAt nahi' };

        const q = await firestore.collection('razorpay_intents')
            .where('uid', '==', String(order.authorID))
            .limit(50)
            .get();

        const umeedwar = q.docs.map(d => d.data() || {}).filter(p => {
            const t = p.createdAt && p.createdAt.toDate ? p.createdAt.toDate().getTime() : 0;
            if (!t || t < banaMs - PARCHI_PEECHE_MS || t > banaMs + PARCHI_AAGE_MS) return false;
            if (Math.abs(Number(p.paise || 0) / 100 - (rakam + pehleWapas)) > 1) return false;
            if (bekaarNatija.includes(p.natija)) return false;
            if (p.kaam === 'topup' || p.kaam === 'giftcard') return false;
            if (p.orderId && p.orderId !== orderId) return false;   // kisi aur order ki
            return true;
        });

        for (const p of umeedwar) {
            // Yahi parchi pehle kisi aur order ke refund mein to nahi gayi?
            const pehle = await firestore.collection('wallet')
                .where('razorpayOrderId', '==', String(p.razorpayOrderId)).limit(2).get();
            if (pehle.docs.some(d => d.id !== `refund_${orderId}`)) continue;

            const paise = await capturedPaise(p);
            if (paise > 0) {
                const wapas = Math.round(Math.min(rakam, paise / 100 - pehleWapas) * 100) / 100;
                if (!(wapas > 0)) continue;
                // parchiJodo: refund ke transaction mein parchi is order se
                // judegi — kisi aur order se judi mili to refund nahi (A4)
                return { ok: true, rakam: wapas, saboot: 'razorpay-andaza', razorpayOrderId: String(p.razorpayOrderId), parchiJodo: true };
            }
        }
        return { ok: false, kyun: 'is order ka koi paid Razorpay payment nahi mila' };
    }

    if (tareeka === 'upi qr' || order.doorQrPaid === true) {
        const q = await firestore.collection('door_payments').where('orderId', '==', orderId).limit(5).get();
        const paid = q.docs.map(d => d.data() || {}).find(d => d.status === 'paid');
        if (!paid) return { ok: false, kyun: 'door_payments mein paid record nahi' };
        return { ok: true, rakam, saboot: 'door_qr' };
    }

    return { ok: false, kyun: `payment_method "${order.payment_method}" ka saboot jaanchne ka tarika nahi` };
}

exports.refundOnOrderCancel = functions
    .region('asia-south1')
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        const orderId = context.params.orderID;

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;
        const before = change.before.exists ? change.before.data() : null;

        // Sirf tab jab status IN dono mein se kisi par pahuncha ho
        if (!REFUND_WALE_STATUS.includes(after.status)) return null;

        // Status sach mein badla ho, tabhi. Warna order par har chhote
        // update par ye dobara chalega.
        if (before && before.status === after.status) return null;

        // 11 Oct 2026 audit: order POORA ho chuka tha (khana grahak tak gaya,
        // dukaan/driver ka hisaab ho chuka) aur baad mein panel se cancel
        // hua. Pehle yahan seedha poora refund chala jaata — kamai ke UPAR.
        // Ye faisla (grahak ko wapas mile ya nahi) niyam ka hai, code ka nahi
        // — isliye apne aap paisa nahi, sirf cheekh.
        if (before && before.status === 'Order Completed') {
            console.error(`[refund] 🔴 order ${orderId}: COMPLETED order ${after.status} hua — ` +
                `apne aap refund NAHI kiya. Haath se dekho.`);
            return null;
        }

        // COD mein paisa liya hi nahi gaya - wapas kya karna
        const paymentMethod = String(after.payment_method || '').toLowerCase();
        if (paymentMethod === '' || paymentMethod === 'cod') {
            console.log(`[refund] order ${orderId}: COD hai, refund ki zaroorat nahi`);
            return null;
        }

        // Rakam order par jama hai. Na ho to ANDAZA NAHI lagate - galat rakam
        // wapas karna refund na karne se bhi bura hai. Log mein likh kar chhod
        // dete hain taaki haath se dekha ja sake.
        const amount = Number(after.totalAmount);
        if (!isFinite(amount) || amount <= 0) {
            console.error(
                `[refund] order ${orderId}: totalAmount theek nahi (${after.totalAmount}) - ` +
                `refund NAHI kiya. Ise haath se dekhna padega.`
            );
            return null;
        }

        const customerId = after.authorID;
        if (!customerId) {
            console.error(`[refund] order ${orderId}: authorID hai hi nahi - refund NAHI kiya`);
            return null;
        }

        // Pehle se ho chuka ho to saboot dhoondhne ki zaroorat hi nahi
        // (transaction ke andar bhi dobara dekha jaata hai).
        const pehleSe = await firestore.collection('wallet').doc(`refund_${orderId}`).get();
        if (pehleSe.exists) {
            console.log(`[refund] order ${orderId}: pehle hi ho chuka hai, dobara nahi kiya`);
            return null;
        }

        // 11 Oct 2026 audit (P5): panel (apna aur admin.pawanveg.in dono) ka
        // `getRefund()` prepaid cancel par grahak ke wallet mein KHUD paisa
        // daal deta hai ("Order amount refunded"), aur wo ye kaam status
        // badalne se PEHLE karta hai. Yahan dobara daalte to grahak ko do baar
        // milta (live: `5c356f6b`, 30 Aug, ₹310.6 do baar). Panel wali entry
        // pehle se ho to yahan kuch nahi — sirf cheekh.
        try {
            const panelSe = await firestore.collection('wallet')
                .where('order_id', '==', orderId).limit(20).get();
            const panelKaRefund = panelSe.docs.find(d => {
                const w = d.data() || {};
                return d.id !== `refund_${orderId}` && w.isTopUp === true &&
                    w.note === 'Order amount refunded';
            });
            if (panelKaRefund) {
                console.error(`[refund] 🔴 order ${orderId}: panel pehle hi refund kar chuka ` +
                    `(wallet/${panelKaRefund.id}, ₹${(panelKaRefund.data() || {}).amount}) — ` +
                    `dobara NAHI kiya. Panel ka refund hatana baaki hai.`);
                return null;
            }
        } catch (e) {
            // Padh hi na paye to aage mat badho — dohra refund atke hue refund se bura hai
            console.error(`[refund] order ${orderId}: panel ka refund nahi dekh paye - ${e.message}`);
            throw e;
        }

        const saboot = await paiseKaSaboot(orderId, after, amount);
        if (!saboot.ok) {
            console.error(`[refund] 🔴 order ${orderId}: refund NAHI kiya — ${saboot.kyun} ` +
                `(payment_method ${after.payment_method}, totalAmount ${after.totalAmount}). Haath se dekho.`);
            return null;
        }
        const wapasRakam = saboot.rakam;

        const walletRef = firestore.collection('wallet').doc(`refund_${orderId}`);
        const userRef = firestore.collection('users').doc(String(customerId));

        try {
            const parchiRef = saboot.parchiJodo && saboot.razorpayOrderId
                ? firestore.collection('razorpay_intents').doc(String(saboot.razorpayOrderId)) : null;

            const kyaHua = await firestore.runTransaction(async (t) => {
                // ---- pehle saara padhna, phir likhna (Firestore ka niyam) ----
                const walletSnap = await t.get(walletRef);
                if (walletSnap.exists) {
                    return 'pehle-ho-chuka';
                }

                // 12 Dec 2026 (A4): parchi ko isi transaction mein is order
                // se jodo. Beech mein kisi aur order ne jod li ho to refund
                // nahi — ek payment, ek order, ek refund.
                let parchi = null;
                if (parchiRef) {
                    const ps = await t.get(parchiRef);
                    parchi = ps.exists ? (ps.data() || {}) : null;
                    if (!parchi) return 'parchi-gayab';
                    if (parchi.orderId && parchi.orderId !== orderId) return 'parchi-kisi-aur-order-ki';
                    if (String(parchi.uid || '') !== String(customerId)) return 'parchi-kisi-aur-ki';
                }

                const userSnap = await t.get(userRef);
                if (!userSnap.exists) {
                    return 'grahak-nahi-mila';
                }

                if (parchiRef && !parchi.orderId) {
                    t.update(parchiRef, { orderId, orderJudaAt: Timestamp.now(), orderJudaKaise: 'refund' });
                }

                const abhiKitna = Number((userSnap.data() || {}).wallet_amount || 0);
                const naya = (isFinite(abhiKitna) ? abhiKitna : 0) + wapasRakam;

                t.update(userRef, { wallet_amount: naya });

                t.set(walletRef, {
                    id: `refund_${orderId}`,
                    user_id: String(customerId),
                    order_id: orderId,
                    amount: wapasRakam,
                    saboot: saboot.saboot,
                    razorpayOrderId: saboot.razorpayOrderId || null,
                    isTopUp: true,
                    payment_method: 'Wallet',
                    payment_status: 'success',
                    transactionUser: 'user',
                    note: after.status === 'Order Rejected'
                        ? 'Dukaan ne order reject kiya - paisa wapas'
                        : 'Order cancel hua - paisa wapas',
                    date: Timestamp.now(),
                });

                return 'ho-gaya';
            });

            if (kyaHua === 'pehle-ho-chuka') {
                console.log(`[refund] order ${orderId}: pehle hi ho chuka hai, dobara nahi kiya`);
            } else if (String(kyaHua).startsWith('parchi')) {
                console.error(`[refund] 🔴 order ${orderId}: refund NAHI kiya — ${kyaHua} (${saboot.razorpayOrderId}). Haath se dekho.`);
            } else if (kyaHua === 'grahak-nahi-mila') {
                console.error(`[refund] order ${orderId}: grahak ${customerId} ka record nahi mila - refund NAHI hua`);
            } else {
                console.log(`[refund] order ${orderId}: ${wapasRakam} grahak ${customerId} ke wallet mein daal diye`);
            }
        } catch (e) {
            // Yahan fail hone ka matlab hai grahak ka paisa atka hua hai.
            // Isliye error log karte hain (Google apne aap dobara koshish
            // karega, aur upar wali jaanch dohra refund nahi hone degi).
            console.error(`[refund] order ${orderId}: refund FAIL - ${e.message}`);
            throw e;
        }

        return null;
    });
