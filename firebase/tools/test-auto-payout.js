/**
 * ============================================================================
 *  AUTO PAYOUT ki poori jaanch — Firestore EMULATOR par, nakli CASHFREE ke saath
 * ----------------------------------------------------------------------------
 *  Asli Firestore ya asli Cashfree ko haath nahi lagta. Har woh haalat jaanchi
 *  jaati hai jisme paisa do baar ja sakta hai ya gum ho sakta hai.
 *
 *  Nakli Cashfree wahi karta hai jo asli sandbox ne 16 Dec 2026 ko kiya:
 *   - ek transfer_id par doosra transfer KABHI nahi (409 transfer_id_already_exists)
 *   - GET na mile to 404 transfer_id_not_found
 *   - beneficiary ki takkar par 409 conflict_with_existing_beneficiary
 *
 *  CHALANE KA TARIKA (JDK 21 chahiye):
 *    cd "D:/Pawanveg Food With Claude/firebase"
 *    export JAVA_HOME="D:/android-tools/jdk-21.0.11+10" PATH="/d/android-tools/jdk-21.0.11+10/bin:$PATH"
 *    npx firebase emulators:exec --only firestore --project demo-autopayout "node tools/test-auto-payout.js"
 * ============================================================================
 */
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

if (!process.env.FIRESTORE_EMULATOR_HOST) {
    console.error('🔴 FIRESTORE_EMULATOR_HOST nahi hai — ye jaanch sirf emulator par chalti hai.');
    process.exit(2);
}
process.env.GCLOUD_PROJECT = process.env.GCLOUD_PROJECT || 'demo-autopayout';
process.env.CASHFREE_ENV = 'test';
process.env.CASHFREE_CLIENT_ID = 'nakli_id';
process.env.CASHFREE_CLIENT_SECRET = 'nakli_secret';
delete process.env.CASHFREE_BASE_URL;
delete process.env.SACHIN_WHATSAPP;
delete process.env.WHATSAPP_TEST_NUMBERS;

const crypto = require('crypto');
const admin = require('firebase-admin');
admin.initializeApp({ projectId: process.env.GCLOUD_PROJECT });
const db = admin.firestore();
const { Timestamp } = require('firebase-admin/firestore');

const AP = require('../functions/products/autoPayout');
const L = require('../functions/products/autoPayoutLogic');
const T = AP._test;

// ---------------------------------------------------------------------------
//  Nakli Cashfree
// ---------------------------------------------------------------------------
const cf = {
    bens: {},          // beneficiary_id -> ben
    transfers: {},     // transfer_id -> transfer
    aglaPost: [],      // agle POST /transfers ka bartaav
    aglaGet: [],       // agle GET /transfers ka bartaav (jaanch wali id chhod kar)
    posts: 0, gets: 0,
    band: false,       // true = IP whitelist nahi / key galat (sab 401)
    reset() { this.bens = {}; this.transfers = {}; this.aglaPost = []; this.aglaGet = []; this.posts = 0; this.gets = 0; this.band = false; },
};
let cfid = 1000;
const q = (path, k) => decodeURIComponent((path.match(new RegExp(`[?&]${k}=([^&]+)`)) || [])[1] || '');
const nakliCashfree = async (method, path, body) => {
    if (cf.band) return { status: 401, json: { code: 'authentication_failed', type: 'authentication_error', message: 'Invalid clientId and clientSecret combination' } };
    if (method === 'POST' && path === '/beneficiary') {
        const i = body.beneficiary_instrument_details || {};
        if (!/^[A-Za-z0-9_|.-]{1,50}$/.test(body.beneficiary_id || '')) return { status: 400, json: { code: 'beneficiary_id_invalid', message: 'bad id' } };
        if (!/^[A-Za-z ]{1,100}$/.test(body.beneficiary_name || '')) return { status: 400, json: { code: 'beneficiary_name_invalid', message: 'bad name' } };
        if (cf.bens[body.beneficiary_id]) return { status: 409, json: { code: 'conflict_with_existing_beneficiary', message: 'beneficiary_id already exists' } };
        if (i.bank_account_number && Object.values(cf.bens).some((b) => b.beneficiary_instrument_details.bank_account_number === i.bank_account_number && b.beneficiary_instrument_details.bank_ifsc === i.bank_ifsc)) {
            return { status: 409, json: { code: 'conflict_with_existing_beneficiary', message: 'Beneficiary with the given bank_account_number and bank_ifsc already exists' } };
        }
        cf.bens[body.beneficiary_id] = { beneficiary_id: body.beneficiary_id, beneficiary_name: body.beneficiary_name, beneficiary_instrument_details: { ...i }, beneficiary_status: 'VERIFIED' };
        return { status: 201, json: { ...cf.bens[body.beneficiary_id] } };
    }
    if (method === 'GET' && path.startsWith('/beneficiary?')) {
        const id = q(path, 'beneficiary_id');
        const acc = q(path, 'bank_account_number'), ifsc = q(path, 'bank_ifsc');
        const b = id ? cf.bens[id] : Object.values(cf.bens).find((x) => x.beneficiary_instrument_details.bank_account_number === acc && x.beneficiary_instrument_details.bank_ifsc === ifsc);
        return b ? { status: 200, json: { ...b } } : { status: 404, json: { code: 'beneficiary_not_found', message: 'Beneficiary id does not exist' } };
    }
    if (method === 'GET' && path.startsWith('/transfers?')) {
        const tid = q(path, 'transfer_id');
        if (!tid.startsWith('pvjaanch')) {
            cf.gets++;
            const b = cf.aglaGet.shift();
            if (b === '500') return { status: 500, json: { code: 'internal_server_error', type: 'api_error' } };
            if (b === 'net') return { status: 0, json: null, netGalti: 'socket hang up' };
            if (b === 'jhootha-404') return { status: 404, json: { code: 'transfer_id_not_found', message: 'transfer_id does not exist' } };
        }
        const t = cf.transfers[tid];
        return t ? { status: 200, json: { ...t } } : { status: 404, json: { code: 'transfer_id_not_found', message: 'transfer_id does not exist' } };
    }
    if (method === 'POST' && path === '/transfers') {
        cf.posts++;
        const b = cf.aglaPost.shift() || 'ok';
        if (!/^[A-Za-z0-9_]{1,40}$/.test(body.transfer_id || '')) return { status: 400, json: { code: 'transfer_id_invalid', message: 'bad transfer id' } };
        if (!(body.transfer_amount >= 1)) return { status: 400, json: { code: 'transfer_amount_invalid', message: 'bad amount' } };
        if (!/^[A-Za-z0-9 ]{1,70}$/.test(body.transfer_remarks || '')) return { status: 400, json: { code: 'transfer_remarks_invalid', message: 'bad remarks' } };
        // Asli Cashfree ka niyam — ek transfer_id, ek hi transfer. Hamesha.
        if (cf.transfers[body.transfer_id]) return { status: 409, json: { code: 'transfer_id_already_exists', message: 'Transfer Id already exists' } };
        if (!cf.bens[(body.beneficiary_details || {}).beneficiary_id]) return { status: 404, json: { code: 'beneficiary_not_found', message: 'Beneficiary id does not exist' } };
        const banao = (status = 'RECEIVED', code = 'RECEIVED') => {
            cf.transfers[body.transfer_id] = { transfer_id: body.transfer_id, cf_transfer_id: String(++cfid), status, status_code: code, transfer_amount: body.transfer_amount, transfer_mode: body.transfer_mode, beneficiary_details: body.beneficiary_details, body: JSON.stringify(body) };
            return { ...cf.transfers[body.transfer_id] };
        };
        if (b === 'ok') return { status: 200, json: banao() };
        if (b === '400') return { status: 400, json: { code: 'transfer_amount_invalid', message: 'transfer_amount is invalid' } };
        if (b === '500') return { status: 500, json: { code: 'internal_server_error', type: 'api_error' } };
        if (b === 'net') return { status: 0, json: null, netGalti: 'socket hang up' };
        if (b === 'ok-baad-mein-500') { banao(); return { status: 500, json: null }; }
        if (b === 'rejected-balance') return { status: 200, json: banao('REJECTED', 'INSUFFICIENT_BALANCE') };
        if (b === 'rejected-dohra') return { status: 200, json: { transfer_id: body.transfer_id, status: 'REJECTED', status_code: 'DUPLICATE_TRANSFER' } };
    }
    return { status: 404, json: { code: 'not_found' } };
};
T._setHttp(nakliCashfree);
const cfTaaza = () => T._setHttp(nakliCashfree); // "juda hai" ka 60s cache saaf

