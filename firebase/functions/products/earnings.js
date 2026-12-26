// ============================================================================
//  DUKAAN AUR DRIVER KI KAMAI — ab SERVER par
// ----------------------------------------------------------------------------
//  PEHLE KYA THA
//
//  Order poora hone par:
//    - Dukaan ka app  `restaurantVendorWalletSet()` chalata tha
//    - Driver ka app  `updateWallateAmount()` chalata tha
//
//  Dono apne-apne phone par poora hisaab (commission, tax, tip, packaging)
//  lagate the aur seedha Firestore mein wallet likh dete the.
//
//  Do bade nuksaan the:
//    1. App fail ho jaye (net gaya, app band, phone hang) to unhe paisa
//       MILTA HI NAHI THA — aur kisi ko pata bhi nahi chalta tha.
//    2. Hisaab phone par hone ka matlab hai ki phone par bharosa karna pad
//       raha tha.
//
//  Aur 17 Aug 2026 ko `wallet_amount` par taala lagne ke baad to ye dono
//  kaam CHUP-CHAAP TOOT GAYE THE — niyam ab app ko wallet likhne hi nahi
//  dete (`wallet` collection bhi sirf admin likh sakta hai). Yaani us din
//  se dukaan aur driver ki kamai kahin ja hi nahi rahi thi.
//
// ----------------------------------------------------------------------------
//  AB KYA HAI
//
//  Order ka status "Order Completed" hote hi ye function apne aap chalta hai
//  aur dono ki kamai daal deta hai. App ka koi kaam nahi — app band ho, net
//  na ho, phir bhi paisa pahunch jayega.
//
// ----------------------------------------------------------------------------
//  HISAAB BILKUL WAHI HAI JO PEHLE APP MEIN THA
//
//  Sabse pehle hisaab hoo-ba-hoo waisa hi rakha gaya tha jaisa app mein tha —
//  sirf jagah badli thi (Dart se JavaScript). Do shak wali baatein tab likh
//  kar chhod di gayi thi.
//
//  17 Aug 2026 ko Sachin ke kehne par wo DONO theek kar di gayi hain:
//
//    1. Commission ab "Fixed" wali dukaan par bhi sahi ghatta hai. Pehle
//       hamesha percent maan liya jaata tha. Poori baat `commissionGhatao()`
//       ke upar likhi hai.
//
//    2. Free delivery + COD par driver ka wallet ab ghatta hai. Pehle nahi
//       ghatta tha, yaani grahak ka diya hua cash hisaab se hi bahar nikal
//       jaata tha. (Online par kamai ka na milna sahi tha — wo waisa hi hai.)
//       Poori baat `driverKiKamai()` ke andar likhi hai.
//
// ----------------------------------------------------------------------------
//  DO BAAR PAISA NA JAYE
//
//  Har entry ka id pehle se tay hai:
//     dukaan ka order ka paisa -> vendor_order_<orderId>
//     dukaan ka tax            -> vendor_tax_<orderId>
//     driver                   -> driver_<orderId>
//
//  Transaction ke andar pehle dekhte hain ki entry pehle se hai ya nahi.
//  Function do baar chal jaye (Firebase kabhi-kabhi dobara chalata hai) to
//  bhi paisa ek hi baar hilega. Wahi tarika jo refund.js aur wallet.js mein
//  hai.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const REGION = 'asia-south1';

// ----------------------------------------------------------------------------
//  Chhoti madad
// ----------------------------------------------------------------------------

/** Kuch bhi aaye — string, number, null — hamesha theek number lautao */
function ank(v) {
    const n = Number(v);
    return isFinite(n) ? n : 0;
}

/**
 * Ek tax ka hisaab. Ye Dart ke `Constant.calculateTax()` ka hoo-ba-hoo tarjuma
 * hai — `enable` band ho to 0, "fix" ho to seedhi rakam, warna percent.
 *
 * `enable` Firestore mein kabhi `true` (bool) hota hai kabhi `"true"` (text) —
 * Dart bhi `.toString()` kar ke jaanchta tha, isliye yahan bhi wahi.
 */
function taxLagao(rakam, tax) {
    if (!tax) return 0;
    if (String(tax.enable).toLowerCase() !== 'true') return 0;
    if (tax.type === 'fix') return ank(tax.tax);
    return (ank(rakam) * ank(tax.tax)) / 100;
}

/** Saare saamaan ka jod (chhoot lagne se pehle) */
// 12 Dec 2026 jaanch: minus daam/nag kabhi asli app nahi likhta — par likh
// diya jaye to subTotal ghat kar kamai/COD ka hisaab ulta ho jaata. Isliye
// har line par 0 se neeche nahi.
function naMinus(v) { return Math.max(0, ank(v)); }

function subTotalNikalo(products) {
    let kul = 0;
    for (const p of products || []) {
        const chhootWalaDaam = naMinus(p.discountPrice);
        const daam = chhootWalaDaam > 0 ? chhootWalaDaam : naMinus(p.price);
        const nag = naMinus(p.quantity);
        const extra = naMinus(p.extras_price);
        kul += (daam * nag) + (extra * nag);
    }
    return kul;
}

/**
 * Har saamaan par laga tax (chhoot ghata kar).
 *
 * Chhoot poore order par milti hai par tax har saamaan par lagta hai, isliye
 * chhoot ko hisse mein baant kar har saamaan se ghataya jaata hai — yahi
 * `discountRatio` hai.
 */
function productTaxNikalo(products, discountRatio) {
    let kul = 0;
    for (const p of products || []) {
        const chhootWalaDaam = naMinus(p.discountPrice);
        const daam = chhootWalaDaam > 0 ? chhootWalaDaam : naMinus(p.price);
        const nag = naMinus(p.quantity);
        const extra = naMinus(p.extras_price);

        const saamaanKaDaam = (daam * nag) + (extra * nag);
        const chhootKeBaad = saamaanKaDaam - (saamaanKaDaam * discountRatio);

        for (const tax of p.taxSetting || []) {
            // "fix" wala tax har nag par alag lagta hai
            if (tax && tax.type === 'fix') kul += taxLagao(chhootKeBaad, tax) * nag;
            else kul += taxLagao(chhootKeBaad, tax);
        }
    }
    return kul;
}

