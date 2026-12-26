/**
 * Storage ke niyamon ki LOCAL jaanch — emulator par, bina deploy kiye.
 *
 *   cd "D:\Pawanveg Food With Claude\firebase"
 *   npx firebase emulators:exec --only storage "node tools/test-storage-rules-local.js"
 *
 * (Is PC par Java 17 hai — firebase-tools v15 Java 21 maangta hai. Isliye
 *  D:\pawanveg-2o\firebase\node_modules\.bin\firebase (v13) se chalao.)
 */
const fs = require('fs');
const path = require('path');
const { initializeTestEnvironment, assertFails, assertSucceeds } = require('@firebase/rules-unit-testing');
const { ref, uploadString, getBytes, deleteObject } = require('firebase/storage');

let pass = 0, fail = 0;
const failures = [];
async function jaanch(naam, fn) {
    try { await fn(); pass++; console.log(`  ✓ ${naam}`); }
    catch (e) { fail++; failures.push(naam); console.log(`  ✗ ${naam}\n      ${String(e.message).split('\n')[0]}`); }
}

async function main() {
    const testEnv = await initializeTestEnvironment({
        projectId: 'demo-pawanveg-rules',
        storage: {
            rules: fs.readFileSync(path.join(__dirname, '..', 'storage.rules'), 'utf8'),
            host: '127.0.0.1', port: 9199,
        },
    });

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        const s = ctx.storage();
        await uploadString(ref(s, 'images/menu_1.png'), 'menu');
        await uploadString(ref(s, 'profileImage/grahak_1/a.png'), 'apni');
        await uploadString(ref(s, 'driverDocument/driver_1/front.png'), 'aadhaar');
    });

    const anjaan = testEnv.unauthenticatedContext().storage();
    const grahak = testEnv.authenticatedContext('grahak_1').storage();
    const chor = testEnv.authenticatedContext('chor_1').storage();
    const driver = testEnv.authenticatedContext('driver_1').storage();
    const panel = testEnv.authenticatedContext('panel-1', { admin: true, panelAdmin: true }).storage();

    console.log('\n[Storage] ched band');
    await jaanch('🔴 bina login koi file nahi daal sakta', () => assertFails(uploadString(ref(anjaan, 'images/x.png'), 'x')));
    await jaanch('🔴 bina login menu ki photo nahi mita sakta', () => assertFails(deleteObject(ref(anjaan, 'images/menu_1.png'))));
    await jaanch('🔴 login wala bhi kisi aur ki photo par nahi likh sakta', () => assertFails(uploadString(ref(chor, 'images/menu_1.png'), 'ganda')));
    await jaanch('login wala kisi aur ki photo nahi mita sakta', () => assertFails(deleteObject(ref(chor, 'images/menu_1.png'))));
    await jaanch('kisi aur ki profile photo badal nahi sakta', () => assertFails(uploadString(ref(chor, 'profileImage/grahak_1/a.png'), 'x')));
    await jaanch('🔴 driver ke kaagaz (Aadhaar) koi aur nahi padh sakta', () => assertFails(getBytes(ref(chor, 'driverDocument/driver_1/front.png'))));
    await jaanch('driver ke kaagaz bina login nahi dikhte', () => assertFails(getBytes(ref(anjaan, 'driverDocument/driver_1/front.png'))));
    await jaanch('kisi aur ke kaagaz ke folder mein file nahi daal sakta', () => assertFails(uploadString(ref(chor, 'driverDocument/driver_1/nakli.png'), 'x')));

    console.log('\n[Storage] app ka kaam chalta rahe');
    await jaanch('bina login menu ki photo dikhti hai', () => assertSucceeds(getBytes(ref(anjaan, 'images/menu_1.png'))));
    await jaanch('login wala nayi photo daal sakta hai (chat / menu / story)', () => assertSucceeds(uploadString(ref(chor, 'images/nayi_uuid.png'), 'x')));
    await jaanch('apni profile photo badal sakta hai', () => assertSucceeds(uploadString(ref(grahak, 'profileImage/grahak_1/a.png'), 'nayi')));
    await jaanch('coupon ki photo (profileImage/<samay>/) nayi ban sakti hai', () => assertSucceeds(uploadString(ref(chor, 'profileImage/2026-09-30T10:00:00/c.png'), 'x')));
    await jaanch('driver apne kaagaz daal/padh sakta hai', async () => {
        await assertSucceeds(uploadString(ref(driver, 'driverDocument/driver_1/back.png'), 'x'));
        await assertSucceeds(getBytes(ref(driver, 'driverDocument/driver_1/front.png')));
    });
    await jaanch('panel sab kar sakta hai (kaagaz dekhna, photo mitana)', async () => {
        await assertSucceeds(getBytes(ref(panel, 'driverDocument/driver_1/front.png')));
        await assertSucceeds(deleteObject(ref(panel, 'images/menu_1.png')));
    });

    await testEnv.cleanup();
    console.log(`\n  Nateeja: ${pass} theek, ${fail} fail`);
    failures.forEach(f => console.log(`    - ${f}`));
    process.exit(fail ? 1 : 0);
}
main().catch(e => { console.error('Jaanch chal hi nahi payi:', e); process.exit(1); });
