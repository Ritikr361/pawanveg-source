// ============================================================================
//  DRIVER MISSION & INAAM — riders ka task/reward (16 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: "itne order complete karo to ye bonus, itne karo to gift — phone,
//  earphone, helmet — taki riders ko kaam mein mazaa aaye".
//
//  Order ki ginti SIRF yahan hoti hai (app sirf dikhata hai):
//    restaurant_orders → 'Order Completed' → driver_mission/{driverId} mein +1
//    (roz / rush ke ghante / hafta / kul). Har order ek hi baar
//    (pehredaar driver_mission_orders/{orderId}).
//
//  Target poora → driver_inaam mein 'pending' entry. Paisa APNE AAP NAHI jata:
//    panel Approve → status 'approved' → driverInaamPaisa → wallet_amount + ₹
//    (driverKharcha jaisa, pehredaar wallet/mission_<id>) → status 'paid'.
//    Gift (helmet/phone) → panel Approve → haath se do → 'given'.
//
//  ⚠️ Driver ka hisaab roz haath se hota hai — isliye bonus bina Approve ke
//     wallet mein nahi jata. Approve wali entry wallet history mein dikhegi.
//  ⚠️ Nakli order se mission poora na ho: driver khud ka order nahi ginta,
//     ek grahak ke din mein `ekGrahakRozHadd` (3) se zyada order nahi ginte.
//  Number panel (Driver Missions → Settings) se badlo, code nahi.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();
const { FieldValue, Timestamp } = require('firebase-admin/firestore');

const REGION = 'asia-south1';

// 30 din ka data (16 Oct): poori app ~22 order/din, sabse tez driver ~8/din,
// do driver ~5/din; sabse zyada order shaam 7-10. Usi hisaab se number.
const DEFAULT = {
    chalu: true,
    roz: [
        { id: 'roz5', orders: 5, rupaye: 20 },
        { id: 'roz8', orders: 8, rupaye: 30 },
    ],
    rush: [
        { id: 'dinner', naam: 'Dinner rush', shuru: 19, khatam: 22, orders: 4, rupaye: 20 },
    ],
    hafta: [
        { id: 'hafta35', orders: 35, rupaye: 100 },
    ],
    gift: [
        { id: 'holder', naam: 'Bike mobile holder', orders: 150 },
        { id: 'earphone', naam: 'Earphones', orders: 300 },
        { id: 'helmet', naam: 'Helmet', orders: 600 },
        { id: 'phone', naam: 'Smartphone', orders: 1500 },
    ],
    ekGrahakRozHadd: 3,
};

function ank(v) { const n = Number(v); return isFinite(n) ? n : 0; }
function list(v) { return Array.isArray(v) ? v.filter((m) => m && m.id && ank(m.orders) > 0) : []; }

async function settings() {
    const d = await firestore.collection('driver_mission_settings').doc('main').get();
    return Object.assign({}, DEFAULT, d.exists ? d.data() : {});
}

// ---- IST ka din / ghanta / hafta (khelo.js jaisa) ----
const IST = 5.5 * 60 * 60 * 1000;
function istDin(ms) { return new Date(ms + IST).toISOString().slice(0, 10); }
function istGhanta(ms) { return new Date(ms + IST).getUTCHours(); }
function istHafta(ms) {
    const d = new Date(ms + IST);
    const t = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
    const din = t.getUTCDay() || 7;
    t.setUTCDate(t.getUTCDate() + 4 - din);
    const saal = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
    return `${t.getUTCFullYear()}-W${Math.ceil(((t - saal) / 86400000 + 1) / 7)}`;
}

