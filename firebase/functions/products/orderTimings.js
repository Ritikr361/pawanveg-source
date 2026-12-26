// ============================================================================
//  Har order ka waqt-hisaab — kis status par kab pahuncha
// ----------------------------------------------------------------------------
//  KYUN CHAHIYE:
//  Order alert par bahut mehnat lagi hai (tez ghanti, poori screen, hamesha
//  chalne wali service). Par ye pata lagane ka koi tarika hi nahi tha ki wo
//  SACH MEIN kaam kar raha hai ya nahi.
//
//  Asli sawaal ek hi hai: **dukaan ne order kitni der mein accept kiya?**
//  10 second matlab alert pahuncha. 8 minute matlab kisi ne notification
//  dekha hi nahi - aur us dukaan ke phone par kuch gadbad hai.
//
//  Dikkat ye thi ki order par sirf `createdAt` hota hai. Kab accept hua, ye
//  kahin likha hi nahi jaata tha.
//
// ----------------------------------------------------------------------------
//  ALAG COLLECTION KYUN (`order_timings`), ORDER PAR KYUN NAHI
//
//  Order par ek bhi field likhte hi uspar lage SAARE function dobara jag
//  jaate hain (dispatch, notification, refund, credits). Khaas kar dispatch -
//  wo "Order Accepted" dekh kar dobara driver dhoondhne lag sakta tha.
//
//  Isliye waqt alag collection mein likhte hain. Order ko haath hi nahi
//  lagate, to kuch dobara chalta hi nahi.
//
// ----------------------------------------------------------------------------
//  PEHLA WAQT HI SAHI MAANTE HAIN
//
//  Cloud Function ek hi badlaav par do baar chal sakta hai (Google khud
//  dobara koshish karta hai). Aise mein doosri baar ka waqt thoda baad ka
//  hoga aur hisaab galat ho jayega. Isliye transaction ke andar dekhte hain -
//  wo waqt pehle se likha hai to chhod dete hain.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

/** Status ka naam -> kis field mein waqt likhna hai */
const KAUNSA_FIELD = {
    'Order Placed': 'placedAt',
    'Order Accepted': 'acceptedAt',
    'Order Rejected': 'rejectedAt',
    'Driver Pending': 'driverPendingAt',
    'Driver Accepted': 'driverAcceptedAt',
    'Driver Rejected': 'driverRejectedAt',
    'Order Shipped': 'shippedAt',
    'In Transit': 'inTransitAt',
    'Order Completed': 'completedAt',
    'Order Cancelled': 'cancelledAt',
};

exports.orderTimings = functions
    .region('asia-south1')
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        const orderId = context.params.orderID;

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;
        const before = change.before.exists ? change.before.data() : null;

        const status = after.status;
        // Status sach mein badla ho tabhi - warna har chhote update par chalega
        if (before && before.status === status) return null;

        const field = KAUNSA_FIELD[status];
        if (!field) return null;   // koi anjaan status - chhod do

        const ref = firestore.collection('order_timings').doc(orderId);

        try {
            await firestore.runTransaction(async (t) => {
                const snap = await t.get(ref);
                const pehle = snap.exists ? (snap.data() || {}) : {};

                // Pehla waqt hi sahi - dobara chale to chhod do
                if (pehle[field]) return;

                t.set(ref, {
                    orderId: orderId,
                    vendorID: String(after.vendorID || ''),
                    authorID: String(after.authorID || ''),
                    // Order kab bana - hisaab isi se shuru hota hai
                    createdAt: after.createdAt || null,
                    lastStatus: status,
                    [field]: admin.firestore.Timestamp.now(),
                }, { merge: true });
            });
        } catch (e) {
            // Ye sirf report ke liye hai - iske fail hone se order ka kaam
            // nahi rukna chahiye. Isliye error sirf log karte hain.
            console.error(`[timings] order ${orderId} (${status}): ${e.message}`);
        }

        return null;
    });
