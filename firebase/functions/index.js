const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');

// Cloud Function ke andar service-account key ki zaroorat nahi hoti —
// Firebase khud hi apne project ka access de deta hai.
// (Original code mein ./serviceAccountKey.json maanga ja raha tha, hata diya.)
//
// ===========================================================================
//  21 Aug 2026 — NOTIFICATION KYUN NAHI JA RAHE THE
//
//  Har notification par ye error aa raha tha:
//      messaging/mismatched-credential
//
//  Matlab: "jis pehchaan se bhej rahe ho aur jis phone ka pata diya hai, wo
//  dono ek hi project ke nahi hain."
//
//  Jaanch ka nichod (dono taraf se ek hi token par):
//    - Firebase Console se bheja  -> phone par AA GAYA  ✅
//    - Cloud Function se bheja    -> mismatched-credential  ❌
//
//  Yaani token bilkul sahi tha. Gadbad function ki taraf thi. Aur yahi error
//  PURANE `deliveryDispatch` se bhi aa raha tha (jo mahinon se chal raha hai)
//  — isliye notification shayad kabhi theek se kaam kare hi nahi.
//
//  `admin.initializeApp()` bina kuch bataye project ka ANDAZA lagata hai.
//  Ab hum use saaf-saaf project ka naam de rahe hain, taaki andaze ki koi
//  gunjaish hi na rahe.
// ===========================================================================
const PROJECT_ID =
  process.env.GCLOUD_PROJECT ||
  process.env.GCP_PROJECT ||
  (process.env.FIREBASE_CONFIG ? JSON.parse(process.env.FIREBASE_CONFIG).projectId : null) ||
  'pawanveg-official';

admin.initializeApp({ projectId: PROJECT_ID });
console.log('[init] Admin SDK is project par chal raha hai:', PROJECT_ID);

const orderNotifications = require('./products/orderNotifications');
const refund = require('./products/refund');
const walletCredits = require('./products/walletCredits');
const orderTimings = require('./products/orderTimings');
const wallet = require('./products/wallet');
const earnings = require('./products/earnings');
const cancelSettlement = require('./products/cancelSettlement');
const stockReset = require('./products/stockReset');
const orderItemRemoval = require('./products/orderItemRemoval');
const razorpayOrder = require('./products/razorpayOrder');
const paymentGuard = require('./products/paymentGuard');
const doorQr = require('./products/doorQr');
const whatsapp = require('./products/whatsapp');
const autoChase = require('./products/autoChase');
const dailyReport = require('./products/dailyReport');
const dashboard = require('./products/dashboard');

// ============================================================================
//  🔴 12 Dec 2026 jaanch (A7): `deliveryDispatch` + `driverRequestSweeper`
//  YAHAN SE EXPORT NAHI HOTE.
// ----------------------------------------------------------------------------
//  Live dispatch us-central1 mein `D:\pawanveg-2o\cloud-functions` se chalta
//  hai (pendingDriverId wala). Ye purana asia-south1 wala yahan export rehta
//  to `firebase deploy --only functions` se DO dispatcher ban jaate aur driver
//  ko ek hi order do baar jaata. File (`products/delivery.js`) sirf padhne /
//  purane hisaab ke liye rakhi hai — wapas jodna ho to pehle live wala band
//  karna.
//
//  ⚠️ Is folder se deploy HAMESHA naam lekar: `--only functions:a,functions:b`.
//  Bina naam ke deploy is codebase mein na hone wale function mitane ka
//  prompt deta hai.
// ============================================================================
// const delivery = require('./products/delivery');
// exports.deliveryDispatch = delivery.dispatch;
// exports.driverRequestSweeper = delivery.driverRequestSweeper;

// Order ke status badalne par notification bhejne wala function.
// Pehle ye kaam app khud karta tha aur uske liye Firebase ki master chaabi
// ek public URL se download karta tha — ab woh zaroorat khatam.
exports.orderNotifications = orderNotifications.orderNotifications;

