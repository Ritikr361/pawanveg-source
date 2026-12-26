// Bot-sudhar (14 Dec 2026, Sachin: "bot khud dikkat theek kare") — RAASTA 1: chhote, pehle se tay, ulte ho sakne wale badlaav.
// Abhi ek auzaar:
//   itemBand — dukaan ne call par kaha "ye item khatam hai" -> vendor_products.publish=false (app mein nahi dikhega)
//              agli subah GP_WAPAS_GHANTA (6) baje IST apne aap publish=true (agar beech mein kisi ne haath se nahi badla)
// Har badlaav Firestore bot_badlaav/{id} mein: kya, kab, kyun (call/order), purana value, wapas kab — panel par Undo.
// Paisa / wallet / order ka total / rules: is file mein KABHI nahi.
const BAND = 'bot_badlaav';

module.exports = function ({ db, admin, ENV }) {
  const L = (...a) => console.log('[bot-sudhar]', ...a);
  const ON = ENV.SUDHAR_ITEM !== '0';
  const WAPAS_GHANTA = Number(ENV.SUDHAR_WAPAS_GHANTA || 6);

  // Agli subah 6 baje IST (UTC +5:30)
  function agliSubah() {
    const ist = new Date(Date.now() + 5.5 * 3600e3);
    ist.setUTCHours(WAPAS_GHANTA, 0, 0, 0);
    if (ist.getTime() <= Date.now() + 5.5 * 3600e3) ist.setUTCDate(ist.getUTCDate() + 1);
    return new Date(ist.getTime() - 5.5 * 3600e3);
  }

  // Order ke items mein se naam milao (dukaan/Claude ka bola naam -> order ka product)
  const saaf = (s) => String(s || '').toLowerCase().replace(/[^a-z0-9ऀ-ॿ]+/g, ' ').trim();
  function milao(naam, products) {
    const n = saaf(naam);
    if (!n) return null;
    const theek = products.filter((p) => saaf(p.name) === n);
    if (theek.length) return theek[0];
    // Aadha mila: sirf tab jab EK hi item mile (do mile to galat item band hone ka dar — kuch mat karo)
    const aadha = products.filter((p) => saaf(p.name).includes(n) || n.includes(saaf(p.name)));
    return aadha.length === 1 ? aadha[0] : null;
  }

  async function itemBand({ vendorID, dukaan, orderId, products, naam, callKey }) {
    if (!ON) return [];
    const kiye = [];
    for (const nm of naam || []) {
      const p = milao(nm, products || []);
      if (!p) { L(`"${nm}" order mein nahi mila — kuch nahi badla`); continue; }
      const pid = String(p.id || '').split('~')[0];
      const ref = db.collection('vendor_products').doc(pid);
      const id = `item_${pid}_${Date.now()}`;
      const wapas = agliSubah();
      const r = await db.runTransaction(async (tx) => {
        const d = await tx.get(ref);
        if (!d.exists) return 'item nahi mila';
        if (d.get('vendorID') !== vendorID) return 'doosri dukaan ka item — chhoda';
        if (d.get('publish') !== true) return 'pehle se band';
        tx.update(ref, { publish: false, botBand: { id, kab: admin.firestore.Timestamp.now(), wapas: admin.firestore.Timestamp.fromDate(wapas) } });
        tx.set(db.collection(BAND).doc(id), {
          kism: 'item_band', vendorID, dukaan: dukaan || null, productId: pid, item: d.get('name') || p.name,
          kyun: `Store said on call: "${nm}" not available`, orderId: orderId || null, callKey: callKey || null,
          kab: admin.firestore.Timestamp.now(), wapasKab: admin.firestore.Timestamp.fromDate(wapas), haal: 'laga',
        });
        return 'band';
      });
      L(`${dukaan}: "${p.name}" -> ${r}${r === 'band' ? ' (wapas ' + wapas.toISOString() + ')' : ''}`);
      if (r === 'band') kiye.push(p.name);
    }
    return kiye;
  }

  // Wapas chalu (samay par ya Undo se). Sirf tab jab item abhi bhi BOT ka band kiya ho.
  async function wapas(id, kaise = 'samay') {
    const bRef = db.collection(BAND).doc(id);
    return db.runTransaction(async (tx) => {
      const b = await tx.get(bRef);
      if (!b.exists || b.get('haal') !== 'laga') return 'pehle se wapas';
      const pRef = db.collection('vendor_products').doc(b.get('productId'));
      const p = await tx.get(pRef);
      if (p.exists && p.get('botBand')?.id === id && p.get('publish') === false) {
        tx.update(pRef, { publish: true, botBand: admin.firestore.FieldValue.delete() });
        tx.update(bRef, { haal: kaise === 'undo' ? 'undo' : 'wapas', wapasHua: admin.firestore.Timestamp.now() });
        return 'wapas chalu';
      }
      // Dukaan/admin ne beech mein khud badal diya — unka faisla rehne do
      if (p.exists && p.get('botBand')?.id === id) tx.update(pRef, { botBand: admin.firestore.FieldValue.delete() });
      tx.update(bRef, { haal: 'haath_se_badla', wapasHua: admin.firestore.Timestamp.now() });
      return 'kisi ne haath se badla — chhoda';
    });
  }

  async function samayHua() {
    const q = await db.collection(BAND).where('haal', '==', 'laga').get();
    for (const d of q.docs) {
      if ((d.get('wapasKab')?.toMillis?.() || 0) <= Date.now()) L(`${d.get('dukaan')}: "${d.get('item')}" -> ${await wapas(d.id)}`);
    }
  }
  setInterval(() => samayHua().catch((e) => L('wapas galti', e.message)), 10 * 60000).unref();
  samayHua().catch((e) => L('wapas galti', e.message));

  async function list() {
    const q = await db.collection(BAND).orderBy('kab', 'desc').limit(50).get();
    return q.docs.map((d) => {
      const x = d.data();
      return { id: d.id, kism: x.kism, dukaan: x.dukaan, item: x.item, kyun: x.kyun, orderId: x.orderId, haal: x.haal,
        kab: x.kab?.toDate?.().toISOString(), wapasKab: x.wapasKab?.toDate?.().toISOString() };
    });
  }

  L(ON ? `chalu: dukaan "item khatam" bole to item band, agli subah ${WAPAS_GHANTA}:00 wapas` : 'item band karna BAND (SUDHAR_ITEM=0)');
  return { itemBand, wapas, list };
};