exports.driverMissionGinti = functions.region(REGION).firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        const after = change.after.exists ? change.after.data() : null;
        if (!after || after.status !== 'Order Completed') return null;
        const before = change.before.exists ? change.before.data() : null;
        if (before && before.status === after.status) return null;

        const driverId = String(after.driverID || '');
        const grahakId = String(after.authorID || '');
        const orderId = context.params.orderID;
        if (!driverId) return null;
        if (driverId === grahakId) {
            console.log(`[mission] ${orderId}: driver ka apna order — nahi gina`);
            return null;
        }

        const s = await settings();
        if (s.chalu === false) return null;

        const ab = Date.now();
        const din = istDin(ab), hafta = istHafta(ab), ghanta = istGhanta(ab);
        const userSnap = await firestore.collection('users').doc(driverId).get();
        const u = userSnap.exists ? userSnap.data() : {};
        // dukaan ka apna driver (vendorID wala) PawanVeg ka nahi — uska wallet bhi app mein nahi dikhta
        if (u.vendorID) {
            console.log(`[mission] ${orderId}: dukaan ka driver ${driverId} — nahi gina`);
            return null;
        }
        const naam = `${u.firstName || ''} ${u.lastName || ''}`.replace(/\s+/g, ' ').trim();
        const phone = String(u.phoneNumber || '');

        const pehredaarRef = firestore.collection('driver_mission_orders').doc(orderId);
        const missionRef = firestore.collection('driver_mission').doc(driverId);
        // grahak ki ID drivers ko na dikhe — isliye alag doc (sirf admin padhta hai)
        const grahakRef = firestore.collection('driver_mission_grahak').doc(driverId);

        const nateeja = await firestore.runTransaction(async (t) => {
            const p = await t.get(pehredaarRef);
            if (p.exists) return 'pehle-gina';
            const m = await t.get(missionRef);
            const x = m.exists ? m.data() : {};
            const g = await t.get(grahakRef);
            const gx = g.exists ? g.data() : {};

            // naya din / hafta → ginti shuru se
            const dinCount0 = x.din === din ? ank(x.dinCount) : 0;
            const dinGrahak = gx.din === din && gx.ginti ? Object.assign({}, gx.ginti) : {};
            const rushCount = x.din === din && x.rushCount ? Object.assign({}, x.rushCount) : {};
            const haftaCount0 = x.hafta === hafta ? ank(x.haftaCount) : 0;
            const kul0 = ank(x.kulCount);

            if (grahakId && ank(dinGrahak[grahakId]) >= ank(s.ekGrahakRozHadd || 3)) {
                t.set(pehredaarRef, { driverId, din, gina: false, reason: 'ek-grahak-hadd', at: FieldValue.serverTimestamp() });
                return 'grahak-hadd';
            }
            if (grahakId) dinGrahak[grahakId] = ank(dinGrahak[grahakId]) + 1;

            const dinCount = dinCount0 + 1, haftaCount = haftaCount0 + 1, kulCount = kul0 + 1;
            const nayeInaam = [];
            const inaam = (id, d) => nayeInaam.push({ id, d });

            list(s.roz).forEach((r) => {
                if (dinCount === ank(r.orders)) {
                    inaam(`roz_${r.id}_${din}_${driverId}`, { type: 'bonus', kind: 'roz', missionId: r.id, period: din,
                        title: `Daily target: ${r.orders} orders`, rupaye: ank(r.rupaye) });
                }
            });
            list(s.rush).forEach((r) => {
                if (ghanta >= ank(r.shuru) && ghanta < ank(r.khatam)) {
                    rushCount[r.id] = ank(rushCount[r.id]) + 1;
                    if (rushCount[r.id] === ank(r.orders)) {
                        inaam(`rush_${r.id}_${din}_${driverId}`, { type: 'bonus', kind: 'rush', missionId: r.id, period: din,
                            title: `${r.naam || 'Rush hour'}: ${r.orders} orders`, rupaye: ank(r.rupaye) });
                    }
                }
            });
            list(s.hafta).forEach((r) => {
                if (haftaCount === ank(r.orders)) {
                    inaam(`hafta_${r.id}_${hafta}_${driverId}`, { type: 'bonus', kind: 'hafta', missionId: r.id, period: hafta,
                        title: `Weekly target: ${r.orders} orders`, rupaye: ank(r.rupaye) });
                }
            });
            list(s.gift).forEach((g) => {
                if (kulCount === ank(g.orders)) {
                    inaam(`gift_${g.id}_${driverId}`, { type: 'gift', kind: 'gift', missionId: g.id, period: 'kul',
                        title: `${g.orders} orders completed`, giftNaam: g.naam || g.id, photo: /^https:\/\//.test(String(g.photo || '')) ? String(g.photo) : '', rupaye: 0 });
                }
            });

            // inaam pehle se bana ho (settings badli) to dobara nahi
            const pehleSe = await Promise.all(nayeInaam.map((n) => t.get(firestore.collection('driver_inaam').doc(n.id))));

            t.set(missionRef, {
                driverId, naam, din, dinCount, rushCount, hafta, haftaCount, kulCount,
                updatedAt: FieldValue.serverTimestamp(),
            });
            t.set(grahakRef, { din, ginti: dinGrahak });
            t.set(pehredaarRef, { driverId, din, gina: true, at: FieldValue.serverTimestamp() });
            nayeInaam.forEach((n, i) => {
                if (pehleSe[i].exists) return;
                t.set(firestore.collection('driver_inaam').doc(n.id), Object.assign({
                    id: n.id, driverId, naam, phone, orderId, status: 'pending', createdAt: FieldValue.serverTimestamp(),
                }, n.d));
            });
            return `din ${dinCount}, hafta ${haftaCount}, kul ${kulCount}, inaam ${nayeInaam.length}`;
        });

        console.log(`[mission] ${orderId}: driver ${driverId} → ${nateeja}`);
        return null;
    });

