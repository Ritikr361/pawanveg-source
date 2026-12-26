// Order mein se item hatana ("aadha order") — JAANCH, bina Firebase ke.
//
// `functions/products/orderItemRemoval.js` ka poora faisla yahan jaancha jaata
// hai: kab item hat sakta hai kab nahi, naya total sahi banta hai ya nahi, COD
// par refund to nahi ho raha, aur ek order par do baar to nahi hota.
//
// Saath mein `earnings.js` ka `grahakKaTotalNikalo()` bhi jaancha jaata hai —
// wahi jod grahak ke app (`customer/constant.dart` ka `totalAmountData`) se
// milna chahiye, warna item hatane par grahak se galat rakam maangi jayegi.
//
// Jaanch ASLI file par hoti hai — uski nakal par nahi.
//
// Chalane ka tarika:
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-item-hatao.js"

module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const fs = require('fs');
const path = require('path');

// ---------------------------------------------------------------------------
//  1. earnings.js ka ASLI hisaab nikalo (grahakKaTotalNikalo + helpers)
// ---------------------------------------------------------------------------
const E_FILE = path.join(__dirname, '..', 'functions', 'products', 'earnings.js');
let eCode = fs.readFileSync(E_FILE, 'utf8')
  .replace(/const functions = require\([^)]*\);/, 'const functions = null;')
  .replace(/const admin = require\([^)]*\);/, 'const admin = null;')
  .replace(/const firestore = admin\.firestore\(\);/, 'const firestore = null;');
eCode = eCode.slice(0, eCode.indexOf('exports.onOrderCompletedEarnings'));
eCode += '\nmodule.exports = { ank, grahakKaTotalNikalo };\n';
const eMod = new module.constructor();
eMod._compile(eCode, E_FILE);
const E = eMod.exports;

// ---------------------------------------------------------------------------
//  2. Naqli Firestore + naqli madadgaar
// ---------------------------------------------------------------------------
const log = { paisaJodo: [], push: [], likha: [] };

const orderRef = {
  async update(data) {
    log.likha.push(data);
    Object.assign(DB.order, data);
    // FieldValue.delete() ka naqli asar
    for (const k of Object.keys(data)) {
      if (data[k] === '__DELETE__') delete DB.order[k];
    }
  },
};

const DB = { order: {}, copy: null };

const fakeAdmin = {
  firestore: {
    Timestamp: { now: () => 'ABHI' },
    FieldValue: { delete: () => '__DELETE__' },
  },
};

const fakeFunctions = (() => {
  const pakda = {};
  return {
    pakda,
    api: {
      region: () => ({
        firestore: {
          document: () => ({
            onWrite: (h) => { pakda.onWrite = h; return 'trigger'; },
          }),
        },
      }),
    },
  };
})();

const fakeWalletCredits = {
  async ekBaarPaisaJodo(id, userId, rakam, extra) {
    log.paisaJodo.push({ id, userId, rakam: Math.round(rakam * 100) / 100, note: (extra || {}).note });
    return 'ho-gaya';
  },
};

const fakeNotifications = {
  async pushRaw(token, title, body) {
    log.push.push({ token, title, body });
    return !!token;
  },
};

// ---------------------------------------------------------------------------
//  3. Asli orderItemRemoval.js chalao
// ---------------------------------------------------------------------------
const O_FILE = path.join(__dirname, '..', 'functions', 'products', 'orderItemRemoval.js');
let oCode = fs.readFileSync(O_FILE, 'utf8')
  .replace(/const functions = require\([^)]*\);/, 'const functions = global.__FN;')
  .replace(/const admin = require\([^)]*\);/, 'const admin = global.__ADM;')
  .replace(/const firestore = admin\.firestore\(\);/, 'const firestore = null;')
  // 11 Oct 2026: file ab seedha `firebase-admin/firestore` se Timestamp/FieldValue
  // leti hai — wo bhi naqli wale se badlo, warna "Cannot find module" aata tha.
  .replace(/const \{ Timestamp, FieldValue \} = require\('firebase-admin\/firestore'\);/,
    'const { Timestamp, FieldValue } = global.__ADM.firestore;')
  .replace(/const earnings = require\('\.\/earnings'\);/, 'const earnings = global.__E;')
  .replace(/const walletCredits = require\('\.\/walletCredits'\);/, 'const walletCredits = global.__WC;')
  .replace(/const orderNotifications = require\('\.\/orderNotifications'\);/, 'const orderNotifications = global.__ON;')
  // 12 Dec 2026: order_paisa ki copy — naqli (DB.copy)
  .replace(/const orderPaisa = require\('\.\/orderPaisa'\);/, 'const orderPaisa = global.__OP;');

