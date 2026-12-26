// ============================================================================
//  ORDER CANCEL PAR PAISE KA FAISLA — 2 Sep 2026
// ----------------------------------------------------------------------------
//  SACHIN NE KYA KAHA (2 Sep 2026)
//
//  "Grahak ne ₹100 ka order kiya. Dukaan ne khana bana diya. Parcel delivery
//   ke liye nikal bhi gaya. Par grahak ne parcel liya hi nahi, aur order
//   cancel ho gaya. Abhi wo nuksaan DUKAAN ke wallet se minus ho jaata hai —
//   jabki usme dukaan ki koi galti nahi. Aisa nuksaan Pawanveg / admin
//   bharega."
//
//  Faisla (Sachin, 2 Sep 2026):
//    - Dukaan ko **wahi kamai** mile jo order poora hone par milti (commission
//      ghata kar) — na kam, na zyada.
//    - Driver ko **poora delivery charge** mile — trip usne kar li thi.
//    - Nuksaan Pawanveg ka. Uska hisaab `order_losses` mein likha jaata hai.
//
// ----------------------------------------------------------------------------
//  PEHLE KYA HO RAHA THA (do alag galtiyan)
//
//  1. DUKAAN KO PAISA MILTA HI NAHI THA.
//     Kamai sirf "Order Completed" par jaati hai (`earnings.js`). Cancel par
//     dukaan ko kuch nahi milta tha — chahe khana ban chuka ho.
//
//  2. UPAR SE DUKAAN KA WALLET KAT JAATA THA.
//     Admin Panel ka `getRefund()` cancel par dukaan ke wallet se
//     (khane ka daam + tax) GHATA deta tha, aur `wallet` mein do entry
//     banata tha:
//         "Order amount refunded to customer"
//         "Order tax refunded to customer"
//
//     Ye seedha minus tha — jo paisa mila hi nahi, wahi kaat liya.
//     Live par 2 Sep 2026 tak: **589 entries, Rs 1,03,054** dukaano se kate.
//     Aakhri katauti usi din subah 8:55 par hui thi.
//
//     Yahi galti dukaan ke APP se aur `refund.js` se pehle hi hataayi ja chuki
//     thi — sirf panel mein reh gayi thi. Ab panel se bhi hata di gayi hai.
//
// ----------------------------------------------------------------------------
//  IS FILE MEIN DO FUNCTION HAIN
//
//  1. `settlementOnOrderCancel`
//        Order cancel hote hi dukaan aur driver ko paisa deta hai, aur
//        Pawanveg ka nuksaan `order_losses` mein likhta hai.
//
//  2. `galatKatautiWapas`
//        Purani galti ka pehredaar. Kisi bhi panel se (Sachin ka local ho ya
//        developer ka `admin.pawanveg.in`) dukaan ke wallet se wo galat
//        katauti hui, to turant wapas kar deta hai.
//
//        Sirf panel theek karna kaafi nahi tha: developer ka panel bhi usi
//        LIVE Firestore par chalta hai aur uska code hamare haath mein nahi
//        hai. Ye trigger us raste ko bhi band kar deta hai.
//
// ----------------------------------------------------------------------------
//  KHANA BAN CHUKA THA YA NAHI — YE KAISE PATA CHALTA HAI
//
//  Order par koi "khana ban gaya" wala nishaan nahi hota. Sabse bharosemand
//  nishaan **`driverID`** hai:
//
//      Dispatch (`delivery.js`) chalta hi tab hai jab status "Order Accepted"
//      ho — yaani dukaan order le chuki ho. `driverID` tabhi lagta hai jab
//      koi driver us order ko accept kar le. Matlab `driverID` hai = dukaan
//      order le chuki thi aur khana ban raha tha / ban chuka tha.
//
//  Live data (400 cancelled order ka namoona): 32 mein driver assign tha,
//  368 pehle hi cancel ho gaye the. Yaani ye rasta un 8% par hi chalega —
//  jo bilkul wahi haalat hai jo Sachin ne batayi.
//
//  Admin chahe to order par `cancelFoodMade: true` likh kar khud bhi bata
//  sakta hai (jaise dukaan ne khana bana liya par driver aaya hi nahi).
//
// ----------------------------------------------------------------------------
//  GALTI KISKI — `cancelFault`
//
//  Order par `cancelFault` likha ho to wahi maana jaata hai:
//      'restaurant' / 'dukaan'  -> dukaan ki galti, use paisa NAHI milta
//      baaki kuch bhi (ya khaali) -> dukaan ki galti nahi, paisa milta hai
//
//  Khaali chhodne par paisa mil jaata hai — ye jaan-boojh kar hai. Shak ki
//  haalat mein dukaan ko paisa DE dena behtar hai: usne khana to bana hi
//  diya tha. (Wahi soch jo `earnings.js` mein commission ke liye hai —
//  shak ho to commission NA lo.)
//
// ----------------------------------------------------------------------------
//  DO BAAR PAISA NA JAYE
//
//  Har entry ka id pehle se tay hai:
//      dukaan ka order ka paisa  -> vendor_order_<orderId>   (earnings.js wahi)
//      dukaan ka tax             -> vendor_tax_<orderId>     (earnings.js wahi)
//      driver                    -> driver_cancel_<orderId>
//      galat katauti wapas       -> undo_<walletId>
//
//  🔴 Dukaan ke liye JAAN-BOOJH KAR `earnings.js` ka wahi `dukaanKiKamai()`
//     bulaya jaata hai — nayi nakal nahi likhi. Isse do fayde:
//       1. Hisaab hoo-ba-hoo wahi hai jo order poore hone par hota.
//       2. Entry ka id bhi wahi hai. Isliye ek order par ya cancel wala paisa
//          jayega ya complete wala — DONO kabhi nahi.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const earnings = require('./earnings');

