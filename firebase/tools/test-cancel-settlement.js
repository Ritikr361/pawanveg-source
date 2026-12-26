// Cancel par paise ka faisla — JAANCH (bina Firebase ke).
//
// `functions/products/cancelSettlement.js` ka poora faisla yahan jaancha jaata
// hai: kis haalat mein dukaan ko paisa milta hai, kis mein nahi, driver ko
// kitna milta hai, aur panel ki galat katauti sach mein wapas hoti hai ya nahi.
//
// Jaanch ASLI file par hoti hai — uski nakal par nahi. Firebase, `functions`
// aur `earnings` teeno naqli lagaye jaate hain, isliye ye turant chalta hai
// aur kisi asli data ko chhoota bhi nahi. (Wahi tarika jo
// `test-earnings-hisaab.js` mein hai.)
//
// Chalane ka tarika:
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-cancel-settlement.js"

module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const fs = require('fs');
const path = require('path');

// ---------------------------------------------------------------------------
//  1. earnings.js ke ASLI hisaab wale function nikalo (ank, taxLagao)
// ---------------------------------------------------------------------------
//  Inki nakal banate to jaanch jhooth bol sakti thi.
const E_FILE = path.join(__dirname, '..', 'functions', 'products', 'earnings.js');
let eCode = fs.readFileSync(E_FILE, 'utf8')
  .replace(/const functions = require\([^)]*\);/, 'const functions = null;')
  .replace(/const admin = require\([^)]*\);/, 'const admin = null;')
  .replace(/const firestore = admin\.firestore\(\);/, 'const firestore = null;');
eCode = eCode.slice(0, eCode.indexOf('exports.onOrderCompletedEarnings'));
eCode += '\nmodule.exports = { ank, taxLagao, affiliateKaHissa };\n';
const eMod = new module.constructor();
eMod._compile(eCode, E_FILE);
const ASLI = eMod.exports;

// ---------------------------------------------------------------------------
//  2. Naqli Firestore
// ---------------------------------------------------------------------------
const db = {
  settings: { AdminCommission: { isEnabled: false, deductFromVendor: true } },  // 'daamKeAndar'
  wallet: {},
  order_losses: {},
};

function fakeFirestore() {
  return {
    collection(naam) {
      return {
        doc(id) {
          return {
            async get() {
              const d = (db[naam] || {})[id];
              return { exists: d !== undefined, data: () => d };
            },
            async set(data, opts) {
              db[naam] = db[naam] || {};
              db[naam][id] = opts && opts.merge
                ? Object.assign({}, db[naam][id], data)
                : data;
            },
          };
        },
      };
    },
  };
}

// ---------------------------------------------------------------------------
//  3. Naqli `functions` — trigger ka handler pakad lo
// ---------------------------------------------------------------------------
const pakda = {};
const fakeFunctions = {
  region: () => ({
    firestore: {
      document: () => ({
        onWrite: (h) => { pakda.onWrite = h; return 'trigger'; },
        onCreate: (h) => { pakda.onCreate = h; return 'trigger'; },
      }),
    },
  }),
};

// ---------------------------------------------------------------------------
//  4. Naqli `earnings` — kaun kitna bulaya gaya, wo yaad rakhta hai
// ---------------------------------------------------------------------------
const log = { dukaan: [], kamaiDo: [], type: 'salary', perParcelRate: 0 };

const fakeEarnings = {
  ank: ASLI.ank,                 // asli
  taxLagao: ASLI.taxLagao,       // asli
  affiliateKaHissa: ASLI.affiliateKaHissa,   // asli (25 Oct: delivery charge ka 90%)
  commissionKaTareeka: () => 'daamKeAndar',
  async dukaanKiKamai(orderId, order, tareeka) {
    log.dukaan.push({ orderId, tareeka });
    // Jaise asli karta hai — wallet mein entry bana do
    db.wallet[`vendor_order_${orderId}`] = { amount: 70 };
    db.wallet[`vendor_tax_${orderId}`] = { amount: 5 };
    return 'ho-gaya';
  },
  async driverKaType() {
    return { type: log.type, perParcelRate: log.perParcelRate };
  },
  async ekBaarKamaiDo({ userId, badlav, entries }) {
    log.kamaiDo.push({ userId, badlav, id: entries[0].id, note: entries[0].data.note });
    db.wallet[entries[0].id] = { amount: entries[0].data.amount };
    return 'ho-gaya';
  },
};