// Order reject/cancel hone par grahak ka paisa apne aap wapas.
// Pehle ye kaam dukaan ka APP karta tha - jo suraksha ke niyam lagne ke baad
// ruk gaya tha (aur ruka hua bhi chup-chaap tha, kisi ko dikhta nahi tha).
exports.refundOnOrderCancel = refund.refundOnOrderCancel;

// Order poora hone par grahak ka cashback aur referral ka paisa.
// Pehle ye DRIVER ke app se hota tha - uska net chala jaye ya app band ho
// jaye to grahak ka cashback kabhi aata hi nahi tha.
exports.onOrderCompleted = walletCredits.onOrderCompleted;

// Har order ka waqt-hisaab (kis status par kab pahuncha).
// Isse pata chalta hai ki dukaan ne order kitni der mein accept kiya —
// yaani order ka alert sach mein kaam kar raha hai ya nahi.
exports.orderTimings = orderTimings.orderTimings;

// ============================================================================
//  WALLET — ab poora server par (products/wallet.js)
//
//  Pehle app KHUD `wallet_amount` likhta tha, isliye koi bhi grahak apna
//  balance jitna marzi bada kar sakta tha. Ab app wallet ko haath bhi nahi
//  lagata — sirf ye chaar function bulata hai. Isi wajah se ab Firestore ke
//  niyam mein `wallet_amount` par taala lag paya hai.
// ============================================================================
// 12 Dec 2026 jaanch: order ke paise ki pakki copy (A2/A4), bina kate paise
// wale wallet order ka pehredaar (A3), gift card Razorpay se (B2), dukaan ka
// withdraw (C3).
exports.orderPaisaCopy = require('./products/orderPaisa').orderPaisaCopy;
// 14 Dec 2026 — purane grahak app se "Pay Now" do baar dabne par bana dohra COD order cancel
exports.dohraOrderRoko = require('./products/dohraOrder').dohraOrderRoko;
exports.walletOrderPehredaar = require('./products/walletOrderGuard').walletOrderPehredaar;
exports.giftCardBuyWithRazorpay = wallet.giftCardBuyWithRazorpay;   // gift card Razorpay se
exports.vendorWithdrawRequest = wallet.vendorWithdrawRequest;       // dukaan ka paisa nikalne ki request

exports.walletTopUp = wallet.walletTopUp;                     // Razorpay se paisa daalna
exports.walletSpendForOrder = wallet.walletSpendForOrder;     // order ka paisa katna
exports.giftCardRedeem = wallet.giftCardRedeem;               // gift card bhunana
exports.giftCardBuyWithWallet = wallet.giftCardBuyWithWallet; // wallet se gift card lena
exports.driverWithdrawRequest = wallet.driverWithdrawRequest; // driver ka paisa nikalne ki request

// ============================================================================
//  DUKAAN AUR DRIVER KI KAMAI — ab server par (products/earnings.js)
//
//  Pehle dono apps khud apne phone par hisaab laga kar wallet likhte the.
//  App fail ho jaye to unhe paisa milta hi nahi tha. Aur `wallet_amount` par
//  taala lagne ke baad ye dono kaam chup-chaap toot chuke the.
//
//  Ab order "Order Completed" hote hi ye function apne aap dono ki kamai
//  daal deta hai.
// ============================================================================
exports.onOrderCompletedEarnings = earnings.onOrderCompletedEarnings;

// ============================================================================
//  ORDER CANCEL PAR PAISE KA FAISLA (products/cancelSettlement.js) — 2 Sep 2026
//
//  Grahak ne parcel liya hi nahi, par khana ban chuka tha aur trip ho chuki
//  thi. Pehle iska poora nuksaan DUKAAN par padta tha: kamai milti nahi thi,
//  aur upar se panel uske wallet se kaat bhi leta tha.
//
//  Ab (Sachin ka faisla, 2 Sep 2026):
//    - dukaan ko wahi kamai jo order poora hone par milti (commission ghata kar)
//    - driver ko poora delivery charge
//    - nuksaan Pawanveg ka — hisaab `order_losses` mein
//
//  `galatKatautiWapas` pehredaar hai: kisi bhi panel se dukaan ke wallet se wo
//  purani galat katauti hui, to turant wapas kar deta hai.
// ============================================================================
exports.settlementOnOrderCancel = cancelSettlement.settlementOnOrderCancel;
exports.galatKatautiWapas = cancelSettlement.galatKatautiWapas;

