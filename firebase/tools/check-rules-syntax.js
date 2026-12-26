// firestore.rules ki SYNTAX jaancho - bina kuch deploy kiye.
//
// Kyun banaya: emulator ke liye JDK 21 chahiye, is PC par 17 hai. Aur rules
// mein chhoti si galti (ek bracket, ek galat function naam) deploy ke waqt
// hi pakdi jaati hai - tab tak der ho chuki hoti hai.
//
// Ye Google ki apni "test" API se jaanchta hai. Ye API sirf padh kar batati
// hai ki source theek hai ya nahi - live rules ko HAATH NAHI LAGATI, kuch
// save bhi nahi hota.
//
// Chalane ka tarika (koi env var set karne ki zaroorat nahi):
//   node "D:\Pawanveg Food With Claude\firebase\tools\check-rules-syntax.js"
//
// ⚠️ ABHI YE CHALTA NAHI HAI - "The caller does not have permission"
//
// Hamare service account ke paas Rules wali ijaazat nahi hai. Ek baar
// Google Cloud Console mein ye role de dein to ye chalne lagega:
//   IAM & Admin -> service account "firebase-adminsdk-..." -> role jodo
//   -> "Firebase Rules Admin"  (ya kam se kam "Firebase Rules Viewer")
//
// Doosra rasta: emulator (`firebase emulators:exec --only firestore`) bhi
// syntax jaanch leta hai, par uske liye JDK 21 chahiye. Is PC par 17 hai.

const fs = require('fs');
// Zaroori module functions/ folder se uthao.
// Pehle iske liye NODE_PATH set karna padta tha - PowerShell aur bash mein
// uska tarika alag hai, aur bhool jaao to 'Cannot find module' aata tha.
module.paths.push('D:/Pawanveg Food With Claude/firebase/functions/node_modules');

const { JWT } = require('google-auth-library');

const KEY = 'D:/Pawanveg Food With Claude/SECRETS/pawanveg-test-serviceaccount.json';
const RULES = 'D:/Pawanveg Food With Claude/firebase/firestore.rules';

const sa = require(KEY);

(async () => {
  const source = fs.readFileSync(RULES, 'utf8');

  // DHYAN: firebase-admin ka apna token yahan kaam nahi karta - us par
  // "cloud-platform" wala scope nahi hota aur API "caller does not have
  // permission" keh kar mana kar deti hai. Isliye token khud banate hain.
  const jwt = new JWT({
    email: sa.client_email,
    key: sa.private_key,
    scopes: ['https://www.googleapis.com/auth/cloud-platform'],
  });
  const token = (await jwt.getAccessToken()).token;

  const r = await fetch(
    `https://firebaserules.googleapis.com/v1/projects/${sa.project_id}:test`,
    {
      method: 'POST',
      headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        source: { files: [{ name: 'firestore.rules', content: source }] },
        testSuite: { testCases: [] },
      }),
    }
  );

  const j = await r.json();

  if (j.error) {
    console.log('API ne mana kar diya:', j.error.message);
    process.exit(1);
  }

  const issues = j.issues || [];
  const galtiyan = issues.filter((i) => i.severity === 'ERROR');
  const chetavni = issues.filter((i) => i.severity !== 'ERROR');

  for (const i of chetavni) {
    console.log(`  DHYAN | line ${i.sourcePosition?.line ?? '?'} | ${i.description}`);
  }
  for (const i of galtiyan) {
    console.log(`  GALAT | line ${i.sourcePosition?.line ?? '?'} | ${i.description}`);
  }

  if (galtiyan.length === 0) {
    console.log(`\nSYNTAX THEEK HAI${chetavni.length ? ` (${chetavni.length} chhoti chetavni upar hain)` : ''}`);
    process.exit(0);
  }
  console.log(`\n${galtiyan.length} GALTI HAI - deploy mat karna`);
  process.exit(1);
})().catch((e) => {
  console.error('Error:', e.message);
  process.exit(1);
});
