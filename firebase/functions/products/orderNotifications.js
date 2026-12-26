// ============================================================================
//  Order ke notification — ab server se jaate hain
// ----------------------------------------------------------------------------
//  PEHLE KYA THA:
//  App khud FCM bhejta tha. Uske liye use Firebase ki service-account chaabi
//  chahiye hoti hai, aur woh chaabi app ek PUBLIC URL se download karta tha
//  (Constant.jsonNotificationFileURL). Matlab aapki master chaabi har grahak
//  ke phone mein pahunch jaati — jisse koi bhi poora database padh ya mita
//  sakta tha.
//
//  Upar se woh URL khaali tha, isliye har order par
//  "Invalid argument(s): No host specified in URI" aata tha aur
//  KISI KO KOI NOTIFICATION JAATA HI NAHI THA.
//
//  AB KYA HAI:
//  Notification yahan se, Cloud Function ke andar se jaate hain. Yahan
//  Firebase khud apne project ka access de deta hai — koi chaabi kahin
//  bhejni nahi padti. App ko ab FCM bhejne ki zaroorat hi nahi.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require("firebase-admin");
const firestore = admin.firestore();

/** HTML template ko saada text mein badlo (notification mein HTML nahi chalta) */
function toPlainText(html) {
    if (!html) return '';
    return String(html)
        .replace(/<br\s*\/?>/gi, ' ')
        .replace(/<\/p>/gi, ' ')
        .replace(/<[^>]+>/g, '')
        .replace(/&nbsp;/gi, ' ')
        .replace(/&amp;/gi, '&')
        .replace(/\s+/g, ' ')
        .trim();
}

/** Template mein {orderid} jaisi jagah bhar do */
function fillPlaceholders(text, order) {
    if (!text) return '';
    const name = (order.author && (order.author.firstName || order.author.lastName))
        ? `${order.author.firstName || ''} ${order.author.lastName || ''}`.trim()
        : 'Customer';
    return String(text)
        .replace(/\{orderid\}/gi, order.id || '')
        .replace(/\{username\}/gi, name)
        .replace(/\{restaurantname\}/gi, (order.vendor && order.vendor.title) || '')
        .replace(/\{paymentmethod\}/gi, order.payment_method || '')
        .replace(/\{amount\}/gi, order.totalAmount != null ? String(order.totalAmount) : '');
}

/**
 * Full-screen alert par dikhane ke liye order ki detail.
 *
 * FCM ke data mein sirf string ja sakti hai, isliye sab kuch String() mein.
 * Chhota rakha hai — FCM ke message ki apni seema hoti hai (4 KB).
 */
function orderDetailsForAlert(order) {
    const a = order.author || {};
    const customerName = `${a.firstName || ''} ${a.lastName || ''}`.trim();

    const products = Array.isArray(order.products) ? order.products : [];
    const itemsSummary = products.length === 0
        ? ''
        : products.slice(0, 4)
            .map(p => `${p.quantity || 1} x ${p.name || 'item'}`)
            .join(', ') + (products.length > 4 ? ` +${products.length - 4} aur` : '');

    // Ab order par totalAmount jama hota hai (naya feature), isliye seedha
    // wahi le lete hain. Purane order mein na ho to khaali chhod do —
    // andaza lagana galat rakam dikha sakta hai.
    const amount = order.totalAmount != null ? `Rs ${order.totalAmount}` : '';

    return {
        customerName: String(customerName || 'Grahak'),
        itemsSummary: String(itemsSummary),
        amount: String(amount),
        paymentMethod: String(order.payment_method || ''),
    };
}

/** dynamic_notification se template lo */
async function getTemplate(type) {
    try {
        const snap = await firestore.collection('dynamic_notification')
            .where('type', '==', type).limit(1).get();
        if (snap.empty) return null;
        const d = snap.docs[0].data();
        return { subject: d.subject || '', message: d.message || '' };
    } catch (e) {
        console.log('template nahi mila:', type, e.message);
        return null;
    }
}

/** kisi user ka fcmToken lo */
async function getToken(userId) {
    if (!userId) return null;
    try {
        const snap = await firestore.collection('users').doc(String(userId)).get();
        if (!snap.exists) return null;
        const t = snap.data().fcmToken;
        return (t && String(t).trim() !== '') ? t : null;
    } catch (e) {
        console.log('token nahi mila:', userId, e.message);
        return null;
    }
}

