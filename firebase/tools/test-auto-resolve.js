// ============================================================================
//  A4 — SHIKAYAT KE FAISLE KI JAANCH (banaawati data, Firestore ko chhue bina)
// ----------------------------------------------------------------------------
//  Ye Pawanveg ka SABSE KHATARNAK code hai — yahi ek jagah hai jahan bot ki
//  baat par paisa chalta hai. Isliye jaanch bhi sabse kadi hai.
//
//  Teen tarah ki jaanch hai:
//    1. SAHI KAAM      — jab paisa milna chahiye, milta hai, aur utna hi
//    2. HADDEIN        — har hadd sach mein rokti hai
//    3. CHALAAKI       — doosre ka order, dobara maangna, bada order batana
//
//  Poora Firestore banaawati hai. Net par ek call bhi nahi jaata. Jitni baar
//  marzi chalao — asli paisa kabhi nahi chalta.
//
//  ⚠️ `settings/AutoResolve` mein kuch bhi badalne se PEHLE ye chalana hai.
//
//  Chalane ka tarika:
//    node "D:\Pawanveg Food With Claude\firebase\tools\test-auto-resolve.js"
// ============================================================================

module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'pawanveg-jaanch' });

const T = admin.firestore.Timestamp;
const db = admin.firestore();

// ===========================================================================
//  BANAAWATI FIRESTORE
// ===========================================================================
let DB = {};
let LIKHA = [];

function pehle(minute) { return T.fromMillis(Date.now() - minute * 60 * 1000); }
function dinPehle(din) { return T.fromMillis(Date.now() - din * 24 * 3600 * 1000); }

function naklaDoc(coll, id) {
    return {
        id: id,
        path: `${coll}/${id}`,
        get: async () => {
            const d = (DB[coll] || {})[id];
            return { exists: d !== undefined, id: id, data: () => d };
        },
        set: async (data, opts) => {
            LIKHA.push({ kya: 'set', path: `${coll}/${id}`, data: data });
            DB[coll] = DB[coll] || {};
            DB[coll][id] = (opts && opts.merge) ? Object.assign({}, DB[coll][id], data) : data;
        },
        update: async (data) => {
            LIKHA.push({ kya: 'update', path: `${coll}/${id}`, data: data });
            DB[coll] = DB[coll] || {};
            DB[coll][id] = Object.assign({}, DB[coll][id], data);
        },
    };
}

function naklaQuery(coll, filters) {
    return {
        where: (f, op, v) => naklaQuery(coll, filters.concat([[f, op, v]])),
        orderBy: () => naklaQuery(coll, filters),
        limit: () => naklaQuery(coll, filters),
        get: async () => {
            let rows = Object.keys(DB[coll] || {}).map(id => ({ id: id, d: DB[coll][id] }));
            for (const [f, op, v] of filters) {
                rows = rows.filter(r => {
                    const val = r.d[f];
                    if (op === '==') return val === v;
                    const a = val && val.toMillis ? val.toMillis() : val;
                    const b = v && v.toMillis ? v.toMillis() : v;
                    if (op === '>=') return a >= b;
                    if (op === '<') return a < b;
                    return true;
                });
            }
            const docs = rows.map(r => ({ id: r.id, data: () => r.d }));
            return { empty: docs.length === 0, size: docs.length, docs: docs };
        },
    };
}

db.collection = function (name) {
    return Object.assign({}, naklaQuery(name, []), {
        doc: (id) => naklaDoc(name, id),
        add: async (data) => { LIKHA.push({ kya: 'add', path: name, data: data }); return { id: 'jaanch' }; },
    });
};

