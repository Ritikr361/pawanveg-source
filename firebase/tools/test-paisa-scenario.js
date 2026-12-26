// Paise ke SCENARIO — asli earnings.js ko naqli (memory wale) Firestore par chalao.
//
// test-earnings-hisaab.js sirf chhote hisaab wale function jaanchta hai. Ye tool
// poora `dukaanKiKamai()` / `driverKiKamai()` chalata hai — transaction, wallet
// entry, do baar chalne par rok — sab kuch, bas Firestore asli nahi, memory ka.
// Isliye live data ko chhoota bhi nahi.
//
// Chalane ka tarika:
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-paisa-scenario.js"

const fs = require('fs');
const path = require('path');

// ---------------------------------------------------------------------------
//  Naqli Firestore — sirf utna jitna earnings.js use karta hai
// ---------------------------------------------------------------------------
function naqliFirestore() {
  const db = {};   // { collection: { id: data } }
  const col = (c) => (db[c] = db[c] || {});

  function docRef(c, id) {
    return {
      _c: c, _id: id,
      async get() {
        const d = col(c)[id];
        return { exists: d !== undefined, id, data: () => d };
      },
    };
  }

  const firestore = {
    _db: db,
    collection(c) {
      return {
        doc: (id) => docRef(c, String(id)),
        where(field, op, val) {
          return {
            limit() { return this; },
            async get() {
              const docs = Object.entries(col(c))
                .filter(([, d]) => d && d[field] === val)
                .map(([id, d]) => ({ id, data: () => d }));
              return { docs, empty: docs.length === 0 };
            },
          };
        },
      };
    },
    async runTransaction(fn) {
      const t = {
        get: (ref) => ref.get(),
        update: (ref, data) => { col(ref._c)[ref._id] = Object.assign({}, col(ref._c)[ref._id], data); },
        set: (ref, data) => { col(ref._c)[ref._id] = Object.assign({}, data); },
      };
      return fn(t);
    },
  };
  return firestore;
}

// earnings.js ko naqli Firestore ke saath load karo (asli code, nakal nahi)
function earningsLoad(firestore) {
  const FILE = path.join(__dirname, '..', 'functions', 'products', 'earnings.js');
  let code = fs.readFileSync(FILE, 'utf8')
    .replace(/const functions = require\([^)]*\);/, 'const functions = { region: () => ({ firestore: { document: () => ({ onWrite: () => null }) } }) };')
    .replace(/const admin = require\([^)]*\);/, 'const admin = { firestore: { Timestamp: { now: () => "abhi" } } };')
    .replace(/const firestore = admin\.firestore\(\);/, 'const firestore = global.__naqliFirestore;');
  global.__naqliFirestore = firestore;
  const m = new module.constructor();
  m.paths = module.paths;
  m._compile(code, FILE);
  return m.exports;
}

// ---------------------------------------------------------------------------
//  Order banane ki madad
// ---------------------------------------------------------------------------
function order({ id = 'o1', khana = 200, delivery = 35, tip = 0, rate = 10, coupon = 0,
  special = 0, method = 'cod', driver = 'd1', doorQrPaid = false, isFreeDelivery = false }) {
  return {
    id,
    status: 'Order Completed',
    products: [{ price: String(khana), discountPrice: '0', quantity: 1, extras_price: '0', extras: [] }],
    adminCommission: String(rate),
    adminCommissionType: 'Percent',
    discount: coupon,
    specialDiscount: { special_discount: special },
    deliveryCharge: String(delivery),
    tip_amount: String(tip),
    payment_method: method,
    driverID: driver,
    doorQrPaid,
    isFreeDelivery,
    vendor: { author: 'v1', packagingCharge: 0 },
    taxSetting: [],
    taxScope: 'order',
  };
}

let sab = true;
function jaancho(naam, mila, chahiye) {
  const theek = Math.abs(Number(mila) - Number(chahiye)) < 0.005;
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK   ' : 'GALAT'} | ${naam.padEnd(58)} | mila ${String(Number(mila).toFixed(2)).padStart(9)}  chahiye ${Number(chahiye).toFixed(2)}`);
}