// ---------------------------------------------------------------------------
let pass = 0, fail = 0;
function jaancho(naam, shart, byora) {
    if (shart) { pass++; console.log('  ✅ ' + naam); } else { fail++; console.log('  ❌ ' + naam + (byora !== undefined ? '  → ' + JSON.stringify(byora) : '')); }
}
async function saafKaro() {
    for (const c of ['users', 'vendors', 'payout_khaate', 'auto_payout_din', 'auto_payout_items', 'payouts', 'driver_payouts', 'wallet', 'settings']) {
        const s = await db.collection(c).get();
        const b = db.batch(); s.forEach((d) => b.delete(d.ref)); if (!s.empty) await b.commit();
    }
    cf.reset(); cfTaaza();
}
const wallet = async (uid) => (await db.collection('users').doc(uid).get()).data().wallet_amount;
const item = async (id) => (await db.collection('auto_payout_items').doc(id).get()).data();
const ctx = (uid) => ({ auth: { uid } });
const PURANA = Timestamp.fromMillis(Date.now() - 3 * 86400 * 1000);
const transferGinti = (id) => Object.values(cf.transfers).filter((t) => t.transfer_id === L.transferId(id)).length;

async function duniyaBanao() {
    await db.collection('settings').doc('autoPayout').set({ chalu: true, manzooriChahiye: true, ekAadmiHadd: 5000, ekDinHadd: 8000, minRakam: 100 });
    await db.collection('vendors').doc('v1').set({ title: 'Dukaan Ek', author: 'malik1' });
    await db.collection('vendors').doc('v2').set({ title: 'Dukaan Do', author: 'malik2' });
    await db.collection('vendors').doc('v3').set({ title: 'Bina Khaata', author: 'malik3' });
    await db.collection('vendors').doc('v4').set({ title: 'Kam Paisa', author: 'malik4' });
    await db.collection('users').doc('malik1').set({ role: 'vendor', vendorID: 'v1', wallet_amount: 1250.75 });
    await db.collection('users').doc('malik2').set({ role: 'vendor', vendorID: 'v2', wallet_amount: 9000 });
    await db.collection('users').doc('malik3').set({ role: 'vendor', vendorID: 'v3', wallet_amount: 700 });
    await db.collection('users').doc('malik4').set({ role: 'vendor', vendorID: 'v4', wallet_amount: 60 });
    await db.collection('users').doc('karmchari').set({ role: 'vendor', vendorID: 'v1', wallet_amount: 5000 });
    await db.collection('users').doc('driver1').set({ role: 'driver', firstName: 'Ramu', wallet_amount: 800, driverEarningType: 'affiliate' });
    await db.collection('users').doc('driver2').set({ role: 'driver', firstName: 'Naya', wallet_amount: 900, driverEarningType: 'perParcel' });
    await db.collection('users').doc('salaryDriver').set({ role: 'driver', firstName: 'Salary', wallet_amount: 3000 });
    await db.collection('users').doc('bandDriver').set({ role: 'driver', firstName: 'Band', wallet_amount: 700, driverEarningType: 'affiliate', active: false });
    await db.collection('users').doc('puranaDriver').set({ role: 'driver', firstName: 'Purana', wallet_amount: 500, driverEarningType: 'affiliate' });
    await db.collection('users').doc('liveDriver').set({ role: 'driver', firstName: 'Live', wallet_amount: 0, driverEarningType: 'affiliate' });
    await db.collection('users').doc('grahak1').set({ role: 'customer', wallet_amount: 500 });
    // RazorpayX ke zamane ka khaata — naye system mein kabhi nahi chalna chahiye
    await db.collection('payout_khaate').doc('puranaDriver').set({ uid: 'puranaDriver', role: 'driver', type: 'upi', vpa: 'p@ybl', mode: 'test', status: 'chalu', fundAccountId: 'fa_purana', badlaAt: PURANA });
}

