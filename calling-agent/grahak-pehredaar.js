// Grahak pehredaar (14 Dec 2026, Sachin): grahak app mein aaya, kahin atka, bina order kiye chala gaya
// -> 5 min baad bot use call kare: "kya dikkat aayi?" -> dikkat note -> phone par hi order le le.
//
// Data: Firestore live_sessions/{installId} (grahak app ka live watcher): phone, uid, screen, cartCount/Total/Vendor,
//       online, lastSeen, events [{at, t: app_open|app_band|screen|toast|otp_maanga, x}]
//
// Niyam (Sachin ke saath tay):
//  - Grahak ne app BAND kiya, GP_DERI_MIN (5) min tak wapas nahi aaya, order nahi kiya -> call
//  - Login/OTP par GP_DERI_MIN min se atka (app khula) -> call (number ho to)
//  - Sirf "atke" grahak: cart bhara / error toast / Login-OTP-Location-Cart-Checkout screen par chhoda (GP_SAB=1 = sab)
//  - Ek number ko din mein ek hi call, sirf 10:00–21:00 IST, "call mat karo" bola to kabhi nahi (grahak-dnd.json)
//  - GP_ASLI=1 nahi to call hamesha GP_CALL_TO (test number) par jaati hai — baat grahak ki jaankari se hoti hai
// Chalu: .env GP_WATCH=1
const fs = require('fs');
const path = require('path');

const YAAD = path.join(__dirname, 'grahak-yaad.json');   // { din, called: {phone10: kab}, ginti }
const DND = path.join(__dirname, 'grahak-dnd.json');     // { phone10: kab }
const LOG = path.join(__dirname, 'grahak-pehredaar.jsonl');
const padho = (f, d) => { try { return JSON.parse(fs.readFileSync(f, 'utf8')); } catch { return d; } };
const das = (p) => String(p || '').replace(/\D/g, '').slice(-10);
const istGhanta = () => Number(new Date().toLocaleString('en-US', { timeZone: 'Asia/Kolkata', hour: 'numeric', hour12: false })) % 24;
const istDin = () => new Date().toLocaleDateString('en-CA', { timeZone: 'Asia/Kolkata' });

const ATKA_SCREEN = /Login|Otp|OTP|Phone|LocationPermission|CartScreen|OrderPlacing|Checkout|Payment/i;
const NAQLI_TOAST = /double press|press again|to exit|copied|added to cart|removed from cart|saved|success/i;
const ORDER_WALI_SCREEN = /OrderDetails|LiveTracking|RateProduct/i; // ye screen = order pehle se chal raha

const SCREEN_HINDI = (s) => {
  s = String(s || '');
  if (/Login|Phone/i.test(s)) return 'login / phone number screen';
  if (/Otp|OTP/i.test(s)) return 'OTP screen';
  if (/LocationPermission/i.test(s)) return 'location permission screen';
  if (/CartScreen/i.test(s)) return 'cart screen';
  if (/OrderPlacing|Checkout|Payment/i.test(s)) return 'order placing / payment screen';
  if (/RestaurantDetails/i.test(s)) return 'a restaurant menu';
  if (/Search/i.test(s)) return 'search';
  if (/DashBoard|Home/i.test(s)) return 'home screen';
  return s || 'unknown screen';
};

