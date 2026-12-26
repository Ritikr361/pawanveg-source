// ============================================================================
//  LOCATION KA PEHREDAAR — 4 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: "Vinod ki location galat bata raha hai" — admin map par Vinod 28
//  minute purani jagah par the, order "Order Shipped" tha. Phone (Oppo/Vivo/
//  Xiaomi jaisa) battery bachane ke liye driver app ko freeze kar deta hai aur
//  location aana band — na driver ko pata, na grahak ko.
//
//  Har 3 minute: jo driver ONLINE hai, jiske paas CHALU ORDER hai, aur jiski
//  location 5 minute se purani hai — use ek notification:
//      "Location paused — open PawanVeg so the customer can see you"
//  Notification `notification` block ke saath jaata hai (sirf data nahi) —
//  kyunki jama hua app khud notification bana hi nahi sakta; ye Android khud
//  dikhata hai. Tap karte hi app khulta hai aur location phir chalu.
//
//  Saath mein `users/<id>.locationRukiAt` likhte hain — driver app use dekh kar
//  battery/auto-start wala parda dobara dikhata hai (battery_setting.dart).
//
//  Ek driver ko 10 minute mein ek hi baar — pareshaan na karein.
//  `locationUpdatedAt` sirf naye app (4 Oct ke baad) likhta hai — purane app
//  wale driver ko chhod dete hain (unke paas samay hai hi nahi, andaza nahi).
//
//  Band karna: `.env` mein LOCATION_PEHREDAAR_OFF=1
// ============================================================================
const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();
const { Timestamp } = require('firebase-admin/firestore');

const PURANI_MIN = 5;
const DOBARA_MIN = 10;

async function jaancho(abMs) {
    const q = await firestore.collection('users')
        .where('role', '==', 'driver')
        .where('isActive', '==', true)
        .get();

    const nateeja = { dekhe: q.size, purani: 0, bheja: 0 };
    for (const d of q.docs) {
        const u = d.data() || {};
        const chaluOrder = Array.isArray(u.inProgressOrderID) && u.inProgressOrderID.length > 0;
        if (!chaluOrder) continue;
        const kab = u.locationUpdatedAt && u.locationUpdatedAt.toMillis ? u.locationUpdatedAt.toMillis() : null;
        if (kab === null) continue;                                  // purana app
        if (abMs - kab < PURANI_MIN * 60 * 1000) continue;           // taaza hai
        nateeja.purani++;

        const pichhli = u.locationRukiAt && u.locationRukiAt.toMillis ? u.locationRukiAt.toMillis() : 0;
        if (abMs - pichhli < DOBARA_MIN * 60 * 1000) continue;       // abhi-abhi bataya tha

        const min = Math.round((abMs - kab) / 60000);
        console.log(`[locPehredaar] ${u.firstName || d.id}: location ${min} min purani, chalu order ${u.inProgressOrderID[0]}`);

        await d.ref.update({ locationRukiAt: Timestamp.fromMillis(abMs) });

        if (u.fcmToken) {
            try {
                await admin.messaging().send({
                    token: String(u.fcmToken),
                    notification: {
                        title: 'Location paused',
                        body: `Open PawanVeg — the customer can't see you (last update ${min} min ago).`,
                    },
                    data: { type: 'location_ruki' },
                    android: {
                        priority: 'high',
                        ttl: 10 * 60 * 1000,
                        notification: { channelId: 'pawanveg_general_v1', tag: 'location_ruki' },
                    },
                });
                nateeja.bheja++;
            } catch (e) {
                console.error(`[locPehredaar] ${d.id}: notification nahi gaya - ${e.code || e.message}`);
            }
        }
    }
    return nateeja;
}

exports.locationPehredaar = functions
    .region('asia-south1')
    .pubsub.schedule('every 3 minutes')
    .timeZone('Asia/Kolkata')
    .onRun(async () => {
        if (process.env.LOCATION_PEHREDAAR_OFF === '1') return null;
        const n = await jaancho(Date.now());
        if (n.purani) console.log(`[locPehredaar] online ${n.dekhe}, purani location ${n.purani}, notification ${n.bheja}`);
        return null;
    });

exports._jaancho = jaancho;
