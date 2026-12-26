// ============================================================================
//  KHELO & JEETO + CREATOR CLUB — server ka hissa (16 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: "game khelo, points kamao, free pizza/burger" + "reel banao to
//  ₹500-5000". Pura dhaancha: firebase/KHELO-DATA.md
//
//  Coins sirf YAHAN se bante/katte hain — app sirf bulata hai. Firestore niyam
//  mein khelo_wallet / khelo_ledger / creator_reels par grahak likh hi nahi
//  sakta (panel admin likh sakta hai).
//
//  Inaam = utne ₹ grahak ke PawanVeg wallet mein (wallet sirf order mein
//  kharch hota hai, isliye "sirf order ke saath" apne aap). Creator ka inaam bhi.
//
//  ⚠️ Game ka score app batata hai — usko poora sach nahi maan sakte. Isliye
//     har game ki hadd (gameMax) + roz ki hadd (gameRozHadd, 30) — badla hua
//     app bhi din mein 30 se zyada nahi le sakta. Spin/scratch din mein 1 baar.
//  ⚠️ Number abhi andaze se hain (Sachin: "koi bhi number daal kar bana do") —
//     panel ki Khelo Settings se badlo, code chhedne ki zaroorat nahi.
// ============================================================================

const functions = require('firebase-functions/v1');
const admin = require('firebase-admin');
const firestore = admin.firestore();
const { FieldValue, Timestamp } = require('firebase-admin/firestore');

const REGION = 'asia-south1';

const DEFAULT = {
    gameRozHadd: 30,
    gameMax: { spin: 15, scratch: 12, catch: 15, tap: 15, memory: 10, chai: 10, quiz: 9 },
    gameBand: {},
    orderCoins: 50,
    hafteKaPehlaBonus: 50,
    streakBonus: 50,
    inaam: [
        { id: 'delivery', naam: 'Free Delivery', emoji: '🛵', coins: 200, rupaye: 35 },
        { id: 'burger', naam: 'Free Burger', emoji: '🍔', coins: 500, rupaye: 60 },
        { id: 'pizza', naam: 'Free Pizza', emoji: '🍕', coins: 1000, rupaye: 120 },
    ],
    gameBudget: 5000,
    creatorBudget: 10000,
    creatorTier: [
        { views: 1000, rupaye: 500 }, { views: 5000, rupaye: 1000 },
        { views: 20000, rupaye: 2500 }, { views: 50000, rupaye: 5000 },
    ],
    creatorMahineMax: 2,
};
const DIN_MEIN_EK_BAAR = ['spin', 'scratch'];

function must(cond, code, msg) {
    if (!cond) throw new functions.https.HttpsError(code, msg);
}
function ank(v) { const n = Number(v); return isFinite(n) ? n : 0; }

async function settings() {
    const d = await firestore.collection('khelo_settings').doc('main').get();
    return Object.assign({}, DEFAULT, d.exists ? d.data() : {});
}

// ---- IST ka din / hafta / mahina ----
const IST = 5.5 * 60 * 60 * 1000;
function istDin(ms = Date.now()) { return new Date(ms + IST).toISOString().slice(0, 10); }
function istHafta(ms = Date.now()) {
    const d = new Date(ms + IST);
    const t = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
    const din = t.getUTCDay() || 7;
    t.setUTCDate(t.getUTCDate() + 4 - din);
    const saal = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
    return `${t.getUTCFullYear()}-W${Math.ceil(((t - saal) / 86400000 + 1) / 7)}`;
}
/** Is mahine ki 1 tareekh 00:00 IST */
function mahineKaShuru() {
    const d = new Date(Date.now() + IST);
    return Timestamp.fromMillis(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), 1) - IST);
}

async function grahak(uid) {
    const u = await firestore.collection('users').doc(String(uid)).get();
    const d = u.exists ? u.data() : {};
    return { naam: `${d.firstName || ''} ${d.lastName || ''}`.trim(), phone: String(d.phoneNumber || '') };
}