module.exports = function ({ ENV, db, admin, callLagao, line = () => 0, vendorNaam = async () => null }) {
  const L = (...a) => console.log('[grahak-pehredaar]', ...a);
  const ON = ENV.GP_WATCH === '1';
  const ASLI = ENV.GP_ASLI === '1';
  const CALL_TO = ENV.GP_CALL_TO || ENV.FS_CALL_TO || '+919000000002';
  const DERI_MIN = Number(ENV.GP_DERI_MIN || 5);
  const MAX_ROZ = Number(ENV.GP_MAX_ROZ || (ASLI ? 30 : 10));
  const SAB = ENV.GP_SAB === '1';
  const SUBAH = Number(ENV.GP_SUBAH || 10), RAAT = Number(ENV.GP_RAAT || 21);
  const BAHUT_PURANA_MIN = 45; // isse pehle chhoda grahak = chhodo (yaad nahi rahega)

  let yaad = padho(YAAD, { din: '', called: {}, ginti: 0 });
  const dnd = padho(DND, {});
  const dekhe = new Map(); // sessionKey -> { haal, ... } (panel ke liye)
  const bachao = () => fs.writeFileSync(YAAD, JSON.stringify(yaad));
  const likho = (row) => fs.appendFileSync(LOG, JSON.stringify({ kab: new Date().toISOString(), ...row }) + '\n');

  function aajKa() { const d = istDin(); if (yaad.din !== d) { yaad = { din: d, called: {}, ginti: 0 }; bachao(); } }

  // Is visit (aakhri app_open se) mein kya hua
  function visit(s) {
    const ev = Array.isArray(s.events) ? s.events : [];
    let i = ev.length - 1; while (i >= 0 && ev[i].t !== 'app_open') i--;
    const v = ev.slice(Math.max(0, i));
    const shuru = i >= 0 ? ev[i].at : (s.startedAt?.toMillis?.() || 0);
    // "Double press to exit" jaise aam sandesh error nahi hain
    const toast = v.filter((e) => e.t === 'toast').map((e) => String(e.x || '').slice(0, 80)).filter((x) => x && !NAQLI_TOAST.test(x));
    const screens = v.filter((e) => e.t === 'screen').map((e) => e.x);
    const otp = v.some((e) => e.t === 'otp_maanga');
    const bandHua = v.length && v[v.length - 1].t === 'app_band';
    return { shuru, toast, screens, otp, bandHua };
  }

  async function orderHua(uid, sinceMs) {
    if (!uid) return false;
    const q = await db.collection('restaurant_orders').where('createdAt', '>=', admin.firestore.Timestamp.fromMillis(sinceMs - 60000)).get();
    return q.docs.some((d) => d.get('authorID') === uid);
  }

  async function jaancho() {
    if (!ON) return;
    aajKa();
    const h = istGhanta();
    const samay = h >= SUBAH && h < RAAT;
    const now = Date.now();
    const q = await db.collection('live_sessions').where('lastSeen', '>=', admin.firestore.Timestamp.fromMillis(now - BAHUT_PURANA_MIN * 60000)).get();
    for (const d of q.docs) {
      const s = d.data();
      const phone = das(s.phone);
      const lastSeen = s.lastSeen?.toMillis?.() || 0;
      const v = visit(s);
      const k = d.id + ':' + v.shuru;
      const purana = dekhe.get(k);
      if (purana && ['call_gayi', 'call_khatam', 'chhoda'].includes(purana.haal)) continue;

      const loginAtka = s.online !== false && ATKA_SCREEN.test(s.screen || '') && /Login|Otp|OTP|Phone/i.test(s.screen || '') && now - (s.screenAt?.toMillis?.() || now) >= DERI_MIN * 60000;
      const chhoda = (s.online === false || v.bandHua) && now - lastSeen >= DERI_MIN * 60000;
      if (!chhoda && !loginAtka) { if (purana || s.online !== false) dekhe.set(k, { ...(purana || {}), haal: 'app mein hai', phone: phone ? '…' + phone.slice(-4) : '', screen: s.screen }); continue; }

      const kaaran = [];
      if (Number(s.cartCount) > 0) kaaran.push(`cart had ${s.cartCount} item(s) worth ₹${s.cartTotal || 0}`);
      if (v.toast.length) kaaran.push(`saw error message(s): "${v.toast.slice(-2).join('" / "')}"`);
      if (ATKA_SCREEN.test(s.screen || '')) kaaran.push(`left on the ${SCREEN_HINDI(s.screen)}`);
      if (v.otp && /Login|Otp|OTP|Phone/i.test(s.screen || '')) kaaran.push('asked for OTP but did not finish login');
      const row = { haal: '', phone: phone ? '…' + phone.slice(-4) : '', screen: s.screen, kaaran: kaaran.join('; '), chhodaMin: Math.round((now - lastSeen) / 60000) };

      const chhodo = (w) => { dekhe.set(k, { ...row, haal: 'chhoda', wajah: w }); };
      if (!kaaran.length && !SAB) { chhodo('not stuck (just browsing)'); continue; }
      if (ORDER_WALI_SCREEN.test(s.screen || '') || v.screens.some((x) => ORDER_WALI_SCREEN.test(x))) { chhodo('was checking an existing order'); continue; }
      if (phone.length !== 10) { chhodo('no phone number (not logged in)'); continue; }
      if (dnd[phone]) { chhodo('customer asked not to be called'); continue; }
      if (yaad.called[phone]) { chhodo('already called today'); continue; }
      if (await orderHua(s.uid, v.shuru)) { chhodo('placed an order'); continue; }
      if (!samay) { dekhe.set(k, { ...row, haal: `waiting for ${SUBAH}:00–${RAAT}:00` }); continue; }
      if (yaad.ginti >= MAX_ROZ) { dekhe.set(k, { ...row, haal: `daily limit ${MAX_ROZ} reached` }); continue; }
      if (line() >= 2) { dekhe.set(k, { ...row, haal: 'line busy — next check' }); continue; }

      // Call!
      yaad.called[phone] = new Date().toISOString(); yaad.ginti++; bachao();
      const to = ASLI ? '+91' + phone : CALL_TO;
      const dukaan = s.cartVendor ? await vendorNaam(s.cartVendor).catch(() => null) : null;
      const info = {
        phone, to, kaaran: kaaran.join('; ') || 'opened the app and left without ordering',
        chhodaMin: row.chhodaMin, screen: SCREEN_HINDI(s.screen), cartVendor: s.cartVendor || null, cartDukaan: dukaan,
        cartCount: Number(s.cartCount) || 0, cartTotal: Number(s.cartTotal) || 0, toast: v.toast.slice(-2),
      };
      dekhe.set(k, { ...row, haal: 'call_gayi', to: ASLI ? 'customer' : 'test ' + CALL_TO });
      L(`call -> ${ASLI ? 'GRAHAK' : 'test'} ${to} | grahak …${phone.slice(-4)} | ${info.kaaran}`);
      likho({ t: 'call', phone: '…' + phone.slice(-4), to: ASLI ? 'customer' : CALL_TO, kaaran: info.kaaran, screen: s.screen });
      callLagao(to, info, (n) => {
        const r = dekhe.get(k) || row;
        dekhe.set(k, { ...r, haal: 'call_khatam', natija: n.uthiNahi ? 'not picked up' : (n.dikkat || 'talked') });
        if (n.bandKaro) { dnd[phone] = new Date().toISOString(); fs.writeFileSync(DND, JSON.stringify(dnd)); L(`…${phone.slice(-4)} ne kaha call mat karo — DND`); }
        likho({ t: 'natija', phone: '…' + phone.slice(-4), uthiNahi: n.uthiNahi || null, sec: n.sec, dikkat: n.dikkat || null, order: n.order || null, bandKaro: !!n.bandKaro });
      }).catch((e) => { L('call fail', e.message); dekhe.set(k, { ...row, haal: 'call_khatam', natija: 'call failed: ' + e.message }); });
    }
    // purane hatao
    for (const [k, v] of dekhe) if (v.t && Date.now() - v.t > 6 * 3600e3) dekhe.delete(k);
    for (const [k, v] of dekhe) if (!v.t) v.t = Date.now();
  }

  if (ON) {
    L(`chalu: app chhodne ke ${DERI_MIN} min baad call -> ${ASLI ? 'GRAHAK KA NUMBER' : 'test ' + CALL_TO} | ${SAB ? 'sab' : 'sirf atke'} grahak | din ki hadd ${MAX_ROZ} | ${SUBAH}:00–${RAAT}:00`);
    let chal = false;
    setInterval(async () => { if (chal) return; chal = true; try { await jaancho(); } catch (e) { L('jaanch galti', e.message); } finally { chal = false; } }, 60000).unref();
  } else L('band (GP_WATCH=1 nahi)');

  function haal() {
    aajKa();
    return {
      on: ON, asli: ASLI, callTo: ASLI ? 'customer number' : CALL_TO, deriMin: DERI_MIN, hadd: MAX_ROZ, aaj: yaad.ginti, samay: `${SUBAH}:00–${RAAT}:00`, sab: SAB,
      dnd: Object.keys(dnd).length,
      grahak: [...dekhe.values()].filter((v) => v.haal !== 'app mein hai').sort((a, b) => (b.t || 0) - (a.t || 0)).slice(0, 40),
    };
  }
  return { haal, jaancho };
};
