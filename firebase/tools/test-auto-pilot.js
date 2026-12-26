// ============================================================================
//  AUTO-PILOT KI JAANCH — asli Firestore par, par KUCH BADLA NAHI JAATA
// ----------------------------------------------------------------------------
//  Ye tool `products/autoChase.js` aur `products/dailyReport.js` ka ASLI code
//  chalata hai — uski nakal nahi. Nakal se jaanch karna jhooth bolta hai.
//
//  🔴 SABSE ZAROORI: ye tool KUCH LIKHTA NAHI. Na order cancel karta hai, na
//  notification bhejta hai, na WhatsApp. Firestore ka `set/update/add` aur
//  notification bhejna dono is file mein chhen liye gaye hain (neeche
//  "TAALA" wala hissa). Isliye ise kabhi bhi, kitni bhi baar chala sakte ho.
//
//  Chalane ka tarika:
//    node "D:\Pawanveg Food With Claude\firebase\tools\test-auto-pilot.js"
//        -> abhi ke ruke hue order dekho: auto-pilot kya karta agar chalu hota
//
//    node "D:\Pawanveg Food With Claude\firebase\tools\test-auto-pilot.js" report
//        -> kal ki poori report banao aur dikhao (WhatsApp par bhejta NAHI)
//        -> ⚠️ ye ek asli Claude call karta hai (₹10 se kam)
//
//    node "...\test-auto-pilot.js" report 3
//        -> 3 din pehle ki report
// ============================================================================

module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const fs = require('fs');

// functions/.env khud padho — deploy par Firebase ye khud karta hai.
// (CRLF file hai, isliye \r?\n par todna zaroori hai — warna kuch nahi milta.)
const ENV_PATH = 'D:/Pawanveg Food With Claude/firebase/functions/.env';
try {
    for (const line of fs.readFileSync(ENV_PATH, 'utf8').split(/\r?\n/)) {
        const m = line.match(/^([A-Z_]+)=(.*)$/);
        if (m && m[2].trim()) process.env[m[1]] = m[2].trim();
    }
} catch (e) {
    console.log('⚠️  functions/.env nahi mili — Claude wala hissa nahi chalega');
}

// ---------------------------------------------------------------------------
//  KAUN SA PROJECT — test ya asli
//
//  Baaki saare tool `pawanveg-test` par chalte hain, isliye default wahi hai.
//  Par report ka asli matlab tabhi hai jab ASLI order dikhein — `pawanveg-test`
//  mein aakhri order 17 Aug ka hai, yaani wahan report hamesha khaali aayegi
//  aur hum khud ko dhokha de rahe honge.
//
//  Isliye `live` likh kar asli project par bhi chala sakte ho. Likhna waise
//  bhi neeche wale TAALE se band hai — ye sirf padhta hai.
//
//    node "...\test-auto-pilot.js" report 1 live
// ---------------------------------------------------------------------------
const admin = require('firebase-admin');

const ASLI_PAR = process.argv.slice(2).map(x => String(x).toLowerCase()).includes('live');
const SA_PATH = ASLI_PAR
    ? 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-official-write.json'
    : 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';

const sa = require(SA_PATH);
admin.initializeApp({ credential: admin.credential.cert(sa) });
console.log(`\n📁 project: ${sa.project_id}${ASLI_PAR ? '  (ASLI — sirf padh rahe hain)' : '  (test)'}`);

const db = admin.firestore();

// ===========================================================================
//  🔒 TAALA — jaanch ke dauraan kuch badal na sake
// ---------------------------------------------------------------------------
//  Asli code chalana hai, par uska koi asar nahi hona chahiye. Isliye
//  Firestore ke likhne wale teeno raaste aur FCM bhejna yahin rok dete hain.
//  Har roki hui koshish ginti mein chadh jaati hai — wahi report banti hai
//  ki "auto-pilot ne kya kiya hota".
// ===========================================================================
const rokeGaye = [];