/**
 * Commission ghata kar dukaan ka apna daam nikalo.
 *
 * ============================================================================
 *  PEHLE YE SAMAJHNA ZAROORI HAI: commission daam ke ANDAR chhupa hota hai
 * ============================================================================
 *
 *  Grahak ko jo daam dikhta hai wo dukaan ka daam NAHI hai — usmein commission
 *  pehle se juda hua hota hai. Ye kaam app `productCommissionPrice()` mein
 *  karta hai (`customer/lib/constant/constant.dart`), aur wo **har nag ke daam
 *  par alag se** lagta hai — saamaan par bhi, aur har add-on par bhi:
 *
 *      Percent : dikhne wala daam = asli daam × (1 + rate/100)
 *      Fixed   : dikhne wala daam = asli daam + rakam
 *
 *  Isliye dukaan ko dene ke liye us jude hue commission ko WAPAS GHATANA
 *  padta hai. Dono tarah ka hisaab alag hai:
 *
 *  ── PERCENT ──
 *     Har daam ek hi guna se bada hua hai, isliye poore subTotal ko usi guna
 *     se bhaag dene par asli daam mil jaata hai:
 *
 *         asli = subTotal / (1 + rate/100)
 *
 *     (Ye chhoot aur extras par bhi apne aap theek baithta hai, kyunki wo bhi
 *      usi guna se bade hue the.)
 *
 *  ── FIXED ──
 *     Yahan guna nahi, JODNA hua tha — aur har nag par alag se. Isliye bhaag
 *     nahi chalega; jitni baar juda tha utni baar ghatana padega:
 *
 *         asli = subTotal − (rakam × kitni baar juda)
 *
 *     "Kitni baar juda" = har line ke liye  nag × (1 saamaan + uske add-on).
 *     Yaani 2 nag pizza jismein 3 add-on hain -> 2 × (1 + 3) = 8 baar.
 *
 *  ⚠️ Dukaan ka app apni screen par Fixed ka commission SIRF EK BAAR dikhata
 *     hai (`home_screen.dart` -> `adminCommission = orderModel.adminCommission`).
 *     Wo sirf dikhane ke liye hai aur daam banane ke tarike se mel nahi khata.
 *     Paisa dene ke liye upar wala hisaab hi sahi hai — warna grahak ne jo
 *     commission diya wo dukaan ke paas hi rah jaata aur Pawanveg ka nuksaan
 *     hota.
 *
 *  ⚠️ "Percent" ya "Percentage", chhote-bade akshar kuch bhi ho sakte hain —
 *     app do jagah do tarah se jaanchta hai (ek jagah case-sensitive
 *     `== 'Percent'`, doosri jagah lowercase kar ke). Yahan hamesha lowercase
 *     kar ke jaancha jaata hai, isliye teeno roop chal jaate hain.
 *
 * ============================================================================
 *  23 Aug 2026 — DO TARAH KA COMMISSION
 * ============================================================================
 *  Upar wali saari baat **'daamKeUpar'** wale tareeke ki hai — jahan grahak ke
 *  daam mein commission pehle se juda hota hai aur yahan use wapas nikaalna
 *  padta hai (bhaag dekar).
 *
 *  Sachin ka asli niyam iska ULTA hai (23 Aug 2026):
 *
 *      Grahak menu ka hi daam de. Restaurant ko **item − commission%** mile.
 *
 *  Ise **'daamKeAndar'** kehte hain. Yahan daam par kuch juda hi nahi tha,
 *  isliye bhaag nahi — seedha ghatao:
 *
 *      Percent : dukaan ka daam = subTotal × (1 − rate/100)
 *      Fixed   : dukaan ka daam = subTotal − (rakam × kitni baar)   [dono
 *                tareekon mein ek jaisa — Fixed kabhi daam mein juda hi nahi]
 *
 *  Kaunsa chalega ye `commissionKaTareeka()` tay karta hai — poori baat wahan
 *  likhi hai.
 */
function commissionGhatao(order, products, subTotal, tareeka) {
    const rakam = ank(order.adminCommission);
    if (rakam <= 0) return subTotal;

    const kism = String(order.adminCommissionType || '').toLowerCase();
    const percentHai = kism === 'percent' || kism === 'percentage';

    if (percentHai) {
        // daamKeAndar : daam par kuch juda hi nahi tha — seedha ghatao
        if (tareeka === 'daamKeAndar') {
            return subTotal * (1 - (rakam / 100));
        }
        // daamKeUpar : daam mein juda hua tha — bhaag dekar nikaalo
        return subTotal / (1 + (rakam / 100));
    }

    // Fixed — dono tareekon mein ek jaisa: jitni baar (juda tha /) lagta hai
    // utni baar ghatao
    let kitniBaar = 0;
    for (const p of products || []) {
        const nag = naMinus(p.quantity);
        const addOn = Array.isArray(p.extras) ? p.extras.length : 0;
        kitniBaar += nag * (1 + addOn);
    }

    const asli = subTotal - (rakam * kitniBaar);

    // Kabhi minus mein na jaye — koi purana order aisa ho jismein daam par
    // commission juda hi na ho, to ghatane par dukaan ka paisa minus ho jaata.
    if (asli < 0) {
        console.error(`[kamai] order ${order.id}: Fixed commission ghatane par daam minus ` +
            `(subTotal ${subTotal}, commission ${rakam} x ${kitniBaar}). subTotal hi de rahe hain.`);
        return subTotal;
    }
    return asli;
}

