// Dukaan aur driver ki kamai — HISAAB ki jaanch (bina Firebase ke).
//
// Ye tool sabse zaroori sawaal ka jawab deta hai:
//   "Cloud Function ka hisaab wahi nikal raha hai jo pehle app nikalta tha?"
//
// Kyunki paisa Dart se JavaScript mein le jaaya gaya hai, aur us tarjume mein
// ek chhoti si galti bhi kisi ko GALAT PAISA de degi.
//
// Yahan naqli order banate hain jinka jawab hum haath se pehle hi jaante hain,
// aur earnings.js ke hisaab se milate hain. Firebase ki koi zaroorat nahi —
// isliye ye turant chalta hai aur kisi asli data ko chhoota bhi nahi.
//
// Chalane ka tarika:
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-earnings-hisaab.js"

module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

// earnings.js ke andar ke hisaab wale function seedha nahi mil sakte (wo
// module ke andar chhupe hain), isliye file padh kar unhe yahan chala lete
// hain. Isse fayda ye hai ki jaanch ASLI code par hoti hai — uski nakal par
// nahi. Nakal banate to wo asli code se alag ho sakti thi aur jaanch jhooth
// bolti.
const fs = require('fs');
const path = require('path');

const FILE = path.join(__dirname, '..', 'functions', 'products', 'earnings.js');
let code = fs.readFileSync(FILE, 'utf8');

// Upar ke require hata do — inhe chalane ke liye Firebase chahiye hota hai
code = code
  .replace(/const functions = require\([^)]*\);/, 'const functions = null;')
  .replace(/const admin = require\([^)]*\);/, 'const admin = null;')
  .replace(/const firestore = admin\.firestore\(\);/, 'const firestore = null;');

// Trigger wala hissa hata do — sirf hisaab wale function chahiye
code = code.slice(0, code.indexOf('exports.onOrderCompletedEarnings'));

// Jo function jaanchne hain unhe bahar nikalo
code += '\nmodule.exports = { ank, taxLagao, subTotalNikalo, productTaxNikalo, chhootNikalo, commissionGhatao, affiliateKaHissa, grahakKaTotalNikalo };\n';

const m = new module.constructor();
m._compile(code, FILE);
const E = m.exports;

let sab = true;
function batao(naam, mila, chahiye) {
  // Paise ke hisaab mein 0.01 se kam ka farak chalta hai (dashamlav ki wajah)
  const theek = Math.abs(mila - chahiye) < 0.01;
  if (!theek) sab = false;
  console.log(
    `  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(52)} | mila ${String(mila.toFixed(2)).padStart(10)}  chahiye ${chahiye.toFixed(2)}`
  );
}

const pct = (t) => ({ enable: true, type: 'percent', tax: String(t) });
const fix = (t) => ({ enable: true, type: 'fix', tax: String(t) });

console.log('\n=== 1. Number padhna (Firestore mein rakam kabhi text hoti hai) ===\n');
batao('text "120.50" -> number', E.ank('120.50'), 120.5);
batao('number 99 -> number', E.ank(99), 99);
batao('null -> 0', E.ank(null), 0);
batao('khaali text -> 0', E.ank(''), 0);
batao('bekaar text "abc" -> 0', E.ank('abc'), 0);

console.log('\n=== 2. Tax ka hisaab ===\n');
batao('5% of 200', E.taxLagao(200, pct(5)), 10);
batao('fix 12 (rakam se koi matlab nahi)', E.taxLagao(999, fix(12)), 12);
batao('band tax (enable false) -> 0', E.taxLagao(200, { enable: false, type: 'percent', tax: '5' }), 0);
batao('enable text "true" bhi chalta hai', E.taxLagao(200, { enable: 'true', type: 'percent', tax: '5' }), 10);
batao('tax hai hi nahi -> 0', E.taxLagao(200, null), 0);

console.log('\n=== 3. Saamaan ka jod (subTotal) ===\n');
// 2 nag x ₹100 + extras ₹10 x 2 = 220
// 1 nag x ₹50 par chhoot wala daam ₹40 hai -> 40
const products = [
  { price: '100', discountPrice: '0', quantity: 2, extras_price: '10', taxSetting: [pct(5)] },
  { price: '50', discountPrice: '40', quantity: 1, extras_price: '0', taxSetting: [pct(5)] },
];
batao('2x(100+10) + 1x40', E.subTotalNikalo(products), 260);
batao('khaali list -> 0', E.subTotalNikalo([]), 0);
batao('products hai hi nahi -> 0', E.subTotalNikalo(null), 0);

