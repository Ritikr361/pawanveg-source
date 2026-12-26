// ---------------------------------------------------------------------------
//  Asli Firestore (pawanveg-official) ke order -> bot ki call.
//
//  🔴 FS_LIKHO=1 ho tabhi order par likhti hai (12 Dec raat Sachin ke kehne par):
//     call ka accept/reject order par — app jaisa hi, transaction mein, sirf
//     'Order Placed' par. Saath mein dukaan_actions/{orderId} aur call-faisle.jsonl.
//     force=1 wali haath ki test call order KABHI nahi badalti.
//
//  🔴 Call kabhi dukaan ko nahi jaati — hamesha FS_CALL_TO (test number) par.
//     Vobiz trial number hai, aur bot abhi test mein hai. Dukaan ka asli number
//     sirf log mein likha jaata hai.
//
//  Do raaste:
//   1. Haath se:  GET /api/order-call?id=<orderId>   (force=1 -> status na dekho)
//   2. Pehredaar: .env FS_WATCH=1 -> naya "Order Placed" aaye aur FS_DERI_MIN
//      tak dukaan app se accept/reject na kare, tabhi call. Default BAND.
// ---------------------------------------------------------------------------
const fs = require('fs');
const path = require('path');
const admin = require((process.env.FN_DIR || 'D:/Pawanveg Food With Claude/firebase/functions/') + 'node_modules/firebase-admin');