/**
 * Coins jodo/kaato — wallet + ledger ek saath. `ledgerId` diya ho to ek hi baar.
 * Lautata hai naya balance, ya null (pehle ho chuka / kam coins).
 */
async function coinsBadlo(uid, c, kya, source, extra = {}, ledgerId = null) {
    const w = firestore.collection('khelo_wallet').doc(String(uid));
    const l = ledgerId ? firestore.collection('khelo_ledger').doc(ledgerId) : firestore.collection('khelo_ledger').doc();
    const g = await grahak(uid);
    return firestore.runTransaction(async (t) => {
        if (ledgerId && (await t.get(l)).exists) return null;
        const wd = await t.get(w);
        const abhi = ank(wd.exists ? wd.data().coins : 0);
        if (abhi + c < 0) return null;
        t.set(w, {
            coins: abhi + c,
            kamaye: FieldValue.increment(c > 0 ? c : 0),
            kharche: FieldValue.increment(c < 0 ? -c : 0),
            naam: g.naam, phone: g.phone,
            updatedAt: FieldValue.serverTimestamp(),
        }, { merge: true });
        t.set(l, Object.assign({ uid: String(uid), naam: g.naam, phone: g.phone, c, kya, source, createdAt: FieldValue.serverTimestamp() }, extra));
        return abhi + c;
    });
}

// ============================================================================
//  1) Game khatam — coins (hadd ke andar)
// ============================================================================
exports.kheloGameKhatam = functions.region(REGION).https.onCall(async (data, context) => {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Please log in first.');
    const uid = context.auth.uid;
    const s = await settings();
    const game = String((data && data.game) || '');
    must(Object.prototype.hasOwnProperty.call(s.gameMax, game), 'invalid-argument', 'Unknown game');
    must(!(s.gameBand || {})[game], 'failed-precondition', 'This game is closed right now.');
    const chahiye = Math.max(0, Math.min(ank(data.coins), ank(s.gameMax[game])));
    const naam = String((data && data.naam) || game).slice(0, 40);

    const w = firestore.collection('khelo_wallet').doc(uid);
    const aaj = istDin();
    // Pehle aaj ka hisaab transaction mein — do phone se ek saath bhi hadd na tute
    const milenge = await firestore.runTransaction(async (t) => {
        const wd = await t.get(w);
        const d = wd.exists ? wd.data() : {};
        const nayaDin = d.aajDin !== aaj;
        const aajGame = nayaDin ? 0 : ank(d.aajGame);
        const khela = nayaDin ? {} : Object.assign({}, d.aajKhela || {});
        if (DIN_MEIN_EK_BAAR.includes(game) && ank(khela[game]) >= 1) return -1;
        const m = Math.max(0, Math.min(chahiye, ank(s.gameRozHadd) - aajGame));
        khela[game] = ank(khela[game]) + 1;
        t.set(w, { aajDin: aaj, aajGame: aajGame + m, aajKhela: khela }, { merge: true });
        return m;
    });
    must(milenge >= 0, 'failed-precondition', 'Already played today. Come back tomorrow!');
    let balance = null;
    if (milenge > 0) balance = await coinsBadlo(uid, milenge, naam, 'game', { game });
    return { milenge, balance };
});

