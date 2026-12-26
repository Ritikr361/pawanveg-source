// ============================================================================
//  ORDER KHATAM HOTE HI DRIVER KI LIST SE HATAO — 2 Oct 2026
// ----------------------------------------------------------------------------
//  KYA HO RAHA THA
//
//  Driver ke `users` doc par `inProgressOrderID` mein uske chalte order hote
//  hain. Order cancel hone par koi bhi use wahan se nahi hatata tha — na
//  grahak app, na dukaan app, na panel. Driver app mein cancel order dikhte
//  rehte the (Sandeep Parmar ne pakda).
//
//  2 Oct 2026 ko live par 8 driver, 17 atki entry mili (Ramesh Chohan ki 6,
//  June tak purani). Haath se saaf ki gayi.
//
//  ⚠️ Ye sirf dikhne ki baat nahi thi: `delivery.js` aur `autoChase.js` us
//  driver ko "busy" maan kar chhod dete hain jiski `inProgressOrderID` khaali
//  na ho. Yaani atka cancel order driver ko naye order milne se rok raha tha.
//
// ----------------------------------------------------------------------------
//  ILAAJ
//
//  Status Cancelled / Rejected / Completed hote hi, jis bhi driver ki list mein
//  ye order ho, wahan se hata do. `driverID` par bharosa nahi — atki entry
//  aise driveron par bhi mili jinka naam order par tha hi nahi (order kisi
//  aur ko chala gaya ya driverID null ho gaya). Isliye `array-contains` se
//  dhoondhte hain.
//
//  Paise ke trigger (`cancelSettlement.js`) se alag rakha hai, taaki
//  THOK_BAND ka taala is safai ko na roke.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const KHATAM = ['Order Cancelled', 'Order Rejected', 'Order Completed'];

exports.driverListSaaf = functions
    .region('asia-south1')
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        const orderId = context.params.orderID;

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;
        const before = change.before.exists ? change.before.data() : null;

        if (!KHATAM.includes(after.status)) return null;
        // Status sach mein badla ho tabhi - warna har chhote update par chalega
        if (before && before.status === after.status) return null;

        for (const field of ['inProgressOrderID', 'orderRequestData']) {
            try {
                const snap = await firestore.collection('users')
                    .where(field, 'array-contains', orderId).get();
                for (const d of snap.docs) {
                    await d.ref.update({
                        [field]: admin.firestore.FieldValue.arrayRemove(orderId),
                    });
                    console.log(`[driverListSaaf] order ${orderId} (${after.status}): ` +
                        `${d.id} ki ${field} se hataya`);
                }
            } catch (e) {
                console.error(`[driverListSaaf] order ${orderId}: ${field} saaf nahi hui - ${e.message}`);
            }
        }
        return null;
    });

// ============================================================================
//  ATKI "NAYE ORDER" REQUEST SAAF — 25 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: "kuch order drivers ke app mein continue baje ja rahe hain."
//  Sandeep aur Hitesh ki `orderRequestData` mein 19 Oct ke do order pade the
//  (status abhi bhi "Driver Pending", 6 din). Driver app list ke har order ko
//  NAYA maan kar ghanti bajata hai — isliye ghanti kabhi rukti hi nahi.
//
//  Upar wala `driverListSaaf` sirf order KHATAM hone par hatata hai, aur ye
//  order kabhi khatam hue hi nahi. Live par jo sweeper chalta hai wo purana
//  us-central1 wala hai (delivery.js wala asia-south1 deploy nahi — region ka
//  jhanjhat, FIREBASE notes dekho) aur wo request ki list nahi chhedta.
//
//  Ye alag scheduled function hai — dispatch ko chhoota NAHI, sirf driver ki
//  list se wo id hatata hai jo ab us driver ke liye zinda offer nahi hai:
//    - order hi nahi mila
//    - status "Driver Pending" nahi (accept/cancel/kuch aur ho chuka)
//    - offer kisi AUR driver ko gaya hai (driverRequestedTo / pendingDriverId)
//    - offer 10 min se purana (driverRequestedAt; na ho to createdAt se 60 min)
//  Order ka status/paisa kuch nahi chhedta.
// ============================================================================
const PURANI_REQUEST_MIN = 10;

async function atkiRequestSaafKaro(abMs, dryRun) {
    const nateeja = { driver: 0, hataye: [] };
    const snap = await firestore.collection('users').where('role', '==', 'driver').get();
    for (const d of snap.docs) {
        const reqs = d.data().orderRequestData;
        if (!Array.isArray(reqs) || reqs.length === 0) continue;
        nateeja.driver++;
        const hatao = [];
        for (const id of reqs) {
            const o = (await firestore.collection('restaurant_orders').doc(String(id)).get()).data();
            let kyun = null;
            if (!o) kyun = 'order nahi mila';
            else if (o.status !== 'Driver Pending') kyun = `status ${o.status}`;
            else {
                const kisko = o.driverRequestedTo || o.pendingDriverId;
                const kab = o.driverRequestedAt && o.driverRequestedAt.toMillis ? o.driverRequestedAt.toMillis() : null;
                const bana = o.createdAt && o.createdAt.toMillis ? o.createdAt.toMillis() : null;
                if (kisko && kisko !== d.id) kyun = 'offer kisi aur driver ko';
                else if (kab !== null && abMs - kab > PURANI_REQUEST_MIN * 60000) kyun = `offer ${Math.round((abMs - kab) / 60000)} min purana`;
                else if (kab === null && bana !== null && abMs - bana > 60 * 60000) kyun = 'offer ka waqt nahi, order 60 min se purana';
            }
            if (kyun) hatao.push({ id: String(id), kyun });
        }
        if (hatao.length === 0) continue;
        for (const h of hatao) {
            nateeja.hataye.push(`${d.data().firstName || d.id}: ${h.id.slice(0, 8)} (${h.kyun})`);
            console.log(`[atkiRequestSaaf] ${d.id} ki orderRequestData se ${h.id} hataya — ${h.kyun}`);
        }
        if (!dryRun) {
            await d.ref.update({
                orderRequestData: admin.firestore.FieldValue.arrayRemove(...hatao.map((h) => h.id)),
            });
        }
    }
    return nateeja;
}

exports.atkiRequestSaaf = functions
    .region('asia-south1')
    .pubsub
    .schedule('every 5 minutes')
    .timeZone('Asia/Kolkata')
    .onRun(async () => {
        if (process.env.ATKI_REQUEST_SAAF_OFF === '1') return null;
        await atkiRequestSaafKaro(Date.now(), false);
        return null;
    });

exports._atkiRequestSaafKaro = atkiRequestSaafKaro;