// ---------------------------------------------------------------------------
//  5. Asli cancelSettlement.js chalao, naqli cheezein daal kar
// ---------------------------------------------------------------------------
const C_FILE = path.join(__dirname, '..', 'functions', 'products', 'cancelSettlement.js');
let cCode = fs.readFileSync(C_FILE, 'utf8')
  .replace(/const functions = require\([^)]*\);/, 'const functions = global.__FN;')
  .replace(/const admin = require\([^)]*\);/, 'const admin = global.__ADM;')
  .replace(/const firestore = admin\.firestore\(\);/, 'const firestore = global.__FS;')
  .replace(/const earnings = require\('\.\/earnings'\);/, 'const earnings = global.__E;');

global.__FN = fakeFunctions;
global.__ADM = { firestore: { Timestamp: { now: () => 'ABHI' } } };
global.__FS = fakeFirestore();
global.__E = fakeEarnings;

const cMod = new module.constructor();
cMod._compile(cCode, C_FILE);

// ---------------------------------------------------------------------------
//  Jaanch ka dhaancha
// ---------------------------------------------------------------------------
let sab = true;
function batao(naam, mila, chahiye) {
  const theek = JSON.stringify(mila) === JSON.stringify(chahiye);
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(58)} | mila ${JSON.stringify(mila)}` +
    (theek ? '' : `  chahiye ${JSON.stringify(chahiye)}`));
}

function safai() {
  log.dukaan = [];
  log.kamaiDo = [];
  log.type = 'salary';
  log.perParcelRate = 0;
  db.wallet = {};
  db.order_losses = {};
}

/** Ek order cancel karke dekho kya hua */
async function cancelKaro(orderId, order, purana) {
  safai();
  await pakda.onWrite(
    {
      before: { exists: !!purana, data: () => purana },
      after: { exists: true, data: () => order },
    },
    { params: { orderID: orderId } }
  );
}

const ORDER = {
  status: 'Order Cancelled',
  driverID: 'DRV1',
  vendorID: 'VEN1',
  vendor: { author: 'VAUTH1', title: 'Apna Restaurant' },
  authorID: 'CUST1',
  payment_method: 'cod',
  deliveryCharge: 30,
  tip_amount: 10,
  driverDeliveryTax: [],
  products: [],
};

/** Order ki nakal, kuch field badal kar */
const jaisa = (badlav) => Object.assign({}, ORDER, badlav);

(async () => {
  console.log('\n=== 1. Kab hisaab chalta hi nahi ===\n');

  await cancelKaro('o1', jaisa({ status: 'Order Completed' }));
  batao('status "Order Completed" — kuch nahi', [log.dukaan.length, log.kamaiDo.length], [0, 0]);

  await cancelKaro('o2', jaisa({}), jaisa({}));
  batao('status pehle se hi Cancelled tha — dobara nahi chalta', [log.dukaan.length, log.kamaiDo.length], [0, 0]);

  await cancelKaro('o3', jaisa({ driverID: null }));
  batao('driver assign hi nahi hua (khana bana hi nahi)', [log.dukaan.length, log.kamaiDo.length], [0, 0]);

  await cancelKaro('o4', jaisa({ cancelFault: 'restaurant' }));
  batao('galti dukaan ki (cancelFault=restaurant)', [log.dukaan.length, log.kamaiDo.length], [0, 0]);

  await cancelKaro('o5', jaisa({ cancelFault: 'DUKAAN' }));
  batao('galti dukaan ki (bade akshar bhi chalein)', [log.dukaan.length, log.kamaiDo.length], [0, 0]);

  console.log('\n=== 2. Kab dukaan ko paisa milta hai ===\n');

  await cancelKaro('o6', jaisa({}));
  batao('driver tha, galti nahi batayi — dukaan ko paisa', log.dukaan.length, 1);
  batao('commission ka tareeka aage bheja gaya', log.dukaan[0] && log.dukaan[0].tareeka, 'daamKeAndar');

  await cancelKaro('o7', jaisa({ cancelFault: 'customer' }));
  batao('galti grahak ki — dukaan ko paisa', log.dukaan.length, 1);

  await cancelKaro('o8', jaisa({ driverID: null, cancelFoodMade: true }));
  batao('driver nahi par cancelFoodMade=true — dukaan ko paisa', log.dukaan.length, 1);
  batao('  ...par driver ko kuch nahi', log.kamaiDo.length, 0);

  console.log('\n=== 2b. Panel ne cancel ke saath driverID mita diya (11 Oct audit) ===\n');

  await cancelKaro('o8b', jaisa({ driverID: null }), jaisa({ status: 'In Transit' }));
  batao('pehle driver tha, cancel par null — dukaan ko paisa', log.dukaan.length, 1);
  batao('  ...order_losses mein pehle wala driver', (db.order_losses.o8b || {}).driverID, 'DRV1');

  safai();
  db.order_timings = { o8c: { driverAcceptedAt: 'kal' } };
  await pakda.onWrite(
    { before: { exists: false, data: () => null }, after: { exists: true, data: () => jaisa({ driverID: null }) } },
    { params: { orderID: 'o8c' } });
  batao('driver ka nishaan sirf order_timings mein — dukaan ko paisa', log.dukaan.length, 1);
  delete db.order_timings;

  await cancelKaro('o8d', jaisa({}), jaisa({ status: 'Order Completed' }));
  batao('COMPLETED order cancel — apne aap kuch nahi', [log.dukaan.length, log.kamaiDo.length], [0, 0]);

  console.log('\n=== 3. Driver ko kitna (ye sabse zaroori hai) ===\n');

  // Salary wala — order par uski koi kamai nahi
  log.type = 'salary';
  await cancelKaro('d1', jaisa({}));
  log.type = 'salary';
  batao('salary driver — kuch nahi banta', log.kamaiDo.length, 0);

  // Affiliate + COD -> delivery charge milta hai, tip nahi (cash aaya hi nahi)
  safai(); log.type = 'affiliate';
  await pakda.onWrite({ before: { exists: false }, after: { exists: true, data: () => jaisa({}) } },
    { params: { orderID: 'd2' } });
  batao('affiliate + COD — delivery 30 ka 90% (tip nahi)',
    log.kamaiDo.map((k) => k.badlav), [27]);
  batao('  ...entry ka id alag hai (kamai wali se na takraye)',
    log.kamaiDo.map((k) => k.id), ['driver_cancel_d2']);

  // Affiliate + prepaid -> tip bhi milti hai (paisa pehle hi aa chuka tha)
  safai(); log.type = 'affiliate';
  await pakda.onWrite({ before: { exists: false }, after: { exists: true, data: () => jaisa({ payment_method: 'razorpay' }) } },
    { params: { orderID: 'd3' } });
  batao('affiliate + prepaid — 27 + tip 10', log.kamaiDo.map((k) => k.badlav), [37]);

  // COD tha par darwaze par QR se paisa aa gaya -> prepaid jaisa
  safai(); log.type = 'affiliate';
  await pakda.onWrite({ before: { exists: false }, after: { exists: true, data: () => jaisa({ doorQrPaid: true }) } },
    { params: { orderID: 'd4' } });
  batao('COD par doorQrPaid=true — tip bhi milti hai', log.kamaiDo.map((k) => k.badlav), [37]);

  // perParcel -> apna tay rate, order/tip se koi matlab nahi
  safai(); log.type = 'perParcel'; log.perParcelRate = 25;
  await pakda.onWrite({ before: { exists: false }, after: { exists: true, data: () => jaisa({}) } },
    { params: { orderID: 'd5' } });
  batao('perParcel driver — apna tay rate', log.kamaiDo.map((k) => k.badlav), [25]);

  // Delivery par tax lagta ho to wo bhi jud kar aaye
  safai(); log.type = 'affiliate';
  await pakda.onWrite({
    before: { exists: false },
    after: { exists: true, data: () => jaisa({ driverDeliveryTax: [{ enable: true, type: 'percent', tax: '10' }] }) },
  }, { params: { orderID: 'd6' } });
  batao('affiliate + COD + 10% delivery tax — sirf 27 (tax PawanVeg ka)', log.kamaiDo.map((k) => k.badlav), [27]);

  console.log('\n=== 4. Driver ka wallet GHATNA nahi chahiye ===\n');
  console.log('  (grahak ne parcel liya hi nahi, yaani cash uske paas aaya hi nahi —');
  console.log('   aam kamai wala hisaab yahan poora order value ghata deta)\n');

  safai(); log.type = 'affiliate';
  await pakda.onWrite({ before: { exists: false }, after: { exists: true, data: () => jaisa({}) } },
    { params: { orderID: 'd7' } });
  const sabPlus = log.kamaiDo.every((k) => k.badlav > 0);
  batao('driver ka har badlav plus mein hai', sabPlus, true);

  console.log('\n=== 5. Pawanveg ka nuksaan likha ja raha hai ===\n');

  safai(); log.type = 'affiliate';
  await pakda.onWrite({ before: { exists: false }, after: { exists: true, data: () => jaisa({}) } },
    { params: { orderID: 'n1' } });
  const rec = db.order_losses['n1'];
  batao('record bana', !!rec, true);
  batao('dukaan ko diya (70 + 5 tax)', rec && rec.dukaanKoDiya, 75);
  batao('driver ko diya (30 ka 90%)', rec && rec.driverKoDiya, 27);
  batao('kul nuksaan', rec && rec.kulNuksaan, 102);
  batao('dukaan ka naam bhi hai', rec && rec.dukaanKaNaam, 'Apna Restaurant');
  batao('galti kisne batayi nahi -> saaf likha hai', rec && rec.cancelFault, '(bataya nahi)');

  console.log('\n=== 6. THOK_BAND ka taala ===\n');

  process.env.THOK_BAND = '1';
  await cancelKaro('t1', jaisa({}));
  batao('taala laga ho to kuch nahi hota', [log.dukaan.length, log.kamaiDo.length], [0, 0]);
  delete process.env.THOK_BAND;

  console.log('\n=== 7. Pehredaar — panel ki galat katauti wapas ===\n');

  async function katauti(id, w) {
    safai();
    await pakda.onCreate({ data: () => w }, { params: { walletId: id } });
  }

  await katauti('w1', {
    transactionUser: 'vendor', isTopUp: false, amount: 157.14,
    note: 'Order amount refunded to customer', user_id: 'VAUTH1', order_id: 'o9',
  });
  batao('galat katauti pakdi gayi', log.kamaiDo.length, 1);
  batao('  ...utni hi rakam wapas', log.kamaiDo[0] && log.kamaiDo[0].badlav, 157.14);
  batao('  ...usi dukaan ko', log.kamaiDo[0] && log.kamaiDo[0].userId, 'VAUTH1');
  batao('  ...id tay hai (do baar wapas na ho)', log.kamaiDo[0] && log.kamaiDo[0].id, 'undo_w1');

  await katauti('w2', {
    transactionUser: 'vendor', isTopUp: false, amount: 12,
    note: 'Order tax refunded to customer', user_id: 'VAUTH1', order_id: 'o9',
  });
  batao('tax wali katauti bhi wapas', log.kamaiDo.length, 1);

  await katauti('w3', {
    transactionUser: 'vendor', isTopUp: true, amount: 70,
    note: 'Order ka paisa jama hua', user_id: 'VAUTH1',
  });
  batao('kamai jama hui thi — usse haath nahi lagta', log.kamaiDo.length, 0);

  await katauti('w4', {
    transactionUser: 'driver', isTopUp: false, amount: 200,
    note: 'Order amount refunded to customer', user_id: 'DRV1',
  });
  batao('driver ki entry — usse haath nahi lagta', log.kamaiDo.length, 0);

  await katauti('w5', {
    transactionUser: 'vendor', isTopUp: false, amount: 3198,
    note: 'Manual Payout (Wallet Zeroed)', user_id: 'VAUTH1',
  });
  batao('asli payout wali katauti — usse haath nahi lagta', log.kamaiDo.length, 0);

  await katauti('w6', {
    transactionUser: 'vendor', isTopUp: false, amount: 0,
    note: 'Order tax refunded to customer', user_id: 'VAUTH1',
  });
  batao('Rs 0 wali entry — kuch nahi karta', log.kamaiDo.length, 0);

  await katauti('w7', {
    transactionUser: 'vendor', isTopUp: false, amount: 50,
    note: 'Order amount refunded to customer',
  });
  batao('user_id hi nahi — chup-chaap ruk jaata hai', log.kamaiDo.length, 0);

  console.log('\n' + (sab ? '✅ SAB THEEK' : '❌ KUCH GALAT HAI — upar dekho') + '\n');
  process.exit(sab ? 0 : 1);
})();
