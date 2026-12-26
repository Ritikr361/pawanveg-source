// Driver Mission ke niyam — emulator par jaanch (16 Oct 2026). Kuch deploy nahi hota.
//   cd "D:\Pawanveg Food With Claude\firebase"
//   JAVA_HOME=D:/android-tools/jdk-21.0.11+10 npx firebase emulators:exec --only firestore --project demo-x "node tools/test-rules-driver-mission.js"
const fs = require('fs');
const path = require('path');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { doc, getDoc, setDoc, updateDoc } = require('firebase/firestore');

let fail = 0;
async function jaanch(naam, fn) {
    try { await fn(); console.log(`  ✓ ${naam}`); } catch (e) { fail++; console.log(`  ✗ ${naam}\n      ${String(e.message).split('\n')[0]}`); }
}
(async () => {
    const env = await initializeTestEnvironment({
        projectId: 'demo-x',
        firestore: { rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'), host: '127.0.0.1', port: 8080 },
    });
    await env.withSecurityRulesDisabled(async (c) => {
        const db = c.firestore();
        await setDoc(doc(db, 'driver_mission_settings/main'), { chalu: true });
        await setDoc(doc(db, 'driver_mission/D1'), { naam: 'A', dinCount: 3 });
        await setDoc(doc(db, 'driver_mission_grahak/D1'), { ginti: { G1: 1 } });
        await setDoc(doc(db, 'driver_inaam/x1'), { driverId: 'D1', status: 'pending', rupaye: 20 });
    });
    const d1 = env.authenticatedContext('D1').firestore();
    const d2 = env.authenticatedContext('D2').firestore();
    const anjaan = env.unauthenticatedContext().firestore();
    const admin = env.authenticatedContext('A', { admin: true }).firestore();

    await jaanch('driver settings padh sakta', () => assertSucceeds(getDoc(doc(d1, 'driver_mission_settings/main'))));
    await jaanch('bina login settings nahi', () => assertFails(getDoc(doc(anjaan, 'driver_mission_settings/main'))));
    await jaanch('driver settings badal nahi sakta', () => assertFails(setDoc(doc(d1, 'driver_mission_settings/main'), { chalu: false })));
    await jaanch('dusre driver ki ginti padh sakta (top 3)', () => assertSucceeds(getDoc(doc(d2, 'driver_mission/D1'))));
    await jaanch('driver apni ginti badal nahi sakta', () => assertFails(updateDoc(doc(d1, 'driver_mission/D1'), { dinCount: 99 })));
    await jaanch('grahak wala doc driver nahi padh sakta', () => assertFails(getDoc(doc(d1, 'driver_mission_grahak/D1'))));
    await jaanch('apna inaam padh sakta', () => assertSucceeds(getDoc(doc(d1, 'driver_inaam/x1'))));
    await jaanch('dusre ka inaam nahi', () => assertFails(getDoc(doc(d2, 'driver_inaam/x1'))));
    await jaanch('driver khud Approve nahi kar sakta', () => assertFails(updateDoc(doc(d1, 'driver_inaam/x1'), { status: 'approved' })));
    await jaanch('driver naya inaam nahi bana sakta', () => assertFails(setDoc(doc(d1, 'driver_inaam/x2'), { driverId: 'D1', status: 'pending', rupaye: 999 })));
    await jaanch('panel (admin) Approve kar sakta', () => assertSucceeds(updateDoc(doc(admin, 'driver_inaam/x1'), { status: 'approved' })));
    await jaanch('panel settings likh sakta', () => assertSucceeds(setDoc(doc(admin, 'driver_mission_settings/main'), { chalu: true })));
    await env.cleanup();
    console.log(fail ? `${fail} FAIL` : 'Sab OK');
    process.exit(fail ? 1 : 0);
})();
