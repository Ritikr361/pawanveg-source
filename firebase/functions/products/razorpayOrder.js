// ============================================================================
//  RAZORPAY KA ORDER BANANA — ab PANEL se nahi, yahan se
// ----------------------------------------------------------------------------
//  PEHLE KYA THA
//
//  Payment shuru karne ke liye app panel ko bulata tha:
//      POST <PANEL_URL>payments/razorpay/createorder
//      (Admin Panel ka `RazorPayController@createOrderid`)
//
//  Ye poore system ki sabse kamzor kadi thi. App ka **saara data Firestore
//  mein hai** — dukaan, menu, order, wallet, sab. Panel ki zaroorat sirf isi
//  EK kaam ke liye padti thi. Aur uska nateeja ye tha:
//
//    - Panel band ho (ya us PC ka bijli chali jaye) to **payment bilkul band**
//    - Kisi ko APK dene se pehle ek chalta hua panel + domain + SSL chahiye
//    - Har mahine hosting ka kharcha, aur server ka rakhrakhaav alag
//
//  Ek chhote se kaam ke liye itna bada bojh.
//
// ----------------------------------------------------------------------------
//  AB KYA HAI
//
//  Wahi kaam Cloud Function karta hai. App ab panel ko bulata hi nahi —
//  yaani panel ka pata tay karne ki zaroorat hi khatam.
//
//  Panel ab bhi kaam ka hai (menu, dukaan, order manage karne ke liye), par
//  wo ab **sirf Sachin ke browser** ke liye hai. Grahak ke phone ka usse koi
//  lena-dena nahi. Wo local chale ya kahin host ho — app ko farak nahi padta.
//
// ----------------------------------------------------------------------------
//  KAAM BILKUL WAHI HAI JO PANEL KARTA THA
//
//  Ek bhi jaanch kam nahi ki gayi — sab uthaa kar yahan laayi gayi hain:
//
//    1. Pehchan  — bina login ke koi order nahi bana sakta
//    2. Rakam    — number ho, 0 se zyada ho, aur bahut badi na ho
//    3. Chaabi   — key/secret SIRF server se (`functions/.env`), app se
//                  aayi hui koi cheez use nahi hoti
//
//  Fayda ye hua ki pehchan ki jaanch ab **apne aap** hoti hai. Panel mein
//  iske liye Firebase ka token haath se jaanchna padta tha
//  (`FirebaseAdmin::verifyIdToken`) — PHP mein poora JWT khud kholna padta
//  tha. Callable function mein Firebase ye khud kar deta hai aur `context.auth`
//  mein bhroesemand uid de deta hai.
//
// ----------------------------------------------------------------------------
//  ⚠️ SECRET KABHI PHONE TAK NAHI
//
//  Ek zamane mein app khud Firestore se secret padh kar bhejta tha — yaani
//  aapka Razorpay SECRET har grahak ke phone mein hota tha. Wo band ho chuka
//  hai. Yahan bhi wahi niyam: `data` mein app jo bhi bheje, key/secret uthaya
//  jaata hai sirf `.env` se.
//
//  (`razorpayKey` yaani key_id alag baat hai — wo public hoti hai aur
//   checkout ki screen par waise bhi dikhti hai. Sirf SECRET chhupana hai.)
// ============================================================================

const functions = require('firebase-functions/v1');
const paymentGuard = require('./paymentGuard');

const REGION = 'asia-south1';

function must(cond, code, msg) {
    if (!cond) throw new functions.https.HttpsError(code, msg);
}