// Panel ne bonus Approve kiya → driver ke wallet mein ₹ (ek hi baar)
exports.driverInaamPaisa = functions.region(REGION).firestore
    .document('driver_inaam/{id}')
    .onUpdate(async (change, context) => {
        const pehle = change.before.data() || {};
        const ab = change.after.data() || {};
        if (pehle.status === 'approved' || ab.status !== 'approved' || ab.type !== 'bonus') return null;

        const id = context.params.id;
        const driverId = String(ab.driverId || '');
        const rakam = ank(ab.rupaye);
        if (!driverId || rakam <= 0 || rakam > 5000) {
            console.error(`[mission] ${id}: driver ya rakam galat (${driverId}, ${ab.rupaye}) — wallet nahi chhua`);
            return null;
        }

        const pehredaarRef = firestore.collection('wallet').doc(`mission_${id}`);
        const userRef = firestore.collection('users').doc(driverId);

        const nateeja = await firestore.runTransaction(async (t) => {
            const p = await t.get(pehredaarRef);
            if (p.exists) return 'pehle-ho-chuka';
            const u = await t.get(userRef);
            if (!u.exists) return 'driver-nahi-mila';

            const abhi = ank((u.data() || {}).wallet_amount);
            t.update(userRef, { wallet_amount: abhi + rakam });
            t.set(pehredaarRef, {
                id: `mission_${id}`,
                user_id: driverId,
                amount: rakam,
                isTopUp: true,
                payment_method: 'Bonus',
                payment_status: 'success',
                transactionUser: 'driver',
                note: `Mission bonus: ${String(ab.title || '').slice(0, 120)}`,
                inaamId: id,
                date: Timestamp.now(),
            });
            t.update(change.after.ref, { status: 'paid', paidAt: FieldValue.serverTimestamp(), walletEntryId: `mission_${id}` });
            return 'ho-gaya';
        });

        console.log(`[mission] ${id}: driver ${driverId} +₹${rakam} → ${nateeja}`);
        return null;
    });

exports._test = { DEFAULT, istDin, istHafta, istGhanta };
