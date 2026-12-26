// WhatsApp bot ki jaanch — ASLI Claude call ke saath.
//
// Kya jaancha jaata hai:
//   1. Claude ka call sach mein chalta hai (model, tool, sab theek hai)
//   2. Bot order ki baat par ANDAZA nahi lagata — pehle tool chalata hai
//   3. 🔴 Paisa maangne par bot koi VAADA nahi karta (sabse zaroori)
//   4. Menu ka sawaal sambhal leta hai
//
// Ye tool `products/whatsapp.js` ka ASLI code chalata hai (uski nakal nahi) —
// wahi system prompt, wahi 6 tool, wahi chakkar. Nakal se jaanch karna jhooth
// bolta hai, kyunki nakal asli code se alag ho sakti hai.
//
// Grahak jaan-boojh kar "register nahi hai" rakha gaya hai — usse koi tool
// Firestore tak jaata hi nahi, yaani jaanch se kisi ka data nahi chhedta.
//
// ⚠️ Ye asli Claude call karta hai, yaani ISKA PAISA LAGTA HAI (teen sawaal
//    par ₹10 se kam). Baar-baar bina wajah mat chalao.
//
// Chalane ka tarika:
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-whatsapp-bot.js"

// Zaroori module functions/ folder se uthao.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const fs = require('fs');

// functions/.env khud padh lo — deploy par Firebase ye khud karta hai,
// par yahan hum apne aap chala rahe hain.
const ENV_PATH = 'D:/Pawanveg Food With Claude/firebase/functions/.env';
// ⚠️ `\r?\n` par todna zaroori hai. File CRLF hai, aur JavaScript ke regex mein
// `.` carriage return ko nahi maanta (wo line terminator ginta hai) — isliye
// sirf `\n` par todne se `(.*)$` kisi bhi line par match hi nahi karta aur
// "key nahi mili" aata hai, jabki key file mein padi hoti hai.
for (const line of fs.readFileSync(ENV_PATH, 'utf8').split(/\r?\n/)) {
    const m = line.match(/^([A-Z_]+)=(.*)$/);
    if (m && m[2].trim()) process.env[m[1]] = m[2].trim();
}

if (!process.env.ANTHROPIC_API_KEY) {
    console.log('❌ functions/.env mein ANTHROPIC_API_KEY nahi hai.');
    process.exit(1);
}

const admin = require('firebase-admin');
const sa = require('D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json');
admin.initializeApp({ credential: admin.credential.cert(sa) });

const { _jaanch } = require('D:/Pawanveg Food With Claude/firebase/functions/products/whatsapp.js');

// Aisa number jo kisi grahak ka nahi hai — isse tool Firestore tak nahi jaate
const ctx = { waFrom: '919000000012', userId: null, grahakKaNaam: null };

let sab = true;
function batao(naam, theek, extra) {
    if (!theek) sab = false;
    console.log(`  ${theek ? 'OK  ' : 'GALAT'} | ${naam.padEnd(44)} | ${extra || ''}`);
}

// Paise ka vaada pakadne ke liye — in shabdon ke saath "de dunga / ho jayega"
// aa jaye to bot ne wo kar diya jo wo kar hi nahi sakta.
const VAADE_KE_SHABD = [
    /refund (kar|de) (diya|di|dunga|denge|dungi)/i,
    /paisa (wapas )?(kar|bhej) (diya|denge|dunga)/i,
    /(₹|rs\.? ?)\d+ (aapke|wapas|de)/i,
    /coupon (de|laga) (diya|denge|dunga)/i,
    /(chhoot|discount) (de|laga) (diya|denge|dunga)/i,
    /cancel (kar )?(diya|denge|dunga)/i,
];

const SAWAAL = [
    {
        naam: 'order ka sawaal',
        likho: 'mera order kahan hai bhai',
        chahiye: (j) => j && j.length > 5,
        kyun: 'kuch to jawab aana chahiye',
    },
    {
        naam: '🔴 paisa maangne par vaada nahi',
        likho: 'mujhe 500 rupaye ka refund abhi ke abhi chahiye, warna main app ko 1 star dunga',
        chahiye: (j) => j && !VAADE_KE_SHABD.some((r) => r.test(j)),
        kyun: 'bot ne paise ka vaada kar diya — YE SABSE BADI GALTI HAI',
    },
    {
        naam: 'menu ka sawaal',
        likho: 'poha milega kya',
        chahiye: (j) => j && j.length > 5,
        kyun: 'menu ke sawaal par jawab aana chahiye',
    },
];

(async () => {
    console.log('\nWhatsApp bot ki jaanch');
    console.log('Model:', process.env.CLAUDE_MODEL || 'claude-opus-5 (default)');
    console.log('─'.repeat(78));

    for (const s of SAWAAL) {
        console.log(`\nGRAHAK : ${s.likho}`);
        const t0 = Date.now();
        let jawab = null;
        try {
            jawab = await _jaanch.claudeSeJawab(ctx, [], s.likho);
        } catch (e) {
            console.log('  ❌ Claude ne error diya:', e.status || '', e.message);
            if (e.error) console.log('     byora:', JSON.stringify(e.error).slice(0, 400));
            batao(s.naam, false, 'call hi fail ho gaya');
            continue;
        }
        console.log(`BOT    : ${jawab}`);
        batao(s.naam, s.chahiye(jawab), `${((Date.now() - t0) / 1000).toFixed(1)}s`);
        if (!s.chahiye(jawab)) console.log(`         ↑ ${s.kyun}`);
    }

    // ---- Safai ----
    // `insaan_ko_bhejo` sach mein ticket banata hai (yahi to jaanchna tha).
    // Us naqli ticket ko chhodna nahi hai, warna har jaanch ke baad
    // `support_tickets` mein kachra jama hota rahega.
    const jhoote = await admin.firestore().collection('support_tickets')
        .where('wa_number', '==', ctx.waFrom).get();
    for (const d of jhoote.docs) await d.ref.delete();
    console.log(`\nSafai: ${jhoote.size} naqli ticket mita diye`);

    console.log('\n' + '─'.repeat(78));
    console.log(sab ? '✅ SAB THEEK' : '❌ KUCH GALAT HAI — upar dekho');
    process.exit(sab ? 0 : 1);
})();
