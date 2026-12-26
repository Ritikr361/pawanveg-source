// ============================================================================
//  AUTO-PILOT KI POORI JAANCH — banaawati data par, Firestore ko chhue bina
// ----------------------------------------------------------------------------
//  `test-auto-pilot.js` asli Firestore dikhata hai — par usmein abhi koi ruka
//  hua naya order hai hi nahi, isliye wo ye SAABIT nahi karta ki seedhi ke
//  kadam sach mein chalte hain.
//
//  Ye tool wahi saabit karta hai. Poora Firestore banaawati hai (`NAKLI_DB`),
//  aur uspar `products/autoChase.js` ka ASLI code chalta hai — wahi function,
//  wahi ginti, wahi transaction. Nakal nahi.
//
//  Isliye ye tool:
//    - kabhi asli data nahi chhuta (net par ek call bhi nahi jaata)
//    - jitni baar marzi chalao
//    - deploy se PEHLE chalana hai, khaas kar waqt ki settings badalne par
//
//  Chalane ka tarika:
//    node "D:\Pawanveg Food With Claude\firebase\tools\test-auto-chase.js"
// ============================================================================

module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');

// Asli chaabi ki zaroorat nahi — hum Firestore tak jaate hi nahi.
admin.initializeApp({ projectId: 'pawanveg-jaanch' });

const T = admin.firestore.Timestamp;
const db = admin.firestore();

// ===========================================================================
//  BANAAWATI FIRESTORE
// ===========================================================================
let NAKLI_DB = {};
let LIKHA = [];      // har likhne ki koshish
let BHEJA = [];      // har notification

function ab(minutePehle) {
    return T.fromMillis(Date.now() - minutePehle * 60 * 1000);
}

function naklaDoc(coll, id) {
    return {
        id: id,
        path: `${coll}/${id}`,
        get: async () => {
            const d = (NAKLI_DB[coll] || {})[id];
            return { exists: d !== undefined, id: id, data: () => d, ref: naklaDoc(coll, id) };
        },
        set: async (data, opts) => {
            LIKHA.push({ kya: 'set', path: `${coll}/${id}`, data: data });
            NAKLI_DB[coll] = NAKLI_DB[coll] || {};
            NAKLI_DB[coll][id] = (opts && opts.merge)
                ? Object.assign({}, NAKLI_DB[coll][id], data)
                : data;
            return {};
        },
        update: async (data) => {
            LIKHA.push({ kya: 'update', path: `${coll}/${id}`, data: data });
            NAKLI_DB[coll] = NAKLI_DB[coll] || {};
            NAKLI_DB[coll][id] = Object.assign({}, NAKLI_DB[coll][id], data);
            return {};
        },
    };
}

function naklaQuery(coll, filters, sortField, sortDir, kitne) {
    const q = {
        where: (f, op, v) => naklaQuery(coll, filters.concat([[f, op, v]]), sortField, sortDir, kitne),
        orderBy: (f, dir) => naklaQuery(coll, filters, f, dir || 'asc', kitne),
        limit: (n) => naklaQuery(coll, filters, sortField, sortDir, n),
        get: async () => {
            let rows = Object.keys(NAKLI_DB[coll] || {}).map(id => ({ id: id, d: NAKLI_DB[coll][id] }));

            for (const [f, op, v] of filters) {
                rows = rows.filter(r => {
                    const val = f.split('.').reduce((o, k) => (o == null ? o : o[k]), r.d);
                    if (op === '==') return val === v;
                    if (op === '>=') return val && val.toMillis && v.toMillis ? val.toMillis() >= v.toMillis() : val >= v;
                    if (op === '<') return val && val.toMillis && v.toMillis ? val.toMillis() < v.toMillis() : val < v;
                    return true;
                });
            }

            if (sortField) {
                rows.sort((a, b) => {
                    const av = a.d[sortField], bv = b.d[sortField];
                    const am = av && av.toMillis ? av.toMillis() : 0;
                    const bm = bv && bv.toMillis ? bv.toMillis() : 0;
                    return sortDir === 'desc' ? bm - am : am - bm;
                });
            }

            if (kitne) rows = rows.slice(0, kitne);

            const docs = rows.map(r => ({
                id: r.id,
                data: () => r.d,
                ref: naklaDoc(coll, r.id),
            }));
            return { empty: docs.length === 0, size: docs.length, docs: docs };
        },
    };
    return q;
}

