// ============================================================================
//  DUKAAN KHUD ORDER BANAYE — 7 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: "store koi order deliver karna ho to wo apne se bana sake" — phone
//  par aaya grahak, ya dukaan par khada grahak jise ghar par chahiye.
//
//  Firestore ke niyam dukaan ko order banane NAHI dete (order sirf wahi grahak
//  bana sakta hai jiske naam par ho) — aur wo taala sahi hai. Isliye order yahan
//  server par banta hai. App sirf itna bhejta hai: grahak, pata, item + ginti.
//
//  Teen callable:
//    dukaanGrahakDhundho  — mobile number se purana grahak (naam + pata)
//    dukaanAawazSeItem    — bola hua text -> menu ke item (Claude Haiku)
//    dukaanOrderBanao     — bill dikhao (`sirfBill: true`) ya order banao
//
//  🔴 PAISA: daam, delivery charge aur total SIRF yahan bante hain — menu ke
//  document se, app ka bheja kuch nahi maana jaata. Total `earnings.js` ke
//  `grahakKaTotalNikalo()` se — wahi jod jisse rider ka COD cash katta hai.
//  Order bilkul grahak wale order ki shakl mein banta hai, isliye dispatch,
//  notification, kamai, refund, cancel — sab purane function khud sambhalte hain.
//
//  Abhi sirf COD. "Dukaan par paisa le liya" jaan-boojh kar nahi: tab dukaan ke
//  paas cash bhi hota aur `onOrderCompletedEarnings` uske wallet mein kamai
//  bhi daal deta — dohra paisa. Uska hisaab alag se banana padega.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const crypto = require('crypto');
const earnings = require('./earnings');

const firestore = admin.firestore();
const REGION = 'asia-south1';

// settings/DukaanOrder se badal sakte hain
const DEFAULT = { on: true, maxRoz: 20, maxRakam: 3000 };

function must(shart, code, msg) {
    if (!shart) throw new functions.https.HttpsError(code, msg);
}

const r2 = (n) => Math.round(Number(n) * 100) / 100;

function dasAnk(phone) {
    const d = String(phone || '').replace(/\D/g, '');
    return d.length >= 10 ? d.slice(-10) : '';
}

/** Login wala aadmi kis dukaan ka hai — maalik ya employee. */
async function meriDukaan(context) {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Please log in again.');
    const uid = context.auth.uid;
    const u = await firestore.collection('users').doc(uid).get();
    const vendorID = u.exists ? String(u.data().vendorID || '') : '';
    must(vendorID, 'permission-denied', 'This account is not linked to a shop.');
    const v = await firestore.collection('vendors').doc(vendorID).get();
    must(v.exists, 'not-found', 'Your shop was not found.');
    return { uid, vendorID, vendor: v.data() };
}

async function setting() {
    try {
        const s = await firestore.collection('settings').doc('DukaanOrder').get();
        return Object.assign({}, DEFAULT, s.exists ? s.data() : {});
    } catch (_) {
        return DEFAULT;
    }
}

/** Seedhi doori km mein — app ka `Geolocator.distanceBetween` bhi yahi karta hai. */
function dooriKm(lat1, lng1, lat2, lng2) {
    const R = 6371;
    const rad = (x) => (x * Math.PI) / 180;
    const dLat = rad(lat2 - lat1);
    const dLng = rad(lng2 - lng1);
    const a = Math.sin(dLat / 2) ** 2 + Math.cos(rad(lat1)) * Math.cos(rad(lat2)) * Math.sin(dLng / 2) ** 2;
    return 2 * R * Math.asin(Math.sqrt(a));
}

/** Grahak app ke `calculatePrice()` wala hi delivery charge. */
async function deliveryChargeNikalo(vendor, km) {
    if (vendor.isSelfDelivery === true) return 0;
    const s = await firestore.collection('settings').doc('DeliveryCharge').get();
    const g = s.exists ? s.data() : {};
    const c = g.vendor_can_modify === true && vendor.DeliveryCharge ? vendor.DeliveryCharge : g;
    const kitneKmTak = earnings.ank(c.minimum_delivery_charges_within_km);
    const pratiKm = earnings.ank(c.delivery_charges_per_km);
    const kamSeKam = earnings.ank(c.minimum_delivery_charges);
    return r2(km > kitneKmTak ? km * pratiKm : kamSeKam);
}

