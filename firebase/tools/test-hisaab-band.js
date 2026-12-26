/*
 * hisaab-band-31-dec.js ki jaanch — SIRF Firestore EMULATOR par.
 *   cd firebase && npx firebase emulators:exec --only firestore --project demo-hisaab "node tools/test-hisaab-band.js"
 */
const path = require('path');
const fs = require('fs');
const { spawnSync } = require('child_process');
module.paths.push(path.join(__dirname, '../functions/node_modules'));
if (!process.env.FIRESTORE_EMULATOR_HOST) { console.error('🔴 sirf emulator par'); process.exit(1); }
const admin = require('firebase-admin');
admin.initializeApp({ projectId: process.env.GCLOUD_PROJECT || 'demo-hisaab' });
const db = admin.firestore();

let pass = 0, fail = 0;
const ok = (c, m) => { if (c) { pass++; console.log('  ✅ ' + m); } else { fail++; console.log('  ❌ ' + m); } };
const OUT = path.join(require('os').tmpdir(), 'hisaab-band-test-' + Date.now());
const chalao = (...a) => spawnSync(process.execPath, [path.join(__dirname, 'hisaab-band-31-dec.js'), ...a, '--out=' + OUT], { env: process.env, encoding: 'utf8' });
const wallet = async (uid) => Number(((await db.collection('users').doc(uid).get()).data() || {}).wallet_amount);

(async () => {
    // ---- nakli data ----
    const b = db.batch();
    b.set(db.collection('vendors').doc('v1'), { title: 'Momo Street', author: 'm1' });
    b.set(db.collection('vendors').doc('v2'), { title: 'Apna', author: 'm2' });
    b.set(db.collection('vendors').doc('v3'), { title: 'Apna 2', author: 'm2' }); // ek maalik do dukaan
    b.set(db.collection('vendors').doc('v4'), { title: 'Bina maalik' });
    b.set(db.collection('users').doc('m1'), { role: 'vendor', vendorID: 'v1', wallet_amount: 41421.5 });
    b.set(db.collection('users').doc('m2'), { role: 'vendor', vendorID: 'v2', wallet_amount: -202 });
    b.set(db.collection('users').doc('d1'), { role: 'driver', firstName: 'Vinod', wallet_amount: -18379 });
    b.set(db.collection('users').doc('d2'), { role: 'driver', firstName: 'Sachin', wallet_amount: 500, driverEarningType: 'salary' });
    b.set(db.collection('users').doc('d3'), { role: 'driver', firstName: 'Zero', wallet_amount: 0 });
    b.set(db.collection('users').doc('dv'), { role: 'driver', vendorID: 'v1', wallet_amount: 77 }); // dukaan ka driver: nahi chhedna
    b.set(db.collection('users').doc('g1'), { role: 'customer', wallet_amount: 345 }); // grahak: kabhi nahi
    b.set(db.collection('payouts').doc('p1'), { paymentStatus: 'Pending', amount: 1000, vendorID: 'v1' });
    b.set(db.collection('settings').doc('autoPayout'), { chalu: true });
    await b.commit();

    console.log('1. dekho — kuch nahi badalta');
    let r = chalao('dekho');
    ok(r.status === 0, 'dekho chala');
    ok(/adhoore payout request: 1/.test(r.stdout), 'adhoora request dikhaya');
    ok(await wallet('m1') === 41421.5 && await wallet('d1') === -18379, 'balance waisa hi');
    const files = fs.readdirSync(OUT);
    ok(files.some((f) => f.endsWith('.csv')) && files.some((f) => f.endsWith('.json')), 'JSON + CSV copy bani');
    const copy = JSON.parse(fs.readFileSync(path.join(OUT, files.find((f) => f.endsWith('.json')))));
    ok(copy.log.length === 5, 'log mein 5 (2 maalik + 3 driver), grahak aur dukaan-driver nahi');
    ok(copy.log.find((x) => x.uid === 'm2').naam.includes('+'), 'do dukaan wala maalik ek baar');

    console.log('2. rok');
    r = chalao('zero');
    ok(r.status === 2 && /pakka/.test(r.stderr), 'bina --pakka nahi chala');
    r = chalao('zero', '--pakka=ZERO-31-DEC');
    ok(r.status === 2 && /Auto payout chalu/.test(r.stderr), 'auto payout chalu ho to nahi chala');
    ok(await wallet('m1') === 41421.5, 'rok ke baad bhi balance waisa hi');
    r = chalao('zero', '--pakka=ZERO-31-DEC', '--live');
    ok(r.status === 2 && /dono/.test(r.stderr), 'emulator par --live mana');
    r = chalao('kuchbhi');
    ok(r.status === 2, 'anjaan kaam mana');

    console.log('3. zero');
    await db.collection('settings').doc('autoPayout').set({ chalu: false });
    r = chalao('zero', '--pakka=ZERO-31-DEC');
    ok(r.status === 0, 'zero chala: ' + (r.stderr || '').slice(0, 200));
    ok(await wallet('m1') === 0 && await wallet('m2') === 0, 'dukaan zero');
    ok(await wallet('d1') === 0 && await wallet('d2') === 0, 'driver zero (minus aur plus dono)');
    ok(await wallet('g1') === 345, 'grahak ka wallet nahi chheda');
    ok(await wallet('dv') === 77, 'dukaan ka driver nahi chheda');
    const w1 = (await db.collection('wallet').doc('hisaab_band_2026_m1').get()).data();
    ok(w1 && w1.purana_balance === 41421.5 && w1.amount === 41421.5 && w1.isTopUp === false, 'plus balance: entry ghatane wali');
    const wd = (await db.collection('wallet').doc('hisaab_band_2026_d1').get()).data();
    ok(wd && wd.purana_balance === -18379 && wd.amount === 18379 && wd.isTopUp === true, 'minus balance: entry jodne wali');
    ok(!(await db.collection('wallet').doc('hisaab_band_2026_d3').get()).exists, 'pehle se zero par entry nahi');
    ok(/sab dukaan \+ driver ka wallet ab 0/.test(r.stdout), 'baad ki jaanch: sab 0');

    console.log('4. dobara chalao — kuch nahi hilta');
    await db.collection('users').doc('m1').update({ wallet_amount: admin.firestore.FieldValue.increment(250) }); // 1 Jan ka naya order
    r = chalao('zero', '--pakka=ZERO-31-DEC');
    ok(await wallet('m1') === 250, 'zero ke baad ki nayi kamai nahi mitayi');
    ok(/pehle-se":4/.test(r.stdout), 'chaaron pehle-se gine gaye');
    ok(r.status === 3, 'bacha balance dikha kar chetavni (exit 3)');
    const ginti = (await db.collection('wallet').where('hisaabBand', '==', 'hisaab_band_2026').get()).size;
    ok(ginti === 4, `wallet entries ab bhi 4 (${ginti})`);

    console.log(`\n${fail ? '🔴' : '✅'} ${pass} pass, ${fail} fail`);
    process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