function taalaLagao() {
    const DocumentReference = db.collection('x').doc('y').constructor;
    const CollectionReference = db.collection('x').constructor;

    for (const naam of ['set', 'update', 'delete', 'create']) {
        const asli = DocumentReference.prototype[naam];
        if (!asli) continue;
        DocumentReference.prototype[naam] = function (...args) {
            rokeGaye.push({ kya: `${naam} ${this.path}`, data: args[0] });
            return Promise.resolve({});
        };
    }

    const asliAdd = CollectionReference.prototype.add;
    CollectionReference.prototype.add = function (data) {
        rokeGaye.push({ kya: `add ${this.path}`, data: data });
        return Promise.resolve({ id: 'jaanch' });
    };

    // Transaction ke andar ka likhna bhi rokna hai
    const asliRunTransaction = db.runTransaction.bind(db);
    db.runTransaction = function (fn, opts) {
        return asliRunTransaction(async (t) => {
            const nakli = {
                get: (ref) => t.get(ref),
                set: (ref, d) => { rokeGaye.push({ kya: `tx set ${ref.path}`, data: d }); return nakli; },
                update: (ref, d) => { rokeGaye.push({ kya: `tx update ${ref.path}`, data: d }); return nakli; },
                delete: (ref) => { rokeGaye.push({ kya: `tx delete ${ref.path}` }); return nakli; },
                create: (ref, d) => { rokeGaye.push({ kya: `tx create ${ref.path}`, data: d }); return nakli; },
            };
            return await fn(nakli);
        }, opts);
    };

    // FCM
    admin.messaging().send = async function (msg) {
        const d = (msg && msg.data) || {};
        rokeGaye.push({ kya: `notification: ${d.title || ''} — ${d.body || ''}`, data: null });
        return 'jaanch';
    };

    // WhatsApp / seedha FCM — dono fetch se jaate hain, dono rokne hain.
    //
    // ⚠️ Par Claude ka SDK BHI isi global fetch se jaata hai. Sab kuch rok
    //    dene se report ka AI wala hissa jaanch mein kabhi chalta hi nahi —
    //    yaani hum wo hissa test kar hi nahi paate jo asli mein fail ho sakta
    //    hai. Isliye sirf Anthropic ko jaane dete hain, baaki sab band.
    const asliFetch = global.fetch;
    global.fetch = async function (url, opts) {
        const u = String(url);
        if (u.includes('api.anthropic.com')) return asliFetch(url, opts);
        rokeGaye.push({ kya: `network roka: ${u.slice(0, 60)}`, data: null });
        return { ok: false, status: 0, text: async () => 'jaanch mein network band hai' };
    };
}

taalaLagao();

const autoChase = require('D:/Pawanveg Food With Claude/firebase/functions/products/autoChase.js');
const dailyReport = require('D:/Pawanveg Food With Claude/firebase/functions/products/dailyReport.js');

const AC = autoChase._jaanch;
const DR = dailyReport._jaanch;

function samay(sec) {
    if (sec == null) return '-';
    if (sec < 60) return `${Math.round(sec)}s`;
    return `${Math.floor(sec / 60)}m ${Math.round(sec % 60)}s`;
}