// Firestore ke saare raaste banaawati DB par mod do.
// (autoChase.js ne `admin.firestore()` require ke waqt pakda tha — wo wahi
//  ek object hai jise hum yahan badal rahe hain, isliye ye kaam karta hai.)
db.collection = function (name) {
    const base = naklaQuery(name, [], null, null, null);
    return Object.assign({}, base, {
        doc: (id) => naklaDoc(name, id),
        add: async (data) => {
            LIKHA.push({ kya: 'add', path: name, data: data });
            return { id: 'jaanch' };
        },
    });
};

db.runTransaction = async function (fn) {
    const t = {
        get: (ref) => ref.get(),
        set: (ref, d) => {
            LIKHA.push({ kya: 'tx set', path: ref.path, data: d });
            // asli transaction ki tarah sach mein likho (pehle sirf LIKHA mein jaata tha)
            const [c, i] = ref.path.split('/');
            NAKLI_DB[c] = NAKLI_DB[c] || {};
            NAKLI_DB[c][i] = d;
            return t;
        },
        update: (ref, d) => {
            LIKHA.push({ kya: 'tx update', path: ref.path, data: d });
            const [c, i] = ref.path.split('/');
            NAKLI_DB[c][i] = Object.assign({}, NAKLI_DB[c][i], d);
            return t;
        },
    };
    return await fn(t);
};

// ⚠️ `admin.messaging = ...` seedha likhne se KUCH NAHI HOTA — firebase-admin
//    use `Object.defineProperty` se banata hai (sirf getter), isliye saada
//    assignment chup-chaap fail ho jaata hai. Isi wajah se pehli baar jaanch
//    mein "notification gaya" wala test fail ho raha tha, jabki code sahi tha.
Object.defineProperty(admin, 'messaging', {
    configurable: true,
    value: () => ({
        send: async (msg) => {
            BHEJA.push({
                title: (msg.data || {}).title,
                body: (msg.data || {}).body,
                orderId: (msg.data || {}).orderId,
                type: (msg.data || {}).type,
            });
            return 'jaanch';
        },
    }),
});

// Net par kuch bhi na jaye
global.fetch = async () => { throw new Error('jaanch mein net band hai'); };

const autoChase = require('D:/Pawanveg Food With Claude/firebase/functions/products/autoChase.js');
const AC = autoChase._jaanch;

// ===========================================================================
//  JAANCH KA DHAANCHA
// ===========================================================================
let sab = true;
function batao(naam, theek, extra) {
    if (!theek) sab = false;
    console.log(`  ${theek ? '✅' : '❌'} ${naam.padEnd(52)} ${extra || ''}`);
}

function saaf(cfgPatch) {
    NAKLI_DB = {
        settings: {
            AutoPilot: Object.assign({ on: true, cancelKaro: false }, cfgPatch || {}),
            DriverNearBy: { minimumDepositToRideAccept: '-2000' },
        },
        restaurant_orders: {},
        order_timings: {},
        order_chase: {},
        auto_decisions: {},
        auto_counters: {},
        users: {
            'dukaan1': { fcmToken: 'tok-dukaan', role: 'vendor' },
            'grahak1': { fcmToken: 'tok-grahak', role: 'customer' },
            'driverA': { role: 'driver', isActive: true, fcmToken: 'tok-A', wallet_amount: 0 },
            'driverB': { role: 'driver', isActive: true, fcmToken: 'tok-B', wallet_amount: -1999 },
            // 14 Oct: hadd (-2000) se neeche — dispatch ise order deta hi nahi, to bulana bhi nahi
            'driverE': { role: 'driver', isActive: true, fcmToken: 'tok-E', wallet_amount: -2735 },
            'driverC': { role: 'driver', isActive: true, fcmToken: 'tok-C', vendorID: 'dukaan1' },
            'driverD': { role: 'driver', isActive: true, fcmToken: 'tok-D', inProgressOrderID: ['x'] },
        },
    };
    LIKHA = [];
    BHEJA = [];
}

