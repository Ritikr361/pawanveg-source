// Paise ke pehredaar (products/paymentGuard.js) ki jaanch — LIVE data par,
// par SIRF PADHTA hai. Kisi ka paisa nahi chhuta, koi parchi nahi banti.
//
//   node test-payment-guard.js
//
// Sabse zaroori jaanch: 26 Aug wala Sine Sine ka mamla. Us grahak ne online
// paisa diya, order nahi bana, phir wahi order COD se DOBARA diya. Agar hamara
// milaan us COD order ko "mil gaya" maan le, to paisa hamesha ke liye dab
// jayega. Isliye neeche uski alag jaanch hai.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const fs = require('fs');
const admin = require('firebase-admin');

// .env se Razorpay ki chaabi — pehredaar seedha Razorpay se poochta hai
const env = {};
fs.readFileSync('D:/Pawanveg Food With Claude/firebase/functions/.env', 'utf8')
  .split(/\r?\n/).forEach(l => { const m = l.match(/^([A-Z_]+)=(.*)$/); if (m) process.env[m[1]] = m[2].trim(); });

admin.initializeApp({
  credential: admin.credential.cert(
    require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-official-write.json')),
});

const guard = require('D:/Pawanveg Food With Claude/firebase/functions/products/paymentGuard')._jaanch;

let paas = 0, fail = 0;
function dekho(naam, mila, chahiye) {
  const theek = String(mila) === String(chahiye);
  if (theek) paas++; else fail++;
  console.log(`${theek ? '  ✅' : '  ❌'} ${naam}`);
  if (!theek) console.log(`       chahiye tha: ${chahiye}\n       mila       : ${mila}`);
}

const T = (s) => new Date(s).getTime();

(async () => {
  console.log('\n--- 1. orderMilaKya: jinka order sach mein bana tha ---\n');

  // 30 Aug 16:40, YPC BITES, ₹265 — iska razorpay order Firestore mein maujood hai
  dekho('₹265 (30 Aug) ka order milna chahiye',
    !!await guard.orderMilaKya('GpId6DW0aGMe2q1YKGJU2Rt8KXm2', 265, T('2026-08-30T16:40:00Z')),
    true);

  // 26 Aug 10:06, ₹405 card se
  dekho('₹405 (26 Aug) ka order milna chahiye',
    !!await guard.orderMilaKya('dKON62Kel4ML9x9R15Pp0IUWdCB2', 405, T('2026-08-26T10:06:00Z')),
    true);

  console.log('\n--- 2. orderMilaKya: jinka paisa SACH MEIN gum hua ---\n');

  // Ujjwal Panwar — 30 Aug 09:42, ₹345. Na order, na wallet.
  dekho('Ujjwal ka ₹345 — koi order NAHI milna chahiye',
    await guard.orderMilaKya('55vZgkFffuZgXZy26gS965i4LVE2', 345, T('2026-08-30T09:42:00Z')),
    null);

  // 🔴 Sabse zaroori — Sine Sine. 13:55 par online ₹345 kate, order nahi bana,
  // 14:28 par WAHI ₹345 ka order COD se dobara diya.
  dekho('Sine Sine ka ₹345 — COD wale order ko NAHI ginna chahiye',
    await guard.orderMilaKya('2tYQpj5f09T7EZCVFG7ejK4bZg02', 345, T('2026-08-26T13:55:00Z')),
    null);

  console.log('\n--- 3. topupMilaKya: wallet top-up ko gum nahi samajhna chahiye ---\n');

  // Ritik Rathod ka ₹100 top-up — wallet mein `topup_<paymentId>` maujood hai
  dekho('₹100 wala top-up pehchana jana chahiye',
    await guard.topupMilaKya('pay_TTYqifmDrrjBq2'), true);

  dekho('bina wajah ka payment id top-up nahi hona chahiye',
    await guard.topupMilaKya('pay_KUCHBHINAHIHAI'), false);

  console.log('\n--- 4. Razorpay se seedha poochna ---\n');

  const p = await guard.capturedPaymentDhoondo('order_TW3AwJ8HUhfmau');
  dekho('30 Aug wale razorpay order ka captured payment milna chahiye',
    p && p.id, 'pay_TW3BvlEkUVLtVF');
  dekho('uski rakam ₹265 honi chahiye', p && p.amount, 26500);

  console.log(`\n=== ${paas} paas, ${fail} fail ===\n`);
  process.exit(fail === 0 ? 0 : 1);
})().catch(e => { console.error('ERR', e); process.exit(1); });