/** notification bhejo */
async function push(token, type, order) {
    if (!token) {
        console.log(`[${type}] token nahi hai, notification nahi bheja`);
        return false;
    }
    const tpl = await getTemplate(type);
    const title = fillPlaceholders(tpl ? tpl.subject : type, order) || 'Pawanveg';
    let body = fillPlaceholders(toPlainText(tpl ? tpl.message : ''), order);
    if (!body) body = 'Aapke order mein update hai.';
    if (body.length > 200) body = body.slice(0, 197) + '...';

    try {
        // ----------------------------------------------------------------
        //  DATA-ONLY message (notification payload jaan-boojh kar nahi bhejte)
        //
        //  Agar "notification" bhejein to Android khud notification bana deta
        //  hai aur app ka apna code CHALTA HI NAHI. Us haalat mein hum apna
        //  tez-awaaz wala channel nahi laga sakte.
        //
        //  Data-only + high priority bhejne se app ka background handler
        //  jagta hai aur wahi notification banata hai - apni ringtone ke saath.
        //
        //  ttl 0 = "abhi ya kabhi nahi". Order ka alert 10 minute baad
        //  pahunchne se koi fayda nahi, isliye 5 minute rakha hai.
        // ----------------------------------------------------------------
        await admin.messaging().send({
            token: token,
            data: Object.assign({
                orderId: String(order.id || ''),
                type: String(type),
                status: String(order.status || ''),
                title: String(title),
                body: String(body),
            }, orderDetailsForAlert(order)),
            android: {
                priority: 'high',
                ttl: 5 * 60 * 1000,
            },
            // iPhone par data-only message app ko nahi jagata, isliye wahan
            // notification payload bhejna hi padta hai.
            apns: {
                headers: { 'apns-priority': '10' },
                payload: {
                    aps: {
                        alert: { title: title, body: body },
                        sound: 'default',
                        'content-available': 1,
                    },
                },
            },
        });
        console.log(`[${type}] bhej diya -> order ${order.id}`);
        return true;
    } catch (e) {
        // Token purana ho gaya ho to Firebase error deta hai — ye aam baat hai
        console.log(`[${type}] fail:`, e.code || e.message);

        // ================================================================
        //  21 Aug 2026 — DOOSRA RAASTA (aur asli wajah ka pata)
        //
        //  Admin SDK har notification par `messaging/mismatched-credential`
        //  de raha tha — jabki wahi token Firebase Console se chal jaata hai.
        //  Yaani token sahi hai, Admin SDK ki taraf kuch gadbad hai.
        //
        //  Isliye ab fail hone par hum SEEDHA Google ke FCM v1 API par
        //  bhejte hain — wahi cheez, bas Admin SDK ke bina. Saath mein
        //  Admin SDK kya samajh raha hai wo bhi log karte hain, taaki
        //  agli baar andaza na lagana pade.
        // ================================================================
        try {
            const appOpts = (admin.app().options || {});
            console.log(`[${type}] jaanch -> admin projectId: ${appOpts.projectId} | env GCLOUD_PROJECT: ${process.env.GCLOUD_PROJECT} | token ke aakhri 8: ${String(token).slice(-8)}`);
        } catch (e2) {
            console.log(`[${type}] jaanch nahi ho payi:`, e2.message);
        }

        try {
            const seedhaGaya = await seedhaFcmBhejo(token, title, body, order, type);
            if (seedhaGaya) {
                console.log(`[${type}] bhej diya (seedhe FCM se) -> order ${order.id}`);
                return true;
            }
        } catch (e3) {
            console.log(`[${type}] seedha FCM bhi fail:`, e3.message);
        }

        return false;
    }
}

/**
 * Seedha FCM v1 API par bhejna — Admin SDK ke bina.
 *
 * Google Cloud ke andar chalne wale har program ko metadata server se
 * apna access token mil jaata hai. Wahi lekar hum FCM ko seedha call
 * karte hain. Project ka naam bhi hum khud dete hain, andaza nahi lagta.
 */
async function seedhaFcmBhejo(token, title, body, order, type) {
    const projectId =
        process.env.GCLOUD_PROJECT ||
        (process.env.FIREBASE_CONFIG ? JSON.parse(process.env.FIREBASE_CONFIG).projectId : null) ||
        'pawanveg-official';

    // 1. Access token — metadata server se
    const metaRes = await fetch(
        'http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/default/token',
        { headers: { 'Metadata-Flavor': 'Google' } },
    );
    if (!metaRes.ok) {
        console.log(`[${type}] access token nahi mila:`, metaRes.status);
        return false;
    }
    const meta = await metaRes.json();

    // 2. FCM v1 par bhejo
    const fcmRes = await fetch(
        `https://fcm.googleapis.com/v1/projects/${projectId}/messages:send`,
        {
            method: 'POST',
            headers: {
                'Authorization': `Bearer ${meta.access_token}`,
                'Content-Type': 'application/json',
            },
            body: JSON.stringify({
                message: {
                    token: token,
                    data: Object.assign({
                        orderId: String(order.id || ''),
                        type: String(type),
                        status: String(order.status || ''),
                        title: String(title),
                        body: String(body),
                    }, orderDetailsForAlert(order)),
                    android: { priority: 'high', ttl: '300s' },
                    apns: {
                        headers: { 'apns-priority': '10' },
                        payload: { aps: { alert: { title: title, body: body }, sound: 'default', 'content-available': 1 } },
                    },
                },
            }),
        },
    );

    if (fcmRes.ok) return true;

    const galti = await fcmRes.text();
    console.log(`[${type}] seedha FCM ne mana kiya (${fcmRes.status}):`, galti.slice(0, 300));
    return false;
}