global.__FN = fakeFunctions.api;
global.__ADM = fakeAdmin;
global.__E = E;
global.__WC = fakeWalletCredits;
global.__ON = fakeNotifications;
// orderPaisa ka naqli roop — copySeOrder ASLI file ka hai
const asliOP = (() => {
  const F = path.join(__dirname, '..', 'functions', 'products', 'orderPaisa.js');
  let c = fs.readFileSync(F, 'utf8')
    .replace(/const functions = require\([^)]*\);/, 'const functions = { region: () => ({ firestore: { document: () => ({ onCreate: () => null }) } }) };')
    .replace(/const admin = require\([^)]*\);/, 'const admin = null;')
    .replace(/const firestore = admin\.firestore\(\);/, 'const firestore = null;')
    .replace(/const \{ Timestamp \} = require\('firebase-admin\/firestore'\);/, 'const Timestamp = null;');
  const m = new module.constructor(); m.paths = module.paths; m._compile(c, F); return m.exports;
})();
global.__OP = {
  copySeOrder: asliOP.copySeOrder,
  async copyPadho() { return DB.copy ? JSON.parse(JSON.stringify(DB.copy)) : null; },
  async copyMeinItemHatao(id, patch) {
    if (!DB.copy) return 'copy-nahi';
    DB.copy.order.products = patch.products; DB.copy.order.totalAmount = patch.totalAmount;
    DB.copy.hataayeGayeItem = patch.hataayeGayeItem; return 'badla';
  },
};

const oMod = new module.constructor();
oMod._compile(oCode, O_FILE);
const onWrite = fakeFunctions.pakda.onWrite;

