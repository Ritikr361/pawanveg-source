/**
 * ============================================================================
 *  AUTO PAYOUT — asli chakkar: TEST Firebase (pawanveg-test) + Cashfree SANDBOX
 * ----------------------------------------------------------------------------
 *  Code is PC par chalta hai (deploy ki zaroorat nahi) — isi PC ka IP Cashfree
 *  sandbox mein whitelist hai. Asli paisa nahi hilta. Live project ko haath nahi.
 *  Aakhir mein test dukaan/driver ka wallet aur settings jaise the waise.
 *
 *    node "D:\Pawanveg Food With Claude\firebase\tools\test-auto-payout-cashfree.js"
 *
 *  ⚠️ Sandbox mein fund source / balance na ho to Cashfree har transfer
 *     REJECTED (ERROR_SELECTING_FUND_SOURCE) karta hai — tab ye jaanch "paisa
 *     wallet mein wapas" wala raasta dikhati hai. Woh bhi sahi nateeja hai.
 * ============================================================================
 */
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');
const fs = require('fs');
const admin = require('firebase-admin');
const sa = require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json');
if (sa.project_id !== 'pawanveg-test') { console.error('🔴 sirf pawanveg-test par'); process.exit(2); }
admin.initializeApp({ credential: admin.credential.cert(sa) });
const db = admin.firestore();

// Cashfree test key (.env.pawanveg-test) — chhapti nahi
fs.readFileSync('D:/Pawanveg Food With Claude/firebase/functions/.env.pawanveg-test', 'utf8').split(/\r?\n/).forEach((l) => {
    const m = l.match(/^(CASHFREE_[A-Z_]+)=(.*)$/); if (m) process.env[m[1]] = m[2].trim();
});
if (process.env.CASHFREE_ENV !== 'test') { console.error('🔴 sirf CASHFREE_ENV=test'); process.exit(2); }
delete process.env.CASHFREE_BASE_URL;
delete process.env.SACHIN_WHATSAPP;

const DUKAAN = '9eJJCnzUgORqaxLTQAX7';                 // The Spice Factory
const DRIVER = 'vqVNm2lNuZQwDRsoEmGRWtJKmn53';          // connie
const DIN = 'T' + new Date(Date.now() + 5.5 * 3600e3).toISOString().slice(0, 16).replace(/[:]/g, '');

const AP = require('../functions/products/autoPayout');
const L = require('../functions/products/autoPayoutLogic');
const T = AP._test;

let pass = 0, fail = 0;
const jaancho = (n, ok, x) => { ok ? pass++ : fail++; console.log(`  ${ok ? '✅' : '❌'} ${n}${!ok && x !== undefined ? '  → ' + JSON.stringify(x) : ''}`); };
const so = (ms) => new Promise((r) => setTimeout(r, ms));