// ============================================================================
//  2) App khulne par streak — 7ve din bonus
// ============================================================================
exports.kheloStreak = functions.region(REGION).https.onCall(async (data, context) => {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Please log in first.');
    const uid = context.auth.uid;
    const s = await settings();
    const w = firestore.collection('khelo_wallet').doc(uid);
    const aaj = istDin();
    const kal = istDin(Date.now() - 86400000);
    const ginti = await firestore.runTransaction(async (t) => {
        const wd = await t.get(w);
        const d = wd.exists ? wd.data() : {};
        if (d.streakDin === aaj) return { ginti: ank(d.streak), naya: false };
        let g = d.streakDin === kal ? ank(d.streak) + 1 : 1;
        if (g > 7) g = 1;
        t.set(w, { streak: g, streakDin: aaj }, { merge: true });
        return { ginti: g, naya: true };
    });
    if (ginti.naya && ginti.ginti === 7 && ank(s.streakBonus) > 0) {
        await coinsBadlo(uid, ank(s.streakBonus), '7-day streak bonus', 'streak', {}, `streak_${uid}_${aaj}`);
    }
    return { streak: ginti.ginti };
});

// ============================================================================
//  3) Inaam lo — coins kato, utne ₹ wallet mein (budget ke andar)
// ============================================================================
exports.kheloRedeem = functions.region(REGION).https.onCall(async (data, context) => {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Please log in first.');
    const uid = context.auth.uid;
    const s = await settings();
    const r = (s.inaam || []).find((x) => x.id === String((data && data.inaamId) || ''));
    must(r, 'invalid-argument', 'Unknown reward');

    // Mahine ka budget
    const is = await firestore.collection('khelo_redemptions').where('createdAt', '>=', mahineKaShuru()).get();
    const kharch = is.docs.reduce((a, d) => a + ank(d.data().rupaye), 0);
    must(kharch + ank(r.rupaye) <= ank(s.gameBudget), 'resource-exhausted',
        'Rewards for this month are finished. Please try again next month!');

    const red = firestore.collection('khelo_redemptions').doc();
    const balance = await coinsBadlo(uid, -ank(r.coins), `Redeemed ${r.naam}`, 'redeem', { inaamId: r.id, redemptionId: red.id });
    must(balance !== null, 'failed-precondition', 'Not enough coins.');

    const g = await grahak(uid);
    const walletDocId = `khelo_${red.id}`;
    await red.set({
        uid, naam: g.naam, phone: g.phone, inaamId: r.id, inaamNaam: r.naam,
        coins: ank(r.coins), rupaye: ank(r.rupaye), walletDocId, createdAt: FieldValue.serverTimestamp(),
    });
    await walletMeinDalo(uid, ank(r.rupaye), walletDocId, `Khelo reward: ${r.naam}`);
    return { balance, rupaye: ank(r.rupaye), naam: r.naam };
});

/** PawanVeg wallet mein ₹ — ek hi baar (tay id), wallet.js jaisa */
async function walletMeinDalo(uid, rakam, walletDocId, note) {
    if (!(rakam > 0)) return 'khaali';
    const walletRef = firestore.collection('wallet').doc(walletDocId);
    const userRef = firestore.collection('users').doc(String(uid));
    return firestore.runTransaction(async (t) => {
        if ((await t.get(walletRef)).exists) return 'pehle-ho-chuka';
        const u = await t.get(userRef);
        if (!u.exists) return 'aadmi-nahi-mila';
        const abhi = ank((u.data() || {}).wallet_amount);
        t.update(userRef, { wallet_amount: abhi + rakam });
        t.set(walletRef, {
            id: walletDocId, user_id: String(uid), amount: rakam, isTopUp: true,
            payment_status: 'success', transactionUser: 'user', payment_method: 'Wallet',
            note, date: Timestamp.now(),
        });
        return 'ho-gaya';
    });
}