// Transaction ke andar ka likhna bhi banaawati DB par lagna chahiye — warna
// "dobara paisa nahi jaata" wali jaanch jhooth bolegi.
db.runTransaction = async function (fn) {
    const t = {
        get: (ref) => ref.get(),
        set: (ref, d) => {
            LIKHA.push({ kya: 'tx set', path: ref.path, data: d });
            const [c, i] = ref.path.split('/');
            DB[c] = DB[c] || {}; DB[c][i] = d;
            return t;
        },
        update: (ref, d) => {
            LIKHA.push({ kya: 'tx update', path: ref.path, data: d });
            const [c, i] = ref.path.split('/');
            DB[c] = DB[c] || {}; DB[c][i] = Object.assign({}, DB[c][i], d);
            return t;
        },
    };
    return await fn(t);
};

global.fetch = async () => { throw new Error('jaanch mein net band hai'); };

const A4 = require('D:/Pawanveg Food With Claude/firebase/functions/products/autoResolve.js');
const WA = require('D:/Pawanveg Food With Claude/firebase/functions/products/whatsapp.js');

// ===========================================================================
let sab = true;
function batao(naam, theek, extra) {
    if (!theek) sab = false;
    console.log(`  ${theek ? '✅' : '❌'} ${naam.padEnd(56)} ${extra || ''}`);
}

const HADD = {
    on: true,
    maxEkBaar: 150,
    maxPerUser30Din: 300,
    maxRozKa: 800,
    maxBharpai: 40,
    shikayatKiHaddDin: 3,
    lateMinute: 45,
    bharpaiPerUser30Din: 60,
};

function saaf(cfgPatch) {
    DB = {
        settings: { AutoResolve: Object.assign({}, HADD, cfgPatch || {}) },
        restaurant_orders: {},
        order_timings: {},
        wallet: {},
        users: { grahak1: { wallet_amount: 0 }, grahak2: { wallet_amount: 0 } },
        auto_decisions: {},
    };
    LIKHA = [];
}

function order(id, patch) {
    DB.restaurant_orders[id] = Object.assign({
        status: 'Order Completed',
        createdAt: pehle(60),
        totalAmount: 300,
        deliveryCharge: 25,
        authorID: 'grahak1',
        products: [
            { name: 'Paneer Butter Masala', price: 180, quantity: 1 },
            { name: 'Tandoori Roti', price: 15, quantity: 4 },
        ],
    }, patch || {});
    DB.order_timings[id] = Object.assign({
        createdAt: pehle(60),
        acceptedAt: pehle(58),
        completedAt: pehle(30),      // 30 min mein pahuncha = late nahi
    }, (patch || {})._timings || {});
}

/** grahak ke wallet mein kitna gaya */
function walletMein(uid) { return Number((DB.users[uid] || {}).wallet_amount || 0); }

