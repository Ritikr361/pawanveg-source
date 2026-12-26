// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const KEY = process.env.SA_KEY ||
  'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
admin.initializeApp({ credential: admin.credential.cert(require(KEY)) });
const db = admin.firestore();

(async () => {
  console.log('--- tax collection (enable=true) ---');
  const t = await db.collection('tax').where('enable', '==', true).get();
  t.forEach(d => {
    const x = d.data();
    console.log(`  ${String(x.title).padEnd(8)} ${String(x.tax).padStart(5)} ${String(x.type).padEnd(11)} scope=${String(x.scope).padEnd(9)} country="${x.country}"`);
  });

  console.log('\n--- wallet transactions ke asli isTopup flags ---');
  const w = await db.collection('wallet')
    .where('user_id', '==', 'S7W3kS9tRcdRea7gOOlEM1SdRSF3').get();
  const w2 = await db.collection('wallet')
    .where('userId', '==', 'S7W3kS9tRcdRea7gOOlEM1SdRSF3').get();
  const all = new Map();
  w.forEach(d => all.set(d.id, d.data()));
  w2.forEach(d => all.set(d.id, d.data()));
  [...all.values()]
    .sort((a, b) => (a.date?._seconds || 0) - (b.date?._seconds || 0))
    .forEach(x => {
      const when = x.date?._seconds ? new Date(x.date._seconds * 1000).toLocaleTimeString('en-IN') : '-';
      console.log(`  ${when.padEnd(12)} amount=${String(x.amount).padStart(8)}  isTopup=${JSON.stringify(x.isTopup)}  "${x.note}"`);
    });

  console.log('\n--- globalSettings ka taxScope ---');
  const g = await db.collection('settings').doc('globalSettings').get();
  console.log('  taxScope =', JSON.stringify(g.data()?.taxScope));
  process.exit(0);
})().catch(e => { console.error(e.message); process.exit(1); });