// ---------------------------------------------------------------------------
// Har status ke liye: kisko bhejna hai aur kaunsa template
//
// NOTE: driver ko "naya order aaya" wala notification deliveryDispatch
// pehle se bhejta hai, isliye woh yahan dobara nahi bhejte.
// ---------------------------------------------------------------------------
const RULES = {
    'Order Placed':     [{ who: 'vendor',   type: 'order_placed' }],
    'Order Accepted':   [{ who: 'customer', type: 'restaurant_accepted' }],
    'Order Rejected':   [{ who: 'customer', type: 'restaurant_rejected' }],
    'Driver Accepted':  [{ who: 'customer', type: 'driver_accepted' }],
    'Order Shipped':    [{ who: 'customer', type: 'driver_accepted' }],
    'Order Completed':  [{ who: 'customer', type: 'driver_completed' }],
    'Order Cancelled':  [{ who: 'vendor',   type: 'restaurant_cancelled' },
                         { who: 'driver',   type: 'driver_cancelled' }],
};

exports.orderNotifications = functions
    .region('asia-south1')
    .firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        // 🔴 THOK-KAAM KA TAALA — dekho earnings.js
        if (process.env.THOK_BAND === '1') {
            // Chup mat raho. 27 Aug 2026 ko ye taala live par chadha reh gaya
            // tha aur 5 din tak 21 dukaano ki kamai, cashback aur saare order
            // notification band rahe — bina kisi nishaan ke. Ab har baar log
            // mein cheekhta hai, taaki dobara chhupa na rahe.
            console.error(`[THOK_BAND] 🔴 TAALA ABHI LAGA HUA HAI — saare order notification band hai. .env mein THOK_BAND=0 karke deploy karo.`);
            return null;
        }

        const after = change.after.exists ? change.after.data() : null;
        if (!after) return null;

        const before = change.before.exists ? change.before.data() : null;
        const newStatus = after.status;
        const oldStatus = before ? before.status : null;

        // Sirf tab bhejo jab status SACH MEIN badla ho.
        // Warna har chhote update par dobara notification chala jayega.
        if (before && oldStatus === newStatus) return null;

        const rules = RULES[newStatus];
        if (!rules) {
            console.log(`status "${newStatus}" ke liye koi notification niyam nahi`);
            return null;
        }

        const order = Object.assign({}, after, { id: context.params.orderID });

        for (const r of rules) {
            let userId = null;
            if (r.who === 'customer')      userId = order.authorID;
            else if (r.who === 'vendor')   userId = order.vendor ? order.vendor.author : null;
            else if (r.who === 'driver')   userId = order.driverID;

            const token = await getToken(userId);
            await push(token, r.type, order);
        }

        return null;
    });

// ===========================================================================
//  pushRaw — apne shabdon wala notification (26 Aug 2026)
// ---------------------------------------------------------------------------
//  Upar wala `push()` `notification_templates` se text uthata hai — order ke
//  aam update ke liye theek hai. Par auto-pilot ko apne shabd chahiye
//  ("Order #123 5 minute se ruka hai"), jo kisi template mein nahi hain.
//
//  Isliye ye chhota raasta: title/body aap dete ho, baaki sab wahi rehta hai —
//  data-only + high priority, aur Admin SDK fail ho to seedha FCM wala doosra
//  raasta (jo 21 Aug ko banaya tha).
//
//  `products/autoChase.js` aur `products/dailyReport.js` isi ko bulate hain.
// ===========================================================================
async function pushRaw(token, title, body, extraData) {
    if (!token) return false;

    const t = String(title || 'Pawanveg').slice(0, 100);
    let b = String(body || '').slice(0, 200);
    if (!b) b = 'Pawanveg';

    const data = Object.assign({
        type: 'auto_pilot',
        title: t,
        body: b,
    }, extraData || {});

    // FCM ke data mein sirf string ja sakti hai
    Object.keys(data).forEach(k => { data[k] = String(data[k] == null ? '' : data[k]); });

    try {
        await admin.messaging().send({
            token: token,
            data: data,
            android: { priority: 'high', ttl: 5 * 60 * 1000 },
            apns: {
                headers: { 'apns-priority': '10' },
                payload: { aps: { alert: { title: t, body: b }, sound: 'default', 'content-available': 1 } },
            },
        });
        return true;
    } catch (e) {
        console.log('[pushRaw] Admin SDK fail:', e.code || e.message);
        try {
            const nakliOrder = { id: data.orderId || '', status: '' };
            return await seedhaFcmBhejo(token, t, b, nakliOrder, data.type);
        } catch (e2) {
            console.log('[pushRaw] seedha FCM bhi fail:', e2.message);
            return false;
        }
    }
}

/** kisi user ka fcmToken — auto-pilot bhi yahi istemaal karta hai */
exports.pushRaw = pushRaw;
exports.getToken = getToken;