exports.razorpayCreateOrder = functions.region(REGION).https.onCall(async (data, context) => {
    // ---- 1. Pehchan ----
    // Callable function mein Firebase khud token jaanch chuka hota hai.
    must(context.auth && context.auth.uid, 'unauthenticated',
        'Pehle app mein login karein.');
    const uid = context.auth.uid;

    // ---- 2. Rakam ----
    // Rakam PAISON mein aati hai (100 = ₹1). Ye wahi jaanch hai jo panel
    // karta tha. Razorpay khud bhi ulti-seedhi rakam par mana kar deta hai,
    // par yahan rok dena sasta aur saaf hai.
    const rakam = Number(data && data.amount);
    must(isFinite(rakam) && rakam > 0 && rakam <= 100000000, 'invalid-argument',
        'Rakam theek nahi hai.');

    // Razorpay poora paisa maangta hai, aadha nahi
    const paise = Math.round(rakam);

    const receipt = String((data && data.receipt_id) || '').trim();
    must(receipt.length > 0 && receipt.length <= 40, 'invalid-argument',
        'receipt_id zaroori hai.');

    const currency = String((data && data.currency) || 'INR').toUpperCase();
    must(currency === 'INR', 'invalid-argument', 'Sirf rupaye (INR) chalte hain.');

    // ---- 3. Chaabi — sirf server se ----
    const key = process.env.RAZORPAY_KEY;
    const secret = process.env.RAZORPAY_SECRET;
    if (!key || !secret) {
        // Chup-chaap app wali key par wapas nahi jaate — wahi to purani
        // dikkat thi. Galti saaf dikhni chahiye taaki turant theek ho sake.
        console.error('[razorpay] .env mein RAZORPAY_KEY / RAZORPAY_SECRET nahi mili');
        throw new functions.https.HttpsError('failed-precondition',
            'Razorpay server par set nahi hai. Admin se kahein.');
    }

    // ---- 4. Razorpay se order banwao ----
    let order;
    try {
        const auth = Buffer.from(`${key}:${secret}`).toString('base64');
        const res = await fetch('https://api.razorpay.com/v1/orders', {
            method: 'POST',
            headers: {
                Authorization: `Basic ${auth}`,
                'Content-Type': 'application/json',
            },
            // ================================================================
            //  `notes` JAAN-BOOJH KAR BHEJA JAATA HAI — 23 Aug 2026
            // ----------------------------------------------------------------
            //  Ye khaali nahi chhodna hai. Razorpay ka niyam hai:
            //
            //    notes bheja hi nahi  ->  jawab mein  "notes": []   (LIST)
            //    notes bheja gaya     ->  jawab mein  "notes": {}   (MAP)
            //
            //  Aur app ka model (`createRazorPayOrderModel.dart`) use hamesha
            //  MAP maan kar padhta hai:
            //
            //      notes: Notes.fromJson(json["notes"])   // Map<String,dynamic> chahiye
            //
            //  List aane par ye wahin type error de deta tha. `catch` use chup-chaap
            //  nigal leta tha aur `null` laut jaata tha — aur app par sirf ye
            //  dikhta tha: **"Something went wrong, please contact admin."**
            //
            //  Isliye log mein order banta hua dikhta tha (status 200) par driver
            //  ka top-up har baar fail hota tha. Do din isi par gaye.
            //
            //  Yahan notes bhejne se app ko haath lagaye bina (naya APK banaye
            //  bina) teeno app ek saath theek ho jaate hain.
            // ================================================================
            body: JSON.stringify({
                amount: paise,
                currency,
                receipt,
                notes: { uid: String(uid), receipt: String(receipt) },
            }),
        });

        order = await res.json();

        if (!res.ok) {
            const kya = (order && order.error && order.error.description) || `HTTP ${res.status}`;
            console.error(`[razorpay] ${uid}: order nahi bana - ${kya}`);
            throw new functions.https.HttpsError('internal',
                `Razorpay ne order nahi banaya: ${kya}`);
        }
    } catch (e) {
        if (e instanceof functions.https.HttpsError) throw e;
        console.error(`[razorpay] ${uid}: Razorpay se baat nahi ho payi - ${e.message}`);
        throw new functions.https.HttpsError('unavailable',
            'Razorpay se baat nahi ho payi. Thodi der baad koshish karein.');
    }

    console.log(`[razorpay] ${uid}: order ${order.id} bana (${paise} paise)`);

    // ---- Parchi likho — paise ke pehredaar ke liye (31 Aug 2026) ----
    //
    // Yahin se pata chalta hai ki "is grahak ne itne ka payment shuru kiya
    // tha". Agar paisa kat gaya par order nahi bana, to `paymentGuard.js` ka
    // sweeper isi parchi ke sahare use pakadta hai aur paisa wallet mein daal
    // deta hai.
    //
    // `await` jaan-boojh kar hai — parchi payment se PEHLE ban jani chahiye,
    // warna wahi khaami reh jayegi jise theek kar rahe hain. `parchiLikho`
    // khud kabhi phenkta nahi, isliye ye grahak ka payment rok nahi sakta.
    await paymentGuard.parchiLikho({
        uid,
        razorpayOrderId: order.id,
        receipt,
        paise,
    });

    // Razorpay ka jawab jaisa ka waisa lautate hain — app ka
    // `CreateRazorPayOrderModel` inhi naamon ko padhta hai (id, entity,
    // amount, amount_paid, amount_due, currency, receipt, status, ...).
    // Isliye app ki taraf model badalne ki zaroorat nahi padi.
    return order;
});
