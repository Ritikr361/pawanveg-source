/**
 * ============================================================================
 *  12 Dec 2026 jaanch ke fix — bina Firebase ke (naqli Firestore)
 * ----------------------------------------------------------------------------
 *  orderPaisa.js   — copy ka paisa order ke badle hue paise par jeetta hai,
 *                    coupon ki hadd, Razorpay signature
 *  walletOrderGuard.js — bina kate paise wala wallet order cancel, kata hua nahi
 *
 *      node "D:\Pawanveg Food With Claude\firebase\tools\test-jaanch-12-dec.js"
 * ============================================================================
 */
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const P = (f) => path.join(__dirname, '..', 'functions', 'products', f);

let sab = true;
function batao(naam, mila, chahiye) {
  const theek = JSON.stringify(mila) === JSON.stringify(chahiye);
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(60)} | mila ${JSON.stringify(mila)}`);
}

// ---- naqli Firestore (sirf jitna chahiye) ----
const DB = {};
function docRef(coll, id) {
  return {
    id, path: `${coll}/${id}`,
    async get() { const d = DB[`${coll}/${id}`]; return { exists: !!d, id, data: () => d, ref: docRef(coll, id) }; },
    async update(p) { DB[`${coll}/${id}`] = Object.assign({}, DB[`${coll}/${id}`], p); },
  };
}
const naqliFirestore = {
  collection: (c) => ({
    doc: (id) => docRef(c, id),
    where() { return this; }, limit() { return this; },
    async get() {
      const docs = Object.keys(DB).filter(k => k.startsWith(c + '/')).map(k => {
        const id = k.slice(c.length + 1); return { id, data: () => DB[k], ref: docRef(c, id) };
      });
      return { docs };
    },
  }),
  async runTransaction(fn) {
    return fn({
      get: (r) => r.get(),
      update: (r, p) => { DB[r.path] = Object.assign({}, DB[r.path], p); },
      set: (r, p) => { DB[r.path] = p; },
    });
  },
};
const naqliAdmin = {
  firestore: Object.assign(() => naqliFirestore, {
    Timestamp: { now: () => ({ toMillis: () => Date.now() }), fromMillis: (m) => ({ toMillis: () => m }) },
  }),
};
const naqliFunctions = { region: () => naqliFunctions, firestore: { document: () => ({ onCreate: () => null }) },
  pubsub: { schedule: () => ({ timeZone: () => ({ onRun: () => null }) }) } };

function load(file) {
  let c = fs.readFileSync(P(file), 'utf8')
    .replace(/const functions = require\([^)]*\);/, 'const functions = global.__F;')
    .replace(/const admin = require\([^)]*\);/, 'const admin = global.__A;')
    .replace(/const \{ Timestamp \} = require\('firebase-admin\/firestore'\);/, 'const Timestamp = global.__A.firestore.Timestamp;');
  const m = new module.constructor(); m.paths = module.paths.concat([path.join(__dirname, '..', 'functions', 'node_modules')]);
  m._compile(c, P(file)); return m.exports;
}
global.__F = naqliFunctions;
global.__A = naqliAdmin;

(async () => {
  console.log('\n=== orderPaisa.js ===\n');
  const OP = load('orderPaisa.js');
  const asli = { totalAmount: 200, products: [{ price: '100', quantity: 2 }], specialDiscount: null, platformFee: '0',
    vendor: { author: 'm1', packagingCharge: '10' }, adminCommission: '10' };
  const copy = { order: OP.paisaFieldNikalo(asli), commission: { amount: 15, commissionType: 'Percent' } };
  const badla = Object.assign({}, asli, { totalAmount: 5000, products: [{ price: '2500', quantity: 2 }],
    specialDiscount: { special_discount: 999 }, vendor: { author: 'm1', packagingCharge: '900', title: 'X' }, adminCommission: '0', status: 'Order Completed' });
  const m = OP.copySeOrder(badla, copy);
  batao('🔴 badla totalAmount nahi — copy ka', m.totalAmount, 200);
  batao('🔴 badle products nahi — copy ke', m.products[0].price, '100');
  batao('🔴 badla specialDiscount nahi', m.specialDiscount, null);
  batao('🔴 badla packagingCharge nahi', m.vendor.packagingCharge, '10');
  batao('vendor ka baaki (title) order se', m.vendor.title, 'X');
  batao('🔴 commission server ka (15), order ka 0 nahi', m.adminCommission, 15);
  batao('status order ka hi', m.status, 'Order Completed');
  batao('copy na ho (purana order) to order jaisa', OP.copySeOrder(badla, null).totalAmount, 5000);

  batao('coupon 10% of 300 = 30', OP._jaanch.couponSeKitniChhoot({ discountType: 'Percentage', discount: '10' }, 300), 30);
  batao('coupon fix 50', OP._jaanch.couponSeKitniChhoot({ discountType: 'Fix Price', discount: '50' }, 300), 50);

  DB['coupons/c1'] = { isEnabled: true, discountType: 'Percentage', discount: '10', resturant_id: 'v1' };
  DB['coupons/c2'] = { isEnabled: true, discountType: 'Fix Price', discount: '50', resturant_id: 'v9' };
  let j = await OP._jaanch.couponJaancho({ discount: 30, couponId: 'c1', vendorID: 'v1' }, 300);
  batao('coupon theek (30 = 10%)', [j.theek, j.maxChhoot], [true, 30]);
  j = await OP._jaanch.couponJaancho({ discount: 290, couponId: 'c1', vendorID: 'v1' }, 300);
  batao('🔴 coupon se zyada chhoot maangi -> hadd 30', [j.theek, j.maxChhoot], [false, 30]);
  j = await OP._jaanch.couponJaancho({ discount: 50, couponId: 'c2', vendorID: 'v1' }, 300);
  batao('🔴 doosri dukaan ka coupon -> 0', [j.theek, j.maxChhoot], [false, 0]);
  j = await OP._jaanch.couponJaancho({ discount: 50, vendorID: 'v1' }, 300);
  batao('🔴 chhoot hai par couponId nahi -> 0', [j.theek, j.maxChhoot], [false, 0]);

  process.env.RAZORPAY_SECRET = 'naqli_secret';
  const sig = crypto.createHmac('sha256', 'naqli_secret').update('order_A|pay_A').digest('hex');
  batao('sahi signature', OP.signatureSahi('order_A', 'pay_A', sig), true);
  batao('🔴 galat signature', OP.signatureSahi('order_A', 'pay_B', sig), false);

  console.log('\n=== walletOrderGuard.js (A3) ===\n');
  const G = load('walletOrderGuard.js');
  const purana = Date.now() - 5 * 60 * 1000;
  const ts = (m) => ({ toMillis: () => m });
  DB['restaurant_orders/w1'] = { payment_method: 'wallet', status: 'Order Placed', createdAt: ts(purana), totalAmount: 300, authorID: 'g1' };
  DB['restaurant_orders/w2'] = { payment_method: 'wallet', status: 'Order Accepted', createdAt: ts(purana), totalAmount: 200, authorID: 'g1' };
  DB['wallet/spend_w2'] = { amount: 200 };
  DB['restaurant_orders/w3'] = { payment_method: 'wallet', status: 'Order Placed', createdAt: ts(Date.now() - 60 * 1000), totalAmount: 100 };
  DB['restaurant_orders/c1'] = { payment_method: 'cod', status: 'Order Placed', createdAt: ts(purana), totalAmount: 100 };
  const g = await G._jaanch.jaanchChalao();
  batao('🔴 bina spend_ ka wallet order CANCEL', DB['restaurant_orders/w1'].status, 'Order Cancelled');
  batao('  ...cancelFault payment', DB['restaurant_orders/w1'].cancelFault, 'payment');
  batao('paisa kata hua order chalu rehta hai', DB['restaurant_orders/w2'].status, 'Order Accepted');
  batao('3 min se naya order abhi nahi chheda', DB['restaurant_orders/w3'].status, 'Order Placed');
  batao('COD ko haath nahi', DB['restaurant_orders/c1'].status, 'Order Placed');
  batao('ginti', g, { 'cancel-kiya': 1, 'paisa-kata': 1 });

  console.log('\n' + (sab ? '✅ SAB THEEK' : '❌ KUCH GALAT HAI') + '\n');
  process.exit(sab ? 0 : 1);
})().catch((e) => { console.error(e); process.exit(1); });