// ============================================================================
//  ORDER KHATAM HOTE HI DRIVER KI LIST SAAF (products/driverListSaaf.js) — 2 Oct 2026
//
//  Cancel order driver ki `inProgressOrderID` mein atke reh jaate the — app mein
//  dikhte the, aur driver "busy" maana jaata tha isliye naye order nahi milte.
// ============================================================================
exports.driverListSaaf = require('./products/driverListSaaf').driverListSaaf;
// 25 Oct 2026: driver ki list mein atke purane offer (ghanti band nahi hoti thi) — har 5 min
exports.atkiRequestSaaf = require('./products/driverListSaaf').atkiRequestSaaf;

// Dukaan khud order banaye (7 Oct 2026) — mobile se grahak, aawaz se item, aur order.
const dukaanOrder = require('./products/dukaanOrder');
exports.dukaanGrahakDhundho = dukaanOrder.dukaanGrahakDhundho;
exports.dukaanAawazSeItem = dukaanOrder.dukaanAawazSeItem;
exports.dukaanOrderBanao = dukaanOrder.dukaanOrderBanao;

// ============================================================================
//  "AAJ KHATAM" WALE ITEM ROZ SUBAH WAPAS (products/stockReset.js) — 2 Sep 2026
//
//  Dukaan app ki "Aaj Khatam" screen se item band hota hai (paneer nahi aaya).
//  Band karna aasan hai, wapas chalu karna yaad rakhna mushkil — bina iske
//  item hafton menu se gayab reh jaata.
//
//  Roz subah 5 baje (IST) sirf un item ko wapas laata hai jin par `aajKhatamSe`
//  ka nishaan hai. Hamesha ke liye hataye hue item ko haath nahi lagata.
// ============================================================================
exports.stockReset = stockReset.stockReset;

// ============================================================================
//  ORDER MEIN SE ITEM HATANA (products/orderItemRemoval.js) — 2 Sep 2026
//
//  Pehle ek bhi item na hone par dukaan ko POORA order cancel karna padta tha.
//  Ab wo item nikal kar baaki order aage badh jaata hai.
//
//  Dukaan ka app sirf `itemHatao: [<id>]` likhta hai — rakam ka koi hisaab
//  wahan nahi hota. Naya total yahan banta hai (`earnings.js` ka wahi
//  `grahakKaTotalNikalo()`), grahak ko batata hai, aur prepaid ho to farak
//  wapas karta hai.
// ============================================================================
exports.orderItemRemoval = orderItemRemoval.orderItemRemoval;

// ============================================================================
//  RAZORPAY KA ORDER — ab panel se nahi (products/razorpayOrder.js)
//
//  Payment shuru karne ke liye app panel ko bulata tha. Wahi ek kaam poore
//  app ko panel se baandhe hue tha — panel band to payment band, aur kisi ko
//  APK dene se pehle domain + SSL + hosting ka poora intezaam.
//
//  Ab wo kaam yahan hota hai. App panel ko bulata hi nahi.
// ============================================================================
exports.razorpayCreateOrder = razorpayOrder.razorpayCreateOrder;

