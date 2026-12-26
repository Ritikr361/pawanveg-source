// Location pehredaar ki jaanch — sirf EMULATOR par (4 Oct 2026)
//   cd "D:\Pawanveg Food With Claude\firebase"
//   node D:/pawanveg-2o/firebase/node_modules/firebase-tools/lib/bin/firebase.js emulators:exec ^
//       --project pawanveg-official --only firestore "node tools/test-location-pehredaar-local.js"
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');
if (!process.env.FIRESTORE_EMULATOR_HOST) { console.error('sirf emulator par'); process.exit(1); }
const admin = require('firebase-admin');
admin.initializeApp({ projectId: process.env.GCLOUD_PROJECT || 'pawanveg-official' });
const db = admin.firestore();
const { Timestamp } = require('firebase-admin/firestore');
const { _jaancho } = require('../functions/products/locationPehredaar');

let pass = 0, fail = 0;
const j = (n, ok) => { if (ok) { pass++; console.log('  ✓ ' + n); } else { fail++; console.log('  ✗ ' + n); } };

(async () => {
    const ab = Date.now();
    const min = (m) => Timestamp.fromMillis(ab - m * 60000);
    const d = (id, x) => db.collection('users').doc(id).set(Object.assign({ id, role: 'driver', isActive: true, fcmToken: '' }, x));
    await d('purani_order', { inProgressOrderID: ['o1'], locationUpdatedAt: min(12) });
    await d('taaza_order', { inProgressOrderID: ['o2'], locationUpdatedAt: min(1) });
    await d('purani_bina_order', { inProgressOrderID: [], locationUpdatedAt: min(30) });
    await d('purana_app', { inProgressOrderID: ['o3'] });
    await d('offline', { isActive: false, inProgressOrderID: ['o4'], locationUpdatedAt: min(30) });
    await d('abhi_bataya', { inProgressOrderID: ['o5'], locationUpdatedAt: min(20), locationRukiAt: min(3) });

    const n = await _jaancho(ab);
    const ruki = async (id) => !!(await db.collection('users').doc(id).get()).data().locationRukiAt;
    j('purani location + chalu order -> nishaan', await ruki('purani_order'));
    j('taaza location -> kuch nahi', !(await ruki('taaza_order')));
    j('bina order -> kuch nahi', !(await ruki('purani_bina_order')));
    j('purana app (samay nahi) -> kuch nahi', !(await ruki('purana_app')));
    j('offline -> kuch nahi', !(await ruki('offline')));
    const abhi = (await db.collection('users').doc('abhi_bataya').get()).data().locationRukiAt.toMillis();
    j('3 min pehle bataya tha -> dobara nahi', abhi === ab - 3 * 60000);
    j('ginti: 2 purani mili (ek ko abhi nahi bataya)', n.purani === 2);
    console.log(`\n  Nateeja: ${pass} theek, ${fail} fail`);
    process.exit(fail ? 1 : 0);
})().catch(e => { console.error(e); process.exit(1); });