(async () => {
    const v = (await db.collection('vendors').doc(DUKAAN).get()).data();
    const MALIK = v.author;
    const uM = db.collection('users').doc(MALIK), uD = db.collection('users').doc(DRIVER);
    const sRef = db.collection('settings').doc('autoPayout');
    const asli = { malik: (await uM.get()).data(), driver: (await uD.get()).data(), settings: (await sRef.get()).data() || null };
    console.log(`Din: ${DIN} · dukaan: ${v.title} · driver: ${asli.driver.firstName || DRIVER}`);

    try {
        console.log('\n0. Cashfree se baat');
        jaancho('sandbox se baat ho rahi hai (key + IP)', await T.cfJudaHai());

        console.log('\n1. Khaata jodna (asli Cashfree sandbox)');
        const k1 = await AP.payoutKhaataJodo.run({ type: 'bank', holderName: 'Spice Factory Test', accountNumber: '00011020001772', ifsc: 'HDFC0000001' }, { auth: { uid: MALIK } });
        jaancho('dukaan maalik: bank khaata chalu', k1 && k1.status === 'chalu' && k1.last4 === '1772', k1);
        await uD.update({ driverEarningType: 'affiliate' });
        const k2 = await AP.payoutKhaataJodo.run({ type: 'upi', holderName: 'Connie Driver Test', vpa: 'success@upi' }, { auth: { uid: DRIVER } });
        jaancho('driver: UPI khaata chalu', k2 && k2.status === 'chalu', k2);
        const k1b = await AP.payoutKhaataJodo.run({ type: 'bank', holderName: 'Spice Factory Test', accountNumber: '00011020001772', ifsc: 'HDFC0000001' }, { auth: { uid: MALIK } });
        jaancho('wahi khaata dobara jodne par bhi chalu (409 sambhala)', k1b && k1b.status === 'chalu', k1b);
        let galat = null;
        try { await AP.payoutKhaataJodo.run({ type: 'bank', holderName: 'Spice', accountNumber: '12', ifsc: 'X' }, { auth: { uid: MALIK } }); } catch (e) { galat = e.code; }
        jaancho('galat account number mana', galat === 'invalid-argument', galat);
        const kd = (await db.collection('payout_khaate').doc(MALIK).get()).data();
        jaancho('khaate par Cashfree beneficiary, poora number nahi', kd.gateway === 'cashfree' && /^pvb/.test(kd.beneficiaryId) && !JSON.stringify(kd).includes('00011020001772'));
        // abhi-abhi jode khaate par 24 ghante ki rok hai — test ke liye peeche karo
        const purana = admin.firestore.Timestamp.fromMillis(Date.now() - 3 * 86400e3);
        await db.collection('payout_khaate').doc(MALIK).update({ badlaAt: purana });
        await db.collection('payout_khaate').doc(DRIVER).update({ badlaAt: purana });

        console.log('\n2. List (test Firestore)');
        await sRef.set({ chalu: true, manzooriChahiye: true }, { merge: true });
        await uM.update({ wallet_amount: 1500.5 });
        await uD.update({ wallet_amount: 600 });
        const n = await T.raatKaKaam(DIN);
        const iM = L.itemId(DIN, MALIK), iD = L.itemId(DIN, DRIVER);
        const itM = (await db.collection('auto_payout_items').doc(iM).get()).data();
        const itD = (await db.collection('auto_payout_items').doc(iD).get()).data();
        jaancho('dukaan ka item ₹1500 manzoori-baaki', itM && itM.rakam === 1500 && itM.status === 'manzoori-baaki', itM && [itM.rakam, itM.status]);
        jaancho('driver ka item ₹600', itD && itD.rakam === 600, itD && itD.rakam);
        if (!itM || !itD) throw new Error('item nahi bane — aage nahi');
        jaancho('wallet abhi nahi kata', (await uM.get()).data().wallet_amount === 1500.5);
        console.log(`   (list mein kul ${n.items} item, ₹${n.kul}; ruke ${n.chhode ? n.chhode.length : 0})`);
        const baaki = await db.collection('auto_payout_items').where('din', '==', DIN).get();
        for (const d of baaki.docs) await d.ref.update({ status: [iM, iD].includes(d.id) ? 'manzoor' : 'roka' });

        console.log('\n3. Approve ke baad bhejna (asli Cashfree sandbox)');
        await T.dinBhejo(DIN);
        let a = (await db.collection('auto_payout_items').doc(iM).get()).data();
        let b = (await db.collection('auto_payout_items').doc(iD).get()).data();
        console.log(`   dukaan: ${a.status} / ${a.gwStatus || '-'} ${a.gwStatusCode || ''} ${a.galti || ''}`);
        console.log(`   driver: ${b.status} / ${b.gwStatus || '-'} ${b.gwStatusCode || ''} ${b.galti || ''}`);
        jaancho('dukaan transfer Cashfree tak gaya', ['bheja', 'processed', 'wapas'].includes(a.status) && !!a.payoutId, [a.status, a.galti]);
        jaancho('driver transfer Cashfree tak gaya', ['bheja', 'processed', 'wapas'].includes(b.status) && !!b.payoutId, [b.status, b.galti]);
        const tr = await T.transferDhoondho(a.transferId);
        jaancho('Cashfree GET se wahi transfer (rakam ₹1500)', tr && tr.transfer_id === a.transferId && Number(tr.transfer_amount) === 1500, tr && [tr.transfer_id, tr.transfer_amount]);

        console.log('\n4. Dobara bhejna → naya transfer nahi');
        const w1 = (await uM.get()).data().wallet_amount;
        await T.itemBhejo(iM);
        await T.cashfreeKoBhejo(iM);
        const a2 = (await db.collection('auto_payout_items').doc(iM).get()).data();
        jaancho('wahi cf_transfer_id, wallet dobara nahi kata', a2.payoutId === a.payoutId && (await uM.get()).data().wallet_amount === w1);

        console.log('\n5. Thoda ruk kar Cashfree se nateeja (pehredaar jaisa)');
        await so(15000);
        await T.pehredaar();
        a = (await db.collection('auto_payout_items').doc(iM).get()).data();
        b = (await db.collection('auto_payout_items').doc(iD).get()).data();
        for (const [naam, x, rakam, shuru] of [['dukaan', a, 1500, 1500.5], ['driver', b, 600, 600]]) {
            const w = (await db.collection('users').doc(x.uid).get()).data().wallet_amount;
            console.log(`   ${naam}: ${x.status} / ${x.gwStatus} ${x.gwStatusCode || ''}${x.utr ? ' UTR ' + x.utr : ''} · wallet ₹${w}`);
            const sahi = x.status === 'wapas' ? Math.abs(w - shuru) < 0.001 : Math.abs(w - (shuru - rakam)) < 0.001;
            jaancho(`${naam}: wallet haal ke hisaab se sahi (${x.status})`, sahi, [x.status, w]);
        }
        const req = (await db.collection('payouts').doc(iM).get()).data();
        jaancho('panel request bani aur haal ke saath', req && req.auto === true && ({ processed: 'Success', wapas: 'Failed' }[a.status] || 'In Process') === req.paymentStatus, req && req.paymentStatus);
    } finally {
        await uM.update({ wallet_amount: asli.malik.wallet_amount === undefined ? admin.firestore.FieldValue.delete() : asli.malik.wallet_amount });
        await uD.update({
            wallet_amount: asli.driver.wallet_amount === undefined ? admin.firestore.FieldValue.delete() : asli.driver.wallet_amount,
            driverEarningType: asli.driver.driverEarningType === undefined ? admin.firestore.FieldValue.delete() : asli.driver.driverEarningType,
        });
        if (asli.settings) await sRef.set(asli.settings); else await sRef.delete();
        console.log('\n(test dukaan/driver ka wallet aur settings wapas pehle jaise)');
    }
    console.log(`\n${fail === 0 ? '✅ SAB PASS' : '❌ FAIL'}: ${pass} pass, ${fail} fail`);
    process.exit(fail ? 1 : 0);
})().catch((e) => { console.error('🔴', e); process.exit(1); });