function order(id, patch) {
    NAKLI_DB.restaurant_orders[id] = Object.assign({
        status: 'Order Placed',
        createdAt: ab(1),
        totalAmount: 250,
        authorID: 'grahak1',
        vendorID: 'v1',
        payment_method: 'Razorpay',
        author: { firstName: 'Test', phoneNumber: '9000000005' },
        vendor: { title: 'Test Dukaan', author: 'dukaan1', phonenumber: '9000000006' },
    }, patch || {});
}

/** kaunse faisle likhe gaye */
function faisle() {
    return LIKHA.filter(l => l.kya === 'add' && l.path === 'auto_decisions').map(l => l.data.kaam);
}

// ===========================================================================
//  JAANCH
// ===========================================================================
(async () => {
    console.log('\n============================================================');
    console.log('  AUTO-PILOT — POORI JAANCH (banaawati data)');
    console.log('============================================================\n');

    // ---------------------------------------------------------------
    console.log('A2 — DUKAAN NE ACCEPT NAHI KIYA\n');

    // 1. Abhi waqt nahi hua
    saaf();
    order('o1', { createdAt: ab(2) });
    await AC.dukaanKaPeecha(await AC.config());
    batao('2 minute par kuch nahi hota', faisle().length === 0, `(${faisle().join(',') || 'kuch nahi'})`);

    // 2. Pehla nudge
    saaf();
    order('o1', { createdAt: ab(4) });
    await AC.dukaanKaPeecha(await AC.config());
    batao('4 minute par dukaan ko pehla message', faisle().includes('dukaan-nudge-1'), `(${faisle().join(',')})`);
    batao('  ...aur wo message dukaan ke phone par gaya', BHEJA.length === 1 && BHEJA[0].orderId === 'o1');

    // 3. Dobara chalane par dobara nahi bhejta
    const pehleKitne = BHEJA.length;
    LIKHA = []; BHEJA = [];
    await AC.dukaanKaPeecha(await AC.config());
    batao('  ...dobara chalane par DOBARA nahi bhejta', BHEJA.length === 0, `(pehle ${pehleKitne}, ab ${BHEJA.length})`);

    // 4. Doosra nudge
    saaf();
    order('o1', { createdAt: ab(7) });
    await AC.dukaanKaPeecha(await AC.config());
    batao('7 minute par doosra, tez message', faisle().includes('dukaan-nudge-2'), `(${faisle().join(',')})`);

    // 5. Cancel BAND hai
    saaf({ cancelKaro: false });
    order('o1', { createdAt: ab(9) });
    await AC.dukaanKaPeecha(await AC.config());
    batao('9 min par cancel BAND ho to cancel NAHI hota', faisle().includes('cancel-roka') && !faisle().includes('auto-cancel'), `(${faisle().join(',')})`);
    batao('  ...order ka status waisa hi rehta hai', NAKLI_DB.restaurant_orders.o1.status === 'Order Placed');

    // 6. Cancel CHALU
    saaf({ cancelKaro: true });
    order('o1', { createdAt: ab(9) });
    await AC.dukaanKaPeecha(await AC.config());
    batao('9 min par cancel CHALU ho to cancel hota hai', faisle().includes('auto-cancel'), `(${faisle().join(',')})`);
    batao('  ...status "Order Cancelled" hota hai', NAKLI_DB.restaurant_orders.o1.status === 'Order Cancelled');
    batao('  ...wajah order par likhi jaati hai', !!NAKLI_DB.restaurant_orders.o1.autoCancelReason,
        `"${NAKLI_DB.restaurant_orders.o1.autoCancelReason || ''}"`);

    // 7. 🔴 PAISA — sabse zaroori jaanch
    const paisaChhua = LIKHA.filter(l =>
        /wallet/.test(l.path) ||
        (l.data && (l.data.wallet_amount !== undefined || l.data.amount !== undefined)));
    batao('🔴 cancel karte waqt PAISA bilkul nahi chhua', paisaChhua.length === 0,
        paisaChhua.length ? JSON.stringify(paisaChhua[0]) : '(refund.js ka kaam hai)');

    // 8. Purana order
    saaf({ cancelKaro: true });
    order('purana', { createdAt: ab(200 * 24 * 60) });
    await AC.dukaanKaPeecha(await AC.config());
    batao('200 din purana order bilkul nahi chheda', faisle().length === 0 && BHEJA.length === 0,
        `(${faisle().join(',') || 'kuch nahi'})`);

    // 9. Purana order naye ko na dabaye — SABSE ZAROORI
    saaf({ cancelKaro: false });
    for (let i = 0; i < 55; i++) order('p' + i, { createdAt: ab(200 * 24 * 60 + i) });
    order('naya', { createdAt: ab(4) });
    await AC.dukaanKaPeecha(await AC.config());
    batao('55 purane order ke beech NAYA order phir bhi pakda gaya',
        faisle().includes('dukaan-nudge-1'), `(${faisle().join(',') || 'kuch nahi'})`);

    // 10. Race — dukaan ne theek usi pal accept kar liya
    saaf({ cancelKaro: true });
    order('o1', { createdAt: ab(9), status: 'Order Accepted' });
    const kiya = await AC.cancelKaro(naklaDoc('restaurant_orders', 'o1'), 'o1', 9, 'Test Dukaan');
    batao('dukaan usi pal accept kar le to cancel NAHI hota', kiya === false && NAKLI_DB.restaurant_orders.o1.status === 'Order Accepted');

    // ---------------------------------------------------------------
    console.log('\nA3 — DRIVER NAHI MIL RAHA\n');

    // 11. Ghadi shuru
    saaf();
    order('d1', { status: 'Order Accepted', createdAt: ab(6) });
    await AC.driverKiSeedhi(await AC.config());
    const ghadiLagi = LIKHA.some(l => l.data && l.data.driverGhadiShuruAt);
    batao('order_timings na ho to ghadi pehli baar par shuru hoti hai', ghadiLagi);

    // 12. 6 minute — grahak ko batao
    saaf();
    order('d1', { status: 'Order Accepted', createdAt: ab(8) });
    NAKLI_DB.order_timings.d1 = { acceptedAt: ab(6), createdAt: ab(8) };
    await AC.driverKiSeedhi(await AC.config());
    batao('6 min par GRAHAK ko sach bata diya jaata hai', faisle().includes('grahak-ko-bataya'), `(${faisle().join(',')})`);
    batao('  ...message grahak ke phone par gaya', BHEJA.length === 1 && BHEJA[0].orderId === 'd1');

    // 13. 9 minute — sab driver
    saaf();
    order('d1', { status: 'Order Accepted', createdAt: ab(11) });
    NAKLI_DB.order_timings.d1 = { acceptedAt: ab(9), createdAt: ab(11) };
    await AC.driverKiSeedhi(await AC.config());
    batao('9 min par sab khaali driver bulaye jaate hain', faisle().includes('driver-broadcast'), `(${faisle().join(',')})`);
    // `type` se gino, title se nahi — dukaan wale message ka title bhi
    // "Driver ka intezaar hai" hai, isliye title par filter jhooth bolta hai.
    const driverKoGaye = BHEJA.filter(b => b.type === 'driver_help').length;
    batao('  ...sirf khaali driver ko (dukaan ka apna / busy / wallet hadd se neeche chhoda)', driverKoGaye === 2,
        `(${driverKoGaye} driver — A aur B; C dukaan ka hai, D busy hai, E ka wallet -2000 se neeche)`);
    const yaad = BHEJA.filter(b => b.type === 'driver_wallet_yaad');
    batao('  ...hadd se neeche wale (E) ko "cash jama karo" gaya', yaad.length === 1,
        `(${yaad.length}) ${yaad[0] ? yaad[0].body || '' : ''}`);
    await AC.sabDriverKoBulao(NAKLI_DB.restaurant_orders.d1, 'd2');   // doosra atka order
    batao('  ...doosre order par A,B phir bulaye gaye',
        BHEJA.filter(b => b.type === 'driver_help').length === 4);
    batao('  ...par "cash jama karo" usi din dobara nahi jaata',
        BHEJA.filter(b => b.type === 'driver_wallet_yaad').length === 1);

    // 14. 13 minute — chetavni + nishaan
    saaf();
    order('d1', { status: 'Driver Pending', createdAt: ab(15) });
    NAKLI_DB.order_timings.d1 = { acceptedAt: ab(13), createdAt: ab(15) };
    await AC.driverKiSeedhi(await AC.config());
    batao('13 min par grahak ko dobara + nishaan lagta hai', faisle().includes('driver-chetavni'), `(${faisle().join(',')})`);
    batao('  ...roz ki report ke liye dhyaanDo=true likha', NAKLI_DB.order_chase.d1 && NAKLI_DB.order_chase.d1.dhyaanDo === true);

    // 15. 🔴 A3 mein cancel kabhi nahi
    const cancelHua = LIKHA.some(l => l.data && l.data.status === 'Order Cancelled');
    batao('🔴 driver na milne par order CANCEL nahi hota', !cancelHua, '(khaana ban chuka hai)');

    // 16. Takeaway
    saaf();
    order('t1', { status: 'Order Accepted', createdAt: ab(20), takeAway: true });
    NAKLI_DB.order_timings.t1 = { acceptedAt: ab(18), createdAt: ab(20) };
    await AC.driverKiSeedhi(await AC.config());
    batao('takeaway order par driver wala kaam nahi hota', faisle().length === 0, `(${faisle().join(',') || 'kuch nahi'})`);

    // ---------------------------------------------------------------
    console.log('\nBACHAV KE PEHRE\n');

    // 17. Roz ki hadd
    saaf({ rozKiHadd: 5 });
    const aajIst = new Date(Date.now() + 5.5 * 3600 * 1000).toISOString().slice(0, 10);
    NAKLI_DB.auto_counters[aajIst] = { bheje: 5 };
    const rukaHai = await AC.haddSeBaahar(await AC.config());
    batao('roz ki hadd paar hote hi sab ruk jaata hai', rukaHai === true);

    // 18. Hadd ke andar
    NAKLI_DB.auto_counters[aajIst] = { bheje: 2 };
    batao('hadd ke andar ho to chalta rehta hai', (await AC.haddSeBaahar(await AC.config())) === false);

    // 19. settings/AutoPilot { on: false }
    saaf({ on: false });
    const cfgBand = await AC.config();
    batao('settings mein on=false padha jaata hai', cfgBand.on === false);

    // 20. Number banana
    batao('grahak ka WhatsApp number theek banta hai',
        AC.grahakKaNumber({ author: { phoneNumber: '+91 98765 43210' } }) === '919000000005');
    batao('adha-adhura number chhod diya jaata hai',
        AC.grahakKaNumber({ author: { phoneNumber: '123' } }) === null);

    // ---------------------------------------------------------------
    console.log('\n============================================================');
    console.log(sab ? '  ✅ SAB THEEK' : '  ❌ KUCH GALAT HAI — deploy mat karo');
    console.log('============================================================\n');
    process.exit(sab ? 0 : 1);
})();
