// Dukaan ka khud order (dukaanOrder.js) — asli menu par jaanch, LIKHNA BAND.
//
//   node test-dukaan-order.js [vendorId] ["bola hua text"]
//
// Kya jaanchta hai:
//   1. bill (sirfBill) — daam menu se, delivery charge doori se, total earnings.js se
//   2. app ka bheja daam andekha hota hai
//   3. doosri dukaan ka item mana
//   4. aawaz se item (asli Claude Haiku call — ~₹0.05)
// Firestore ka set/update/add/delete yahan chalte hi phenk dete hain.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');
const fs = require('fs');
for (const l of fs.readFileSync('D:/Pawanveg Food With Claude/firebase/functions/.env', 'utf8').split(/\r?\n/)) {
  const m = l.match(/^\s*([A-Z0-9_]+)\s*=\s*(.*)\s*$/);
  if (m && !process.env[m[1]]) process.env[m[1]] = m[2].replace(/^["']|["']$/g, '');
}
const admin = require('firebase-admin');
admin.initializeApp({ credential: admin.credential.cert(require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-official-write.json')) });
const FS = require('D:/Pawanveg Food With Claude/firebase/functions/node_modules/@google-cloud/firestore');
const band = () => { throw new Error('LIKHNA BAND HAI (sirf jaanch)'); };
for (const m of ['set', 'update', 'delete', 'create']) FS.DocumentReference.prototype[m] = band;
FS.WriteBatch.prototype.commit = band;
FS.CollectionReference.prototype.add = band;
// Firebase login bhi band: number "nahi mila", aur naya account banana mana
const _auth = { getUserByPhoneNumber: async () => { const e = new Error('nahi'); e.code = 'auth/user-not-found'; throw e; }, createUser: band };
for (const m of [admin, require('D:/Pawanveg Food With Claude/firebase/functions/node_modules/firebase-admin')]) {
  Object.defineProperty(m, 'auth', { value: () => _auth, configurable: true, writable: true });
}

const db = admin.firestore();
const D = require('D:/Pawanveg Food With Claude/firebase/functions/products/dukaanOrder.js');

let pass = 0, fail = 0;
const ok = (shart, naam, extra = '') => { if (shart) { pass++; console.log('  ✅', naam, extra); } else { fail++; console.log('  ❌', naam, extra); } };

(async () => {
  const vendorId = process.argv[2] || 'ZD7g3e6qvzy1JbBQ9tVv';
  const text = process.argv[3] || '3 tawa roti, ek paneer, 2 chaanch';
  const v = (await db.collection('vendors').doc(vendorId).get()).data();
  const ctx = { auth: { uid: v.author } };
  console.log('Dukaan:', v.title, '| maalik', v.author);

  const menu = (await db.collection('vendor_products').where('vendorID', '==', vendorId).where('publish', '==', true).limit(3).get()).docs;
  if (menu.length < 2) { console.log('Menu mein 2 chalu item chahiye'); process.exit(1); }
  const [a, b] = menu;
  const daam = (p) => { const d = Number(p.disPrice) > 0 ? Number(p.disPrice) : Number(p.price); return d; };

  const pata = { lat: Number(v.latitude) + 0.012, lng: Number(v.longitude), locality: 'Jaanch ka pata' };
  const maang = { phone: '9000000008', naam: 'Jaanch Grahak', pata, items: [{ productId: a.id, qty: 3, price: 1 }, { productId: b.id, qty: 1 }], sirfBill: true };

  console.log('\n1. Bill');
  const r = await D.dukaanOrderBanao.run(maang, ctx);
  const chahiye = 3 * daam(a.data()) + daam(b.data());
  ok(r.bill && Math.abs(r.bill.subTotal - chahiye) < 0.01, 'subtotal menu ke daam se', `${r.bill.subTotal} = ${chahiye}`);
  ok(r.bill.km > 1.2 && r.bill.km < 1.5, 'doori ~1.33 km', String(r.bill.km));
  ok(r.bill.deliveryCharge === 35, 'delivery 2 km ke andar = ₹35', String(r.bill.deliveryCharge));
  ok(Math.abs(r.bill.total - (chahiye + r.bill.deliveryCharge + r.bill.tax)) < 0.01, 'total = item + delivery + tax', String(r.bill.total));
  ok(!r.orderId, 'sirfBill par order nahi bana');

  console.log('\n2. Door ka pata');
  const door = await D.dukaanOrderBanao.run(Object.assign({}, maang, { pata: { lat: Number(v.latitude) + 0.03, lng: Number(v.longitude) } }), ctx);
  ok(door.bill.km > 3 && Math.abs(door.bill.deliveryCharge - door.bill.km * 20) < 0.2, 'door: km × ₹20', `${door.bill.km} km -> ₹${door.bill.deliveryCharge}`);

  console.log('\n2b. Sirf mobile number (naya grahak, na naam na pata)');
  const sirf = await D.dukaanOrderBanao.run({ phone: '9000000009', items: maang.items, sirfBill: true }, ctx);
  ok(sirf.bill.km === 0 && sirf.bill.deliveryCharge === 35, 'pata nahi = doori 0, kam-se-kam charge', `${sirf.bill.km} km ₹${sirf.bill.deliveryCharge}`);
  ok(sirf.bill.pata === '' && /^Customer 0002$/.test(sirf.bill.naam), 'naam "Customer 0002", pata khaali', `${sirf.bill.naam} | ${sirf.bill.pata}`);

  console.log('\n3. Doosri dukaan ka item');
  const paraya = (await db.collection('vendor_products').where('publish', '==', true).limit(30).get()).docs.find((d) => d.data().vendorID !== vendorId);
  try { await D.dukaanOrderBanao.run(Object.assign({}, maang, { items: [{ productId: paraya.id, qty: 1 }] }), ctx); ok(false, 'paraya item mana hona chahiye'); }
  catch (e) { ok(/not from your shop/.test(e.message), 'paraya item mana', e.message); }

  console.log('\n4. Bina login / bina dukaan');
  try { await D.dukaanOrderBanao.run(maang, {}); ok(false, 'bina login mana'); } catch (e) { ok(e.code === 'unauthenticated', 'bina login mana'); }

  console.log('\n5. Asli order banane ki koshish (likhna band hai, isliye phenkna chahiye)');
  try { await D.dukaanOrderBanao.run(Object.assign({}, maang, { sirfBill: false }), ctx); ok(false, 'likhna rukna chahiye tha'); }
  catch (e) { ok(/LIKHNA BAND/.test(e.message), 'write tak pahuncha aur ruk gaya', e.message.slice(0, 60)); }

  console.log(`\n6. Aawaz: "${text}"`);
  if (!process.env.ANTHROPIC_API_KEY) { console.log('  (ANTHROPIC_API_KEY nahi — chhoda)'); }
  else {
    const aw = await D.dukaanAawazSeItem.run({ text }, ctx);
    console.log('  items:', JSON.stringify(aw.items));
    console.log('  nahi mile:', JSON.stringify(aw.nahiMile));
    ok(Array.isArray(aw.items) && Array.isArray(aw.nahiMile), 'jawab sahi shakl mein');
    const ids = new Set((await db.collection('vendor_products').where('vendorID', '==', vendorId).get()).docs.map((d) => d.id));
    ok(aw.items.every((i) => ids.has(i.productId)), 'har item isi dukaan ke menu ka');
  }

  console.log(`\n${pass} pass, ${fail} fail`);
  process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
