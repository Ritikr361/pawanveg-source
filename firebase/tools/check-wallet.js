// Kisi user ka wallet balance aur uske saare transaction dikhata hai.
//   node check-wallet.js <userId>
// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');
const KEY = process.env.SA_KEY ||
  'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
admin.initializeApp({ credential: admin.credential.cert(require(KEY)) });
const db = admin.firestore();

const uid = process.argv[2];

(async () => {
  const u = await db.collection('users').doc(uid).get();
  if (u.exists) {
    const d = u.data();
    console.log('USER :', d.firstName || '', d.lastName || '', '|', d.email || '', '|', d.role);
    console.log('  wallet_amount :', d.wallet_amount, `(type: ${typeof d.wallet_amount})`);
  } else {
    console.log('user nahi mila');
  }

  console.log('\n--- is user ke saare wallet transactions ---');
  const wt = await db.collection('wallet').where('user_id', '==', uid).get();
  const wt2 = await db.collection('wallet').where('userId', '==', uid).get();
  const all = new Map();
  wt.forEach(d => all.set(d.id, d.data()));
  wt2.forEach(d => all.set(d.id, d.data()));

  if (all.size === 0) { console.log('  ek bhi transaction nahi'); }
  const rows = [...all.values()].sort((a, b) => {
    const ta = a.date && a.date._seconds ? a.date._seconds : 0;
    const tb = b.date && b.date._seconds ? b.date._seconds : 0;
    return tb - ta;
  });
  let sum = 0;
  rows.forEach(t => {
    const amt = Number(t.amount || 0);
    const signed = t.isTopUp ? amt : -amt;
    sum += signed;
    const when = t.date && t.date._seconds
      ? new Date(t.date._seconds * 1000).toLocaleString('en-IN') : '-';
    console.log(`  ${when.padEnd(22)} ${(t.isTopUp ? '+' : '-')}${String(amt).padStart(9)}  ${String(t.paymentMethod || '').padEnd(10)} ${t.note || ''}`);
  });
  if (rows.length) {
    console.log('  ' + '-'.repeat(60));
    console.log('  transactions ka jod :', Math.round(sum * 100) / 100);
    console.log('  users me likha hai  :', u.exists ? u.data().wallet_amount : '?');
  }
  process.exit(0);
})().catch(e => { console.error(e.message); process.exit(1); });