const REGION = 'asia-south1';

/** In status par ye hisaab chalta hai */
const CANCEL_STATUS = 'Order Cancelled';

/**
 * Panel ki galat katauti ke note. In notes wali entry ka matlab hai ki dukaan
 * ke wallet se wo paisa kaata gaya jo use kabhi mila hi nahi tha.
 *
 * ⚠️ Yahan sirf wahi note daalna jo PANEL cancel par banata hai. Koi asli
 *    katauti (jaise payout hone par wallet zero karna) galti se yahan aa gaya
 *    to wo bhi wapas ho jayega — aur paisa do baar bahar chala jayega.
 */
const PANEL_KI_GALAT_KATAUTI = [
    'Order amount refunded to customer',
    'Order tax refunded to customer',
];

// ============================================================================
//  DRIVER KA PAISA — CANCEL WALA
// ----------------------------------------------------------------------------
//  `earnings.js` ka `driverKiKamai()` yahan seedha nahi chalta, aur wajah
//  bahut zaroori hai:
//
//      Wo COD order par driver ke wallet se GRAHAK KA POORA TOTAL ghata deta
//      hai — kyunki aam haalat mein grahak ka cash driver ke haath mein aa
//      chuka hota hai, aur wo cash company ka hai.
//
//  Par yahan grahak ne parcel liya hi nahi. Yaani **cash aaya hi nahi.**
//  Wahan wala hisaab chala dete to driver ke wallet se poora ₹100 ghat jaata
//  — us paise ka jo uske paas kabhi tha hi nahi. Ulta nuksaan driver par aa
//  jaata.
//
//  Isliye yahan sirf uski KAMAI wali line chalti hai, cash wali nahi.
//  Type ka hisaab aur tax dono `earnings.js` ke hi helper se aate hain —
//  taaki do jagah do hisaab na ho jayein.
//
//  Tip ka niyam: COD par tip bhi grahak ne di hi nahi (cash aaya hi nahi),
//  isliye COD par tip nahi milti. Prepaid par paisa pehle hi aa chuka hai,
//  wahan tip milti hai.
// ============================================================================
async function driverKaCancelPaisa(orderId, order) {
    const driverId = order.driverID;
    if (!driverId) return 'driver-nahi';

    const ank = earnings.ank;

    const deliveryCharge = ank(order.deliveryCharge);
    const tip = ank(order.tip_amount);

    // COD tha par darwaze par QR se de diya -> wo online hai (doorQr.js)
    const cod = String(order.payment_method || '').toLowerCase() === 'cod'
        && order.doorQrPaid !== true;

    const { type, perParcelRate } = await earnings.driverKaType(driverId);

    let kamai;
    if (type === 'affiliate') {
        kamai = earnings.affiliateKaHissa(deliveryCharge) + (cod ? 0 : tip);   // tax PawanVeg ka (25 Oct)
    } else if (type === 'perParcel') {
        // Rate order se, doori se, cancel se — kisi se matlab nahi rakhta
        kamai = perParcelRate;
        if (perParcelRate <= 0) {
            console.error(`[cancel] order ${orderId}: driver ${driverId} perParcel hai par ` +
                `uska perParcelRate 0 hai — panel mein rate daalna baaki hai`);
        }
    } else {
        kamai = 0;   // salary — order par koi kamai nahi
    }

    if (kamai === 0) return `kuch-nahi-banta (${type})`;

    return await earnings.ekBaarKamaiDo({
        userId: driverId,
        badlav: kamai,
        entries: [
            {
                id: `driver_cancel_${orderId}`,
                data: {
                    order_id: orderId,
                    amount: kamai,
                    isTopUp: true,
                    payment_method: cod ? 'COD' : (order.payment_method || 'online'),
                    transactionUser: 'driver',
                    driverEarningType: type,
                    note: 'Cancelled order — delivery paid to you',
                },
            },
        ],
    });
}