module.exports = function ({ ENV, callLagao, koiCallChalu = () => false, onItemKhatam = null }) {
  const app = admin.initializeApp({
    credential: admin.credential.cert(require(ENV.FS_SA || process.env.SA_FILE || 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-official-write.json')),
  }, 'calling-agent');
  const db = app.firestore();

  const CALL_TO = ENV.FS_CALL_TO || '+919000000001';
  // 14 Dec (Sachin): FS_ASLI=1 -> call dukaan ke apne number (vendor.phonenumber) par; number na ho/galat ho to CALL_TO par
  const ASLI = ENV.FS_ASLI === '1';
  const dukaanNumber = (o) => {
    let d = String(o?.vendor?.phonenumber || '').replace(/\D/g, '');
    if (d.length === 12 && d.startsWith('91')) d = d.slice(2);
    if (d.length === 11 && d.startsWith('0')) d = d.slice(1);
    return /^[6-9]\d{9}$/.test(d) ? '+91' + d : null;
  };
  const DERI_MIN = Number(ENV.FS_DERI_MIN || 2);
  const MAX_ROZ = Number(ENV.FS_MAX_CALL_ROZ || 10);       // ek din mein isse zyada call nahi
  const PURANA_MIN = 15;                                    // isse purana order chhedo mat
  const VENDORS = (ENV.FS_VENDORS || '').split(',').map(s => s.trim()).filter(Boolean); // khaali = sab
  const FAISLE = path.join(__dirname, 'call-faisle.jsonl');

  const dekhe = new Map();   // orderId -> { haal, ... }
  let roz = { din: '', ginti: 0 };
  const L = (...a) => console.log('[firestore]', ...a);

  // Firestore order -> bot ka order (sirf wahi jo call mein bolna hai)
  function botKaOrder(id, o) {
    return {
      id: id.slice(0, 8),
      vendorID: o.vendorID,
      dukaan: o.vendor?.title || 'दुकान',
      grahak: (o.author?.firstName || 'ग्राहक').split(' ')[0],
      pata: o.address?.locality || o.address?.address || 'झाबुआ',
      // Grahak ka chuna hua vikalp (Butter / Plain, Khatti Mitthi dal, Half / Full) + add-on — dukaan ko batana zaroori
      items: (o.products || []).map(p => ({
        naam: p.name, ginti: Number(p.quantity) || 1, daam: Number(p.discountPrice) > 0 ? Number(p.discountPrice) : Number(p.price) || 0,
        vikalp: Object.values(p.variant_info?.variant_options || {}).map(v => String(v).replace(/\s+/g, ' ').trim()).filter(Boolean).join(', '),
        saath: (Array.isArray(p.extras) ? p.extras : []).map(e => String(e).trim()).filter(Boolean),
      })),
      note: String(o.notes || '').trim().slice(0, 200),
      kul: Number(o.totalAmount) || 0,
      payment: o.payment_method === 'cod' ? 'Cash on Delivery' : 'Online paid',
    };
  }

  // Call ki rok: jahan bot ka call bekaar ya galat hoga
  function rok(o) {
    if (o.status !== 'Order Placed') return 'status ' + o.status;
    if (o.scheduleTime) return 'schedule wala order';
    if (o.takeAway) return 'takeaway';
    if (o.isPosOrder) return 'POS order';
    if (!(o.products || []).length) return 'item khaali';
    if (VENDORS.length && !VENDORS.includes(o.vendorID)) return 'dukaan list mein nahi';
    return null;
  }

  // ---------------------------------------------------------------------------
  //  Order par faisla (FS_LIKHO=1). Dukaan app jo likhta hai, HOO-BA-HOO wahi:
  //   accept -> { status: 'Order Accepted', estimatedTimeToPrepare: 'HH:MM', estimatedTimeSetAt }
  //   reject -> { status: 'Order Rejected' } (+ cashback_redeem ki row hatao, app jaisa)
  //  Sirf transaction mein, sirf jab status abhi bhi 'Order Placed' ho — dukaan ne
  //  beech mein app se kar diya ho to bot kuch nahi badalta.
  //  Refund, notification, dispatch: maujooda Cloud Function khud karte hain.
  //  item_khatam / callback / jawab nahi -> order ko haath nahi lagate.
  // ---------------------------------------------------------------------------
  const LIKHO = ENV.FS_LIKHO === '1';
  const LIKHO_FORCE = false; // force=1 wali test call kabhi order nahi badalti
  const hhmm = m => `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
  async function orderParFaisla(id, f, callTo) {
    const action = f?.faisla === 'accept' ? 'accept' : f?.faisla === 'reject' ? 'reject' : null;
    if (!action) return 'order nahi badla (' + (f?.faisla || 'jawab nahi') + ')';
    if (!LIKHO) return 'FS_LIKHO band — order nahi badla';
    // 14 Dec (Sachin): har order par 35 minute pakka — dukaan kuch bhi time bole (FIX_MINUTE=0 se purana tareeka)
    const FIX = Number(ENV.FIX_MINUTE ?? 35);
    let minute = FIX > 0 ? FIX : Number(f.minute);
    if (!(minute >= 5 && minute <= 90)) minute = 20;
    const ref = db.collection('restaurant_orders').doc(id);
    const natija = await db.runTransaction(async tx => {
      const o = (await tx.get(ref)).data();
      if (!o) return 'order nahi mila';
      if (o.status !== 'Order Placed') return 'pehle se ' + o.status + ' — kuch nahi badla';
      if (action === 'reject') { tx.update(ref, { status: 'Order Rejected' }); return 'Order Rejected likha'; }
      // Subscription: app wala hi niyam (abhi live par dono switch band hain)
      const [rs, ac, vs] = await Promise.all([
        tx.get(db.collection('settings').doc('restaurant')), tx.get(db.collection('settings').doc('AdminCommission')),
        tx.get(db.collection('vendors').doc(o.vendorID)),
      ]);
      const v = vs.data() || {};
      let subUpdate = null;
      if ((rs.data()?.subscription_model === true || ac.data()?.isEnabled === true) && v.subscriptionPlan) {
        const n = v.subscriptionTotalOrders;
        if (n == null || n === '0') return 'subscription ke order khatam — accept nahi kiya';
        if (n !== '-1') subUpdate = String(parseInt(n, 10) - 1); // String hi, increment nahi
      }
      tx.update(ref, { status: 'Order Accepted', estimatedTimeToPrepare: hhmm(minute), estimatedTimeSetAt: admin.firestore.Timestamp.now() });
      if (subUpdate !== null) tx.update(vs.ref, { subscriptionTotalOrders: subUpdate });
      return `Order Accepted likha (${hhmm(minute)})`;
    });
    if (natija === 'Order Rejected likha') {
      const o = (await ref.get()).data();
      if (o?.cashback?.id) {
        const q = await db.collection('cashback_redeem').where('orderId', '==', id).where('cashbackId', '==', o.cashback.id).get();
        for (const d of q.docs) await d.ref.delete();
      }
    }
    // Kisne, kis raaste se, kyun — order par nahi, alag collection mein
    await db.collection('dukaan_actions').doc(id).set({
      channel: 'call', action, minute: action === 'accept' ? minute : null, wajah: f.wajah || null,
      callTo, natija, at: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
    return natija;
  }

  function faislaLikho(row) {
    fs.appendFileSync(FAISLE, JSON.stringify(row) + '\n');
  }

  async function orderParCall(id, { force = false, to = null } = {}) {
    let CALL_TO_ISS = to || CALL_TO; // force/test call: diya hua ya test number
    if (!id) throw new Error('id chahiye');
    const snap = await db.collection('restaurant_orders').doc(id).get();
    if (!snap.exists) throw new Error('order nahi mila: ' + id);
    const o = snap.data();
    const r = rok(o);
    if (r && !force) return { call: false, wajah: r };

    const aaj = new Date().toISOString().slice(0, 10);
    if (roz.din !== aaj) roz = { din: aaj, ginti: 0 };
    if (roz.ginti >= MAX_ROZ) return { call: false, wajah: `aaj ki hadd ${MAX_ROZ} call poori` };
    roz.ginti++;

    if (ASLI && !force && !to) CALL_TO_ISS = dukaanNumber(o) || CALL_TO;
    const order = botKaOrder(id, o);
    order.asliDukaan = CALL_TO_ISS !== CALL_TO && !force; // server.js isi se TEST_NUMBER rok chhodta hai
    const shuru = Date.now();
    L(`call: ${o.vendor?.title} (${id}) -> ${order.asliDukaan ? 'DUKAAN' : 'test'} number ${CALL_TO_ISS} | dukaan ka number ${o.vendor?.phonenumber || '-'}`);
    const d = dekhe.get(id) || {}; d.haal = 'call_gayi'; dekhe.set(id, d);
    let likha = false, poora;
    const done = new Promise(r => { poora = r; });
    const khatam = async (nateeja) => {
      if (likha) return; likha = true;
      d.haal = 'call_khatam'; d.faisla = nateeja.faisla;
      let order_par = 'order nahi badla';
      try { order_par = (force && !LIKHO_FORCE) ? 'force test — order nahi badla' : await orderParFaisla(id, nateeja.faisla, CALL_TO_ISS); }
      catch (e) { order_par = 'LIKHNA FAIL: ' + e.message; }
      d.orderPar = order_par;
      // Raasta 1 (14 Dec): dukaan ne kaha item khatam -> bot-sudhar item band (agli subah wapas). Test/force call par nahi.
      let itemBand = [];
      if (!force && LIKHO && onItemKhatam && nateeja.khatamItems?.length) {
        try { itemBand = await onItemKhatam({ vendorID: o.vendorID, dukaan: o.vendor?.title, orderId: id, products: o.products || [], naam: nateeja.khatamItems, callKey: nateeja.key }); }
        catch (e) { L('item band galti', e.message); }
      }
      faislaLikho({ itemBand: itemBand.length ? itemBand : undefined, khatamItems: nateeja.khatamItems?.length ? nateeja.khatamItems : undefined,
        kab: new Date().toISOString(), orderId: id, dukaan: o.vendor?.title, vendorID: o.vendorID,
        callTo: CALL_TO_ISS, faisla: nateeja.faisla?.faisla || 'jawab_nahi', minute: nateeja.faisla?.minute ?? null,
        wajah: nateeja.faisla?.wajah ?? null, sec: nateeja.sec, appSeHaal: o.status, orderPar: order_par,
      });
      L(`nateeja ${id}: ${nateeja.faisla?.faisla || 'jawab nahi'} ${nateeja.faisla?.minute ? nateeja.faisla.minute + ' min' : ''} -> ${order_par}`);
      poora();
    };
    // Phone na uthe to WebSocket judta hi nahi — 3 min baad "jawab_nahi" likh do
    setTimeout(() => khatam({ faisla: null, sec: 0 }), 3 * 60000).unref();
    let res;
    try { res = await callLagao(CALL_TO_ISS, order, khatam); }
    catch (e) { likha = true; poora(); throw e; }
    return { call: true, order, to: CALL_TO_ISS, ...res, lagaMs: Date.now() - shuru, done };
  }

  // ---- Pehredaar (FS_WATCH=1) ----
  // 12 Dec raat (Sachin: "bahut order ek saath aaye to chhoot jaayenge"):
  //  - Har PHONE NUMBER ki apni line — ek phone ek baar mein ek hi call utha sakta hai, par alag dukaan ko ek saath call
  //  - Kul ek saath call: MAX_SAATH (Vobiz trial = 3 concurrent; kharide plan par badhao) — grahak ki inbound call bhi gini jaati hai
  //  - Phone na uthe to RETRY_SEC baad dobara (kul RETRY_MAX koshish); orderParCall har baar status dobara jaanchta hai
  //    (beech mein dukaan ne app se le liya to call nahi lagti)
  const RETRY_MAX = Number(ENV.FS_RETRY || 3), RETRY_SEC = Number(ENV.FS_RETRY_SEC || 45);
  const MAX_SAATH = Number(ENV.VOBIZ_MAX_SAATH || 3);
  const ruko = ms => new Promise(r => setTimeout(r, ms));
  const LINES = new Map(); // number -> us number ki aakhri call ka promise
  let bahar = 0;           // humari lagayi call jo abhi baj rahi / chal rahi
  // Abhi har call test number par jaati hai (orderParCall -> CALL_TO). Asli dukaan number par jaane lage to yahan o.vendor.phonenumber
  const kisNumberPar = (id) => (ASLI && dekhe.get(id)?.num) || CALL_TO;
  function lineMeinDalo(id, koshish) {
    const num = kisNumberPar(id);
    const pichhli = LINES.get(num) || Promise.resolve();
    const yeh = pichhli.then(async () => {
      try {
        for (let i = 0; i < 300 && bahar + koiCallChalu() >= MAX_SAATH; i++) { if (i === 0) L(`${id}: ${MAX_SAATH} call pehle se chal rahi — jagah ka intezaar`); await ruko(1000); }
        bahar++;
        let r;
        try {
          r = await orderParCall(id);
          if (!r.call) { (dekhe.get(id) || {}).haal = 'call_nahi: ' + r.wajah; L(`${id}: call nahi — ${r.wajah}`); return; }
          await r.done;
        } finally { bahar = Math.max(0, bahar - 1); }
        const d = dekhe.get(id) || {};
        if (!d.faisla && koshish < RETRY_MAX) { L(`${id}: jawab nahi (koshish ${koshish}/${RETRY_MAX}) — ${RETRY_SEC}s baad dobara`); d.haal = 'dobara_lagegi'; setTimeout(() => lineMeinDalo(id, koshish + 1), RETRY_SEC * 1000); }
        else if (!d.faisla) L(`🔴 ${id}: ${RETRY_MAX} koshish, jawab nahi — order app par hi chhoda`);
      } catch (e) { L(`${id}: call fail — ${e.message}`); (dekhe.get(id) || {}).haal = 'fail: ' + e.message; }
    });
    LINES.set(num, yeh);
  }
  if (ENV.FS_WATCH === '1') {
    L(`pehredaar chalu: naya order ${DERI_MIN} min tak app se na le to ${ASLI ? 'DUKAAN KE NUMBER' : CALL_TO} par call (din ki hadd ${MAX_ROZ}) | order par likhna: ${LIKHO ? 'CHALU' : 'BAND'}`);
    db.collection('restaurant_orders').where('status', '==', 'Order Placed').onSnapshot(qs => {
      for (const ch of qs.docChanges()) {
        if (ch.type !== 'added' || dekhe.has(ch.doc.id)) continue;
        const o = ch.doc.data();
        const bana = o.createdAt?.toDate?.()?.getTime() || 0;
        // createdAt grahak ke phone ki ghadi se aata hai — bahut purane (mare hue) order chhodo
        if (Date.now() - bana > PURANA_MIN * 60000) { dekhe.set(ch.doc.id, { haal: 'purana' }); continue; }
        const intezaar = Math.max(0, bana + DERI_MIN * 60000 - Date.now());
        dekhe.set(ch.doc.id, { haal: 'intezaar', dukaan: o.vendor?.title, num: dukaanNumber(o) });
        L(`naya order ${ch.doc.id} (${o.vendor?.title}) — ${Math.round(intezaar / 1000)}s baad jaanch`);
        // Ek number par ek baar mein ek hi call — baaki line mein (status call se theek pehle dobara jaanchte hain)
        setTimeout(() => lineMeinDalo(ch.doc.id, 1), intezaar);
      }
    }, e => L('snapshot error:', e.message));
  } else {
    L('pehredaar BAND (FS_WATCH=1 nahi). Haath se: /api/order-call?id=<orderId>');
  }

  function haal() {
    return {
      pehredaar: ENV.FS_WATCH === '1', likho: LIKHO, asliDukaan: ASLI, callTo: ASLI ? 'dukaan ka number' : CALL_TO, deriMin: DERI_MIN, aajCall: roz, hadd: MAX_ROZ,
      orders: [...dekhe.entries()].filter(([, v]) => v.haal !== 'purana').map(([id, v]) => ({ id, ...v })),
    };
  }
  return { orderParCall, haal, orderParFaisla, db };
};