// ============================================================================
//  4) Creator Club — reel ka link bhejo
// ============================================================================
exports.creatorReelSubmit = functions.region(REGION).https.onCall(async (data, context) => {
    must(context.auth && context.auth.uid, 'unauthenticated', 'Please log in first.');
    const uid = context.auth.uid;
    const s = await settings();
    const link = String((data && data.link) || '').trim().slice(0, 500);
    const x = link.toLowerCase();
    must(x.startsWith('http') && /(instagram\.com|facebook\.com|fb\.watch|youtube\.com|youtu\.be)/.test(x),
        'invalid-argument', 'Please paste a valid Instagram, Facebook or YouTube link');
    const platform = ['Instagram', 'Facebook', 'YouTube'].includes(data.platform) ? data.platform : 'Instagram';

    const pehle = await firestore.collection('creator_reels').where('link', '==', link).limit(1).get();
    must(pehle.empty, 'already-exists', 'This reel is already submitted');

    // Mahine mein kitne bheje (bina inaam wale bhi) — spam na ho
    const mere = await firestore.collection('creator_reels').where('uid', '==', uid).where('createdAt', '>=', mahineKaShuru()).get();
    must(mere.size < ank(s.creatorMahineMax) * 3, 'resource-exhausted', 'Too many reels this month. Please try next month.');

    const g = await grahak(uid);
    const ref = firestore.collection('creator_reels').doc();
    await ref.set({ id: ref.id, uid, naam: g.naam, phone: g.phone, link, platform, status: 'pending', createdAt: FieldValue.serverTimestamp() });
    return { id: ref.id };
});

// ============================================================================
//  5) Panel ne reel Approve kiya → budget jaanch → wallet mein ₹ → 'paid'
// ============================================================================
exports.creatorReelPaisa = functions.region(REGION).firestore
    .document('creator_reels/{id}')
    .onUpdate(async (change, context) => {
        const a = change.after.data();
        if (a.status !== 'approved') return null;
        const id = context.params.id;
        const rakam = ank(a.rupaye);
        const s = await settings();
        if (!(rakam > 0)) {
            await change.after.ref.update({ status: 'rejected', reason: 'Amount was 0' });
            return null;
        }
        // Creator ko mahine mein max inaam
        const isMahine = await firestore.collection('creator_reels')
            .where('uid', '==', a.uid).where('paidAt', '>=', mahineKaShuru()).get();
        if (isMahine.size >= ank(s.creatorMahineMax)) {
            await change.after.ref.update({ status: 'rejected', reason: `Max ${s.creatorMahineMax} rewards per month reached` });
            return null;
        }
        // Mahine ka creator budget
        const paid = await firestore.collection('creator_reels').where('paidAt', '>=', mahineKaShuru()).get();
        const kharch = paid.docs.reduce((x, d) => x + ank(d.data().rupaye), 0);
        if (kharch + rakam > ank(s.creatorBudget)) {
            await change.after.ref.update({ status: 'budget-full' });
            return null;
        }
        const kya = await walletMeinDalo(a.uid, rakam, `creator_${id}`, 'Creator Club reward');
        if (kya === 'aadmi-nahi-mila') {
            await change.after.ref.update({ status: 'rejected', reason: 'User not found' });
            return null;
        }
        await change.after.ref.update({ status: 'paid', paidAt: FieldValue.serverTimestamp() });
        return null;
    });

// ============================================================================
//  6) Order deliver hua → coins (+ hafte ka pehla order bonus)
// ============================================================================
exports.kheloOrderCoins = functions.region(REGION).firestore
    .document('restaurant_orders/{orderID}')
    .onWrite(async (change, context) => {
        const after = change.after.exists ? change.after.data() : null;
        if (!after || after.status !== 'Order Completed') return null;
        const before = change.before.exists ? change.before.data() : null;
        if (before && before.status === after.status) return null;
        const uid = after.authorID;
        if (!uid) return null;
        const s = await settings();
        const orderId = context.params.orderID;
        if (ank(s.orderCoins) > 0) {
            await coinsBadlo(uid, ank(s.orderCoins), 'Order delivered', 'order', { orderId }, `order_${orderId}`);
        }
        if (ank(s.hafteKaPehlaBonus) > 0) {
            await coinsBadlo(uid, ank(s.hafteKaPehlaBonus), 'First order of the week', 'order', { orderId }, `week_${uid}_${istHafta()}`);
        }
        return null;
    });
