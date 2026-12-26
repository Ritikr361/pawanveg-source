// Purana bill bug (P2) ka pehra — grahak app ka SOURCE padh kar jaanch.
//
// CartController ko Flutter test mein chalana Firebase ke bina mumkin nahi
// (onInit hi Firestore bulata hai). Isliye yahan wahi teen baatein source se
// pakki ki jaati hain jin par 11 Oct 2026 ka sudhaar tika hai — koi inhe
// galti se hata de to ye tool laal ho jayega.
//
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-cart-bill-pehle.js"

const fs = require('fs');
const path = require('path');

const APP = path.join(__dirname, '..', '..', 'source', 'Foodie_V9.1_Source_Code', 'Apps', 'foodie-9.1', 'customer', 'lib');
const cart = fs.readFileSync(path.join(APP, 'controllers', 'cart_controller.dart'), 'utf8');
const screen = fs.readFileSync(path.join(APP, 'app', 'cart_screen', 'cart_screen.dart'), 'utf8');

let sab = true;
function dekho(naam, theek) {
  if (!theek) sab = false;
  console.log(`  ${theek ? 'OK  ' : 'FAIL'} | ${naam}`);
}

// Ek function ka badan nikalo (pehli '{' se uski jodi wali '}' tak)
function badan(src, shuru) {
  const i = src.indexOf(shuru);
  if (i < 0) return '';
  let j = src.indexOf('{', i), gehrai = 0;
  for (let k = j; k < src.length; k++) {
    if (src[k] === '{') gehrai++;
    else if (src[k] === '}' && --gehrai === 0) return src.slice(j, k + 1);
  }
  return '';
}

const pakki = badan(cart, 'Future<bool> dukaanPakkiKaro()');
const place = badan(cart, 'Future<void> placeOrder()');
const setO = badan(cart, 'Future<void> setOrder()');

console.log('\n=== dukaanPakkiKaro() ===\n');
dekho('function mila', pakki.length > 0);
dekho('sahi dukaan wale raaste par bhi `await calculatePrice()` (purana bill bug)',
  /==\s*cartKiDukaan\)\s*\{[\s\S]*?await calculatePrice\(\);[\s\S]*?return true;/.test(pakki));
dekho('dukaan dobara laane wale raaste par `await calculatePrice()`',
  (pakki.match(/await calculatePrice\(\);/g) || []).length >= 2);
dekho('bina await wala calculatePrice() yahan nahi', !/[^t] calculatePrice\(\);/.test(pakki.replace(/await calculatePrice\(\);/g, '')));

console.log('\n=== placeOrder() ===\n');
dekho('setOrder se PEHLE `await dukaanPakkiKaro()`',
  place.indexOf('await dukaanPakkiKaro()') >= 0 &&
  place.indexOf('await dukaanPakkiKaro()') < place.indexOf('setOrder()'));

console.log('\n=== setOrder() ===\n');
dekho('order par totalAmount controller ke taaza bill se', /orderModel\.totalAmount = totalAmount\.value;/.test(setO));

console.log('\n=== cart_screen "Pay Now" ===\n');
const payNow = screen.indexOf('await controller.dukaanPakkiKaro()');
const rzp = screen.indexOf('createOrderRazorPay(amount: double.parse(controller.totalAmount.value');
dekho('Pay Now par payment se PEHLE `await controller.dukaanPakkiKaro()`', payNow > 0 && rzp > payNow);

console.log(sab ? '\n✅ SAB THEEK\n' : '\n❌ KUCH TOOTA HAI\n');
process.exit(sab ? 0 : 1);
