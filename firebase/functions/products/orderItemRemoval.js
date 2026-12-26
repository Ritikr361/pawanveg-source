// ============================================================================
//  ORDER MEIN SE ITEM HATANA — "AADHA ORDER" (2 Sep 2026)
// ----------------------------------------------------------------------------
//  SACHIN NE KYA KAHA (2 Sep 2026)
//
//  "Grahak ne 10 chapati, 1 matar paneer, 1 raita mangaya — par unme se koi
//   ek-do item available nahi hote, to store ko POORA order cancel karna
//   padta hai. Iska bhi koi solution batao."
//
//  Poora order cancel karne ka nateeja:
//    - baaki item ka dhandha bhi gaya
//    - grahak ka poora khana gaya (usne shayad ek hi cheez ke liye order kiya
//      hi nahi tha)
//    - order "fail" ki ginti mein chala gaya — aur fail rate pehle hi 24% hai
//
//  Ab dukaan app se wo item nikal sakti hai aur **baaki order aage badh jaata
//  hai**. Grahak ko naya total bata diya jaata hai; pasand na aaye to wo apne
//  app se khud cancel kar sakta hai (ye suvidha pehle se hai).
//
// ----------------------------------------------------------------------------
//  KAAM KAISE BANTA HAI
//
//    Dukaan ka app  ->  order par sirf `itemHatao: [<cart line ke id>]` likhta
//                       hai. Rakam ka koi hisaab wahan NAHI hota.
//    Ye function    ->  item nikalta hai, NAYA TOTAL banata hai, grahak ko
//                       batata hai, aur prepaid ho to farak wapas karta hai.
//
//  🔴 Naya total app mein banana sabse badi galti hoti. Poora jod
//     (subtotal, chhoot ka ratio, product/order/delivery/packaging/platform
//     tax, delivery charge, tip) `customer/constant.dart` ke `totalAmountData`
//     mein hai. Use dukaan ke app mein dobara likhte to do jagah do hisaab ho
//     jaate — wahi galti jisse `refund.js` bhi bachta hai ("jo liya wahi
//     wapas, dobara hisaab nahi").
//
//     Isliye yahan wahi ek jod chalta hai jo `earnings.js` mein hai —
//     `grahakKaTotalNikalo()`. Wo bhi usi Dart wale hisaab ka tarjuma hai, aur
//     driver ke COD hisaab mein pehle se chal raha hai.
//
// ----------------------------------------------------------------------------
//  EK ORDER PAR EK HI BAAR — JAAN-BOOJH KAR
//
//  `hataayeGayeItem` ek baar likh jaye, to us order par dobara kuch nahi hota.
//
//  Wajah paise ki hai. Dukaan ko item hatane ka kaam order LETE WAQT karna hai
//  (naye order ke parde par). Baar-baar hatane dete to har baar refund ka naya
//  hisaab banta, aur "kitna pehle wapas ho chuka hai" ka hisaab rakhna padta —
//  wahi jagah hai jahan paisa do baar nikal jaata hai.
//
//  Dukaan se galti ho jaye to sahi kaam "Reject" hai — grahak ko poora paisa
//  wapas mil jaata hai.
//
// ----------------------------------------------------------------------------
//  KAB TAK HATA SAKTE HAIN
//
//  Sirf `Order Placed` par. Uske baad khana ban chuka hota hai ya driver nikal
//  chuka hota hai — us waqt daam badalna grahak ke saath dhokha hai.
//
// ----------------------------------------------------------------------------
//  PAISA
//
//  COD     : kuch wapas nahi karna — grahak ne diya hi nahi. `totalAmount`
//            ghat gaya, isliye driver ab kam cash lega aur uska COD wala
//            hisaab (`earnings.js`) apne aap sahi ho jayega.
//  Prepaid : farak grahak ke wallet mein wapas. Id `itemhatao_<orderId>` —
//            ek order par ek hi baar.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();
// Seedha modular import — emulator ka admin-proxy `admin.firestore.Timestamp/FieldValue` nahi deta
const { Timestamp, FieldValue } = require('firebase-admin/firestore');

const earnings = require('./earnings');
const walletCredits = require('./walletCredits');
const orderNotifications = require('./orderNotifications');
const orderPaisa = require('./orderPaisa');

const REGION = 'asia-south1';

/** Item sirf itne der tak hataya ja sakta hai */
const HATANE_WALE_STATUS = ['Order Placed'];

/** Rakam ka farak isse kam ho to refund nahi (dashamlav ka kachra) */
const CHHOTI_RAKAM = 0.5;

/** Naam ki list banao — "Matar Paneer aur Raita" */
function naamJodo(list) {
    const naam = list.map((p) => p.name).filter(Boolean);
    if (naam.length === 0) return 'kuch item';
    if (naam.length === 1) return naam[0];
    return naam.slice(0, -1).join(', ') + ' aur ' + naam[naam.length - 1];
}