/** Wallet ki ek entry ka amount padho (na ho to 0) */
async function entryKiRakam(id) {
    try {
        const d = await firestore.collection('wallet').doc(id).get();
        return d.exists ? earnings.ank((d.data() || {}).amount) : 0;
    } catch (e) {
        console.error(`[cancel] wallet/${id} nahi padh paye - ${e.message}`);
        return 0;
    }
}

// ============================================================================
//  TRIGGER 1 — order "Order Cancelled" hote hi
// ============================================================================
exports.settlementOnOrderCancel = functions
    .region(REGION)
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        // Wahi taala jo earnings.js par hai — thok-kaam ke waqt paisa band
        if (process.env.THOK_BAND === '1') {
            console.error('[THOK_BAND] 🔴 TAALA LAGA HUA HAI — cancel wala hisaab bhi band hai. ' +
                '.env mein THOK_BAND=0 karke deploy karo.');
            return null;
        }

        const orderId = context.params.orderID;

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;
        const before = change.before.exists ? change.before.data() : null;

        if (after.status !== CANCEL_STATUS) return null;
        // Status sach mein badla ho tabhi — warna har chhote update par chalega
        if (before && before.status === after.status) return null;

        // ---- Galti dukaan ki to use paisa nahi ----
        const galti = String(after.cancelFault || '').trim().toLowerCase();
        if (galti === 'restaurant' || galti === 'dukaan' || galti === 'vendor') {
            console.log(`[cancel] order ${orderId}: cancelFault='${galti}' — dukaan ki galti, paisa nahi diya`);
            return null;
        }
        // 12 Dec 2026 (A3): wallet order jiska paisa kata hi nahi tha, use
        // `walletOrderPehredaar` (walletOrderGuard.js) cancel karta hai —
        // us par PawanVeg ki jeb se kisi ko kuch nahi.
        if (galti === 'payment') {
            console.log(`[cancel] order ${orderId}: cancelFault='payment' — grahak ka paisa aaya hi nahi tha, kuch nahi diya`);
            return null;
        }

        // ---- Poore ho chuke order ka cancel — paisa apne aap NAHI ----
        //
        // 11 Oct 2026 audit: completed order baad mein cancel hua to
        // `vendor_order_` pehle se tha (dukaan ko dobara nahi jaata) par
        // affiliate driver ko `driver_cancel_` alag id se DOOSRI baar milta,
        // aur `order_losses` mein wo paisa nuksaan gina jaata jo asal mein
        // order ki kamai thi. Aise maamle mein insaan dekhe.
        if (before && before.status === 'Order Completed') {
            console.error(`[cancel] 🔴 order ${orderId}: COMPLETED order cancel hua — ` +
                `apne aap koi paisa nahi diya. Haath se dekho.`);
            return null;
        }

        // ---- Khana ban hi nahi chuka tha to dene ko kuch nahi ----
        //
        // 11 Oct 2026 audit: panel (apna aur admin.pawanveg.in dono) cancel ke
        // SAATH hi `driverID: null` likh deta hai. Sirf `after.driverID`
        // dekhne par 1 Sep se 46 aise order chhoot gaye jinme driver accept
        // kar chuka tha — dukaan ko ₹0 mila. Ab cancel se pehle wala driver
        // (`before.driverID`) aur `order_timings` bhi dekhte hain.
        const pehleKaDriver = after.driverID || (before && before.driverID) || '';
        let timingSeDriverTha = false;
        if (!pehleKaDriver && after.cancelFoodMade !== true) {
            try {
                const t = await firestore.collection('order_timings').doc(orderId).get();
                const d = t.exists ? (t.data() || {}) : {};
                timingSeDriverTha = !!(d.driverAcceptedAt || d.shippedAt || d.inTransitAt);
            } catch (e) {
                console.error(`[cancel] order ${orderId}: order_timings nahi padh paye - ${e.message}`);
            }
        }
        const khanaBanChukaTha = !!pehleKaDriver || timingSeDriverTha || after.cancelFoodMade === true;
        if (!khanaBanChukaTha) {
            console.log(`[cancel] order ${orderId}: driver assign hi nahi hua tha — khana bana hi nahi, ` +
                `kisi ko paisa nahi banta`);
            return null;
        }

        // ---- Commission ka tareeka (bilkul jaisa earnings.js mein hai) ----
        //
        // Setting na padh paye to 'band' — yaani dukaan ko poora paisa. Shak
        // ki haalat mein commission NA lena behtar hai.
        let tareeka = 'band';
        try {
            const s = await firestore.collection('settings').doc('AdminCommission').get();
            tareeka = earnings.commissionKaTareeka(s.data());
        } catch (e) {
            console.error(`[cancel] order ${orderId}: AdminCommission setting nahi padh paye - ${e.message}`);
        }

        // ---- Dukaan ko wahi kamai jo order poora hone par milti ----
        //
        // Ek ka fail hona doosre ko na rok de — isliye alag-alag try
        // 12 Dec 2026 (A2): paise wale field order BANTE waqt ki copy se
        // (orderPaisa.js) — dukaan/driver ke baad mein likhe daam nahi.
        let paisaOrder = after;
        let jaanch = {};
        try {
            const orderPaisa = require('./orderPaisa');
            const r = await orderPaisa.paisaWalaOrder(orderId, after);
            paisaOrder = r.order;
            if (r.copy && r.copy.coupon && typeof r.copy.coupon.maxChhoot === 'number') {
                jaanch.couponHadd = r.copy.coupon.maxChhoot;
            }
        } catch (e) {
            console.error(`[cancel] order ${orderId}: order_paisa nahi padh paye, order ke field maane - ${e.message}`);
        }

        let dukaanNat = 'chala hi nahi';
        try {
            dukaanNat = await earnings.dukaanKiKamai(orderId, paisaOrder, tareeka, jaanch);
            console.log(`[cancel] order ${orderId}: dukaan -> ${dukaanNat} (commission: ${tareeka})`);
        } catch (e) {
            console.error(`[cancel] order ${orderId}: dukaan ki kamai fail - ${e.message}`);
        }

        // ---- Driver ko poora delivery charge ----
        let driverNat = 'chala hi nahi';
        try {
            // Panel ne driverID mita diya ho to bhi trip usi driver ne ki thi
            driverNat = await driverKaCancelPaisa(orderId,
                Object.assign({}, paisaOrder, { driverID: pehleKaDriver }));
            console.log(`[cancel] order ${orderId}: driver -> ${driverNat}`);
        } catch (e) {
            console.error(`[cancel] order ${orderId}: driver ka paisa fail - ${e.message}`);
        }

        // ====================================================================
        //  PAWANVEG KA NUKSAAN — likh kar rakho
        // --------------------------------------------------------------------
        //  Bina record ke ye kharcha kahin dikhta hi nahi, aur mahine ke
        //  aakhir mein pata hi nahi chalta ki kitna gaya. Rakam wallet ki
        //  banayi hui entry se hi padhi jaati hai — dobara hisaab nahi lagate,
        //  warna do jagah do aankde ho jaate.
        //
        //  Document ka id orderId hai, isliye function dobara chale to bhi
        //  ek hi record banta hai.
        // ====================================================================
        try {
            const dukaanKaPaisa = await entryKiRakam(`vendor_order_${orderId}`)
                + await entryKiRakam(`vendor_tax_${orderId}`);
            const driverKaPaisa = await entryKiRakam(`driver_cancel_${orderId}`);

            await firestore.collection('order_losses').doc(orderId).set({
                order_id: orderId,
                vendorID: after.vendorID || (after.vendor || {}).id || '',
                dukaanKaNaam: (after.vendor || {}).title || '',
                driverID: pehleKaDriver,
                authorID: after.authorID || '',
                payment_method: after.payment_method || '',
                cancelFault: galti || '(bataya nahi)',
                dukaanKoDiya: dukaanKaPaisa,
                driverKoDiya: driverKaPaisa,
                kulNuksaan: dukaanKaPaisa + driverKaPaisa,
                dukaanNat,
                driverNat,
                date: admin.firestore.Timestamp.now(),
            }, { merge: true });

            console.log(`[cancel] order ${orderId}: Pawanveg ka nuksaan Rs ` +
                `${dukaanKaPaisa + driverKaPaisa} (dukaan ${dukaanKaPaisa}, driver ${driverKaPaisa})`);
        } catch (e) {
            console.error(`[cancel] order ${orderId}: nuksaan ka record nahi bana - ${e.message}`);
        }

        return null;
    });