async function khaataJodo(uid, data) {
    return AP.payoutKhaataJodo.run(data, ctx(uid));
}
async function khaataPurana(uid) {
    await db.collection('payout_khaate').doc(uid).update({ badlaAt: PURANA });
}

(async () => {
    // ======================================================================
    console.log('\n1. Hisaab ke chhote kaam (bina Firebase)');
    const s0 = L.settingsBanao({ rokRakam: 50, ekAadmiHadd: 1000 });
    jaancho('rakam: 1250.75 - 50 rok = 1200, hadd 1000', L.rakamNikalo(1250.75, s0) === 1000);
    jaancho('rakam: 140.9 - 50 = 90 < 100 → 0', L.rakamNikalo(140.9, s0) === 0);
    jaancho('rakam: minus balance → 0', L.rakamNikalo(-500, s0) === 0);
    jaancho('rakam: "abc" → 0', L.rakamNikalo('abc', s0) === 0);
    jaancho('settings: default band', L.settingsBanao(null).chalu === false && L.settingsBanao({ chalu: 'true' }).chalu === false);
    jaancho('settings: minus hadd nahi maani', L.settingsBanao({ ekDinHadd: -5 }).ekDinHadd === 200000);
    const id0 = L.itemId('2026-12-16', 'A'.repeat(28));
    const t0 = L.transferId(id0);
    jaancho('transfer_id <= 40, sirf akshar/ank/_', t0.length <= 40 && /^[A-Za-z0-9_]+$/.test(t0), t0);
    jaancho('transfer_id har baar same', L.transferId(id0) === t0);
    jaancho('alag item → alag transfer_id', L.transferId(L.itemId('2026-12-17', 'A'.repeat(28))) !== t0);
    const b0 = L.beneficiaryId('test', 'A'.repeat(28), { type: 'bank', accountNumber: '123456789', ifsc: 'SBIN0001234' });
    jaancho('beneficiary_id <= 50, saaf akshar', b0.length <= 50 && /^[A-Za-z0-9_|.-]+$/.test(b0), b0);
    jaancho('beneficiary_id: test/live alag', b0 !== L.beneficiaryId('live', 'A'.repeat(28), { type: 'bank', accountNumber: '123456789', ifsc: 'SBIN0001234' }));
    jaancho('Cashfree naam: sirf akshar/space', L.cfNaam("Ram-Lal 2 D'Souza.") === 'Ram Lal D Souza', L.cfNaam("Ram-Lal 2 D'Souza."));
    jaancho('IFSC galat mana', !!L.khaataJaancho({ type: 'bank', holderName: 'Ram Lal', accountNumber: '123456789', ifsc: 'SBIN123' }).galti);
    jaancho('account number galat mana', !!L.khaataJaancho({ type: 'bank', holderName: 'Ram Lal', accountNumber: '12ab', ifsc: 'SBIN0001234' }).galti);
    jaancho('UPI galat mana', !!L.khaataJaancho({ type: 'upi', holderName: 'Ram Lal', vpa: 'ramlal' }).galti);
    jaancho('UPI sahi', L.khaataJaancho({ type: 'upi', holderName: 'Ram Lal', vpa: 'RamLal@okaxis' }).vpa === 'ramlal@okaxis');
    jaancho('naam 3 se kam mana', !!L.khaataJaancho({ type: 'upi', holderName: 'R', vpa: 'a@ok' }).galti);
    jaancho('naam bina English akshar (jaise Hindi) mana', !!L.khaataJaancho({ type: 'upi', holderName: 'राम लाल', vpa: 'a@ok' }).galti);
    jaancho('SUCCESS + COMPLETED = poora', L.statusKaKaam('SUCCESS', 'COMPLETED') === 'poora');
    jaancho('SUCCESS + SENT_TO_BENEFICIARY = abhi pakka nahi', L.statusKaKaam('SUCCESS', 'SENT_TO_BENEFICIARY') === 'intezaar');
    jaancho('FAILED/REJECTED/MANUALLY_REJECTED/REVERSED = wapas', ['FAILED', 'REJECTED', 'MANUALLY_REJECTED', 'REVERSED'].every((x) => L.statusKaKaam(x, 'X') === 'wapas'));
    jaancho('RECEIVED/PENDING/QUEUED/APPROVAL_PENDING/koi naya = intezaar', ['RECEIVED', 'PENDING', 'QUEUED', 'APPROVAL_PENDING', 'KUCH_NAYA', ''].every((x) => L.statusKaKaam(x) === 'intezaar'));
    jaancho('REJECTED + DUPLICATE_TRANSFER = dohra (wapas NAHI)', L.dohraJawab('REJECTED', 'DUPLICATE_TRANSFER') && L.lagaoKya('bheja', 'REJECTED', 'DUPLICATE_TRANSFER') === null);
    jaancho('status: wapas ke baad kuch nahi', L.lagaoKya('wapas', 'SUCCESS', 'COMPLETED') === null);
    jaancho('status: processed ke baad REVERSED = wapas', L.lagaoKya('processed', 'REVERSED', 'RETURNED_FROM_BENEFICIARY') === 'wapas');
    jaancho('status: processed ke baad PENDING = kuch nahi', L.lagaoKya('processed', 'PENDING') === null);
    jaancho('status: manzoori-baaki par nateeja = kuch nahi', L.lagaoKya('manzoori-baaki', 'SUCCESS', 'COMPLETED') === null);
    jaancho('jawab: 401/403/409/429/500/0 = pata-nahi', [401, 403, 409, 429, 500, 0].every((x) => L.jawabKaMatlab(x) === 'pata-nahi'));
    jaancho('jawab: 400/404/422 = nahi-bana', [400, 404, 422].every((x) => L.jawabKaMatlab(x) === 'nahi-bana'));
    const raw = Buffer.from('{"a":1}');
    const sig = crypto.createHmac('sha256', 'nakli_secret').update('1700000000' + raw.toString()).digest('base64');
    jaancho('webhook signature sahi', L.cfSignatureSahi(raw, '1700000000', sig, 'nakli_secret'));
    jaancho('webhook signature galat / timestamp alag / secret khaali', !L.cfSignatureSahi(raw, '1700000000', (sig[0] === 'A' ? 'B' : 'A') + sig.slice(1), 'nakli_secret') && !L.cfSignatureSahi(raw, '1700000001', sig, 'nakli_secret') && !L.cfSignatureSahi(raw, '1700000000', sig, ''));
    jaancho('CASHFREE_ENV: sirf test/live', L.cfMode('test') === 'test' && L.cfMode(' LIVE ') === 'live' && L.cfMode('prod') === null && L.cfMode('') === null);

    // ======================================================================
    console.log('\n2. Khaata jodna');
    await saafKaro(); await duniyaBanao();
    const r1 = await khaataJodo('malik1', { type: 'bank', holderName: 'Malik Ek', accountNumber: '123456789012', ifsc: 'sbin0001234' });
    jaancho('dukaan maalik ka khaata juda (test mode = chalu)', r1.status === 'chalu' && r1.last4 === '9012' && r1.ifsc === 'SBIN0001234', r1);
    const kd = (await db.collection('payout_khaate').doc('malik1').get()).data();
    jaancho('poora account number Firestore mein NAHI', !JSON.stringify(kd).includes('123456789012'));
    jaancho('Cashfree mein beneficiary bana + khaate par id', !!cf.bens[kd.beneficiaryId] && kd.gateway === 'cashfree' && kd.mode === 'test');
    const r1b = await khaataJodo('malik1', { type: 'bank', holderName: 'Malik Ek', accountNumber: '123456789012', ifsc: 'SBIN0001234' });
    const kd1b = (await db.collection('payout_khaate').doc('malik1').get()).data();
    jaancho('wahi khaata dobara → wahi beneficiary (409 ko sambhala)', r1b.status === 'chalu' && kd1b.beneficiaryId === kd.beneficiaryId && Object.keys(cf.bens).length === 1);
    let mana = null;
    try { await khaataJodo('karmchari', { type: 'upi', holderName: 'Karm Chari', vpa: 'k@okaxis' }); } catch (e) { mana = e.code; }
    jaancho('karmchari (maalik nahi) ko mana', mana === 'permission-denied', mana);
    mana = null;
    try { await khaataJodo('grahak1', { type: 'upi', holderName: 'Grahak Ek', vpa: 'g@okaxis' }); } catch (e) { mana = e.code; }
    jaancho('grahak ko mana', mana === 'permission-denied', mana);
    mana = null;
    try { await AP.payoutKhaataJodo.run({ type: 'upi', holderName: 'Koi', vpa: 'k@ok' }, {}); } catch (e) { mana = e.code; }
    jaancho('bina login mana', mana === 'unauthenticated', mana);
    // Kisi aur ne malik1 ka hi bank khaata diya → usi id par, par admin-jaanch
    const rAur = await khaataJodo('bandDriver', { type: 'bank', holderName: 'Band Driver', accountNumber: '123456789012', ifsc: 'SBIN0001234' });
    const kAur = (await db.collection('payout_khaate').doc('bandDriver').get()).data();
    jaancho('doosre ka bank khaata → admin-jaanch (chalu NAHI)', rAur.status === 'admin-jaanch' && kAur.beneficiaryId === kd.beneficiaryId, [rAur.status]);
    // Live mode mein naya khaata → admin-jaanch
    process.env.CASHFREE_ENV = 'live';
    const rLive = await khaataJodo('liveDriver', { type: 'upi', holderName: 'Live Driver', vpa: 'live@ybl' });
    process.env.CASHFREE_ENV = 'test';
    jaancho('LIVE mein naya khaata → admin-jaanch', rLive.status === 'admin-jaanch', rLive);
    await khaataJodo('malik2', { type: 'upi', holderName: 'Malik Do', vpa: 'malik2@okaxis' });
    await khaataJodo('driver1', { type: 'bank', holderName: 'Ramu Driver', accountNumber: '998877665544', ifsc: 'HDFC0000123' });
    await khaataJodo('driver2', { type: 'upi', holderName: 'Naya Driver', vpa: 'naya@ybl' });
    await khaataJodo('malik4', { type: 'upi', holderName: 'Malik Char', vpa: 'm4@ybl' });
    await khaataJodo('salaryDriver', { type: 'upi', holderName: 'Salary Driver', vpa: 'sal@ybl' });
    for (const u of ['malik1', 'malik2', 'driver1', 'malik4', 'salaryDriver', 'bandDriver', 'liveDriver']) await khaataPurana(u);
    // driver2 ka khaata abhi-abhi bana → ruka rehna chahiye
    const dekho = await AP.payoutKhaataDekho.run({}, ctx('malik1'));
    jaancho('khaata dekho: sirf aakhri 4 ank', dekho.hai && dekho.last4 === '9012' && dekho.modeMilta === true && !JSON.stringify(dekho).includes('123456789012'));

    // ======================================================================
    console.log('\n3. Roz raat ki list');
    await db.collection('settings').doc('autoPayout').update({ chalu: false });
    let n = await T.raatKaKaam('2026-12-16');
    jaancho('chalu=false → kuch nahi', n.band === true && (await db.collection('auto_payout_items').get()).empty);
    await db.collection('settings').doc('autoPayout').update({ chalu: true });
    n = await T.raatKaKaam('2026-12-16');
    const items = (await db.collection('auto_payout_items').get()).docs.map((d) => d.data());
    const byUid = Object.fromEntries(items.map((x) => [x.uid, x]));
    jaancho('malik1: ₹1250 (paise chhode)', byUid.malik1 && byUid.malik1.rakam === 1250, byUid.malik1);
    jaancho('malik2: ek aadmi ki hadd ₹5000', byUid.malik2 && byUid.malik2.rakam === 5000, byUid.malik2);
    jaancho('driver1: ₹800', byUid.driver1 && byUid.driver1.rakam === 800);
    jaancho('din ki hadd ₹8000 se upar nahi', n.kul <= 8000, n.kul);
    jaancho('malik3 (khaata nahi) ruka aur report mein', !byUid.malik3 && n.chhode.some((x) => x.uid === 'malik3'));
    jaancho('driver2 (khaata abhi-abhi bana) ruka', !byUid.driver2 && n.chhode.some((x) => x.uid === 'driver2' && /badla/.test(x.kaaran)));
    jaancho('purana RazorpayX khaata → ruka ("dobara jodna hoga")', !byUid.puranaDriver && n.chhode.some((x) => x.uid === 'puranaDriver' && /dobara jodna/.test(x.kaaran)));
    jaancho('malik4 (₹60 < min) list mein nahi', !byUid.malik4);
    jaancho('karmchari / grahak kabhi nahi', !byUid.karmchari && !byUid.grahak1);
    jaancho('salary wala driver nahi (wallet = COD ka hisaab)', !byUid.salaryDriver);
    jaancho('band (active false) driver nahi', !byUid.bandDriver);
    jaancho('sab manzoori-baaki', items.every((x) => x.status === 'manzoori-baaki'));
    jaancho('har item par cashfree + beneficiary + transfer_id', items.every((x) => x.gateway === 'cashfree' && !!x.beneficiaryId && x.transferId === L.transferId(x.id)));
    jaancho('wallet abhi CHHUA NAHI', (await wallet('malik1')) === 1250.75 && (await wallet('driver1')) === 800);
    jaancho('Cashfree ko abhi ek bhi transfer nahi', cf.posts === 0);
    const n2 = await T.raatKaKaam('2026-12-16');
    jaancho('dobara chala to nayi list nahi', n2.pehle === true && (await db.collection('auto_payout_items').get()).size === items.length);

    // ======================================================================
    console.log('\n4. Manzoori → bhejna');
    const dinRef = db.collection('auto_payout_din').doc('2026-12-16');
    const before = (await dinRef.get()).data();
    await AP.autoPayoutManzoori.run({ before: { data: () => ({ status: 'khaali' }) }, after: { data: () => ({ status: 'manzoor' }) } }, { params: { din: '2026-12-16' } });
    jaancho('khaali → manzoor anadekha', cf.posts === 0);
    await db.collection('auto_payout_items').doc(byUid.malik1.id).update({ status: 'roka' });
    await dinRef.update({ status: 'manzoor', manzoorBy: 'admin' });
    const getsPehle = cf.gets;
    await AP.autoPayoutManzoori.run({ before: { data: () => before }, after: { data: () => ({ ...before, status: 'manzoor' }) } }, { params: { din: '2026-12-16' } });
    const it2 = await item(byUid.malik2.id);
    const itD = await item(byUid.driver1.id);
    jaancho('malik2 bheja gaya', it2.status === 'bheja' && !!it2.payoutId, it2.status);
    jaancho('driver1 bheja gaya', itD.status === 'bheja', itD.status);
    jaancho('har POST se pehle GET hua', cf.gets - getsPehle >= cf.posts && cf.posts === 2, [cf.gets - getsPehle, cf.posts]);
    jaancho('roka hua malik1 nahi gaya', (await item(byUid.malik1.id)).status === 'roka' && (await wallet('malik1')) === 1250.75);
    jaancho('malik2 wallet 9000 → 4000', (await wallet('malik2')) === 4000, await wallet('malik2'));
    jaancho('driver1 wallet 800 → 0', (await wallet('driver1')) === 0);
    const req2 = (await db.collection('payouts').doc(byUid.malik2.id).get()).data();
    jaancho('panel request bani: In Process + auto', req2 && req2.paymentStatus === 'In Process' && req2.auto === true && req2.vendorID === 'v2');
    jaancho('driver ki request driver_payouts mein', (await db.collection('driver_payouts').doc(byUid.driver1.id).get()).exists);
    jaancho('wallet history mein entry', (await db.collection('wallet').doc('withdraw_' + byUid.malik2.id).get()).exists);
    const bM2 = JSON.parse(cf.transfers[it2.transferId].body);
    const bD1 = JSON.parse(cf.transfers[itD.transferId].body);
    jaancho('UPI khaate par mode upi, rupaye mein rakam', bM2.transfer_mode === 'upi' && bM2.transfer_amount === 5000 && bM2.beneficiary_details.beneficiary_id === it2.beneficiaryId);
    jaancho('bank khaate par mode imps, ₹800', bD1.transfer_mode === 'imps' && bD1.transfer_amount === 800);

    console.log('\n5. Dobara chalaana — paisa do baar nahi');
    const postsAbhi = cf.posts;
    await T.dinBhejo('2026-12-16');
    await T.itemBhejo(byUid.malik2.id);
    await Promise.all([T.itemBhejo(byUid.driver1.id), T.itemBhejo(byUid.driver1.id)]);
    jaancho('wallet dobara nahi kata', (await wallet('malik2')) === 4000 && (await wallet('driver1')) === 0);
    jaancho('Cashfree ko naya transfer nahi gaya', cf.posts === postsAbhi && Object.keys(cf.transfers).length === 2);

    // ======================================================================
    console.log('\n6. Webhook (body par bharosa nahi — Cashfree se GET)');
    async function webhook(type, data, galatSig) {
        const body = { type, data, event_time: '2026-12-16T20:00:00' };
        const rawB = Buffer.from(JSON.stringify(body));
        const ts = String(Math.floor(Date.now() / 1000));
        const s = crypto.createHmac('sha256', galatSig ? 'galat' : 'nakli_secret').update(ts + rawB.toString()).digest('base64');
        let code = 0;
        const req = { method: 'POST', rawBody: rawB, body, get: (h) => ({ 'x-webhook-signature': s, 'x-webhook-timestamp': ts }[h.toLowerCase()]) };
        const res = { status(c) { code = c; return this; }, send() { return this; } };
        await AP.cashfreePayoutWebhook(req, res);
        return code;
    }
    const tM2 = cf.transfers[it2.transferId];
    jaancho('galat signature → 400, kuch nahi badla', (await webhook('TRANSFER_SUCCESS', { transfer_id: tM2.transfer_id, status: 'SUCCESS' }, true)) === 400 && (await item(byUid.malik2.id)).status === 'bheja');
    jaancho('webhook SUCCESS bole par Cashfree GET abhi RECEIVED → processed NAHI', (await webhook('TRANSFER_SUCCESS', { transfer_id: tM2.transfer_id, status: 'SUCCESS', status_code: 'COMPLETED' })) === 200 && (await item(byUid.malik2.id)).status === 'bheja');
    tM2.status = 'SUCCESS'; tM2.status_code = 'SENT_TO_BENEFICIARY';
    await webhook('TRANSFER_SUCCESS', { transfer_id: tM2.transfer_id });
    jaancho('SUCCESS + SENT_TO_BENEFICIARY → abhi bhi bheja', (await item(byUid.malik2.id)).status === 'bheja');
    tM2.status_code = 'COMPLETED'; tM2.transfer_utr = 'UTR123';
    jaancho('SUCCESS + COMPLETED → 200', (await webhook('TRANSFER_SUCCESS', { transfer_id: tM2.transfer_id })) === 200);
    const it2b = await item(byUid.malik2.id);
    jaancho('item processed + UTR', it2b.status === 'processed' && it2b.utr === 'UTR123');
    jaancho('panel request Success', (await db.collection('payouts').doc(byUid.malik2.id).get()).data().paymentStatus === 'Success');
    tM2.status = 'REVERSED'; tM2.status_code = 'RETURNED_FROM_BENEFICIARY';
    await webhook('TRANSFER_REVERSED', { transfer_id: tM2.transfer_id });
    jaancho('processed ke baad REVERSED → wallet wapas 4000 → 9000', (await wallet('malik2')) === 9000, await wallet('malik2'));
    await webhook('TRANSFER_REVERSED', { transfer_id: tM2.transfer_id });
    await webhook('TRANSFER_FAILED', { transfer_id: tM2.transfer_id });
    await T.wapasDo(byUid.malik2.id, 'dobara');
    jaancho('dohra REVERSED/FAILED → paisa ek hi baar wapas', (await wallet('malik2')) === 9000, await wallet('malik2'));
    jaancho('panel request Failed', (await db.collection('payouts').doc(byUid.malik2.id).get()).data().paymentStatus === 'Failed');
    tM2.status = 'SUCCESS'; tM2.status_code = 'COMPLETED';
    await webhook('TRANSFER_SUCCESS', { transfer_id: tM2.transfer_id });
    jaancho('wapas ke baad SUCCESS aaya → kuch nahi', (await item(byUid.malik2.id)).status === 'wapas' && (await wallet('malik2')) === 9000);
    const tD = cf.transfers[itD.transferId];
    await webhook('TRANSFER_FAILED', { transfer_id: tD.transfer_id, status: 'FAILED' });
    jaancho('webhook FAILED bole par Cashfree GET RECEIVED → wapas NAHI', (await item(byUid.driver1.id)).status === 'bheja' && (await wallet('driver1')) === 0);
    tD.status = 'SUCCESS'; tD.status_code = 'COMPLETED';
    await webhook('TRANSFER_SUCCESS', { transfer_id: tD.transfer_id });
    await webhook('TRANSFER_SUCCESS', { transfer_id: tD.transfer_id });
    jaancho('wahi event dobara → ek hi baar', (await item(byUid.driver1.id)).status === 'processed' && (await wallet('driver1')) === 0);
    jaancho('anjaan transfer_id ka webhook → 200, kuch nahi', (await webhook('TRANSFER_REVERSED', { transfer_id: 'pv_kisi_aur_ka' })) === 200 && (await wallet('driver1')) === 0);
    jaancho('LOW_BALANCE_ALERT → 200', (await webhook('LOW_BALANCE_ALERT', { current_balance: 50 })) === 200);

    // ======================================================================
    console.log('\n7. Cashfree ki galtiyan');
    async function ekItem(uid, din, balance) {
        await db.collection('users').doc(uid).update({ wallet_amount: balance });
        const id = L.itemId(din, uid);
        const k = (await db.collection('payout_khaate').doc(uid).get()).data();
        await db.collection('auto_payout_items').doc(id).set({
            id, din, uid, role: k.role, vendorID: k.vendorID, naam: uid, rakam: 500, balanceTab: balance,
            gateway: 'cashfree', beneficiaryId: k.beneficiaryId, khaataType: k.type, khaataDikhao: '-', mode: 'test',
            transferId: L.transferId(id), referenceId: L.transferId(id), status: 'manzoor', koshish: 0,
            createdAt: PURANA, manzoorAt: PURANA,
        });
        return id;
    }
    const pehredaarBaad = async (pid, ms = 10 * 60e3) => {
        await db.collection('auto_payout_items').doc(pid).update({ kataAt: Timestamp.fromMillis(Date.now() - ms), taalaTak: null });
        await T.pehredaar();
    };
    // 7a. 400 pehli koshish + GET 404 → wapas
    let id = await ekItem('malik1', '2026-12-17', 1000);
    cf.aglaPost = ['400'];
    await T.itemBhejo(id);
    jaancho('400 (pakka nahi bana) → wallet wapas 1000', (await item(id)).status === 'wapas' && (await wallet('malik1')) === 1000, [(await item(id)).status, await wallet('malik1')]);
    // 7b. 500 (bana hi nahi) → kata; pehredaar GET 404 → POST → bheja; phir COMPLETED
    id = await ekItem('malik1', '2026-12-18', 1000);
    cf.aglaPost = ['500'];
    await T.itemBhejo(id);
    jaancho('500 → wallet kata, item kata (wapas NAHI)', (await item(id)).status === 'kata' && (await wallet('malik1')) === 500);
    await pehredaarBaad(id);
    jaancho('pehredaar ne dobara bheja, ek hi transfer', (await item(id)).status === 'bheja' && transferGinti(id) === 1);
    Object.assign(cf.transfers[L.transferId(id)], { status: 'SUCCESS', status_code: 'COMPLETED', transfer_utr: 'U77' });
    await T.pehredaar();
    jaancho('pehredaar ne GET se processed lagaya', (await item(id)).status === 'processed' && (await item(id)).utr === 'U77' && (await wallet('malik1')) === 500);
    // 7c. transfer ban gaya par jawab 500 → pehredaar GET se wahi mila, POST nahi
    id = await ekItem('malik1', '2026-12-19', 1000);
    cf.aglaPost = ['ok-baad-mein-500'];
    await T.itemBhejo(id);
    const postsC = cf.posts;
    await pehredaarBaad(id);
    jaancho('jawab kho gaya → GET se wahi mila, dobara POST nahi', cf.posts === postsC && transferGinti(id) === 1 && (await item(id)).status === 'bheja' && (await wallet('malik1')) === 500);
    // 7d. Cashfree ne REJECTED (balance kam) kaha, GET bhi wahi → wapas, ek hi baar
    id = await ekItem('malik1', '2026-12-20', 1000);
    cf.aglaPost = ['rejected-balance'];
    await T.itemBhejo(id);
    await T.pehredaar(); await T.wapasDo(id, 'dobara');
    jaancho('REJECTED INSUFFICIENT_BALANCE → wallet ek hi baar wapas', (await item(id)).status === 'wapas' && (await wallet('malik1')) === 1000, [(await item(id)).status, await wallet('malik1')]);
    // 7e. GET ne 404 bola jabki transfer bana pada hai → POST par 409 → wahi lagao
    id = await ekItem('malik1', '2026-12-21', 1000);
    cf.aglaPost = ['ok-baad-mein-500'];
    await T.itemBhejo(id);
    cf.aglaGet = ['jhootha-404'];
    await pehredaarBaad(id);
    jaancho('GET 404 bola par transfer tha → 409 → dobara transfer NAHI, wapas NAHI', transferGinti(id) === 1 && (await item(id)).status === 'bheja' && (await wallet('malik1')) === 500, [(await item(id)).status, await wallet('malik1')]);
    // 7f. POST 200 par REJECTED + DUPLICATE_TRANSFER → wapas NAHI
    id = await ekItem('malik1', '2026-12-22', 1000);
    cf.aglaPost = ['rejected-dohra'];
    await T.itemBhejo(id);
    jaancho('REJECTED DUPLICATE_TRANSFER → wapas NAHI', (await item(id)).status === 'kata' && (await wallet('malik1')) === 500, [(await item(id)).status, await wallet('malik1')]);
    // 7g. net galti 12 baar → atka + khabar, wapas NAHI
    id = await ekItem('malik1', '2026-12-23', 1000);
    cf.aglaPost = Array(20).fill('net');
    await T.itemBhejo(id);
    await db.collection('auto_payout_items').doc(id).update({ kataAt: PURANA, koshish: 12, taalaTak: null });
    await T.pehredaar();
    jaancho('12 koshish ke baad atka (andaze se wapas NAHI)', (await item(id)).status === 'atka' && (await wallet('malik1')) === 500);
    cf.aglaPost = [];
    // 7h. pehli koshish 500 (bana nahi), doosri par 400 → andaze se wapas NAHI, atka
    id = await ekItem('malik1', '2026-12-24', 1000);
    cf.aglaPost = ['500', '400'];
    await T.itemBhejo(id);
    await pehredaarBaad(id);
    jaancho('doosri koshish par 400 → atka, wapas NAHI', (await item(id)).status === 'atka' && (await wallet('malik1')) === 500, [(await item(id)).status, await wallet('malik1')]);
    // 7i. ek saath teen bhejne wale → ek hi POST
    id = await ekItem('malik1', '2026-12-25', 1000);
    cf.aglaPost = [];
    const pB = cf.posts;
    await Promise.all([T.itemBhejo(id), T.itemBhejo(id), T.itemBhejo(id)]);
    jaancho('teen ek saath → ek hi POST, ek hi katauti', cf.posts === pB + 1 && (await wallet('malik1')) === 500, [cf.posts - pB, await wallet('malik1')]);
    // 7j. GET hi fail (500) → POST bilkul nahi, kata
    id = await ekItem('malik1', '2026-12-26', 1000);
    const pJ = cf.posts;
    cf.aglaGet = ['500'];
    await T.itemBhejo(id);
    jaancho('GET fail → POST NAHI, item kata', cf.posts === pJ && (await item(id)).status === 'kata' && (await wallet('malik1')) === 500);
    await pehredaarBaad(id);
    jaancho('GET theek hua → pehredaar ne bhej diya', (await item(id)).status === 'bheja' && transferGinti(id) === 1);
    // 7k. beech mein khaate ki kism badli → dobara wahi purani body
    id = await ekItem('malik1', '2026-12-27', 1000);
    cf.aglaPost = ['500'];
    await T.itemBhejo(id);
    const pehliBody = JSON.stringify((await item(id)).body);
    await db.collection('auto_payout_items').doc(id).update({ khaataType: 'upi', rakam: 999 });
    await pehredaarBaad(id);
    const bheji = cf.transfers[L.transferId(id)];
    jaancho('dobara koshish mein hoo-ba-hoo wahi body', bheji && bheji.body === pehliBody && (await item(id)).status === 'bheja');
    await db.collection('auto_payout_items').doc(id).update({ khaataType: 'bank', rakam: 500 });
    // 7l. 20 ghante se zyada 'kata' → atka
    id = await ekItem('malik1', '2026-12-28', 1000);
    cf.aglaPost = ['net'];
    await T.itemBhejo(id);
    await pehredaarBaad(id, 21 * 3600e3);
    jaancho('21 ghante purana kata → atka', (await item(id)).status === 'atka' && (await wallet('malik1')) === 500);
    // 7m. atka par admin ka faisla
    async function faisla(aid, f) {
        const b4 = await item(aid);
        await db.collection('auto_payout_items').doc(aid).update({ adminFaisla: f });
        await AP.autoPayoutAtkaFaisla.run({ before: { data: () => b4 }, after: { data: () => ({ ...b4, adminFaisla: f }), ref: db.collection('auto_payout_items').doc(aid) } }, { params: { id: aid } });
    }
    const atka1 = L.itemId('2026-12-24', 'malik1'); // Cashfree mein kuch nahi
    const w0 = await wallet('malik1');
    await faisla(atka1, 'wapas');
    jaancho('atka + transfer nahi mila + admin wapas → wallet +500', (await item(atka1)).status === 'wapas' && (await wallet('malik1')) === w0 + 500);
    const atka2 = L.itemId('2026-12-28', 'malik1');
    cf.transfers[L.transferId(atka2)] = { transfer_id: L.transferId(atka2), cf_transfer_id: 'chhupa1', status: 'SUCCESS', status_code: 'COMPLETED', transfer_utr: 'U9' };
    const w1 = await wallet('malik1');
    await faisla(atka2, 'wapas');
    jaancho('atka par Cashfree mein transfer MILA → admin ka wapas mana', (await item(atka2)).status === 'processed' && (await wallet('malik1')) === w1, (await item(atka2)).status);
    const atka3 = L.itemId('2026-12-23', 'malik1');
    cf.aglaGet = ['500'];
    const w2 = await wallet('malik1');
    await faisla(atka3, 'wapas');
    jaancho('atka + Cashfree jawab nahi de raha → admin ka wapas bhi ruka', (await item(atka3)).status === 'atka' && (await wallet('malik1')) === w2);
    cf.aglaGet = [];

    // ======================================================================
    console.log('\n8. Bhejne se pehle ki jaanch');
    id = await ekItem('malik1', '2027-01-01', 300); // rakam 500, balance 300
    await T.itemBhejo(id);
    jaancho('balance kam → chhoda, wallet nahi chhua', (await item(id)).status === 'chhoda' && (await wallet('malik1')) === 300);
    id = await ekItem('malik1', '2027-01-02', 1000);
    const asliBen = (await item(id)).beneficiaryId;
    await db.collection('payout_khaate').doc('malik1').update({ beneficiaryId: 'pvb_naya' });
    await T.itemBhejo(id);
    jaancho('list ke baad khaata badla → chhoda', (await item(id)).status === 'chhoda' && (await wallet('malik1')) === 1000);
    await db.collection('payout_khaate').doc('malik1').update({ beneficiaryId: asliBen });
    id = await ekItem('malik1', '2027-01-03', 1000);
    await db.collection('auto_payout_items').doc(id).update({ gateway: null, transferId: null });
    await T.itemBhejo(id);
    jaancho('purane system ka item → chhoda, wallet nahi chhua', (await item(id)).status === 'chhoda' && (await wallet('malik1')) === 1000);
    id = await ekItem('malik1', '2027-01-04', 1000);
    process.env.CASHFREE_ENV = 'live';
    await T.itemBhejo(id);
    process.env.CASHFREE_ENV = 'test';
    jaancho('test ka item LIVE key par → chhoda', (await item(id)).status === 'chhoda' && (await wallet('malik1')) === 1000);
    // Cashfree juda hi nahi (IP whitelist / key) → kisi ka wallet nahi katta
    id = await ekItem('malik1', '2027-01-05', 1000);
    await db.collection('auto_payout_din').doc('2027-01-05').set({ din: '2027-01-05', status: 'manzoor' });
    cf.band = true; cfTaaza();
    await T.dinBhejo('2027-01-05');
    jaancho('Cashfree se baat nahi → wallet NAHI kata, item manzoor', (await item(id)).status === 'manzoor' && (await wallet('malik1')) === 1000);
    jaancho('din par "cashfree-nahi-juda" likha', (await db.collection('auto_payout_din').doc('2027-01-05').get()).data().status === 'cashfree-nahi-juda');
    cf.band = false; cfTaaza();
    await T.pehredaar();
    jaancho('theek hone par pehredaar ne bhej diya', (await item(id)).status === 'bheja' && (await wallet('malik1')) === 500);
    id = await ekItem('malik1', '2027-01-06', 1000);
    await db.collection('settings').doc('autoPayout').update({ chalu: false });
    const postsB = cf.posts;
    await T.dinBhejo('2027-01-06');
    jaancho('chalu=false → bhejna ruka', (await item(id)).status === 'manzoor' && cf.posts === postsB && (await wallet('malik1')) === 1000);
    await T.pehredaar();
    jaancho('band par pehredaar bhi nahi bhejta', (await item(id)).status === 'manzoor');
    await db.collection('settings').doc('autoPayout').update({ chalu: true });
    await T.pehredaar();
    jaancho('chalu karne par pehredaar ne bhej diya', (await item(id)).status === 'bheja' && (await wallet('malik1')) === 500);

    // ======================================================================
    console.log('\n9. Aakhri milaan');
    const sabItem = (await db.collection('auto_payout_items').get()).docs.map((d) => d.data());
    const wapasDocs = (await db.collection('wallet').get()).docs.filter((d) => d.id.startsWith('payout_wapas_')).length;
    jaancho('jitne item wapas, utni hi wapasi entry', wapasDocs === sabItem.filter((x) => x.status === 'wapas').length, [wapasDocs, sabItem.filter((x) => x.status === 'wapas').length]);
    const bhejeItem = sabItem.filter((x) => ['bheja', 'processed'].includes(x.status));
    jaancho('har bheje item ka Cashfree mein theek ek transfer', bhejeItem.every((x) => transferGinti(x.id) === 1), bhejeItem.filter((x) => transferGinti(x.id) !== 1).map((x) => x.id));

    console.log(`\n${fail === 0 ? '✅ SAB PASS' : '❌ FAIL'}: ${pass} pass, ${fail} fail`);
    process.exit(fail === 0 ? 0 : 1);
})().catch((e) => { console.error('🔴', e); process.exit(1); });