// ============================================================================
//  PAISE KA PEHREDAAR (products/paymentGuard.js) — 31 Aug 2026
// ----------------------------------------------------------------------------
//  Razorpay se paisa katne ke BAAD order banane ka kaam phone karta hai
//  (cart_controller.dart -> handlePaymentSuccess -> placeOrder). Beech mein
//  net gaya ya app band hui to paisa kat jaata tha aur order banta hi nahi —
//  aur server ko iski khabar tak nahi hoti thi.
//
//  Do asli mamle pakde gaye: 30 Aug ko ₹345 (Ujjwal Panwar) aur 26 Aug ko
//  ₹345 (Sine Sine — jisne phir wahi order COD se DOBARA diya, yaani do baar
//  paisa diya).
//
//  Ab har payment se pehle ek parchi banti hai, aur `paymentSweeper` har 5
//  minute dekhta hai ki us paise ka order bana ya nahi. Na bana to paisa
//  grahak ke wallet mein chala jaata hai aur Sachin ko WhatsApp par khabar.
//
//  Ye webhook par nirbhar NAHI hai — sweeper khud Razorpay se poochta hai.
//
//  BAND KARNE KE SWITCH:
//    .env PAYMENT_GUARD_OFF=1          -> poora band
//    .env PAYMENT_GUARD_SIRF_KHABAR=1  -> paisa apne aap na daale, sirf khabar
// ============================================================================
exports.paymentSweeper = paymentGuard.paymentSweeper;

// ============================================================================
//  DARWAZE PAR QR SE PAISA (products/doorQr.js)
//
//  COD order par grahak delivery ke waqt online dena chahe to driver ke app
//  mein usi rakam ka UPI QR ban jaata hai, aur paisa aate hi apne aap tick
//  lag jaata hai. Rakam server khud order se nikalta hai — app se aayi hui
//  rakam kabhi nahi mani jaati.
//
//  `razorpayWebhook` khula URL hai, isliye wo har request ka signature
//  jaanchta hai. Razorpay dashboard mein ye do event lagane hain:
//  qr_code.credited aur qr_code.closed.
// ============================================================================
exports.doorQrCreate = doorQr.doorQrCreate;    // QR banao
exports.doorQrCheck = doorQr.doorQrCheck;      // paisa aaya ya nahi
exports.doorQrCancel = doorQr.doorQrCancel;    // grahak mana kare to band karo
exports.razorpayWebhook = doorQr.razorpayWebhook;

// ============================================================================
//  WHATSAPP PAR GRAHAK SE BAAT (products/whatsapp.js)
//
//  Grahak WhatsApp par likhta hai -> Claude uske order ka haal dekh kar
//  jawab deta hai. Wahi kaam jo abhi haath se hota hai.
//
//  ⚠️ Do pehre yaad rakhna (dono .env mein):
//    - WHATSAPP_TEST_NUMBERS bhara ho to bot SIRF unhi numbers ko jawab
//      deta hai. Testing khatam hone tak ise bhara hi rakhna.
//    - `whatsappOrderUpdate` (proactive message) tabhi chalta hai jab
//      WHATSAPP_UPDATES_ON=1 ho. Default: BAND.
//
//  Bot kuch BADAL nahi sakta - uske saare tool sirf padhte hain. Refund /
//  cancel / paisa jaisa koi bhi kaam `support_tickets` mein ticket ban kar
//  Sachin ke paas aata hai.
// ============================================================================
exports.whatsappWebhook = whatsapp.whatsappWebhook;         // grahak ka message aane par
exports.whatsappOrderUpdate = whatsapp.whatsappOrderUpdate; // order ka status badalne par

// ============================================================================
//  AUTO-PILOT (26 Aug 2026) — jo kaam office karta tha
// ----------------------------------------------------------------------------
//  orderChaseSweeper (har minute):
//    - dukaan ne accept nahi kiya  -> 3 min yaad dilao, 6 min dobara,
//                                     8 min apne aap cancel (refund.js paisa
//                                     wapas karta hai, ye nahi)
//    - driver nahi mil raha        -> 5 min grahak ko sach batao, 8 min saare
//                                     khaali driver ko bulao, 12 min dobara
//
//  dailyReport (roz subah 8 baje IST):
//    - kal ka poora hisaab Sachin ke WhatsApp par + `daily_reports` mein
//
//  🔴 Dono paisa KHUD nahi chhute. Cancel par sirf status badalta hai; paisa
//     wapas karne ka kaam wahi purana `refundOnOrderCancel` karta hai.
//
//  BAND KARNE KE SWITCH:
//    .env AUTO_PILOT_OFF=1              -> peecha band
//    .env DAILY_REPORT_OFF=1            -> report band
//    settings/AutoPilot { on: false }   -> peecha band (panel se)
//    settings/AutoPilot { cancelKaro }  -> sirf auto-cancel band/chalu
//                                          (shuru mein FALSE rakha hai)
// ============================================================================
exports.orderChaseSweeper = autoChase.orderChaseSweeper;

