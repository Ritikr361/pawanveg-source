// Order ka hisaab check karne ka tool.
// Firestore se sabse naye order nikaal kar unka poora joda dikhata hai.
//   node check-order-math.js [kitne]
// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const admin = require('firebase-admin');

const KEY = process.env.SA_KEY ||
  'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
admin.initializeApp({ credential: admin.credential.cert(require(KEY)) });

const N = parseInt(process.argv[2] || '2', 10);
const db = admin.firestore();
const r2 = n => Math.round((Number(n) + Number.EPSILON) * 100) / 100;

(async () => {
  const snap = await db.collection('restaurant_orders')
    .orderBy('createdAt', 'desc').limit(N).get();

  if (snap.empty) { console.log('Koi order nahi mila.'); process.exit(0); }

  for (const doc of snap.docs) {
    const o = doc.data();
    console.log('='.repeat(74));
    console.log('ORDER ', doc.id);
    console.log('  banaa       :', o.createdAt ? o.createdAt.toDate().toLocaleString('en-IN') : '-');
    console.log('  status      :', o.status);
    console.log('  payment     :', o.payment_method);
    console.log('  dukaan      :', o.vendor ? o.vendor.title : '-');
    console.log('  takeAway    :', o.takeAway);
    console.log('  POS order   :', o.isPosOrder);
    console.log('');

    // ---- items ----
    let itemTotal = 0;
    console.log('  ITEMS');
    (o.products || []).forEach(p => {
      const qty   = Number(p.quantity || 0);
      const price = Number(p.price || 0);
      const disc  = Number(p.discountPrice || 0);
      // app jaisa: discountPrice 0 se bada ho to wahi lagta hai
      const use   = (disc > 0 && disc < price) ? disc : price;
      const extra = Number(p.extras_price || p.extrasPrice || 0);
      const line  = (use + extra) * qty;
      itemTotal += line;
      console.log(`    ${String(p.name || '?').padEnd(30)} ${String(qty).padStart(2)} x ${String(use).padStart(7)}` +
                  (extra ? ` (+${extra} extra)` : '') + ` = ${r2(line)}`);
    });
    console.log('  ' + '-'.repeat(50));
    console.log('  item total          :', r2(itemTotal));

    // ---- discount ----
    const discount = Number(o.discount || 0);
    const sd = o.specialDiscount || {};
    const spDisc = Number(sd.special_discount || 0);
    if (discount) console.log('  coupon discount     : -', r2(discount), o.couponCode ? `(${o.couponCode})` : '');
    if (spDisc)   console.log('  special discount    : -', r2(spDisc));

    const afterDisc = itemTotal - discount - spDisc;
    console.log('  discount ke baad    :', r2(afterDisc));

    // ---- tax ----
    const taxOn = afterDisc;
    let taxTotal = 0;
    const showTax = (list, label) => {
      (list || []).forEach(t => {
        const amt = t.type === 'fix' ? Number(t.tax || 0) : (taxOn * Number(t.tax || 0)) / 100;
        taxTotal += amt;
        console.log(`  ${label} ${t.title}`.padEnd(24) + ':', r2(amt),
          t.type === 'fix' ? '(fix)' : `(${t.tax}%)`);
      });
    };
    showTax(o.taxSetting, 'order tax');

    // ---- charges ----
    const delivery  = Number(o.deliveryCharge || 0);
    const tip       = Number(o.tip_amount || 0);
    const platform  = Number(o.platformFee || 0);
    const packaging = Number((o.vendor && (o.vendor.packagingCharge ?? o.vendor.packaging_charge)) || 0);

    // Delivery / packaging / platform ke apne tax alag se lagte hain,
    // aur woh apne-apne charge par lagte hain (item total par nahi).
    const taxOnBase = (list, base, label) => {
      (list || []).forEach(t => {
        const amt = t.type === 'fix' ? Number(t.tax || 0) : (base * Number(t.tax || 0)) / 100;
        taxTotal += amt;
        console.log(`  ${label} ${t.title}`.padEnd(24) + ':', r2(amt),
          t.type === 'fix' ? '(fix)' : `(${t.tax}% of ${r2(base)})`);
      });
    };
    if (!o.takeAway) taxOnBase(o.driverDeliveryTax, delivery, 'delivery tax');
    if (packaging > 0) taxOnBase(o.packagingTax, packaging, 'packaging tax');
    if (platform > 0)  taxOnBase(o.platformTax, platform, 'platform tax');

    if (packaging) console.log('  packaging charge    :', r2(packaging));
    if (delivery)  console.log('  delivery charge     :', r2(delivery));
    if (tip)       console.log('  tip                 :', r2(tip));
    if (platform)  console.log('  platform fee        :', r2(platform));
    if (taxTotal)  console.log('  kul tax             :', r2(taxTotal));
    console.log('  isFreeDelivery      :', o.isFreeDelivery);

    const grand = afterDisc + taxTotal + delivery + tip + platform + packaging;
    console.log('  ' + '='.repeat(50));
    console.log('  >>> KUL BANTA HAI   :', r2(grand));

    // Order par jama hua total (naya feature) — ise dobara jodna nahi padta
    if (o.totalAmount != null) {
      console.log('  >>> ORDER PAR SAVED  :', r2(o.totalAmount),
        `(subTotal=${r2(o.subTotal ?? 0)}, tax=${r2(o.totalTax ?? 0)})`);
      const diff = r2(Math.abs(Number(o.totalAmount) - grand));
      console.log('  >>> milta hai?       :',
        diff < 0.02 ? 'HAAN, bilkul sahi' : `NAHI — ${diff} ka fark`);
    } else {
      console.log('  >>> ORDER PAR SAVED  : KUCH NAHI (purane app se aaya order)');
    }

    // ---- admin commission ----
    console.log('  adminCommission     :', o.adminCommission, o.adminCommissionType);
    console.log('');
  }
  process.exit(0);
})().catch(e => { console.error('Error:', e.message); process.exit(1); });
