// ============================================================================
//  PRODUCT KA SHARE LINK — https://pawanveg-official.web.app/p/<productId>
//  (8 Oct 2026)
// ----------------------------------------------------------------------------
//  Grahak app se koi product share kare to ye link jaata hai.
//
//  - App laga hai  → Android App Links link ko seedha app mein bhej deta hai,
//    ye page khulta hi nahi (customer/lib/utils/product_link.dart).
//  - App nahi hai  → ye page: WhatsApp ke preview ke liye photo/naam/daam
//    (og: tags), aur Android par turant Play Store.
//  - Computer par → product aur "Download app" ka button.
//
//  Hosting ka rewrite `/p/**` → ye function (firebase.json). Sirf padhta hai,
//  likhta kuch nahi. Product na mile to bhi Play Store wala page aata hai.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();

const REGION = 'asia-south1';
const PACKAGE = 'com.pawanveg.user';
const HOST = 'pawanveg-official.web.app';

const esc = (s) => String(s == null ? '' : s)
  .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
  .replace(/"/g, '&quot;').replace(/'/g, '&#39;');

exports.productLink = functions.region(REGION).https.onRequest(async (req, res) => {
  const id = String(req.path || '').split('/').filter(Boolean)[1] || '';
  const safeId = /^[A-Za-z0-9_-]{1,64}$/.test(id) ? id : '';

  let naam = 'PawanVeg — Order Food';
  let dukaan = '';
  let photo = '';
  let daam = '';
  if (safeId) {
    try {
      const p = await firestore.collection('vendor_products').doc(safeId).get();
      if (p.exists) {
        const d = p.data();
        naam = d.name || naam;
        photo = d.photo || '';
        const dis = parseFloat(d.disPrice);
        daam = dis > 0 ? dis : d.price;
        if (d.vendorID) {
          const v = await firestore.collection('vendors').doc(String(d.vendorID)).get();
          if (v.exists) dukaan = v.data().title || '';
        }
      }
    } catch (e) {
      console.error('[productLink]', safeId, e.message);
    }
  }

  const referrer = encodeURIComponent(`product=${safeId}`);
  const play = `https://play.google.com/store/apps/details?id=${PACKAGE}&referrer=${referrer}`;
  // App laga ho par App Link verify na hua ho (kuch in-app browser) to bhi app
  // khule; na laga ho to Play Store.
  const intent = `intent://${HOST}/p/${safeId}#Intent;scheme=https;package=${PACKAGE};` +
    `S.browser_fallback_url=${encodeURIComponent(play)};end`;
  const desc = [dukaan && `${dukaan}`, daam && `₹${daam}`, 'PawanVeg app par order kijiye'].filter(Boolean).join(' · ');

  res.set('Cache-Control', 'public, max-age=300, s-maxage=600');
  res.status(200).send(`<!doctype html>
<html lang="en"><head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(naam)} — PawanVeg</title>
<meta property="og:type" content="product">
<meta property="og:site_name" content="PawanVeg">
<meta property="og:title" content="${esc(naam)}">
<meta property="og:description" content="${esc(desc)}">
${photo ? `<meta property="og:image" content="${esc(photo)}">` : ''}
<meta property="og:url" content="https://${HOST}/p/${esc(safeId)}">
<style>
body{margin:0;font-family:system-ui,sans-serif;background:#f4f6fa;color:#14213a;display:flex;min-height:100vh;align-items:center;justify-content:center}
.c{background:#fff;border-radius:18px;max-width:360px;width:calc(100% - 32px);padding:20px;text-align:center;box-shadow:0 6px 24px #0001}
img{width:100%;border-radius:12px;max-height:240px;object-fit:cover}
h1{font-size:20px;margin:14px 0 4px}p{margin:0 0 16px;color:#5a6578}
a.b{display:block;background:#123a6b;color:#fff;text-decoration:none;padding:14px;border-radius:12px;font-weight:700}
</style>
</head><body><div class="c">
${photo ? `<img src="${esc(photo)}" alt="">` : ''}
<h1>${esc(naam)}</h1><p>${esc(desc)}</p>
<a class="b" id="go" href="${esc(play)}">Open in PawanVeg app</a>
</div>
<script>
if (/Android/i.test(navigator.userAgent)) {
  document.getElementById('go').href = ${JSON.stringify(intent)};
  location.replace(${JSON.stringify(intent)});
}
</script>
</body></html>`);
});