// Menu 3 minute yaad — aawaz ke har call par 100-400 doc dobara padhna dheema tha.
// (Sirf naam pehchanne ke liye; daam order banate waqt hamesha taaza padhte hain.)
const _menuYaad = new Map();
async function menu(vendorID) {
    const y = _menuYaad.get(vendorID);
    if (y && Date.now() - y.at < 3 * 60e3) return y.list;
    const q = await firestore.collection('vendor_products')
        .where('vendorID', '==', vendorID).where('publish', '==', true).limit(400).get();
    const list = q.docs.map((d) => Object.assign({ id: d.id }, d.data()));
    _menuYaad.set(vendorID, { at: Date.now(), list });
    return list;
}

/** Mobile se grahak — `users.phoneNumber` 10 ank mein jama hota hai. */
async function grahakPhoneSe(phone) {
    const q = await firestore.collection('users').where('phoneNumber', '==', phone).limit(5).get();
    const doc = q.docs.find((d) => (d.data().role || 'customer') === 'customer');
    return doc ? Object.assign({ id: doc.id }, doc.data()) : null;
}

// ============================================================================
//  1. Mobile se grahak
// ============================================================================
exports.dukaanGrahakDhundho = functions.region(REGION).https.onCall(async (data, context) => {
    await meriDukaan(context);
    const phone = dasAnk(data && data.phone);
    must(phone, 'invalid-argument', 'Enter a 10-digit mobile number.');

    const g = await grahakPhoneSe(phone);
    if (!g) return { mila: false };

    const pate = (g.shippingAddress || []).filter((a) => a && a.location && a.location.latitude != null);
    const pata = pate.find((a) => a.isDefault) || pate[0] || null;

    return {
        mila: true,
        naam: `${g.firstName || ''} ${g.lastName || ''}`.trim(),
        pata: pata ? {
            locality: pata.locality || pata.address || '',
            landmark: pata.landmark || '',
            lat: pata.location.latitude,
            lng: pata.location.longitude,
        } : null,
    };
});

// ============================================================================
//  2. Aawaz se item — Claude sirf PEHCHAANTA hai, daam kabhi nahi
// ============================================================================
let _client = null;
function claude() {
    if (_client) return _client;
    const pkg = require('@anthropic-ai/sdk');
    const Anthropic = pkg.Anthropic || pkg.default || pkg;
    _client = new Anthropic({ apiKey: process.env.ANTHROPIC_API_KEY });
    return _client;
}

const AAWAZ_TOOL = {
    name: 'order_ke_item',
    description: 'Return the menu items the shopkeeper asked for.',
    input_schema: {
        type: 'object',
        properties: {
            items: {
                type: 'array',
                description: 'Items that clearly match one menu entry.',
                items: {
                    type: 'object',
                    properties: {
                        menu_no: { type: 'integer', description: 'The number of the menu line.' },
                        qty: { type: 'integer', minimum: 1, maximum: 50 },
                    },
                    required: ['menu_no', 'qty'],
                },
            },
            nahi_mile: {
                type: 'array',
                description: 'Things that were said but are not clearly on the menu.',
                items: {
                    type: 'object',
                    properties: {
                        suna: { type: 'string', description: 'What was said, as heard.' },
                        qty: { type: 'integer', minimum: 1, maximum: 50 },
                        shayad: { type: 'array', items: { type: 'integer' }, description: 'Up to 2 menu numbers that are close.' },
                    },
                    required: ['suna', 'qty'],
                },
            },
        },
        required: ['items', 'nahi_mile'],
    },
};

const AAWAZ_SYSTEM = 'You turn a shopkeeper\'s spoken order (Hindi, Hinglish or English, speech-to-text, may have spelling mistakes) into items from their menu. ' +
    'Numbers can be words: ek=1, do=2, teen=3, char=4, paanch=5, chhe=6, saat=7, aath=8, nau=9, das=10, aadha/half is NOT a quantity. No number means 1. ' +
    'Match by meaning and sound (chaanch/chhach/buttermilk are the same; roti/chapati are the same only if the menu has one of them). ' +
    'Put an item in `items` only when exactly one menu line clearly fits. If unsure or not on the menu, put it in `nahi_mile` with up to 2 close menu numbers. ' +
    'Never invent items.';