// Driver ki location chalu order ke dauraan ruk jaye to use khabar (4 Oct 2026)
exports.locationPehredaar = require('./products/locationPehredaar').locationPehredaar;
exports.dailyReport = dailyReport.dailyReport;

// ============================================================================
//  LIVE DASHBOARD — phone par khulne wala ek page
// ----------------------------------------------------------------------------
//  Sab kuch ek jagah: aaj ka haal, abhi atke hue order, auto-pilot ne kya
//  kiya, WhatsApp par kya bheja, kis se kya baat hui, khule ticket.
//
//  🔴 Is page par grahak ke NAAM AUR NUMBER dikhte hain, aur Cloud Function ka
//     URL public hota hai. Isliye `.env` ke `DASHBOARD_KEY` ke bina wo khulta
//     hi nahi. Wo key kabhi screenshot ya WhatsApp mein baahar mat jaane dena.
//
//  Ye page sirf PADHTA hai — yahan se kuch badla nahi ja sakta.
// ============================================================================
exports.dashboard = dashboard.dashboard;

// Grahak app se share kiye product ka link (/p/<id>) — preview + Play Store
exports.productLink = require('./products/shareLink').productLink;

// Naya dukaan/rider: manzoori tak dukaan grahak se chhupi, manzoori par wapas
const nayaPartner = require('./products/nayaPartner');
exports.nayiDukaanChhupao = nayaPartner.nayiDukaanChhupao;
exports.partnerManzoor = nayaPartner.partnerManzoor;

// Rider ka kharcha: Master Admin Accept kare to wallet mein +rakam (ek hi baar)
exports.driverKharchaManzoor = require('./products/driverKharcha').driverKharchaManzoor;

// ============================================================================
//  Auth user delete karna
// ----------------------------------------------------------------------------
//  ⚠️ YAHAN EK BADI SURAKSHA KI KHAAMI THI — ab band hai.
//
//  Pehle ismein koi pehchaan ki jaanch thi HI NAHI. Function seedha
//  `data.uid` uthata aur us aadmi ka Firebase account uda deta tha.
//
//  Matlab: is duniya ka koi bhi aadmi (ya app ka koi bhi grahak) ek chhoti si
//  request bhej kar KISI KA BHI account mita sakta tha — admin ka, saare
//  driver ka, saari dukaanon ka. Bina login ke bhi. URL public hota hai.
//  Ye galti CodeCanyon ke original code se aayi thi.
//
//  AB DO HI LOG KAR SAKTE HAIN:
//    1. Admin (panel) — kisi ka bhi account. Panel ke token par `admin: true`
//       ka nishaan hota hai (FirebaseAdmin.php dekho).
//    2. Koi bhi aadmi — sirf APNA account ("delete my account" wala button).
//
//  Jaancha gaya: teeno app (grahak/dukaan/driver) sirf apna hi uid bhejte
//  hain — `deleteAuthUser(FireStoreUtils.getCurrentUid())`. Isliye is rok se
//  app ka koi kaam nahi rukta.
//
//  DOOSRI GALTI JO SAATH MEIN THEEK HUI:
//  Pehle error hone par bhi function 200 (theek hai) lautata tha, bas message
//  badal jaata tha. App use "ho gaya" samajh leta tha aur user ko lagta tha
//  account mit gaya — jabki wo waise ka waisa pada rehta tha. Ab galti hone
//  par saaf error jaata hai.
// ============================================================================
exports.deleteUser = functions.https.onCall(async (data, context) => {
    const uid = data && data.uid;

    if (!uid || typeof uid !== 'string') {
        throw new functions.https.HttpsError('invalid-argument', 'uid chahiye');
    }

    // Bina login ke koi baat nahi
    if (!context.auth) {
        throw new functions.https.HttpsError('unauthenticated', 'Pehle login karo');
    }

    const adminHai = context.auth.token && context.auth.token.admin === true;
    const apnaHiHai = context.auth.uid === uid;

    if (!adminHai && !apnaHiHai) {
        console.warn(
            `deleteUser ROKA: ${context.auth.uid} ne ${uid} ka account mitane ki koshish ki`
        );
        throw new functions.https.HttpsError(
            'permission-denied',
            'Aap sirf apna hi account mita sakte hain'
        );
    }

    try {
        await admin.auth().deleteUser(uid);
        console.log(`Account mita diya: ${uid} (${adminHai ? 'admin ne' : 'khud'})`);
        return { success: true };
    } catch (error) {
        // Account pehle se maujood nahi hai to ise galti nahi maanenge —
        // app dobara koshish kare to wo bhi "ho gaya" hi hai.
        if (error && error.code === 'auth/user-not-found') {
            console.log(`Account pehle se nahi tha: ${uid}`);
            return { success: true };
        }
        console.error('Account mitane mein galti:', error);
        throw new functions.https.HttpsError('internal', 'Account mit nahi paya');
    }
});

