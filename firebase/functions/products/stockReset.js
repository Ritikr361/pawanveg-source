// ============================================================================
//  "AAJ KHATAM" WALE ITEM ROZ SUBAH WAPAS MENU PAR — 2 Sep 2026
// ----------------------------------------------------------------------------
//  KYUN
//
//  Dukaan app ki "Aaj Khatam" screen se item band hota hai (paneer nahi aaya,
//  aata khatam). Us waqt do cheezein likhi jaati hain:
//      publish     : false        -> grahak ke menu se turant gayab
//      aajKhatamSe : abhi ka waqt -> "ye sirf AAJ ke liye band hai" ka nishaan
//
//  Par band karna aasan hai, **wapas chalu karna yaad rakhna mushkil**. Bina
//  is function ke item hafton menu se gayab reh jaata aur dukaan ko pata bhi
//  nahi chalta — yaani rok-thaam ka faida ulta nuksaan ban jaata.
//
//  Ye function roz **subah 5 baje (IST)** chalta hai aur un sab item ko wapas
//  menu par le aata hai. Dukaan subah dukaan kholti hai to poora menu chalu
//  milta hai. Jo aaj bhi nahi hai, use dobara ek tap mein band kar degi.
//
// ----------------------------------------------------------------------------
//  🔴 SIRF `aajKhatamSe` WALE ITEM — YE SABSE ZAROORI BAAT HAI
//
//  Sirf `publish == false` dekh kar chalte to ye function un item ko bhi menu
//  par wapas le aata jo dukaan ne **hamesha ke liye hataye** the (purani dish,
//  ab banati hi nahi). Wo har subah chup-chaap wapas aa jaate, aur dukaan ko
//  khabar tak na hoti — grahak wo cheez order kar leta jo banti hi nahi.
//
//  Isliye query `aajKhatamSe` par hai. "Manage Products" wala purana switch ye
//  nishaan lagata hi nahi, isliye us se band kiya hua item yahan aata hi nahi.
//
// ----------------------------------------------------------------------------
//  SUBAH 5 BAJE HI KYUN
//
//  Dukaanein raat 10-11 baje tak chalti hain (55% order shaam 6-10 baje aate
//  hain). Aadhi raat 12 baje chalate to jo item raat 11 baje khatam hua wo ek
//  ghante baad hi menu par wapas aa jaata — aur us raat ke aakhri order us par
//  aa jaate. 5 baje tak koi dukaan khuli nahi hoti, isliye wo waqt surakshit
//  hai.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const REGION = 'asia-south1';

/** Ek baar mein itne se zyada nahi — batch ki hadd 500 hai */
const EK_BAAR_MEIN = 400;

exports.stockReset = functions
    .region(REGION)
    .runWith({ timeoutSeconds: 300 })
    .pubsub
    .schedule('0 5 * * *')
    .timeZone('Asia/Kolkata')
    .onRun(async () => {
        if (process.env.STOCK_RESET_OFF === '1') {
            console.log('[stock] STOCK_RESET_OFF=1 — band hai');
            return null;
        }

        let kul = 0;
        let chakkar = 0;

        // Jab tak nishaan wale item milte rahein. Har chakkar mein nishaan mit
        // jaata hai, isliye agli query mein wahi item dobara nahi aate — koi
        // cursor sambhalne ki zaroorat nahi.
        while (chakkar < 20) {
            chakkar++;

            const mile = await firestore
                .collection('vendor_products')
                .where('aajKhatamSe', '!=', null)
                .limit(EK_BAAR_MEIN)
                .get();

            if (mile.empty) break;

            const batch = firestore.batch();
            for (const doc of mile.docs) {
                batch.update(doc.ref, {
                    publish: true,
                    aajKhatamSe: admin.firestore.FieldValue.delete(),
                });
            }
            await batch.commit();

            kul += mile.size;
            console.log(`[stock] chakkar ${chakkar}: ${mile.size} item wapas menu par`);

            if (mile.size < EK_BAAR_MEIN) break;
        }

        console.log(`[stock] ho gaya — kul ${kul} item wapas menu par aaye`);
        return null;
    });

// ============================================================================
//  HAATH SE CHALANE KE LIYE
// ----------------------------------------------------------------------------
//  `tools/test-stock-reset.js` isi function ka andar wala kaam bulata hai,
//  taaki jaanch asli code par ho — uski nakal par nahi.
// ============================================================================
exports.abhiChalao = async function () {
    let kul = 0;
    let chakkar = 0;

    while (chakkar < 20) {
        chakkar++;
        const mile = await firestore
            .collection('vendor_products')
            .where('aajKhatamSe', '!=', null)
            .limit(EK_BAAR_MEIN)
            .get();

        if (mile.empty) break;

        const batch = firestore.batch();
        for (const doc of mile.docs) {
            batch.update(doc.ref, {
                publish: true,
                aajKhatamSe: admin.firestore.FieldValue.delete(),
            });
        }
        await batch.commit();
        kul += mile.size;
        if (mile.size < EK_BAAR_MEIN) break;
    }

    return kul;
};