// ============================================================================
//  COMMISSION KA TAREEKA — 23 Aug 2026
// ----------------------------------------------------------------------------
//  `settings/AdminCommission` ke do field se tay hota hai:
//
//    isEnabled          Ye GRAHAK KE APP ka switch hai. Chalu ho to app har
//                       daam par commission JOD kar dikhata hai
//                       (`productCommissionPrice()`).
//    deductFromVendor   Ye SIRF SERVER ka switch hai — app ise padhta hi
//                       nahi. Chalu ho to restaurant ke paise se commission
//                       ghataya jaata hai.
//
//  Teen haalat banti hain:
//
//    'band'          dono band — kisi se kuch nahi liya jaata
//                    (23 Aug 2026 tak yahi chal raha tha: company ko khaane
//                     par ₹0 mil raha tha)
//
//    'daamKeUpar'    isEnabled chalu — grahak ke daam mein commission juda
//                    hua hai, isliye restaurant ko dete waqt wapas nikaalna
//                    hai (bhaag dekar)
//
//    'daamKeAndar'   isEnabled BAND + deductFromVendor chalu — grahak menu ka
//                    hi daam deta hai, aur restaurant ke hisse se commission
//                    ghatta hai. **Sachin ka niyam yahi hai.**
//
//  ⚠️ SABSE ZAROORI SURAKSHA: dono switch ek saath chalu ho jayein to
//     commission DO BAAR lag jaata — grahak se bhi (app jod kar) aur
//     restaurant se bhi (server ghata kar). Isliye jab `isEnabled` chalu ho
//     tab 'daamKeUpar' hi chalta hai, `deductFromVendor` ko andekha kar diya
//     jaata hai. Chetavni log mein chali jaati hai.
// ============================================================================
function commissionKaTareeka(setting) {
    const s = setting || {};
    const appWala = s.isEnabled === true;
    const serverWala = s.deductFromVendor === true;

    if (appWala) {
        if (serverWala) {
            console.error('[kamai] CHETAVNI: AdminCommission par isEnabled AUR ' +
                'deductFromVendor dono chalu hain. Commission do baar lag jaata, ' +
                "isliye sirf 'daamKeUpar' chala rahe hain. Ek switch band karo.");
        }
        return 'daamKeUpar';
    }

    return serverWala ? 'daamKeAndar' : 'band';
}

/**
 * Order par jitni chhoot lagi (coupon + special), aur uska ratio.
 *
 * 12 Dec 2026 jaanch (A2): chhoot kabhi minus nahi, aur dono milakar subTotal
 * se upar nahi — wahi "aakhri pehredaar" jo grahak ke app mein hai
 * (cart_controller.dart, DISCOUNT RATIO). Pehle driver bada special_discount
 * likh deta to grahak ka total minus aata aur COD ka minus PLUS ban jaata.
 *
 * `couponHadd` (sirf dukaan ki kamai ke liye): coupon ki jaanch
 * (`orderPaisa.js`) ne jitni chhoot sahi maani, usse upar nahi.
 */
function chhootNikalo(order, subTotal, couponHadd) {
    let coupon = Math.max(0, ank(order.discount));
    if (typeof couponHadd === 'number' && isFinite(couponHadd) && coupon > couponHadd) {
        console.error(`[kamai] 🔴 order ${order.id}: coupon chhoot ${coupon} -> ${couponHadd} (coupon ki jaanch ki hadd)`);
        coupon = Math.max(0, couponHadd);
    }
    let special = Math.max(0, ank((order.specialDiscount || {}).special_discount));
    const sub = Math.max(0, ank(subTotal));
    if (coupon > sub) coupon = sub;
    if (coupon + special > sub) {
        console.error(`[kamai] 🔴 order ${order.id}: chhoot (${coupon} + ${special}) subTotal ${sub} se zyada — ghata di`);
        special = sub - coupon;
    }
    const kulChhoot = coupon + special;

    let ratio = 0;
    if (subTotal > 0 && kulChhoot > 0) ratio = kulChhoot / subTotal;

    return { coupon, special, kulChhoot, ratio };
}

/**
 * Wallet mein paisa daalo/kaato — EK HI BAAR.
 *
 * `entries[0]` ka id pehredaar hai: wo document pehle se ho to samajh lo kaam
 * ho chuka hai aur kuch mat karo.
 *
 * ⚠️ Yahan balance minus mein ja sakta hai — ye JAAN-BOOJH KAR hai. COD order
 *    par driver ke paas company ka paisa hota hai, isliye uska wallet ghatta
 *    hai aur minus mein jaana bilkul theek hai.
 *
 * @returns {'ho-gaya'|'pehle-ho-chuka'|'aadmi-nahi-mila'|'kuch-nahi'}
 */
async function ekBaarKamaiDo({ userId, badlav, entries }) {
    if (!userId || !entries || entries.length === 0) return 'kuch-nahi';

    const pehredaarRef = firestore.collection('wallet').doc(entries[0].id);
    const userRef = firestore.collection('users').doc(String(userId));

    return await firestore.runTransaction(async (t) => {
        // Pehle saara padhna, phir likhna — Firestore ka niyam
        const pehredaar = await t.get(pehredaarRef);
        if (pehredaar.exists) return 'pehle-ho-chuka';

        const u = await t.get(userRef);
        if (!u.exists) return 'aadmi-nahi-mila';

        const abhi = Number((u.data() || {}).wallet_amount || 0);
        t.update(userRef, { wallet_amount: (isFinite(abhi) ? abhi : 0) + badlav });

        for (const e of entries) {
            t.set(firestore.collection('wallet').doc(e.id), Object.assign({
                id: e.id,
                user_id: String(userId),
                payment_status: 'success',
                date: admin.firestore.Timestamp.now(),
            }, e.data));
        }

        return 'ho-gaya';
    });
}