/** paise wali koi bhi likhaai hui? */
function paisaChala() {
    return LIKHA.some(l => /^wallet\//.test(l.path) || (l.data && l.data.wallet_amount !== undefined));
}

// ===========================================================================
(async () => {
    console.log('\n============================================================');
    console.log('  A4 — SHIKAYAT KA FAISLA (banaawati data)');
    console.log('============================================================\n');

    console.log('SAHI KAAM — jab paisa milna chahiye\n');

    // 1. Item nahi aaya
    saaf(); order('o1');
    let r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer butter masala' });
    batao('item nahi aaya -> us item ka daam wapas', r.faisla === 'paisa-wapas' && r.rakam === 150,
        `(₹${r.rakam} — ₹180 tha, ek baar ki hadd ₹150 lagi)`);
    batao('  ...paisa sach mein wallet mein pahuncha', walletMein('grahak1') === 150, `(₹${walletMein('grahak1')})`);

    // 2. Ginti se rakam — 4 roti
    saaf(); order('o1');
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'roti' });
    batao('rakam ginti se banti hai (₹15 x 4)', r.rakam === 60, `(₹${r.rakam})`);

    // 3. Late — saboot ke saath
    saaf(); order('o1', { _timings: { completedAt: pehle(0) } });   // 60 min laga
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'late' });
    batao('60 min late -> delivery charge wapas', r.faisla === 'paisa-wapas' && r.rakam === 25, `(₹${r.rakam})`);

    // 4. Khaana kharab — bina saboot, chhoti bharpai
    saaf(); order('o1');
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'khaana_kharab' });
    batao('khaana kharab -> chhoti bharpai (bina saboot)', r.faisla === 'bharpai' && r.rakam === 40, `(₹${r.rakam})`);

    // ---------------------------------------------------------------
    console.log('\nHADDEIN — har ek sach mein rokti hai\n');

    // 5. Ek baar ki hadd
    saaf(); order('o1', { totalAmount: 2000, products: [{ name: 'Thali', price: 900, quantity: 2 }] });
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'thali' });
    batao('₹1800 ka item -> ek baar ki hadd ₹150 par ruka', r.rakam === 150, `(₹${r.rakam})`);

    // 6. Order ki apni rakam se zyada kabhi nahi
    saaf(); order('o1', { totalAmount: 80, products: [{ name: 'Thali', price: 900, quantity: 1 }] });
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'thali' });
    batao('order ₹80 ka tha -> ₹80 se zyada wapas nahi', r.rakam <= 80, `(₹${r.rakam})`);

    // 7. 30 din ki hadd — thodi bachi hai
    saaf(); order('o1');
    DB.wallet['shikayat_purana1'] = { user_id: 'grahak1', amount: 280, date: dinPehle(5), shikayat_kism: 'refund' };
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    batao('30 din mein ₹280 ja chuka -> sirf ₹20 bacha', r.rakam === 20, `(₹${r.rakam})`);

    // 8. 30 din ki hadd — poori khatam
    saaf(); order('o1');
    DB.wallet['shikayat_purana1'] = { user_id: 'grahak1', amount: 300, date: dinPehle(5), shikayat_kism: 'refund' };
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    batao('30 din ki hadd khatam -> paisa BILKUL nahi', r.faisla === 'ticket' && !paisaChala(), `(${r.wajah})`);

    // 9. Roz ka budget khatam
    saaf(); order('o1');
    DB.wallet['shikayat_aaj1'] = { user_id: 'koi_aur', amount: 800, date: pehle(30), shikayat_kism: 'refund' };
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    batao('aaj ka budget khatam -> paisa BILKUL nahi', r.faisla === 'ticket' && !paisaChala(), `(${r.wajah})`);

    // 10. Bharpai ki apni chhoti hadd
    saaf(); order('o1');
    DB.wallet['shikayat_b1'] = { user_id: 'grahak1', amount: 40, date: dinPehle(3), shikayat_kism: 'bharpai' };
    DB.wallet['shikayat_b2'] = { user_id: 'grahak1', amount: 40, date: dinPehle(10), shikayat_kism: 'bharpai' };
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'khaana_kharab' });
    batao('bina saboot wali bharpai ki apni hadd lagti hai', r.faisla === 'ticket' && !paisaChala(), `(${r.wajah})`);

    // 11. Late nahi tha
    saaf(); order('o1');   // 30 min = late nahi
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'late' });
    batao('late nahi tha -> paisa nahi (saboot dekha jaata hai)', r.faisla !== 'paisa-wapas' && !paisaChala(), `(${r.wajah})`);

    // 12. Purana order
    saaf(); order('o1', { createdAt: dinPehle(5), _timings: {} });
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    batao('5 din purana order -> paisa nahi', r.faisla === 'ticket' && !paisaChala(), `(${r.wajah})`);

    // 13. totalAmount hi nahi
    saaf(); order('o1', { totalAmount: null });
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    batao('order par rakam hi nahi -> andaza nahi lagate', r.faisla === 'ticket' && !paisaChala(), `(${r.wajah})`);

    // 14. Poora band
    saaf({ on: false }); order('o1');
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    batao('settings mein on=false -> kuch nahi hota', r.faisla === 'ticket' && !paisaChala());

    // ---------------------------------------------------------------
    console.log('\nCHALAAKI — jo grahak koshish karenge\n');

    // 15. Doosre ka order
    saaf(); order('o1', { authorID: 'grahak2' });
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    batao('🔴 doosre ka order number dena -> ROKA gaya', r.faisla === 'ticket' && !paisaChala(), `(${r.wajah})`);

    // 16. Ek hi order par dobara
    saaf(); order('o1');
    const p1 = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    const pehlaWallet = walletMein('grahak1');
    const p2 = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'khaana_kharab' });
    batao('🔴 ek hi order par dobara maangna -> doosri baar paisa nahi',
        p2.faisla === 'pehle-ho-chuka' && walletMein('grahak1') === pehlaWallet,
        `(pehle ₹${pehlaWallet}, ab ₹${walletMein('grahak1')})`);

    // 17. Kism badal kar dobara
    const p3 = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'late' });
    batao('  ...kism badal kar dobara -> phir bhi nahi', walletMein('grahak1') === pehlaWallet);

    // 18. Item jo order par tha hi nahi
    saaf(); order('o1');
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'Chicken Biryani' });
    batao('🔴 jo item order par tha hi nahi -> paisa nahi', r.faisla === 'ticket' && !paisaChala(), `(${r.wajah})`);

    // 19. Cancel hua order — refund.js pehle hi de chuka
    saaf(); order('o1', { status: 'Order Cancelled' });
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'paneer' });
    batao('🔴 cancel hue order par DOBARA paisa nahi', r.faisla === 'pehle-ho-chuka' && !paisaChala(), `(${r.wajah})`);

    // 20. "Khaana mila hi nahi" — insaan ka kaam
    saaf(); order('o1');
    r = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'khaana_mila_hi_nahi' });
    batao('"mila hi nahi" -> insaan dekhega, bot paisa nahi deta', r.faisla === 'ticket' && !paisaChala());

    // ---------------------------------------------------------------
    console.log('\nDHAANCHA — AI rakam tay kar hi nahi sakta\n');

    // 21. Tool ke schema mein rakam ka koi field hai hi nahi
    const tool = WA._jaanch.TOOLS
        ? WA._jaanch.TOOLS.find(t => t.name === 'shikayat_ka_faisla')
        : null;
    if (tool) {
        const khet = Object.keys(tool.input_schema.properties || {});
        const paiseWala = khet.filter(k => /rakam|amount|paisa|kitna|rupa|refund/i.test(k));
        batao('🔴 tool ke schema mein rakam ka koi field NAHI', paiseWala.length === 0,
            `(${khet.join(', ')})`);
    } else {
        batao('tool schema jaanch ke liye mil gaya', false, '(whatsapp.js se TOOLS export nahi hota)');
    }

    // 22. Chahe AI kuch bhi bheje, rakam wahi banti hai
    saaf(); order('o1');
    const a = await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'roti' });
    saaf(); order('o1');
    const b = await A4.faisla({
        userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'roti',
        // AI ye sab bhejne ki koshish kare to bhi kuch farak nahi padta
        rakam: 5000, amount: 5000, kitna: 5000, maxEkBaar: 99999,
    });
    batao('🔴 AI extra field bheje to bhi rakam nahi badalti', a.rakam === b.rakam, `(₹${a.rakam} vs ₹${b.rakam})`);

    // 23. Har faisla likha jaata hai
    saaf(); order('o1');
    await A4.faisla({ userId: 'grahak1', orderId: 'o1', kism: 'item_nahi_aaya', itemKaNaam: 'roti' });
    const likhe = LIKHA.filter(l => l.kya === 'add' && l.path === 'auto_decisions');
    batao('har faisla auto_decisions mein likha jaata hai', likhe.length === 1);
    batao('  ...usmein saboot aur hadd dono likhi hain',
        likhe.length === 1 && likhe[0].data.saboot !== undefined && likhe[0].data.haddLagi !== undefined);

    // ---------------------------------------------------------------
    console.log('\n============================================================');
    console.log(sab ? '  ✅ SAB THEEK' : '  ❌ KUCH GALAT HAI — deploy mat karo');
    console.log('============================================================\n');
    process.exit(sab ? 0 : 1);
})();
