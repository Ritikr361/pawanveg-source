// ============================================================================
//  RIDER KA KHARCHA — company ke kaam mein diya cash (8 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: driver kabhi dukaan ko payment karta hai ya kisi aur kaam mein
//  company ka paisa kharch karta hai. Wo driver app ke Wallet se request
//  banata hai (`driver_expenses`, status 'pending'). Master Admin se:
//
//    Accept → status 'approved' → YAHI function: wallet_amount + rakam
//             (driver ka karz ghata: −₹1000 tha, ₹200 kharche → −₹800) aur
//             wallet history mein entry. EK HI BAAR (pehredaar `expense_<id>`).
//    Reject → status 'rejected' → kuch nahi. Wallet jaisa tha waisa.
//
//  App sirf 'pending' bana sakta hai (firestore.rules). Status sirf admin
//  (Master Admin service account) badalta hai.
//
//  ⚠️ Driver ke wallet ka roz haath se hisaab hota hai — ye entry bhi usi
//     hisaab mein dikhegi (purane panel ki wallet history mein bhi).
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const REGION = 'asia-south1';

exports.driverKharchaManzoor = functions.region(REGION).firestore
    .document('driver_expenses/{id}')
    .onUpdate(async (change, context) => {
        const pehle = change.before.data() || {};
        const ab = change.after.data() || {};
        if (pehle.status === 'approved' || ab.status !== 'approved') return null;

        const id = context.params.id;
        const driverId = String(ab.driverId || '');
        const rakam = Number(ab.amount || 0);
        if (!driverId || !isFinite(rakam) || rakam <= 0) {
            console.error(`[kharcha] ${id}: driver ya rakam galat (${driverId}, ${ab.amount}) — wallet nahi chhua`);
            return null;
        }

        const pehredaarRef = firestore.collection('wallet').doc(`expense_${id}`);
        const userRef = firestore.collection('users').doc(driverId);

        const nateeja = await firestore.runTransaction(async (t) => {
            const p = await t.get(pehredaarRef);
            if (p.exists) return 'pehle-ho-chuka';
            const u = await t.get(userRef);
            if (!u.exists) return 'driver-nahi-mila';

            const abhi = Number((u.data() || {}).wallet_amount || 0);
            t.update(userRef, { wallet_amount: (isFinite(abhi) ? abhi : 0) + rakam });
            t.set(pehredaarRef, {
                id: `expense_${id}`,
                user_id: driverId,
                amount: rakam,
                isTopUp: true,
                payment_method: 'Expense',
                payment_status: 'success',
                transactionUser: 'driver',
                note: `Company expense approved${ab.note ? ': ' + String(ab.note).slice(0, 120) : ''}`,
                expenseId: id,
                date: admin.firestore.Timestamp.now(),
            });
            t.update(change.after.ref, { walletDone: true, walletEntryId: `expense_${id}` });
            return 'ho-gaya';
        });

        console.log(`[kharcha] ${id}: driver ${driverId} +₹${rakam} → ${nateeja}`);
        return null;
    });