// ============================================================================
//  GRAHAK NE KUL KITNA DIYA — 2 Sep 2026
// ----------------------------------------------------------------------------
//  Ye `customer/lib/constant/constant.dart` ke `totalAmountData` ka hoo-ba-hoo
//  tarjuma hai — wahi jod jo grahak ko checkout par dikhta hai aur order par
//  `totalAmount` mein jama hota hai.
//
//  DO JAGAH ISKI ZAROORAT HAI:
//    1. `driverKiKamai()` — COD par driver ke haath mein itna hi cash aaya hota
//       hai, aur wo cash company ka hai.
//    2. `cancelSettlement.js` ka item-hatao — order mein se item nikalne par
//       naya total banana padta hai.
//
//  Isliye jod EK hi jagah hai. Do jagah likhte to kabhi na kabhi ek dooosre se
//  alag ho jaate — aur paise ke kaam mein wahi sabse mehngi galti hoti hai
//  (yahi wajah `refund.js` mein bhi likhi hai: "do jagah do hisaab").
//
//  ⚠️ Free delivery par grahak se delivery charge aur tip liye hi NAHI jaate,
//     isliye wo apne aap 0 aa jaate hain. `isFreeDelivery` ki alag shart lagane
//     ki zaroorat nahi — Dart mein wo shart sirf safai ke liye hai.
// ============================================================================
function grahakKaTotalNikalo(order) {
    const products = order.products || [];
    const subTotal = subTotalNikalo(products);
    const { kulChhoot, ratio } = chhootNikalo(order, subTotal);

    const deliveryCharge = naMinus(order.deliveryCharge);
    const tip = naMinus(order.tip_amount);
    const packagingCharge = naMinus((order.vendor || {}).packagingCharge);
    const platformFee = naMinus(order.platformFee);

    let productTax = 0;
    if (order.taxScope === 'product') productTax = productTaxNikalo(products, ratio);

    let orderTax = 0;
    if (order.taxScope === 'order') {
        for (const tax of order.taxSetting || []) {
            orderTax += taxLagao(subTotal - kulChhoot, tax);
        }
    }

    let deliveryTax = 0;
    if (order.takeAway !== true && (order.vendor || {}).isSelfDelivery !== true) {
        for (const tax of order.driverDeliveryTax || []) {
            deliveryTax += taxLagao(deliveryCharge, tax);
        }
    }

    let packagingTax = 0;
    if (packagingCharge > 0) {
        for (const tax of order.packagingTax || []) {
            packagingTax += taxLagao(packagingCharge, tax);
        }
    }

    let platformTax = 0;
    if (platformFee > 0) {
        for (const tax of order.platformTax || []) {
            platformTax += taxLagao(platformFee, tax);
        }
    }

    const kulTax = productTax + orderTax + deliveryTax + packagingTax + platformTax;

    const kul = (subTotal - kulChhoot) + kulTax
        + packagingCharge + platformFee
        + deliveryCharge + tip;

    return {
        kul,
        subTotal,
        kulChhoot,
        kulTax,
        productTax,
        orderTax,
        deliveryTax,
        packagingTax,
        platformTax,
        deliveryCharge,
        tip,
        packagingCharge,
        platformFee,
    };
}

// ============================================================================
//  1. DUKAAN KI KAMAI
// ----------------------------------------------------------------------------
//  Do entry banti hain (bilkul jaise app banata tha):
//     - order ka paisa (commission ghata kar)
//     - tax ka paisa
//  Balance ek hi baar badlta hai — dono ka jod.
// ============================================================================
// Ek order par dukaan ko isse zyada kabhi apne aap nahi (galat data ka pehra).
// Asli bada order ho to `kamai_ruki/<orderId>` dekh kar haath se do.
const DUKAAN_KAMAI_HADD = Number(process.env.DUKAAN_KAMAI_HADD || 50000);

async function kamaiRoko(orderId, kiski, kyun, byora) {
    console.error(`[kamai] 🔴 order ${orderId}: ${kiski} ki kamai ROKI — ${kyun}`);
    try {
        await firestore.collection('kamai_ruki').doc(`${kiski}_${orderId}`).set(Object.assign({
            orderId, kiski, kyun, kab: (admin.firestore.Timestamp || require('firebase-admin/firestore').Timestamp).now(),
        }, byora || {}), { merge: true });
    } catch (e) {
        console.error(`[kamai] order ${orderId}: kamai_ruki likh nahi paye - ${e.message}`);
    }
    return 'ruki';
}

/**
 * @param {object} [jaanch]  { couponHadd } — `orderPaisa.js` ki coupon jaanch se
 */
async function dukaanKiKamai(orderId, order, tareeka, jaanch) {
    const vendorId = (order.vendor || {}).author;
    if (!vendorId) {
        console.error(`[kamai] order ${orderId}: dukaan ke maalik ka id (vendor.author) hai hi nahi`);
        return 'aadmi-nahi-mila';
    }

    const products = order.products || [];
    const subTotal = subTotalNikalo(products);
    const { coupon, special, kulChhoot, ratio } = chhootNikalo(order, subTotal, (jaanch || {}).couponHadd);
    const packagingCharge = naMinus((order.vendor || {}).packagingCharge);

    let productTax = 0;
    if (order.taxScope === 'product') productTax = productTaxNikalo(products, ratio);

    let orderTax = 0;
    if (order.taxScope === 'order') {
        for (const tax of order.taxSetting || []) {
            orderTax += taxLagao(subTotal - kulChhoot, tax);
        }
    }

    let packagingTax = 0;
    if (packagingCharge > 0) {
        for (const tax of order.packagingTax || []) {
            packagingTax += taxLagao(packagingCharge, tax);
        }
    }

    const kulTax = productTax + orderTax + packagingTax;

    // ---- Commission ghata kar dukaan ka apna daam ----
    //
    // (17 Aug 2026: pehle yahan commission HAMESHA percent maana jaata tha.
    //  Ab "Fixed" wali dukaan ka hisaab bhi sahi hota hai — poori baat
    //  `commissionGhatao()` ke upar likhi hai.)
    let dukaanKaDaam;
    if (tareeka === 'band') {
        dukaanKaDaam = subTotal - coupon - special + packagingCharge;
    } else {
        dukaanKaDaam = commissionGhatao(order, products, subTotal, tareeka)
            - coupon - special + packagingCharge;
    }

    // 12 Dec 2026 jaanch: minus/NaN ya bahut badi rakam par paisa apne aap nahi
    const kulKamai = dukaanKaDaam + kulTax;
    if (!isFinite(kulKamai) || kulKamai < 0) {
        return await kamaiRoko(orderId, 'vendor', `rakam theek nahi (${kulKamai})`, { vendorId, rakam: isFinite(kulKamai) ? kulKamai : null });
    }
    if (kulKamai > DUKAAN_KAMAI_HADD) {
        return await kamaiRoko(orderId, 'vendor', `rakam ${kulKamai} hadd ${DUKAAN_KAMAI_HADD} se zyada`, { vendorId, rakam: kulKamai });
    }

    return await ekBaarKamaiDo({
        userId: vendorId,
        badlav: dukaanKaDaam + kulTax,
        entries: [
            {
                id: `vendor_order_${orderId}`,
                data: {
                    order_id: orderId,
                    amount: dukaanKaDaam,
                    isTopUp: true,
                    payment_method: 'wallet',
                    transactionUser: 'vendor',
                    note: 'Order ka paisa jama hua',
                },
            },
            {
                id: `vendor_tax_${orderId}`,
                data: {
                    order_id: orderId,
                    amount: kulTax,
                    isTopUp: true,
                    payment_method: 'tax',
                    transactionUser: 'vendor',
                    note: 'Order ka tax jama hua',
                },
            },
        ],
    });
}