// ===========================================================================
//  1. ABHI KA HAAL — kaun se order ruke hue hain
// ===========================================================================
async function abhiKaHaal() {
    console.log('\n============================================================');
    console.log('  ABHI KE RUKE HUE ORDER');
    console.log('============================================================\n');

    const cfg = await AC.config();

    console.log('Settings (settings/AutoPilot + default):');
    console.log(`  on              : ${cfg.on}`);
    console.log(`  cancelKaro      : ${cfg.cancelKaro}  ${cfg.cancelKaro ? '' : '<- auto-cancel abhi BAND hai'}`);
    console.log(`  dukaan          : ${cfg.dukaanNudge1Min} / ${cfg.dukaanNudge2Min} / ${cfg.dukaanCancelMin} min`);
    console.log(`  driver          : ${cfg.driverBatao1Min} / ${cfg.driverBroadcastMin} / ${cfg.driverChetavniMin} min`);
    console.log(`  roz ki hadd     : ${cfg.rozKiHadd}`);
    console.log(`  WhatsApp template: dukaan="${cfg.dukaanRukaTemplate || '(khaali)'}" grahak="${cfg.grahakIntezaarTemplate || '(khaali)'}"`);

    for (const status of ['Order Placed', 'Order Accepted', 'Driver Pending']) {
        // Wahi kram jo asli code istemaal karta hai — naye pehle. Bina iske
        // ye list jhooth bolti hai: Firestore jo marzi 60 utha laata hai aur
        // purane upar aa jaate hain, jisse lagta hai ki naya order dikha hi
        // nahi. (26 Aug: asli project mein aise 95+ purane order pade hain.)
        const snap = await db.collection('restaurant_orders')
            .where('status', '==', status)
            .orderBy('createdAt', 'desc')
            .limit(60).get();

        console.log(`\n--- ${status}: ${snap.size} order (naye pehle) ---`);
        if (snap.empty) continue;

        let puraneChhode = 0;
        for (const doc of snap.docs) {
            const o = doc.data();
            const bana = AC.ms(o.createdAt);
            const umr = bana ? AC.minute(bana) : null;
            const purana = umr != null && umr > cfg.puranaChhodoGhante * 60;

            let ghadi = umr;
            if (status !== 'Order Placed') {
                try {
                    const t = await db.collection('order_timings').doc(doc.id).get();
                    if (t.exists) {
                        const acc = AC.ms(t.data().acceptedAt);
                        if (acc) ghadi = AC.minute(acc);
                    }
                } catch (e) { /* chhod do */ }
            }

            let kya = '—';
            if (purana) {
                kya = 'PURANA — chhod diya jayega';
            } else if (status === 'Order Placed') {
                if (umr >= cfg.dukaanCancelMin) kya = cfg.cancelKaro ? '🔴 CANCEL hota' : '🔴 cancel hota, par abhi BAND hai';
                else if (umr >= cfg.dukaanNudge2Min) kya = 'dukaan ko doosri baar';
                else if (umr >= cfg.dukaanNudge1Min) kya = 'dukaan ko pehli baar';
                else kya = 'abhi waqt nahi hua';
            } else if (o.takeAway === true) {
                kya = 'takeaway — driver ki zaroorat nahi';
            } else {
                if (ghadi >= cfg.driverChetavniMin) kya = '🔴 grahak ko dobara + nazar chahiye';
                else if (ghadi >= cfg.driverBroadcastMin) kya = 'sab driver ko bulate';
                else if (ghadi >= cfg.driverBatao1Min) kya = 'grahak ko batate';
                else kya = 'abhi waqt nahi hua';
            }

            // Purane sab ek jaise hain — ek-ek karke likhne ka koi faayda
            // nahi, sirf ginti kaam ki hai.
            if (purana) { puraneChhode++; continue; }

            const dukaan = ((o.vendor && o.vendor.title) || '').slice(0, 22);
            console.log(`  #${doc.id.slice(-6)} | ${String(Math.round(ghadi || 0)).padStart(5)} min | ${dukaan.padEnd(22)} | ${kya}`);
        }

        if (puraneChhode) {
            console.log(`  (aur ${puraneChhode} order ${cfg.puranaChhodoGhante} ghante se purane hain — auto-pilot inhe kabhi nahi chhuta)`);
        }
    }

    // Asli code chalao — sab kuch roka hua hai, sirf ye dekhna hai ki
    // wo KYA karta.
    console.log('\n--- asli code chalakar dekhte hain (sab likhna roka hua hai) ---\n');
    rokeGaye.length = 0;

    const a2 = await AC.dukaanKaPeecha(cfg);
    const a3 = await AC.driverKiSeedhi(cfg);

    console.log(`  dukaan ka peecha : ${a2.dekha} dekhe, ${a2.kiya} par kaam hota`);
    console.log(`  driver ki seedhi : ${a3.dekha} dekhe, ${a3.kiya} par kaam hota`);

    if (rokeGaye.length === 0) {
        console.log('\n  ✅ abhi kisi order par kuch karne ki zaroorat nahi hai');
    } else {
        console.log(`\n  Jo hota (${rokeGaye.length} kaam):`);
        for (const r of rokeGaye.slice(0, 40)) {
            console.log(`    • ${r.kya}`);
        }
        if (rokeGaye.length > 40) console.log(`    ... aur ${rokeGaye.length - 40}`);
    }

    console.log('\n  🔒 Firestore mein kuch NAHI likha gaya. Notification/WhatsApp bhi nahi gaya.');
}