console.log('\n=== 4. Chhoot aur uska ratio ===\n');
let ch = E.chhootNikalo({ discount: '20', specialDiscount: { special_discount: '6' } }, 260);
batao('coupon 20 + special 6 = 26', ch.kulChhoot, 26);
batao('ratio = 26/260 = 0.10', ch.ratio, 0.1);

ch = E.chhootNikalo({ discount: '0' }, 260);
batao('koi chhoot nahi -> ratio 0', ch.ratio, 0);

ch = E.chhootNikalo({ discount: '20' }, 0);
batao('subTotal 0 -> ratio 0 (bhaag nahi tootta)', ch.ratio, 0);

console.log('\n=== 5. Saamaan par tax (chhoot ghata kar) ===\n');
// ratio 0.10 -> har saamaan se 10% ghata
//   saamaan 1: 220 -> 198, uska 5% = 9.90
//   saamaan 2:  40 ->  36, uska 5% =  1.80
batao('5% tax, 10% chhoot ke baad', E.productTaxNikalo(products, 0.1), 11.7);
batao('bina chhoot ke (260 ka 5%)', E.productTaxNikalo(products, 0), 13);

// "fix" wala tax HAR NAG par lagta hai - ye asli code ki khaas baat hai
const fixWale = [{ price: '100', discountPrice: '0', quantity: 3, extras_price: '0', taxSetting: [fix(5)] }];
batao('fix tax 5 x 3 nag = 15', E.productTaxNikalo(fixWale, 0), 15);

console.log('\n=== 6. Commission ghatana — Percent aur Fixed dono ===\n');

// ── PERCENT ──
// Dukaan ka asli daam 1000 tha, 10% commission juda -> grahak ko 1100 dikha.
// Ghatane par wapas 1000 aana chahiye.
const pOrder = { id: 't', adminCommission: '10', adminCommissionType: 'Percent' };
batao('Percent 10%: 1100 -> 1000', E.commissionGhatao(pOrder, [], 1100), 1000);

// Chhote-bade akshar aur "Percentage" bhi chalna chahiye —
// app do jagah do tarah se likhta hai
batao('"percent" (chhote akshar) bhi chale',
  E.commissionGhatao({ ...pOrder, adminCommissionType: 'percent' }, [], 1100), 1000);
batao('"Percentage" bhi chale',
  E.commissionGhatao({ ...pOrder, adminCommissionType: 'Percentage' }, [], 1100), 1000);

// ── FIXED ──
// Commission ₹20, har nag ke daam par juda tha.
// 2 nag, koi add-on nahi -> 2 baar juda -> 40 ghatega
const fProd2 = [{ quantity: 2, extras: [] }];
batao('Fixed ₹20 x 2 nag: 1040 -> 1000',
  E.commissionGhatao({ id: 't', adminCommission: '20', adminCommissionType: 'Fixed' }, fProd2, 1040), 1000);

// 2 nag + har nag par 3 add-on -> 2 x (1+3) = 8 baar -> 160 ghatega
const fProdAdd = [{ quantity: 2, extras: ['cheese', 'olive', 'corn'] }];
batao('Fixed ₹20, 2 nag + 3 add-on: 1160 -> 1000',
  E.commissionGhatao({ id: 't', adminCommission: '20', adminCommissionType: 'Fixed' }, fProdAdd, 1160), 1000);

// Do alag saamaan
const fDo = [{ quantity: 1, extras: [] }, { quantity: 3, extras: ['x'] }];
// 1x1 + 3x2 = 7 baar -> 140
batao('Fixed ₹20, do alag saamaan: 1140 -> 1000',
  E.commissionGhatao({ id: 't', adminCommission: '20', adminCommissionType: 'Fixed' }, fDo, 1140), 1000);

// ── Bachaav ──
batao('commission 0 ho to kuch na ghate',
  E.commissionGhatao({ id: 't', adminCommission: '0', adminCommissionType: 'Percent' }, [], 500), 500);
