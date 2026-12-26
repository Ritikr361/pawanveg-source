/*
 * Naye order par `isPosOrder` ki mohar lagata hai.
 *
 * ================================ WAJAH ================================
 *
 * Panel ki order list (admin/resources/views/orders/index.blade.php) ye query
 * chalati hai:
 *
 *     collection('restaurant_orders').where('isPosOrder', '==', false)
 *
 * Firestore aise documents ko CHHOD deta hai jinme wo field HAI HI NAHI.
 * Aur grahak ki app order banate waqt ye field likhti nahi — wo tab judta hai
 * jab koi order ko POORA dobara likhta hai (driver lagna, panel se edit, etc.).
 *
 * Natija: jis order ko koi haath nahi lagata, wo panel mein KABHI dikhta hi nahi.
 *
 * 20 Aug 2026 ko naapa gaya: pichhle 60 din mein **138 order** aise chhupe rahe,
 * kul **Rs 32,713** ke. Unme 29 to abhi bhi "Order Placed" par pade the —
 * yaani grahak ne order kiya aur kisi ne dekha tak nahi.
 *
 * ============================== ILAAJ KYUN YAHAN ==============================
 *
 * Panel ki query badalne ki koshish ki thi (shart hata kar) — par usse poore
 * 6,148 order kheenchne padte hain (16.7 second) aur list khaali aa jaati hai.
 * Aur app badalne ka matlab hai Play Store par naya version, jo sab tak
 * pahunchne mein hafte lagte hain.
 *
 * Isliye sabse sahi jagah yahi hai: order bante hi server khud mohar laga deta
 * hai. Na panel chhedna padta hai, na app update.
 *
 * Ye jaan-boojh kar sirf tab likhta hai jab field GAYAB ho — POS wale order
 * (jinme `true` hota hai) ko haath nahi lagata.
 */

const functions = require('firebase-functions');
const admin = require('firebase-admin');

exports.stampNewOrder = functions.firestore
  .document('restaurant_orders/{orderID}')
  .onCreate(async (snap, context) => {
    const data = snap.data();

    // Pehle se mohar hai to kuch nahi karna (POS ke order `true` hote hain).
    if (data && Object.prototype.hasOwnProperty.call(data, 'isPosOrder')) {
      return null;
    }

    try {
      await snap.ref.update({ isPosOrder: false });
      console.log('[orderStamp] Order #' + context.params.orderID + ' par isPosOrder:false laga diya');
    } catch (err) {
      // Chup-chaap chhod do — mohar na lagne se order kharab nahi hota,
      // bas panel ki list mein nahi dikhega. Crash karke order ka koi
      // aur kaam rokna theek nahi.
      console.error('[orderStamp] mohar nahi lag payi #' + context.params.orderID, err);
    }

    return null;
  });