// ============================================================================
//  TRIGGER 2 — PEHREDAAR: dukaan ke wallet se galat katauti wapas
// ----------------------------------------------------------------------------
//  KYUN CHAHIYE
//
//  Admin Panel ka `getRefund()` cancel par dukaan ka wallet ghata deta tha.
//  Sachin ke local panel se wo code hata diya gaya hai — par developer ka
//  panel (`admin.pawanveg.in`) bhi USI live Firestore par chalta hai, aur
//  uska code hamare paas hai hi nahi.
//
//  Isliye ye trigger `wallet` par nazar rakhta hai. Wahi galat katauti dikhi
//  to turant utni hi rakam wapas jama kar deta hai. Kaun se panel se hui, is
//  se koi farak nahi padta.
//
//  KYUN SAHI HAI
//
//  Dukaan ko cancel/reject hue order ka paisa MILTA HI NAHI (kamai sirf
//  "Order Completed" par jaati hai). Isliye in do note wali har katauti bina
//  wajah hai — koi aisi haalat hai hi nahi jismein wo sahi ho.
//
//  DO BAAR NA HO
//
//  Wapsi ka id `undo_<walletId>` hai — ek katauti ki wapsi ek hi baar.
//  Aur hamari apni entry `isTopUp: true` hai, isliye wo khud ko dobara
//  trigger nahi karti (neeche `isTopUp === false` ki shart hai).
// ============================================================================
exports.galatKatautiWapas = functions
    .region(REGION)
    .firestore
    .document('wallet/{walletId}')
    .onCreate(async (snap, context) => {
        const walletId = context.params.walletId;
        const w = snap.data() || {};

        if (w.transactionUser !== 'vendor') return null;
        if (w.isTopUp !== false) return null;
        if (!PANEL_KI_GALAT_KATAUTI.includes(w.note)) return null;

        const rakam = earnings.ank(w.amount);
        if (rakam <= 0) return null;                 // ₹0 ki entry — kuch kata hi nahi

        const userId = w.user_id;
        if (!userId) {
            console.error(`[pehredaar] wallet/${walletId}: user_id hai hi nahi, wapas nahi kar sakte`);
            return null;
        }

        const nat = await earnings.ekBaarKamaiDo({
            userId,
            badlav: rakam,
            entries: [
                {
                    id: `undo_${walletId}`,
                    data: {
                        order_id: w.order_id || '',
                        amount: rakam,
                        isTopUp: true,
                        payment_method: w.payment_method || 'wallet',
                        transactionUser: 'vendor',
                        note: 'Panel ki galat katauti wapas — cancel par dukaan ka paisa nahi katta',
                    },
                },
            ],
        });

        console.error(`[pehredaar] 🔴 wallet/${walletId}: panel ne dukaan ${userId} se Rs ${rakam} ` +
            `galat kaata tha ("${w.note}", order ${w.order_id}). Wapas -> ${nat}. ` +
            `Koi panel abhi bhi purana code chala raha hai — dekho.`);

        return null;
    });