/** Google Gemini — JSON schema ke saath, sirf menu number aur ginti. */
async function geminiSe(userText) {
    const model = process.env.DUKAAN_GEMINI_MODEL || 'gemini-2.5-flash';
    const res = await fetch(`https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'x-goog-api-key': process.env.GEMINI_API_KEY },
        body: JSON.stringify({
            systemInstruction: { parts: [{ text: AAWAZ_SYSTEM }] },
            contents: [{ role: 'user', parts: [{ text: userText }] }],
            generationConfig: {
                temperature: 0,
                responseMimeType: 'application/json',
                responseSchema: {
                    type: 'OBJECT',
                    properties: {
                        items: { type: 'ARRAY', items: { type: 'OBJECT', properties: { menu_no: { type: 'INTEGER' }, qty: { type: 'INTEGER' } }, required: ['menu_no', 'qty'] } },
                        nahi_mile: { type: 'ARRAY', items: { type: 'OBJECT', properties: { suna: { type: 'STRING' }, qty: { type: 'INTEGER' }, shayad: { type: 'ARRAY', items: { type: 'INTEGER' } } }, required: ['suna', 'qty'] } },
                    },
                    required: ['items', 'nahi_mile'],
                },
                thinkingConfig: { thinkingBudget: 0 },
            },
        }),
        signal: AbortSignal.timeout(15000),
    });
    const j = await res.json();
    if (!res.ok) throw new Error(`${res.status} ${(j.error && j.error.message) || ''}`.slice(0, 200));
    const t = (((j.candidates || [])[0] || {}).content || {}).parts;
    return JSON.parse((t || []).map((x) => x.text || '').join(''));
}

exports.dukaanAawazSeItem = functions.region(REGION).runWith({ timeoutSeconds: 30 }).https.onCall(async (data, context) => {
    const { vendorID } = await meriDukaan(context);

    // New Order screen khulte hi app ek "jaago" call bhejta hai — server ka cold
    // start (~7 sec) aur menu dono bolne se pehle hi taiyaar ho jaate hain.
    if (data && data.jaago === true) {
        await menu(vendorID);
        return { ok: true };
    }

    const text = String((data && data.text) || '').trim().slice(0, 400);
    must(text, 'invalid-argument', 'Nothing was heard. Please speak again.');
    must(process.env.GEMINI_API_KEY || process.env.ANTHROPIC_API_KEY, 'failed-precondition', 'Voice ordering is not set up on the server.');

    const list = await menu(vendorID);
    must(list.length > 0, 'failed-precondition', 'Your menu has no items switched on.');
    const lines = list.map((p, i) => `${i + 1}. ${p.name}`).join('\n');
    const userText = `MENU:\n${lines}\n\nSPOKEN ORDER:\n${text}`;

    // Pehle Gemini (Google ki free key), na ho ya fail ho to Claude.
    let out = null;
    if (process.env.GEMINI_API_KEY) {
        try { out = await geminiSe(userText); } catch (e) { console.error(`[dukaan-aawaz] Gemini fail: ${e.message}`); }
    }
    if (!out && process.env.ANTHROPIC_API_KEY) {
        const res = await claude().messages.create({
            model: process.env.DUKAAN_AAWAZ_MODEL || 'claude-haiku-4-5',
            max_tokens: 800,
            system: AAWAZ_SYSTEM,
            tools: [AAWAZ_TOOL],
            tool_choice: { type: 'tool', name: 'order_ke_item' },
            messages: [{ role: 'user', content: userText }],
        });
        const block = (res.content || []).find((b) => b.type === 'tool_use');
        out = (block && block.input) || null;
    }
    must(out, 'unavailable', 'Could not understand the order right now. Please add items by hand.');
    const nam = (n) => list[n - 1];
    const qtySahi = (q) => Math.min(50, Math.max(1, parseInt(q, 10) || 1));

    // Ek hi item do baar aaye to ginti jodo
    const jod = new Map();
    for (const it of out.items || []) {
        const p = nam(it.menu_no);
        if (!p) continue;
        jod.set(p.id, { productId: p.id, name: p.name, qty: Math.min(50, (jod.get(p.id) || { qty: 0 }).qty + qtySahi(it.qty)) });
    }

    const nahiMile = (out.nahi_mile || []).slice(0, 10).map((x) => ({
        suna: String(x.suna || '').slice(0, 60),
        qty: qtySahi(x.qty),
        shayad: (x.shayad || []).map(nam).filter(Boolean).slice(0, 2).map((p) => ({ productId: p.id, name: p.name })),
    }));

    console.log(`[dukaan-aawaz] ${vendorID}: "${text}" -> ${jod.size} item, ${nahiMile.length} nahi mile`);
    return { items: [...jod.values()], nahiMile };
});

// ============================================================================
//  3. Bill / order
// ============================================================================
async function orderTaiyarKaro(data, dukaan) {
    const { vendorID, vendor } = dukaan;

    // ---- grahak: sirf mobile number zaroori (Sachin, 7 Oct) ----
    const phone = dasAnk(data.phone);
    must(phone, 'invalid-argument', 'Enter the customer\'s 10-digit mobile number.');
    must(vendor.latitude != null && vendor.longitude != null, 'failed-precondition', 'Your shop location is not set.');
    const purana = await grahakPhoneSe(phone);
    const naam = String(data.naam || '').trim().slice(0, 60)
        || (purana ? `${purana.firstName || ''} ${purana.lastName || ''}`.trim() : '')
        || `Customer ${phone.slice(-4)}`;

    // Pata: purane grahak ka saved pata. Naya grahak ho to pata hai hi nahi —
    // tab dukaan ki jagah likhte hain aur rider grahak ko call karke poochta hai.
    // Doori 0 = kam-se-kam delivery charge.
    let pata = data.pata || {};
    let pataMila = isFinite(Number(pata.lat)) && Number(pata.lat) !== 0;
    if (!pataMila && purana) {
        const pate = (purana.shippingAddress || []).filter((a) => a && a.location && a.location.latitude != null);
        const p = pate.find((a) => a.isDefault) || pate[0];
        if (p) {
            pata = { lat: p.location.latitude, lng: p.location.longitude, locality: p.locality || p.address || '', landmark: p.landmark || '' };
            pataMila = true;
        }
    }
    if (!pataMila) {
        pata = { lat: Number(vendor.latitude), lng: Number(vendor.longitude), locality: 'Address not given — rider will call the customer', landmark: '' };
    }
    const lat = Number(pata.lat);
    const lng = Number(pata.lng);

    // ---- item: daam menu se ----
    const maang = Array.isArray(data.items) ? data.items.slice(0, 40) : [];
    must(maang.length > 0, 'invalid-argument', 'Add at least one item.');

    const products = [];
    for (const m of maang) {
        const qty = parseInt(m.qty, 10);
        if (!m.productId || !(qty >= 1)) continue;
        must(qty <= 50, 'invalid-argument', 'Quantity is too high.');
        const d = await firestore.collection('vendor_products').doc(String(m.productId)).get();
        must(d.exists, 'not-found', 'An item is no longer on your menu.');
        const p = d.data();
        must(String(p.vendorID) === vendorID, 'permission-denied', 'That item is not from your shop.');
        must(p.publish === true, 'failed-precondition', `"${p.name}" is switched off in your menu.`);
        products.push({
            id: d.id,
            category_id: p.categoryID || '',
            name: p.name || '',
            photo: p.photo || '',
            price: String(p.price ?? '0'),
            discountPrice: String(p.disPrice ?? '0'),
            quantity: qty,
            extras: [],
            extras_price: '0',
            variant_info: { variant_id: '', variant_options: {}, variant_image: '', variant_price: 'null', variant_sku: '' },
            taxSetting: [],
            vendorID,
        });
    }
    must(products.length > 0, 'invalid-argument', 'Add at least one item.');

    // ---- delivery ----
    const km = dooriKm(Number(vendor.latitude), Number(vendor.longitude), lat, lng);
    must(km <= 25, 'failed-precondition', `That address is ${km.toFixed(1)} km away — too far for delivery.`);
    const deliveryCharge = await deliveryChargeNikalo(vendor, km);

    // ---- grahak ka record ----
    const authorID = purana ? purana.id : `dukaan_grahak_${phone}`;
    const author = purana
        ? Object.assign({}, purana, { id: purana.id })
        : {
            id: authorID, firstName: naam, lastName: '', phoneNumber: phone, countryCode: '+91',
            email: '', role: 'customer', active: true, fcmToken: '', profilePictureURL: '',
            provider: 'dukaan', appIdentifier: 'dukaan', zoneId: vendor.zoneId || '',
        };
    delete author.wallet_amount;
    if (purana) author.firstName = author.firstName || naam;

    const vc = vendor.adminCommission || {};
    const order = {
        id: crypto.randomUUID(),
        address: {
            id: null, address: String(pata.address || '').slice(0, 200) || null, addressAs: 'Other',
            isDefault: null, landmark: String(pata.landmark || '').slice(0, 120) || null,
            locality: String(pata.locality || '').slice(0, 200),
            location: { latitude: lat, longitude: lng },
        },
        author,
        authorID,
        vendor,
        vendorID,
        products,
        adminCommission: String(vc.fix_commission ?? vc.amount ?? ''),
        adminCommissionType: vc.commissionType || '',
        status: 'Order Accepted',
        estimatedTimeToPrepare: `00:${String(Math.min(90, Math.max(5, parseInt(data.minute, 10) || 20))).padStart(2, '0')}`,
        payment_method: 'cod',
        discount: 0,
        couponId: null,
        couponCode: null,
        specialDiscount: { specialType: '', special_discount: 0, special_discount_label: 0 },
        deliveryCharge: deliveryCharge.toFixed(1),
        tip_amount: '0.0',
        notes: String(data.note || '').slice(0, 200),
        takeAway: false,
        scheduleTime: null,
        cashback: null,
        isFreeDelivery: false,
        taxSetting: [],
        driverDeliveryTax: [],
        packagingTax: [],
        platformTax: [],
        taxScope: '',
        platformFee: '0.0',
        isPosOrder: false,
        rejectedByDrivers: [],
        // Pehchaan: report mein alag dikhe, referral na chale (walletCredits.js)
        dukaanNeBanaya: true,
    };

    const bill = earnings.grahakKaTotalNikalo(order);
    order.subTotal = r2(bill.subTotal);
    order.totalTax = r2(bill.kulTax || 0);
    order.totalAmount = r2(bill.kul);

    return { order, km, pataMila };
}

/**
 * Naya number = PawanVeg ka asli grahak (Sachin, 7 Oct 2026).
 *
 * Firebase login (phone) + `users/{uid}` + `referral/{uid}` — bilkul waisa jaisa
 * grahak app signup par banata hai. Isliye wo grahak baad mein isi number se OTP
 * daale to seedha apne account (aur in orders) mein pahunchta hai; panel mein
 * grahak ki details khulti hain; aur number marketing ki list mein aata hai.
 *
 * Number par pehle se login ho (signup adhoora chhoda tha) to wahi uid. Us uid
 * par grahak ke alawa kisi aur role ka record ho (dukaan/driver ka number) to
 * kuch nahi banate — null.
 */
async function grahakBanao(phone, naam, dukaan) {
    const e164 = `+91${phone}`;
    let uid;
    try {
        uid = (await admin.auth().getUserByPhoneNumber(e164)).uid;
    } catch (e) {
        if (e.code !== 'auth/user-not-found') throw e;
        uid = (await admin.auth().createUser({ phoneNumber: e164, displayName: naam })).uid;
    }

    const ref = firestore.collection('users').doc(uid);
    const pehle = await ref.get();
    if (pehle.exists) {
        const d = pehle.data();
        if ((d.role || 'customer') !== 'customer') return null;
        return Object.assign({ id: uid }, d);
    }

    const user = {
        id: uid,
        firstName: naam,
        lastName: '',
        email: '',
        phoneNumber: phone,
        countryCode: '+91',
        countryISOCode: 'IN',
        role: 'customer',
        active: true,
        isActive: null,
        isDocumentVerify: false,
        zoneId: dukaan.vendor.zoneId || '',
        fcmToken: '',
        profilePictureURL: '',
        provider: 'phone',
        appIdentifier: 'dukaan',
        shippingAddress: [],
        wallet_amount: 0,
        createdAt: admin.firestore.Timestamp.now(),
        // Kahan se aaya — marketing aur report ke liye
        dukaanSeBana: { vendorID: dukaan.vendorID, dukaan: dukaan.vendor.title || '', uid: dukaan.uid },
    };
    await ref.set(user);
    await firestore.collection('referral').doc(uid).set({
        id: uid, referralBy: '', referralCode: String(crypto.randomInt(100000, 1000000)),
    });
    console.log(`[dukaan-order] naya grahak bana: ${uid} (${phone}) — ${dukaan.vendor.title}`);
    return user;
}

exports.dukaanOrderBanao = functions.region(REGION).https.onCall(async (data, context) => {
    data = data || {};
    const dukaan = await meriDukaan(context);
    const s = await setting();
    must(s.on !== false, 'failed-precondition', 'Creating orders from the shop app is switched off.');

    const { order, km, pataMila } = await orderTaiyarKaro(data, dukaan);
    must(order.totalAmount <= Number(s.maxRakam), 'failed-precondition',
        `Order total ₹${order.totalAmount} is above the ₹${s.maxRakam} limit.`);

    const bill = {
        items: order.products.map((p) => ({ name: p.name, qty: p.quantity, price: earnings.ank(p.discountPrice) > 0 ? earnings.ank(p.discountPrice) : earnings.ank(p.price) })),
        subTotal: order.subTotal,
        deliveryCharge: earnings.ank(order.deliveryCharge),
        tax: order.totalTax,
        total: order.totalAmount,
        km: r2(km),
        puranaGrahak: !order.authorID.startsWith('dukaan_grahak_'),
        naam: `${order.author.firstName || ''} ${order.author.lastName || ''}`.trim(),
        pata: pataMila ? order.address.locality : '',
    };

    if (data.sirfBill === true) return { bill };

    // ---- roz ki hadd ----
    const aajSe = new Date(); // IST ki aadhi raat
    aajSe.setTime(aajSe.getTime() + 5.5 * 3600e3); aajSe.setUTCHours(0, 0, 0, 0);
    aajSe.setTime(aajSe.getTime() - 5.5 * 3600e3);
    const aaj = await firestore.collection('restaurant_orders')
        .where('vendorID', '==', dukaan.vendorID).where('createdAt', '>=', admin.firestore.Timestamp.fromDate(aajSe))
        .orderBy('createdAt', 'desc').limit(300).get(); // dukaan app wala index (vendorID + createdAt desc)
    const banaye = aaj.docs.filter((d) => d.data().dukaanNeBanaya === true).length;
    must(banaye < Number(s.maxRoz), 'resource-exhausted', `Daily limit reached (${s.maxRoz} orders from the shop app).`);

    // Naya number: abhi (bill ke baad, order se theek pehle) asli grahak banao.
    if (order.authorID.startsWith('dukaan_grahak_')) {
        const naya = await grahakBanao(dasAnk(data.phone), order.author.firstName, dukaan);
        if (naya) {
            const author = Object.assign({}, naya);
            delete author.wallet_amount;
            order.author = author;
            order.authorID = naya.id;
        }
    }

    order.createdAt = admin.firestore.Timestamp.now();
    order.dukaanNeBanayaUid = dukaan.uid;
    await firestore.collection('restaurant_orders').doc(order.id).set(order);

    console.log(`[dukaan-order] ${dukaan.vendorID} ne order ${order.id} banaya: ₹${order.totalAmount}, ${bill.km} km, grahak ${order.authorID}`);
    return { orderId: order.id, bill };
});

exports._jaanch = { dooriKm, deliveryChargeNikalo, orderTaiyarKaro, dasAnk };