async function chalao({ o, driverType = 'salary', perParcelRate = 0, tareeka = 'daamKeAndar',
  doorPayment = false, doBaar = false }) {
  const fsx = naqliFirestore();
  fsx._db.users = {
    v1: { wallet_amount: 0 },
    d1: { wallet_amount: 0, driverEarningType: driverType, perParcelRate },
  };
  if (doorPayment) fsx._db.door_payments = { p1: { orderId: o.id, status: 'paid' } };
  const E = earningsLoad(fsx);
  await E.dukaanKiKamai(o.id, o, tareeka);
  await E.driverKiKamai(o.id, o);
  if (doBaar) {   // Firebase trigger dobara chal gaya
    await E.dukaanKiKamai(o.id, o, tareeka);
    await E.driverKiKamai(o.id, o);
  }
  return {
    dukaan: fsx._db.users.v1.wallet_amount,
    driver: fsx._db.users.d1.wallet_amount,
    grahak: E.grahakKaTotalNikalo(o).kul,
    wallet: fsx._db.wallet || {},
  };
}

(async () => {
  console.log('\n=== Scenario: ₹200 khana + ₹35 delivery, 10% commission ===\n');

  let r = await chalao({ o: order({}) });
  jaancho('1. COD, salary driver: grahak deta hai', r.grahak, 235);
  jaancho('1. COD, salary driver: dukaan ko', r.dukaan, 180);
  jaancho('1. COD, salary driver: driver par company ka cash (minus)', r.driver, -235);

  r = await chalao({ o: order({ method: 'razorpay' }) });
  jaancho('2. Online, salary driver: dukaan ko', r.dukaan, 180);
  jaancho('2. Online, salary driver: driver wallet nahi badla', r.driver, 0);

  for (const rate of [0, 5, 9]) {
    r = await chalao({ o: order({ rate }) });
    jaancho(`${rate === 0 ? 3 : rate === 5 ? 4 : 5}. ${rate}% commission: dukaan ko`, r.dukaan, 200 * (1 - rate / 100));
  }

  r = await chalao({ o: order({ delivery: 30 }), driverType: 'affiliate' });
  jaancho('6. Affiliate (90% delivery), COD ₹230: driver wallet', r.driver, -230 + 27);
  r = await chalao({ o: order({ delivery: 30, method: 'razorpay' }), driverType: 'affiliate' });
  jaancho('6. Affiliate, online: driver ko 90% delivery charge', r.driver, 27);

  r = await chalao({ o: order({ delivery: 30 }), driverType: 'perParcel', perParcelRate: 25 });
  jaancho('7. Per parcel ₹25, COD ₹230: jama karna = 205 (minus)', r.driver, -205);
  r = await chalao({ o: order({ delivery: 30, method: 'razorpay' }), driverType: 'perParcel', perParcelRate: 25 });
  jaancho('7. Per parcel ₹25, online: driver ko 25', r.driver, 25);

  r = await chalao({ o: order({ method: 'razorpay' }), driverType: 'salary' });
  jaancho('8. Salary, online: per-order kamai 0', r.driver, 0);

  r = await chalao({ o: order({ coupon: 30 }) });
  jaancho('9. ₹30 coupon, COD: grahak deta hai', r.grahak, 205);
  jaancho('9. ₹30 coupon, COD: driver par cash', r.driver, -205);
  jaancho('9. ₹30 coupon: dukaan ko (abhi ka niyam: 180 − 30)', r.dukaan, 150);

  r = await chalao({ o: order({ isFreeDelivery: true, delivery: 0 }) });
  jaancho('11. Free delivery, COD: grahak deta hai', r.grahak, 200);
  jaancho('11. Free delivery, COD: driver par cash', r.driver, -200);

  r = await chalao({ o: order({ doorQrPaid: true }) });
  jaancho('13. COD -> darwaze par QR: driver par cash nahi', r.driver, 0);
  r = await chalao({ o: order({}), doorPayment: true });
  jaancho('13. COD, order par nishaan mit gaya par door_payments paid', r.driver, 0);

  r = await chalao({ o: order({}), doBaar: true });
  jaancho('15. Order Completed do baar: dukaan ko ek hi baar', r.dukaan, 180);
  jaancho('15. Order Completed do baar: driver ek hi baar', r.driver, -235);

  console.log(sab ? '\n✅ SAB THEEK\n' : '\n❌ KUCH GALAT HAI — upar GALAT wali line dekho\n');
  process.exit(sab ? 0 : 1);
})();