// ============================================================================
//  DRIVER KA TYPE — 23 Aug 2026 ko joda gaya
// ----------------------------------------------------------------------------
//  Sachin ke teen tarah ke delivery man hote hain. Type driver ke apne
//  `users` document par `driverEarningType` mein rakha jaata hai (panel se
//  set hota hai):
//
//    'salary'     Mahine ki tankhwah. Order par uski KOI kamai nahi — delivery
//                 charge bhi company ka, tip bhi company ka.
//    'affiliate'  Delivery charge hi uski kamai hai (tip bhi uska).
//    'perParcel'  Har order par ek tay rakam, chahe order kitne ka bhi ho,
//                 doori kitni bhi ho, tip kitni bhi ho. Rakam usi driver ke
//                 document par `perParcelRate` mein hoti hai.
//
//  ⚠️ Default 'salary' hai. Ye jaan-boojh kar — 23 Aug 2026 tak Pawanveg ke
//     SAARE driver salary par hain, aur field abhi kisi ke document par hai
//     hi nahi. Default 'affiliate' rakhne par har purane driver ka hisaab
//     galat chalta rehta.
// ============================================================================
const DEFAULT_EARNING_TYPE = 'salary';

// ============================================================================
//  AFFILIATE KA HISSA — 25 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: "Delivery charge ka 90% unko aur humko 10%". Ads se naye
//  affiliate rider aa rahe hain (Rapido wale). Sirf DELIVERY CHARGE banta
//  hai — tip poori rider ki. Delivery TAX PawanVeg ka (Sachin, 25 Oct) —
//  COD par wo cash rider ke paas aata hai, isliye uske wallet se ghatta hai.
//  25 Oct ko live par koi affiliate driver nahi tha, isliye kisi purane ka
//  hisaab nahi badla. Driver app ka card (order_cards.dart `_kamai`) bhi yahi
//  0.90 lagata hai — badlo to dono jagah.
// ============================================================================
const AFFILIATE_HISSA = 0.90;

/** Delivery charge mein se affiliate rider ka hissa (paise tak gol) */
function affiliateKaHissa(deliveryCharge) {
    return Math.round(ank(deliveryCharge) * AFFILIATE_HISSA * 100) / 100;
}

/** Driver ke document se uska type aur per-parcel rate padho */
async function driverKaType(driverId) {
    try {
        const d = await firestore.collection('users').doc(String(driverId)).get();
        const u = d.exists ? (d.data() || {}) : {};

        let type = String(u.driverEarningType || '').trim();
        if (type !== 'salary' && type !== 'affiliate' && type !== 'perParcel') {
            type = DEFAULT_EARNING_TYPE;
        }

        return { type, perParcelRate: ank(u.perParcelRate) };
    } catch (e) {
        console.error(`[kamai] driver ${driverId} ka type nahi padh paye - ${e.message}. ` +
            `'${DEFAULT_EARNING_TYPE}' maan rahe hain.`);
        return { type: DEFAULT_EARNING_TYPE, perParcelRate: 0 };
    }
}

