// ============================================================================
//  NAYA PARTNER / RIDER — manzoori tak dukaan chhupi (8 Oct 2026)
// ----------------------------------------------------------------------------
//  Dukaan aur driver app mein ab "Register" ka poora raasta hai
//  (lib/app/naya_partner/). Naya account `applicationStatus: 'pending'` aur
//  `active: false` ke saath banta hai; team call karke purane panel se
//  `active: true` karti hai.
//
//  Dikkat: grahak app zone ki SAARI dukaanein dikhata hai — avedan wali dukaan
//  (jiski abhi jaanch bhi nahi hui) bhi dikh jaati. Isliye:
//
//    nayiDukaanChhupao — dukaan likhi gayi aur uska malik abhi pending hai
//                        → `zoneId` ko `pendingZoneId` mein rakh do, zoneId ''.
//                        (Grahak app zoneId se hi dukaan dhoondhta hai.)
//    partnerManzoor    — user ka `active` false → true hua aur wo pending tha
//                        → applicationStatus 'approved', aur dukaan ka zoneId
//                        wapas. Rider ke liye bas status.
//
//  Purane partner (applicationStatus hi nahi) par kuch nahi hota.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const REGION = 'asia-south1';

// ============================================================================
//  12 Dec 2026 jaanch (A5): "pending" ki pehchaan sirf ek field par nahi
// ----------------------------------------------------------------------------
//  Pehle sirf `applicationStatus === 'pending'` dekhte the. Malik apne user
//  record se wo field hata/badal deta (rules ab ise rokte hain, par purane
//  rules/purane app ke full set() ka bharosa nahi) to bina manzoori ki dukaan
//  seedha grahakon ko dikhne lagti. Ab:
//    - `active === true` -> manzoor (team ne chalu kiya)
//    - `applicationStatus` 'pending'/'rejected' -> pending
//    - field hi nahi, par Auth account NAYA (PARTNER_FLOW_SHURU ke baad) ->
//      pending. Purane partner (us din se pehle ke) pehle jaise chalte rahein.
//    - `pendingZoneId` pehle se laga hai (ek baar chhupi thi) -> pending
// ============================================================================
const PARTNER_FLOW_SHURU = Date.parse(process.env.PARTNER_FLOW_SHURU || '2026-10-09T00:00:00+05:30');

async function pendingHai(uid, u, vendor) {
    if (u.active === true) return false;
    const st = String(u.applicationStatus || '');
    if (st === 'pending' || st === 'rejected') return true;
    if (st === 'approved') return false;
    if (vendor && vendor.pendingZoneId) return true;
    try {
        const au = await admin.auth().getUser(uid);
        const bana = Date.parse(au.metadata.creationTime || '');
        if (isFinite(bana) && bana >= PARTNER_FLOW_SHURU) {
            console.error(`[nayaPartner] 🔴 ${uid}: applicationStatus '${st}' par account naya hai, active nahi — pending maana`);
            return true;
        }
    } catch (e) {
        console.error(`[nayaPartner] ${uid}: Auth nahi padh paye - ${e.message}`);
    }
    return false;
}

exports.nayiDukaanChhupao = functions.region(REGION).firestore
    .document('vendors/{vendorId}')
    .onWrite(async (change) => {
        if (!change.after.exists) return null;
        const d = change.after.data() || {};
        const zone = d.zoneId || '';
        if (!zone || !d.author) return null;

        const u = (await firestore.collection('users').doc(String(d.author)).get()).data() || {};
        if (!(await pendingHai(String(d.author), u, d))) return null;

        console.log(`[nayaPartner] dukaan ${change.after.id} chhupayi (malik ${d.author} pending), zone ${zone}`);
        await change.after.ref.update({ zoneId: '', pendingZoneId: zone });
        return null;
    });

exports.partnerManzoor = functions.region(REGION).firestore
    .document('users/{uid}')
    .onUpdate(async (change) => {
        const pehle = change.before.data() || {};
        const ab = change.after.data() || {};
        // 12 Dec: `applicationStatus` app ke full set() se mit gaya ho to bhi
        // (khaali) manzoori chalti hai — sirf 'approved'/'rejected' par nahi
        const st = String(ab.applicationStatus || '');
        if (pehle.active === true || ab.active !== true || st === 'approved' || st === 'rejected') return null;
        if (st !== 'pending') {
            const v = ab.vendorID ? ((await firestore.collection('vendors').doc(String(ab.vendorID)).get()).data() || {}) : {};
            if (!v.pendingZoneId) return null;   // purana partner — kuch nahi
        }

        const badlav = {
            applicationStatus: 'approved',
            approvedAt: admin.firestore.FieldValue.serverTimestamp(),
        };
        // 25 Oct 2026: app se register karne wala rider affiliate hai (delivery
        // charge ka 90%, earnings.js AFFILIATE_HISSA). Type na ho to earnings.js
        // use 'salary' maan kar ₹0 deta. Panel se pehle hi type diya ho to wahi rahe.
        if (ab.role === 'driver' && !ab.driverEarningType) badlav.driverEarningType = 'affiliate';
        await change.after.ref.update(badlav);

        if (ab.vendorID) {
            const vRef = firestore.collection('vendors').doc(String(ab.vendorID));
            const v = (await vRef.get()).data() || {};
            if (v.pendingZoneId && !v.zoneId) {
                await vRef.update({ zoneId: v.pendingZoneId, pendingZoneId: admin.firestore.FieldValue.delete() });
            }
        }
        console.log(`[nayaPartner] manzoor: ${change.after.id} (${ab.role})`);
        return null;
    });

exports._jaanch = { pendingHai };