// ===========================================================================
//  2. REPORT — kal ka poora hisaab
// ===========================================================================
async function reportBanao(kitneDinPehle) {
    const din = DR.istDinKiSeema(kitneDinPehle);

    console.log('\n============================================================');
    console.log(`  ${din.tareekh} KI REPORT`);
    console.log('============================================================\n');

    const a = await DR.aankdaJamaKaro(din);

    console.log('--- kachcha aankda ---');
    console.log(`  order          : ${a.ginti.kul} (poore ${a.ginti.completed}, cancel ${a.ginti.cancelled}, reject ${a.ginti.rejected}, chal rahe ${a.ginti.chal_rahe})`);
    console.log(`  paisa          : ₹${a.gmv}`);
    console.log(`  alag grahak    : ${a.alagGrahak}`);
    console.log(`  accept ka waqt : ${samay(a.avgAcceptSec)} (accept hi nahi hue: ${a.acceptHiNahi})`);
    console.log(`  late delivery  : ${a.lateDelivery}`);
    console.log(`  refund         : ₹${a.refundRakam} (${a.refundKitne} baar)`);
    console.log(`  auto-pilot     : ${Object.keys(a.autoKaam).length ? JSON.stringify(a.autoKaam) : 'kuch nahi'}`);
    console.log(`  nazar chahiye  : ${a.dhyaanDo.length}`);
    if (a.dheemiDukaan.length) {
        console.log('  dhyaan wali dukaan:');
        a.dheemiDukaan.forEach(d =>
            console.log(`    • ${d.naam} — ${d.kul} order, accept ${samay(d.avgAcceptSec)}, cancel ${d.cancel}, reject ${d.reject}`));
    }

    console.log('\n--- bina AI ke report (backup, hamesha banti hai) ---');
    console.log(DR.saadiReport(a).split('\n').map(l => '  ' + l).join('\n'));

    if (!process.env.ANTHROPIC_API_KEY) {
        console.log('\n⚠️  ANTHROPIC_API_KEY nahi hai — Claude wala saar nahi bana');
        return;
    }

    console.log('\n--- Claude ka saar (asli call) ---');
    // Claude ka call fetch se nahi, SDK se jaata hai — isliye taala use nahi rokta
    const saar = await DR.claudeSeSaar(a);
    if (saar) {
        console.log(saar.split('\n').map(l => '  ' + l).join('\n'));
    } else {
        console.log('  ❌ Claude se saar nahi bana (log dekho)');
    }

    console.log(`\n  Kisko jaata: ${DR.kiskoBhejein() || '(SACHIN_WHATSAPP set nahi hai)'}`);
    console.log('  🔒 WhatsApp par bheja NAHI gaya, Firestore mein likha bhi NAHI gaya.');
}

// ===========================================================================
(async () => {
    const kaam = String(process.argv[2] || '').toLowerCase();
    try {
        if (kaam === 'report') {
            // ⚠️ `|| 1` nahi likhna — `0` (yaani AAJ) khud falsy hai, aur
            //    "report 0" chup-chaap kal ki report bana deta tha.
            const din = parseInt(process.argv[3], 10);
            await reportBanao(Number.isFinite(din) ? din : 1);
        } else {
            await abhiKaHaal();
        }
    } catch (e) {
        console.error('\n❌ jaanch mein galti:', e.message);
        console.error(e.stack);
        process.exitCode = 1;
    }

    // Firestore ka connection saaf band karo. Bina iske `process.exit()` par
    // Windows par "Assertion failed ... uv_handle" wala ganda error aata hai —
    // kaam theek hone ke baad bhi. Wo grpc ke khule handle ki wajah se hai,
    // jaanch mein koi gadbad nahi hoti, par har baar dekhne mein lagta hai
    // ki kuch toota hua hai.
    try { await admin.app().delete(); } catch (e) { /* koi baat nahi */ }
})();