// ============================================================================
//  2. DRIVER KI KAMAI
// ----------------------------------------------------------------------------
//  EK HI SEEDHA NIYAM — teeno type par chalta hai:
//
//      wallet ka badlav  =  (cash liya to −grahak ka poora total)  +  uski kamai
//
//  COD (grahak ne cash diya)  -> saara cash COMPANY ka hai, isliye poora total
//                                ghatta hai; uske baad uski apni kamai wapas
//                                jud jaati hai (yaani utna wo apne paas rakh
//                                leta hai).
//  Online / prepaid           -> paisa company ke paas pehle hi hai, driver ke
//                                haath mein kuch aaya hi nahi. Sirf uski kamai
//                                jama hoti hai.
//
//  Uski kamai type se tay hoti hai — salary ka 0, affiliate ka delivery charge
//  + tip, perParcel ka uska tay rate.
// ============================================================================
async function driverKiKamai(orderId, order) {
    const driverId = order.driverID;
    if (!driverId) return 'kuch-nahi';   // takeaway / dukaan ki apni delivery

    // ========================================================================
    //  FREE DELIVERY — 17 Aug 2026 ko theek kiya
    // ------------------------------------------------------------------------
    //  App mein ye shart thi: `if (isFreeDelivery == false)`. Yaani free
    //  delivery wale order par driver ke wallet par KUCH BHI nahi hota tha —
    //  na kamai judti thi, na COD ka paisa ghata.
    //
    //  Aadha sahi tha, aadha galat:
    //
    //  ✅ KAMAI ka na milna SAHI hai. Free delivery par grahak se delivery
    //     charge AUR tip dono liye hi nahi jaate (`constant.dart` ka
    //     `totalAmountData` dekho — free delivery par dono jod mein aate hi
    //     nahi). Jo paisa grahak ne diya hi nahi, wo driver ko dena Pawanveg
    //     ke apne jeb se jaata. Isliye ye waisa hi rehne diya gaya hai.
    //
    //  ❌ COD ka na ghatna GALAT tha, aur yahi asli chhed tha. Free delivery
    //     par bhi grahak ne khaane ka poora cash driver ke haath mein diya
    //     hai — aur wo cash COMPANY ka hai. Uska wallet na ghatane ka matlab
    //     hai ki har free-delivery COD order par utna paisa hisaab se hi
    //     bahar nikal jaata tha.
    //
    //  Isliye ab COD hamesha ghatta hai.
    //
    //  ⚠️ 23 Aug 2026 (driver ke teen type aane ke baad) ye upar wali "kamai
    //     nahi milni chahiye" wali baat sirf AFFILIATE par lagti hai — uski
    //     kamai delivery charge hi hai, aur free delivery par wo liya hi nahi
    //     gaya, isliye usko ₹0 milta hai (apne aap, kyunki deliveryCharge 0
    //     hai).
    //
    //     **perParcel driver ko free delivery par bhi apna tay rate MILTA
    //     HAI** — uska rate order se, doori se, delivery charge se koi matlab
    //     nahi rakhta. Ye jaan-boojh kar hai, Sachin ne 23 Aug ko yahi kaha.
    // ========================================================================

    const products = order.products || [];
    const subTotal = subTotalNikalo(products);
    const { kulChhoot, ratio } = chhootNikalo(order, subTotal);

    const deliveryCharge = naMinus(order.deliveryCharge);
    const tip = naMinus(order.tip_amount);
    const packagingCharge = naMinus((order.vendor || {}).packagingCharge);
    const platformFee = naMinus(order.platformFee);

    let productTax = 0;
    if (order.taxScope === 'product') productTax = productTaxNikalo(products, ratio);

    let orderTax = 0;
    if (order.taxScope === 'order') {
        for (const tax of order.taxSetting || []) {
            orderTax += taxLagao(subTotal - kulChhoot, tax);
        }
    }

    let packagingTax = 0;
    if (packagingCharge > 0) {
        for (const tax of order.packagingTax || []) {
            packagingTax += taxLagao(packagingCharge, tax);
        }
    }

    let platformTax = 0;
    if (platformFee > 0) {
        for (const tax of order.platformTax || []) {
            platformTax += taxLagao(platformFee, tax);
        }
    }

    // ========================================================================
    //  COD tha, par darwaze par QR se online de diya — to ye online hai
    // ------------------------------------------------------------------------
    //  `doorQr.js` paisa aate hi order par `doorQrPaid: true` aur
    //  `payment_method: 'UPI QR'` dono likhta hai. Sirf `payment_method` par
    //  bharosa karna khatarnak hai: teeno app order ko poore `.set()` se save
    //  karte hain, aur kisi app ke paas purani copy padi ho to wo `cod` wapas
    //  likh sakta hai. `doorQrPaid` OrderModel mein hai isliye wo mitta nahi —
    //  isiliye asli faisla usi par tika hai.
    //
    //  Nateeja: us order ka cash driver ke paas gaya hi nahi, isliye uska
    //  wallet ghatega nahi — ulta delivery charge + tip milega.
    // ========================================================================
    let cod = String(order.payment_method || '').toLowerCase() === 'cod'
        && order.doorQrPaid !== true;

    // ---- Aakhri jaanch: asli record `door_payments` mein hai ----
    //
    // Upar wale dono nishaan order par hote hain, aur order ko teeno app poore
    // `.set()` se likhte hain. Kisi app ke paas purani copy padi ho aur wo
    // baad mein save kar de, to dono nishaan ek saath mit sakte hain — aur
    // driver ke wallet se wo paisa ghat jaata jo uske paas aaya hi nahi tha.
    //
    // `door_payments` par kisi app ka likhne ka haq hai hi nahi, isliye uspar
    // pura bharosa hai. Ek extra read sirf COD order par, aur wahi asli
    // faisla hai.
    if (cod) {
        try {
            const mile = await firestore.collection('door_payments')
                .where('orderId', '==', orderId)
                .limit(5)
                .get();
            if (mile.docs.some((d) => (d.data() || {}).status === 'paid')) {
                console.log(`[kamai] order ${orderId}: door_payments mein paid mila - online maana`);
                cod = false;
            }
        } catch (e) {
            console.error(`[kamai] order ${orderId}: door_payments nahi padh paye - ${e.message}`);
        }
    }

    // ========================================================================
    //  Grahak ne kul jitna diya — COD par itna hi cash driver ke haath aaya
    // ------------------------------------------------------------------------
    //  Free delivery par grahak se delivery charge aur tip liye hi nahi jaate
    //  (`constant.dart` ka `totalAmountData` dekho), isliye wo apne aap 0 aa
    //  jaate hain — alag shart lagane ki zaroorat nahi.
    // ========================================================================
    //  2 Sep 2026: ye jod ab `grahakKaTotalNikalo()` mein hai, kyunki ab wahi
    //  hisaab `cancelSettlement.js` ko bhi chahiye (order mein se item hatane
    //  par naya total banana padta hai). Do jagah do jod likhne se bachne ke
    //  liye ek hi function — poori wajah us function ke upar likhi hai.
    let grahakKaTotal = grahakKaTotalNikalo(order).kul;
    // 12 Dec 2026 jaanch: grahak ka total kabhi minus nahi — warna COD par
    // driver ka wallet ulta BADH jaata (A2)
    if (!isFinite(grahakKaTotal) || grahakKaTotal < 0) {
        console.error(`[kamai] 🔴 order ${orderId}: grahak ka total ${grahakKaTotal} — 0 maana`);
        grahakKaTotal = 0;
    }

    // ---- Driver ki apni kamai, uske type se ----
    const { type, perParcelRate } = await driverKaType(driverId);

    let kamai;
    if (type === 'affiliate') {
        kamai = affiliateKaHissa(deliveryCharge) + tip;   // tax PawanVeg ka
    } else if (type === 'perParcel') {
        // Order kitne ka bhi ho, doori kitni bhi ho, tip kitni bhi ho —
        // usko sirf apna tay rate milta hai. Free delivery par bhi milta hai.
        kamai = perParcelRate;
        if (perParcelRate <= 0) {
            console.error(`[kamai] order ${orderId}: driver ${driverId} perParcel hai par ` +
                `uska perParcelRate 0 hai — panel mein rate daalna baaki hai`);
        }
    } else {
        kamai = 0;   // salary — order par koi kamai nahi
    }

    // ---- Wallet ka badlav ----
    const rakam = cod ? (kamai - grahakKaTotal) : kamai;

    // Online par salary driver ka kuch banta hi nahi — bekaar entry mat banao
    if (rakam === 0) {
        return `kuch-nahi-banta (${type})`;
    }

    const entry = {
        id: `driver_${orderId}`,
        data: {
            order_id: orderId,
            amount: rakam,
            isTopUp: rakam > 0,
            payment_method: cod ? 'COD' : (order.payment_method || 'online'),
            transactionUser: 'driver',
            driverEarningType: type,
            // 25 Oct 2026: note driver app ki screen par dikhta hai — English
            note: cod
                ? `Cash order — collected from customer (your earning ₹${kamai} kept)`
                : 'Order earning',
        },
    };

    return await ekBaarKamaiDo({ userId: driverId, badlav: rakam, entries: [entry] });
}