// ---------------------------------------------------------------------------
//  Jaanch ka dhaancha
// ---------------------------------------------------------------------------
let sab = true;
function batao(naam, mila, chahiye) {
  const theek = typeof mila === 'number' && typeof chahiye === 'number'
    ? Math.abs(mila - chahiye) < 0.01
    : JSON.stringify(mila) === JSON.stringify(chahiye);
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(56)} | mila ${JSON.stringify(mila)}` +
    (theek ? '' : `  chahiye ${JSON.stringify(chahiye)}`));
}

// ---------------------------------------------------------------------------
//  Naqli order — Sachin ka wahi udaharan
//    10 chapati (Rs 12)  +  1 matar paneer (Rs 180)  +  1 raita (Rs 40)
// ---------------------------------------------------------------------------
const item = (id, name, price, qty) => ({
  id, name, price: String(price), discountPrice: '0', quantity: qty,
  extras_price: '0', extras: [], taxSetting: [],
});

function naqliOrder(badlav) {
  return Object.assign({
    id: 'ord1',
    status: 'Order Placed',
    authorID: 'CUST1',
    author: { fcmToken: 'TOKEN1' },
    payment_method: 'cod',
    products: [
      item('p1', 'Tawa Roti', 12, 10),
      item('p2', 'Matar Paneer', 180, 1),
      item('p3', 'Raita', 40, 1),
    ],
    vendor: { packagingCharge: 0 },
    deliveryCharge: 30,
    tip_amount: 0,
    discount: 0,
    taxScope: 'order',
    taxSetting: [],
    driverDeliveryTax: [],
    totalAmount: 370,        // 120 + 180 + 40 + 30 delivery
  }, badlav);
}

async function chalao(order, opts) {
  const o = opts || {};
  log.paisaJodo = []; log.push = []; log.likha = [];
  DB.order = JSON.parse(JSON.stringify(order));
  DB.copy = o.copy ? JSON.parse(JSON.stringify(o.copy)) : null;
  const snap = { exists: true, data: () => DB.order, ref: orderRef };
  const before = o.create ? { exists: false } : { exists: true, data: () => (o.before || {}) };
  await onWrite({ before, after: snap }, { params: { orderID: 'ord1' } });
}

(async () => {
  console.log('\n=== 1. Jod wahi hai jo grahak ke app mein hai ===\n');
  console.log('  (10 chapati x12 = 120, paneer 180, raita 40, delivery 30)\n');

  batao('poora order ka total', E.grahakKaTotalNikalo(naqliOrder({})).kul, 370);
  batao('paneer hatane par', E.grahakKaTotalNikalo(naqliOrder({
    products: [item('p1', 'Tawa Roti', 12, 10), item('p3', 'Raita', 40, 1)],
  })).kul, 190);

  // 5% order tax ke saath
  const taxWala = naqliOrder({
    taxSetting: [{ enable: true, type: 'percent', tax: '5' }],
  });
  batao('5% tax ke saath poora (340 + 17 + 30)', E.grahakKaTotalNikalo(taxWala).kul, 387);

  console.log('\n=== 2. Item hatna — Sachin ka asli udaharan ===\n');

  await chalao(naqliOrder({ itemHatao: ['p2'] }));
  batao('paneer hat gaya, do item bache', (DB.order.products || []).map((p) => p.id), ['p1', 'p3']);
  batao('naya total (120 + 40 + 30)', DB.order.totalAmount, 190);
  batao('kya hataya, wo likha gaya', (DB.order.hataayeGayeItem || []).map((p) => p.name), ['Matar Paneer']);
  batao('itemHatao saaf ho gaya', DB.order.itemHatao, undefined);
  batao('COD hai — koi refund nahi', log.paisaJodo.length, 0);
  batao('grahak ko notification gaya', log.push.length, 1);
  batao('  ...usme naya total likha hai', /190/.test(log.push[0] ? log.push[0].body : ''), true);
  batao('  ...aur item ka naam bhi', /Matar Paneer/.test(log.push[0] ? log.push[0].body : ''), true);

  console.log('\n=== 3. Do item ek saath ===\n');

  await chalao(naqliOrder({ itemHatao: ['p2', 'p3'] }));
  batao('sirf chapati bachi', (DB.order.products || []).map((p) => p.id), ['p1']);
  batao('naya total (120 + 30)', DB.order.totalAmount, 150);
  batao('dono naam sandesh mein', /Matar Paneer aur Raita/.test(log.push[0].body), true);

  console.log('\n=== 4. Prepaid — farak wapas jaata hai ===\n');

  await chalao(naqliOrder({ itemHatao: ['p2'], payment_method: 'razorpay' }));
  batao('refund hua', log.paisaJodo.length, 1);
  batao('  ...utna hi jitna item ka tha (370-190)', log.paisaJodo[0].rakam, 180);
  batao('  ...usi grahak ko', log.paisaJodo[0].userId, 'CUST1');
  batao('  ...id tay hai (do baar na jaye)', log.paisaJodo[0].id, 'itemhatao_ord1');
  batao('sandesh mein "wallet" ki baat', /wallet/.test(log.push[0].body), true);

  console.log('\n=== 5. Kab kuch nahi hota ===\n');

  await chalao(naqliOrder({}));
  batao('itemHatao hai hi nahi', log.likha.length, 0);

  await chalao(naqliOrder({ itemHatao: ['p2'], status: 'Order Accepted' }));
  batao('khana ban raha hai — ab nahi hata sakte', DB.order.totalAmount, 370);
  batao('  ...par maang saaf kar di gayi', DB.order.itemHatao, undefined);

  await chalao(naqliOrder({ itemHatao: ['p2'], status: 'In Transit' }));
  batao('driver nikal chuka — ab nahi', DB.order.totalAmount, 370);

  await chalao(naqliOrder({
    itemHatao: ['p3'],
    hataayeGayeItem: [{ id: 'p2', name: 'Matar Paneer' }],
  }));
  batao('ek order par do baar nahi', DB.order.totalAmount, 370);
  batao('  ...paisa bhi nahi gaya', log.paisaJodo.length, 0);

  await chalao(naqliOrder({ itemHatao: ['aisa-item-hai-hi-nahi'] }));
  batao('jo id hai hi nahi — kuch nahi badla', DB.order.totalAmount, 370);
  batao('  ...products waise ke waise', (DB.order.products || []).length, 3);

  console.log('\n=== 6. Saare item hat gaye -> order cancel ===\n');

  await chalao(naqliOrder({ itemHatao: ['p1', 'p2', 'p3'] }));
  batao('order cancel hua', DB.order.status, 'Order Cancelled');
  batao('galti dukaan ki likhi gayi (khana bana hi nahi)', DB.order.cancelFault, 'restaurant');
  batao('totalAmount chheda hi nahi', DB.order.totalAmount, 370);
  batao('yahan se koi refund nahi (refund.js karega)', log.paisaJodo.length, 0);

  console.log('\n=== 7. THOK_BAND ka taala ===\n');

  process.env.THOK_BAND = '1';
  await chalao(naqliOrder({ itemHatao: ['p2'] }));
  batao('taala laga ho to kuch nahi hota', log.likha.length, 0);
  delete process.env.THOK_BAND;

  console.log('\n=== 8. Chhoti-moti baatein ===\n');

  await chalao(naqliOrder({ itemHatao: ['p2'], author: {} }));
  batao('token na ho to bhi item hat jaata hai', DB.order.totalAmount, 190);

  await chalao(naqliOrder({ itemHatao: ['p2'], payment_method: '' }));
  batao('payment_method khaali = COD, refund nahi', log.paisaJodo.length, 0);

  console.log('\n=== 9. 12 Dec 2026 jaanch — A1/A2 ===\n');

  await chalao(naqliOrder({ itemHatao: ['p2'], payment_method: 'razorpay', totalAmount: 50000 }), { create: true });
  batao('🔴 order BANTE waqt itemHatao — andekha', DB.order.totalAmount, 50000);
  batao('  ...koi refund nahi', log.paisaJodo.length, 0);
  batao('  ...maang hata di', DB.order.itemHatao, undefined);

  await chalao(naqliOrder({ itemHatao: ['p2'], payment_method: 'razorpay' }), { before: { itemHatao: ['p2'] } });
  batao('pehle se wahi maang thi — dobara kuch nahi', log.paisaJodo.length, 0);

  // Dukaan ne order par products ka daam bada diya + totalAmount bada (copy asli hai)
  const asli = naqliOrder({});
  const badla = naqliOrder({ itemHatao: ['p2'], payment_method: 'razorpay', totalAmount: 5000,
    products: [item('p1', 'Tawa Roti', 12, 10), item('p2', 'Matar Paneer', 4800, 1), item('p3', 'Raita', 40, 1)] });
  await chalao(badla, { copy: { order: Object.assign({}, asli, { payment_method: 'razorpay' }) } });
  batao('🔴 badla hua daam nahi — refund copy se (180)', log.paisaJodo[0] ? log.paisaJodo[0].rakam : null, 180);
  batao('  ...naya total copy se (190)', DB.order.totalAmount, 190);
  batao('  ...copy mein bhi nishaan laga', (DB.copy.hataayeGayeItem || []).length, 1);

  await chalao(naqliOrder({ itemHatao: ['p3'], payment_method: 'razorpay' }),
    { copy: { order: naqliOrder({ payment_method: 'razorpay' }), hataayeGayeItem: [{ id: 'p2' }] } });
  batao('🔴 order se hataayeGayeItem mit gaya par copy mein hai — dobara nahi', log.paisaJodo.length, 0);
  batao('  ...total waisa hi', DB.order.totalAmount, 370);

  console.log('\n' + (sab ? '✅ SAB THEEK' : '❌ KUCH GALAT HAI — upar dekho') + '\n');
  process.exit(sab ? 0 : 1);
})();