exports.orderItemRemoval = functions
    .region(REGION)
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        // Wahi taala jo earnings.js aur walletCredits.js par hai — thok-kaam
        // ke waqt paisa bilkul nahi chalna chahiye. Chup nahi rehte, kyunki
        // 27 Aug 2026 ko ye taala 5 din live par chadha reh gaya tha aur kisi
        // ko pata hi nahi chala.
        if (process.env.THOK_BAND === '1') {
            console.error('[THOK_BAND] 🔴 TAALA LAGA HUA HAI — item hatane ka kaam bhi band hai. ' +
                '.env mein THOK_BAND=0 karke deploy karo.');
            return null;
        }

        const orderId = context.params.orderID;

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;

        const hatao = Array.isArray(after.itemHatao) ? after.itemHatao.filter(Boolean) : [];
        if (hatao.length === 0) return null;

        const orderRef = change.after.ref;

        // ====================================================================
        //  🔴 12 Dec 2026 jaanch (A1): SIRF mojooda order par, naya likha hua
        // --------------------------------------------------------------------
        //  Pehle ye order BANTE waqt bhi chalta tha. Koi "razorpay" likh kar
        //  ₹50,000 ka order banata aur saath mein `itemHatao` laga deta — to
        //  farak ka ₹49,999 seedha wallet mein. Ab:
        //    - naya order (create) -> kuch nahi, maang hata do
        //    - pehle se `itemHatao` tha (wahi purani maang) -> kuch nahi
        //  (Rules bhi create par `itemHatao` mana karte hain — ye doosra pehra.)
        // ====================================================================
        const before = change.before && change.before.exists ? (change.before.data() || {}) : null;
        if (!before) {
            console.error(`[itemHatao] 🔴 order ${orderId}: order BANTE waqt hi itemHatao likha tha — andekha, maang hata rahe hain`);
            await orderRef.update({ itemHatao: FieldValue.delete() });
            return null;
        }
        const pehleKi = Array.isArray(before.itemHatao) ? before.itemHatao.filter(Boolean) : [];
        if (pehleKi.length > 0) return null;   // wahi purani maang — pehli baar hi nipat chuki/nipat rahi

        // ---- Paise wale field order BANTE waqt ki copy se (A2) ----
        // Dukaan ne `products` ya `totalAmount` baad mein badle hon to unse
        // refund/total nahi banta. Copy na ho (purana order) to order se.
        let copy = null;
        try {
            copy = await orderPaisa.copyPadho(orderId);
        } catch (e) {
            console.error(`[itemHatao] order ${orderId}: order_paisa nahi padh paye - ${e.message}`);
            throw e;   // paise ka kaam — andaze se nahi; Google dobara chalayega
        }
        const paisaOrder = orderPaisa.copySeOrder(after, copy);

        // ---- Ek order par ek hi baar ----
        // Copy mein bhi dekhte hain — dukaan/driver ka app order POORA set()
        // karta hai aur `hataayeGayeItem` mita deta hai (JAANCH C1).
        const pehleHataye = (Array.isArray(after.hataayeGayeItem) && after.hataayeGayeItem.length > 0) ||
            (copy && Array.isArray(copy.hataayeGayeItem) && copy.hataayeGayeItem.length > 0);
        if (pehleHataye) {
            console.error(`[itemHatao] order ${orderId}: is order par pehle hi item hataye ja chuke hain. ` +
                `Dobara nahi hoga — sahi kaam "Reject" hai. Nayi maang hata rahe hain.`);
            await orderRef.update({ itemHatao: FieldValue.delete() });
            return null;
        }

        // ---- Ab bahut der ho chuki ----
        if (!HATANE_WALE_STATUS.includes(after.status)) {
            console.error(`[itemHatao] order ${orderId}: status "${after.status}" hai — ab item nahi hat sakta ` +
                `(khana ban chuka hai ya driver nikal chuka hai). Maang hata rahe hain.`);
            await orderRef.update({ itemHatao: FieldValue.delete() });
            return null;
        }

        const puraneProducts = paisaOrder.products || [];
        const hataneWale = puraneProducts.filter((p) => hatao.includes(p.id));
        const bacheProducts = puraneProducts.filter((p) => !hatao.includes(p.id));

        if (hataneWale.length === 0) {
            console.log(`[itemHatao] order ${orderId}: jo id bheji gayi wo order mein hai hi nahi — kuch nahi kiya`);
            await orderRef.update({ itemHatao: FieldValue.delete() });
            return null;
        }

        // ====================================================================
        //  SAARE ITEM HAT GAYE -> order hi cancel
        // --------------------------------------------------------------------
        //  Khaali order aage badhne dena sabse bura nateeja hota: driver
        //  bulaya jaata, khana kuch hota nahi, aur grahak ko ₹0 ka parcel
        //  milta.
        //
        //  `cancelFault: 'restaurant'` isliye ki khana bana hi nahi — yahan
        //  dukaan ko paisa nahi banta (`cancelSettlement.js` wahi dekhta hai).
        //  Grahak ka paisa `refundOnOrderCancel` apne aap wapas kar dega.
        // ====================================================================
        if (bacheProducts.length === 0) {
            console.log(`[itemHatao] order ${orderId}: saare item hat gaye — order cancel kar rahe hain`);
            await orderRef.update({
                status: 'Order Cancelled',
                cancelFault: 'restaurant',
                cancelNote: 'Dukaan ke paas koi item nahi tha',
                itemHatao: FieldValue.delete(),
            });
            return null;
        }

        // ---- Naya total ----
        //
        // Purana total wahi maante hain jo order par likha hai — yaani jo
        // grahak ne sach mein dekha aur diya. Use dobara hisaab se nahi
        // banate (`refund.js` wali hi soch).
        const puranaTotal = earnings.ank(paisaOrder.totalAmount);
        let nayaTotal = earnings.grahakKaTotalNikalo(
            Object.assign({}, paisaOrder, { products: bacheProducts })
        ).kul;

        // 4 Oct 2026: hadd. Coupon/special discount rupaye mein tay hote hain
        // aur bache saamaan se bade ho sakte hain — tab naya total MINUS aata
        // tha aur farak (refund) grahak ke diye paise se bhi zyada. Ab naya
        // total 0 se kam nahi, purane se zyada nahi; refund kabhi diye hue se
        // zyada nahi.
        if (!isFinite(nayaTotal) || nayaTotal < 0) {
            console.error(`[itemHatao] 🔴 order ${orderId}: naya total ${nayaTotal} aaya — 0 maan rahe hain`);
            nayaTotal = 0;
        }
        if (nayaTotal > puranaTotal) nayaTotal = puranaTotal;
        nayaTotal = Math.round(nayaTotal * 100) / 100;

        const farak = Math.max(0, Math.min(puranaTotal, puranaTotal - nayaTotal));

        const hataayeGayeItem = hataneWale.map((p) => ({
            id: p.id || '',
            name: p.name || '',
            quantity: earnings.ank(p.quantity),
            price: earnings.ank(p.price),
        }));

        // Copy pehle — wahi "ek hi baar" ka pakka nishaan hai (order wala
        // dukaan ka app mita sakta hai)
        if (copy) {
            await orderPaisa.copyMeinItemHatao(orderId, { products: bacheProducts, totalAmount: nayaTotal, hataayeGayeItem });
        }

        await orderRef.update({
            products: bacheProducts,
            totalAmount: nayaTotal,
            hataayeGayeItem,
            itemHataneKaWaqt: Timestamp.now(),
            itemHatao: FieldValue.delete(),
        });

        console.log(`[itemHatao] order ${orderId}: ${hataneWale.length} item hataye ` +
            `(${naamJodo(hataneWale)}). Total ${puranaTotal} -> ${nayaTotal}`);

        // ====================================================================
        //  PREPAID — farak wapas
        // --------------------------------------------------------------------
        //  COD par kuch nahi karna: grahak ne paisa diya hi nahi. `totalAmount`
        //  ghat chuka hai, isliye driver ab kam cash lega aur uska COD hisaab
        //  apne aap sahi ho jayega.
        // ====================================================================
        const cod = String(paisaOrder.payment_method || '').toLowerCase() === 'cod'
            || String(paisaOrder.payment_method || '') === '';

        if (!cod && farak > CHHOTI_RAKAM) {
            try {
                const nat = await walletCredits.ekBaarPaisaJodo(
                    `itemhatao_${orderId}`,
                    after.authorID,
                    farak,
                    {
                        order_id: orderId,
                        payment_method: 'Wallet',
                        note: `${naamJodo(hataneWale)} nahi tha — utna paisa wapas`,
                    }
                );
                console.log(`[itemHatao] order ${orderId}: grahak ko Rs ${farak} wapas -> ${nat}`);
            } catch (e) {
                console.error(`[itemHatao] order ${orderId}: refund fail - ${e.message}`);
            }
        }

        // ====================================================================
        //  GRAHAK KO BATANA — ye sabse zaroori hissa hai
        // --------------------------------------------------------------------
        //  Bina bataye daam badalna grahak ke saath dhokha hai. Isliye ye kaam
        //  fail bhi ho jaye to log mein cheekhna chahiye.
        // ====================================================================
        const naam = naamJodo(hataneWale);
        const sandesh = cod
            ? `${naam} aaj nahi hai, isliye order se hata diya gaya. Ab aapko sirf Rs ${Math.round(nayaTotal)} dene hain. Baaki order aa raha hai.`
            : `${naam} aaj nahi hai, isliye order se hata diya gaya. Rs ${Math.round(farak)} aapke wallet mein wapas daal diye gaye hain. Baaki order aa raha hai.`;

        try {
            const token = (after.author || {}).fcmToken;
            const gaya = await orderNotifications.pushRaw(
                token,
                'Order mein badlav',
                sandesh,
                { orderId, type: 'item_hataya' }
            );
            if (!gaya) {
                console.error(`[itemHatao] order ${orderId}: 🔴 grahak ko notification NAHI gaya ` +
                    `(token ${token ? 'tha' : 'hai hi nahi'}). Grahak ko daam badalne ka pata nahi chalega.`);
            }
        } catch (e) {
            console.error(`[itemHatao] order ${orderId}: 🔴 notification fail - ${e.message}`);
        }

        return null;
    });

// Jaanch ke liye
exports._jaanch = { naamJodo, HATANE_WALE_STATUS, CHHOTI_RAKAM };