// ============================================================================
//  TRIGGER — order "Order Completed" hote hi
// ============================================================================
exports.onOrderCompletedEarnings = functions
    .region(REGION)
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        // 🔴 THOK-KAAM KA TAALA (27 Aug 2026)
        //  Hazaron purane order ek saath seedha Firestore se theek karne ke
        //  liye. `.env` mein THOK_BAND=1 hote hi ye trigger bilkul chup —
        //  na kamai, na paisa. Kaam khatam hote hi .env se HATANA zaroori hai.
        if (process.env.THOK_BAND === '1') {
            // Chup mat raho. 27 Aug 2026 ko ye taala live par chadha reh gaya
            // tha aur 5 din tak 21 dukaano ki kamai, cashback aur saare order
            // notification band rahe — bina kisi nishaan ke. Ab har baar log
            // mein cheekhta hai, taaki dobara chhupa na rahe.
            console.error(`[THOK_BAND] 🔴 TAALA ABHI LAGA HUA HAI — dukaan aur driver ki kamai band hai. .env mein THOK_BAND=0 karke deploy karo.`);
            return null;
        }

        const orderId = context.params.orderID;

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;
        const before = change.before.exists ? change.before.data() : null;

        if (after.status !== 'Order Completed') return null;
        // Status sach mein badla ho tabhi — warna har chhote update par chalega
        if (before && before.status === after.status) return null;

        // Ek ka fail hona doosre ko na rok de — isliye alag-alag try
        //
        // Setting na padh paye to 'band' — yaani restaurant ko poora paisa.
        // Jaan-boojh kar: shak ki haalat mein commission NA lena behtar hai,
        // kyunki galti se kaata hua paisa wapas karna padta hai.
        let tareeka = 'band';
        try {
            const s = await firestore.collection('settings').doc('AdminCommission').get();
            tareeka = commissionKaTareeka(s.data());
        } catch (e) {
            console.error(`[kamai] order ${orderId}: AdminCommission setting nahi padh paye - ${e.message}`);
        }

        // ====================================================================
        //  12 Dec 2026 jaanch (A2/A3): paisa ORDER BANTE WAQT ki copy se
        // --------------------------------------------------------------------
        //  `order_paisa/<orderId>` (orderPaisa.js) mein order bante hi paise
        //  wale field, server ka commission aur coupon ki jaanch rakh li jaati
        //  hai. Dukaan/driver ne baad mein order par kuch bhi likha ho
        //  (`products`, `specialDiscount`, `platformFee`...) — kamai usse nahi
        //  badalti. Purane order (copy nahi) pehle jaise chalte hain.
        // ====================================================================
        let paisaOrder = after;
        let jaanch = {};
        try {
            const orderPaisa = require('./orderPaisa');
            const { order: o, copy } = await orderPaisa.paisaWalaOrder(orderId, after);
            paisaOrder = o;
            if (copy && copy.coupon && typeof copy.coupon.maxChhoot === 'number') {
                jaanch.couponHadd = copy.coupon.maxChhoot;
            }
        } catch (e) {
            // Copy padh hi na paye to order ke field se (pehle jaisa) — kamai
            // chhootna usse bura hai. Log mein cheekh.
            console.error(`[kamai] 🔴 order ${orderId}: order_paisa nahi padh paye, order ke field maane - ${e.message}`);
        }

        // Wallet order: paisa sach mein kata tha? (`walletSpendForOrder` ki entry)
        // Bina kate paise ke order par dukaan ko kamai nahi — haath se dekho.
        let dukaanKoDo = true;
        if (String(paisaOrder.payment_method || '').toLowerCase() === 'wallet') {
            const kata = await firestore.collection('wallet').doc(`spend_${orderId}`).get();
            if (!kata.exists) {
                dukaanKoDo = false;
                await kamaiRoko(orderId, 'vendor', 'wallet order par spend_ entry nahi — grahak ka paisa kata hi nahi');
            }
        }

        if (dukaanKoDo) {
            try {
                const kya = await dukaanKiKamai(orderId, paisaOrder, tareeka, jaanch);
                console.log(`[kamai] order ${orderId}: dukaan -> ${kya} (commission: ${tareeka})`);
            } catch (e) {
                console.error(`[kamai] order ${orderId}: dukaan ki kamai fail - ${e.message}`);
            }
        }

        try {
            const kya = await driverKiKamai(orderId, paisaOrder);
            console.log(`[kamai] order ${orderId}: driver -> ${kya}`);
        } catch (e) {
            console.error(`[kamai] order ${orderId}: driver ki kamai fail - ${e.message}`);
        }

        return null;
    });