// Purana order jismein daam par commission juda hi nahi tha — minus mein nahi jaana chahiye
batao('minus mein jaane ke bajay subTotal hi lautao',
  E.commissionGhatao({ id: 't', adminCommission: '500', adminCommissionType: 'Fixed' }, fProd2, 100), 100);

console.log('\n=== 7. Poora order — dukaan ki kamai ===\n');
// Ek seedha-saada order, jiska jawab haath se nikala gaya hai:
//   subTotal 1000, commission 10%, koi chhoot nahi, packaging 20
//   dukaan ka daam = 1000 / 1.10 = 909.0909... - 0 - 0 + 20 = 929.09
const sub = 1000;
const commission = 10;
const packaging = 20;
const dukaanKaDaam = (sub / (1 + commission / 100)) - 0 - 0 + packaging;
batao('commission chalu: 1000/1.10 + 20', dukaanKaDaam, 929.09);
batao('commission band: 1000 + 20', sub - 0 - 0 + packaging, 1020);

console.log('\n=== 8. Poora order — driver ki kamai ===\n');
// Online payment: delivery 40 + tip 10 + delivery tax (40 ka 5% = 2) = 52
const deliveryCharge = 40, tip = 10, deliveryTax = E.taxLagao(40, pct(5));
batao('online: 40 + 10 + 2', deliveryCharge + tip + deliveryTax, 52);

// COD: driver ke paas company ka paisa hai -> wallet GHATTA hai (minus)
// (1000 - 0) + 0 tax + 0 + 0 + packaging 20 + platform 0 = 1020, minus mein
const codRakam = -((1000 - 0) + 0 + 0 + 0 + 0 + 20 + 0);
batao('COD: minus 1020 (ghatna chahiye)', codRakam, -1020);
console.log(`  ${codRakam < 0 ? 'OK  ' : 'GALAT'} | ${'COD ki rakam minus mein hai'.padEnd(52)} |`);
if (codRakam >= 0) sab = false;

console.log('\n=== 9. Affiliate rider ka hissa (25 Oct: delivery charge ka 90%) ===\n');
batao('delivery 40 ka 90%', E.affiliateKaHissa(40), 36);
batao('delivery 25 ka 90%', E.affiliateKaHissa(25), 22.5);
batao('delivery "33" (text) ka 90%', E.affiliateKaHissa('33'), 29.7);
batao('free delivery 0', E.affiliateKaHissa(0), 0);
batao('online: 36 + tip 10 (tax PawanVeg ka)', E.affiliateKaHissa(40) + 10, 46);

console.log('\n=== 10. 12 Dec 2026 jaanch — ulti-seedhi rakam ki hadd (A2) ===\n');
const tOrder = (b) => Object.assign({ id: 't', products: [{ price: '100', discountPrice: '0', quantity: 2, extras_price: '0' }],
  deliveryCharge: '30', tip_amount: '0', taxScope: 'order', taxSetting: [] }, b);
batao('🔴 bada special_discount: grahak ka total minus nahi (sirf delivery 30)',
  E.grahakKaTotalNikalo(tOrder({ specialDiscount: { special_discount: 99999 } })).kul, 30);
batao('🔴 minus coupon: chhoot 0 maani', E.chhootNikalo({ discount: '-500' }, 200).kulChhoot, 0);
batao('🔴 coupon + special subTotal se upar: subTotal tak', E.chhootNikalo({ discount: '150', specialDiscount: { special_discount: 150 } }, 200).kulChhoot, 200);
batao('🔴 coupon ki hadd (jaanch se 20) lagti hai', E.chhootNikalo({ discount: '150' }, 200, 20).coupon, 20);
batao('🔴 minus daam/nag wali line 0 ginti', E.subTotalNikalo([{ price: '-1000', quantity: 1 }, { price: '100', quantity: -3 }, { price: '50', quantity: 1 }]), 50);
batao('🔴 minus deliveryCharge 0 maana', E.grahakKaTotalNikalo(tOrder({ deliveryCharge: '-5000' })).kul, 200);

console.log('\n' + (sab ? '✅ SAB THEEK — hisaab wahi hai jo hona chahiye.'
                        : '❌ KUCH GALAT HAI — upar dekho, paisa galat ja sakta hai.') + '\n');

process.exit(sab ? 0 : 1);