// ---------------------------------------------------------------------------
//  Khelo & Jeeto + Creator Club (16 Oct 2026) — products/khelo.js, KHELO-DATA.md
// ---------------------------------------------------------------------------
const khelo = require('./products/khelo');
exports.kheloGameKhatam = khelo.kheloGameKhatam;   // game khatam → coins (hadd ke andar)
exports.kheloStreak = khelo.kheloStreak;           // roz app khule → streak, 7ve din bonus
exports.kheloRedeem = khelo.kheloRedeem;           // coins → inaam (₹ wallet mein)
exports.creatorReelSubmit = khelo.creatorReelSubmit; // reel ka link
exports.creatorReelPaisa = khelo.creatorReelPaisa;   // panel Approve → wallet mein ₹
exports.kheloOrderCoins = khelo.kheloOrderCoins;     // order deliver → coins

// 16 Oct 2026: Driver Mission & Inaam — order gino, target par bonus/gift (panel Approve)
const driverMission = require('./products/driverMission');
exports.driverMissionGinti = driverMission.driverMissionGinti; // order deliver → driver ki ginti + inaam
exports.driverInaamPaisa = driverMission.driverInaamPaisa;     // panel Approve → wallet mein ₹

// 18 Nov 2026: driver aur grahak ka number chhupa kar call (NUMBER-MASKING-PLAN.md)
const maskedCall = require('./products/maskedCall');
exports.maskedCall = maskedCall.maskedCall;             // app se call lagao
exports.maskedCallStatus = maskedCall.maskedCallStatus; // Exotel se call ka nateeja

// 16 Dec 2026: dukaan + driver ka paisa apne aap bank mein (Cashfree Payouts)
// Poora hisaab products/autoPayout.js ke upar. settings/autoPayout.chalu = false
// rehne tak kuch nahi bhejta.
const autoPayout = require('./products/autoPayout');
exports.payoutKhaataJodo = autoPayout.payoutKhaataJodo;       // app: bank/UPI jodo
exports.payoutKhaataDekho = autoPayout.payoutKhaataDekho;     // app: mera khaata
exports.autoPayoutRaat = autoPayout.autoPayoutRaat;           // roz 11 PM list
exports.autoPayoutManzoori = autoPayout.autoPayoutManzoori;   // panel Approve -> bhejo
exports.autoPayoutPehredaar = autoPayout.autoPayoutPehredaar; // har 15 min nateeja/dobara
exports.cashfreePayoutWebhook = autoPayout.cashfreePayoutWebhook; // Cashfree payout ka webhook
exports.autoPayoutAtkaFaisla = autoPayout.autoPayoutAtkaFaisla; // panel: atka item ka faisla