// ============================================================================
//  DOORSTEP QR KA SUDHAAR — jab paisa "delivered" ke BAAD aaya ho
// ----------------------------------------------------------------------------
//  Aam haalat mein driver pehle paisa leta hai, phir "delivered" dabata hai —
//  tab tak order par `doorQrPaid` lag chuka hota hai aur upar wala hisaab khud
//  hi sahi rasta le leta hai.
//
//  Par ulta bhi ho sakta hai: driver ne "delivered" daba diya aur paisa 10
//  second baad aaya. Tab tak COD wali entry ban chuki hogi — driver ke wallet
//  se khaane ka paisa ghat chuka hoga, jabki asal mein wo paisa uske paas
//  aaya hi nahi.
//
//  Ye function wahi theek karta hai, ek hi nayi entry se:
//      ghata hua paisa wapas  +  online wali kamai
//
//  `doorQr.js` ise sirf usi haalat mein bulata hai. Do baar chalane par kuch
//  nahi hoga — pehchan `driver_<orderId>_qr` hai aur `ekBaarKamaiDo()` pehle
//  se maujood entry dekh kar ruk jaata hai.
// ============================================================================
exports.doorQrSudhaar = async function (orderId, order) {
    const driverId = order.driverID;
    if (!driverId) return 'driver-nahi';

    // COD wali entry bani hi nahi (kamai abhi tak chali hi nahi) to sudhaarne
    // ko kuch nahi — order poora hone par hisaab khud sahi rasta lega.
    const codSnap = await firestore.collection('wallet').doc(`driver_${orderId}`).get();
    if (!codSnap.exists) return 'kamai-abhi-hui-hi-nahi';

    const purani = Number((codSnap.data() || {}).amount || 0);

    const deliveryCharge = naMinus(order.deliveryCharge);
    const tip = naMinus(order.tip_amount);

    // 4 Oct 2026: online order par driver ko WAHI milta hai jo uske type se
    // banta hai — bilkul `driverKiKamai()` jaisa. Pehle yahan hamesha
    // delivery charge + tip jud jaata tha: salary driver (sab yahi hain) ko
    // muft ka paisa, aur perParcel ka rate gayab.
    const { type, perParcelRate } = await driverKaType(driverId);
    let onlineKamai;
    if (type === 'affiliate') {
        // Free delivery par grahak se delivery charge aur tip liye hi nahi
        // gaye the, isliye dene ko kuch nahi (upar `driverKiKamai()` ka note).
        onlineKamai = order.isFreeDelivery === true ? 0 : (affiliateKaHissa(deliveryCharge) + tip);   // tax PawanVeg ka
    } else if (type === 'perParcel') {
        onlineKamai = perParcelRate;
    } else {
        onlineKamai = 0;   // salary
    }

    // Jo entry bani thi (COD wali) uski jagah online wali — farak hi jodo.
    // perParcel ka rate order se bada ho to COD wali entry PLUS mein bhi ho
    // sakti hai, isliye ab sirf "minus" par nahi rukte.
    if (Math.abs(onlineKamai - purani) < 0.005) return 'kuch-badalna-nahi';

    return await ekBaarKamaiDo({
        userId: driverId,
        badlav: onlineKamai - purani,
        entries: [
            {
                id: `driver_${orderId}_qr`,
                data: {
                    order_id: orderId,
                    amount: onlineKamai - purani,
                    isTopUp: onlineKamai - purani > 0,
                    payment_method: 'UPI QR',
                    transactionUser: 'driver',
                    note: 'Paid by QR at the door — earning added',
                },
            },
        ],
    });
};

// ============================================================================
//  RUKA HUA PAISA CHUKANE KE LIYE (1 Sep 2026)
// ----------------------------------------------------------------------------
//  27 Aug ko `THOK_BAND` ka taala live par chadha reh gaya tha, isliye 5 din
//  tak kisi dukaan ya driver ki kamai gayi hi nahi. Wo purana paisa chukane
//  ke liye ye function `tools/ruka-paisa-chukao.js` se bulaye jaate hain.
//
//  🔴 Jaan-boojh kar WAHI function export kiye ja rahe hain jo asli trigger
//  chalata hai — nayi nakal likhne par hisaab do jagah do tarah ka ho jaata,
//  aur paise ke kaam mein wo sabse mehngi galti hoti hai. Har entry ka id
//  pehle se tay hai (`vendor_order_<orderId>` / `driver_<orderId>`), isliye
//  script kitni bhi baar chale, paisa ek hi baar jaata hai.
// ============================================================================
exports.dukaanKiKamai = dukaanKiKamai;
exports.driverKiKamai = driverKiKamai;
exports.commissionKaTareeka = commissionKaTareeka;

// ============================================================================
//  CANCEL WALE HISAAB KE LIYE (2 Sep 2026)
// ----------------------------------------------------------------------------
//  `cancelSettlement.js` ko driver ka hisaab lagana padta hai jab grahak ne
//  parcel liya hi nahi. Wahan COD ka cash driver ke paas aaya hi nahi, isliye
//  poora `driverKiKamai()` nahi chalta — sirf uski kamai wali line chahiye.
//
//  🔴 Jaan-boojh kar YAHI helper export kiye ja rahe hain. Wahan tax ya type
//  ka hisaab dobara likhne par do jagah do hisaab ho jaate, aur paise ke kaam
//  mein wo sabse mehngi galti hoti hai (yahi baat `ruka-paisa-chukao.js` ke
//  liye upar bhi likhi hai).
// ============================================================================
exports.ank = ank;
exports.subTotalNikalo = subTotalNikalo;
exports.chhootNikalo = chhootNikalo;
exports.kamaiRoko = kamaiRoko;
exports.grahakKaTotalNikalo = grahakKaTotalNikalo;
exports.taxLagao = taxLagao;
exports.driverKaType = driverKaType;
exports.affiliateKaHissa = affiliateKaHissa;
exports.ekBaarKamaiDo = ekBaarKamaiDo;
