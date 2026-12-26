/**
 * ============================================================================
 *  Firestore ke niyamon ki LOCAL jaanch — emulator par, BINA DEPLOY KIYE
 * ----------------------------------------------------------------------------
 *  KYUN BANA:
 *  Baaki dono tool (test-firestore-rules.js aur test-dukaan-writes.js) asli
 *  pawanveg-test project par chalte hain — yaani niyam pehle DEPLOY karne
 *  padte hain, tabhi jaanch hoti hai. Iska matlab hai ki galat niyam pehle
 *  live ho jaate hain, phir pata chalta hai.
 *
 *  Ye tool emulator par chalta hai. Kuch deploy nahi hota, kisi asli data ko
 *  haath nahi lagta. Niyam badal kar TURANT dekha ja sakta hai ki
 *  (a) chhed band hua ya nahi, aur (b) app ka apna kaam toota to nahi.
 *
 *  Dono baatein zaroori hain — CLAUDE.md mein likha "jaal #0" yahi tha:
 *  niyam kas diye the aur dukaan ka apna app hi bekaar ho gaya tha.
 *
 * ----------------------------------------------------------------------------
 *  CHALANE KA TARIKA (Java chahiye — is PC par hai):
 *
 *      cd "D:\Pawanveg Food With Claude\firebase"
 *      npx firebase emulators:exec --only firestore "node tools/test-rules-local.js"
 * ============================================================================
 */

const fs = require('fs');
const path = require('path');
const {
    initializeTestEnvironment,
    assertFails,
    assertSucceeds,
} = require('@firebase/rules-unit-testing');

const {
    doc, getDoc, setDoc, updateDoc, deleteDoc,
    collection, query, where, getDocs, limit,
} = require('firebase/firestore');

const GRAHAK = 'grahak_1';
const GRAHAK2 = 'grahak_2';
const DUKAAN_MALIK = 'dukaan_malik_1';
const DUKAAN_ID = 'vendor_1';
const DRIVER = 'driver_1';

let pass = 0, fail = 0;
const failures = [];

async function jaanch(naam, fn) {
    try {
        await fn();
        pass++;
        console.log(`  ✓ ${naam}`);
    } catch (e) {
        fail++;
        failures.push(naam);
        console.log(`  ✗ ${naam}`);
        console.log(`      ${String(e.message).split('\n')[0]}`);
    }
}

async function main() {
    const testEnv = await initializeTestEnvironment({
        projectId: 'pawanveg-rules-test',
        firestore: {
            rules: fs.readFileSync(path.join(__dirname, '..', 'firestore.rules'), 'utf8'),
            host: '127.0.0.1',
            port: 8080,
        },
    });

    // ---- Shuruaati data (niyamon se bahar rakh kar) ----
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        await setDoc(doc(db, 'users', GRAHAK), { id: GRAHAK, role: 'customer', wallet_amount: 100, firstName: 'Ram' });
        await setDoc(doc(db, 'users', GRAHAK2), { id: GRAHAK2, role: 'customer', wallet_amount: 50, firstName: 'Shyam' });
        await setDoc(doc(db, 'users', DUKAAN_MALIK), { id: DUKAAN_MALIK, role: 'vendor', vendorID: DUKAAN_ID, firstName: 'Dukaan' });
        await setDoc(doc(db, 'users', DRIVER), { id: DRIVER, role: 'driver', wallet_amount: 0, firstName: 'Driver' });
        await setDoc(doc(db, 'vendors', DUKAAN_ID), {
            id: DUKAAN_ID, author: DUKAAN_MALIK, title: 'Test Dukaan',
            adminCommission: { fix_commission: 10 }, walletAmount: 500, reststatus: true,
        });
        await setDoc(doc(db, 'vendor_products', 'item_1'), { id: 'item_1', vendorID: DUKAAN_ID, name: 'Poha', price: '30' });
        await setDoc(doc(db, 'restaurant_orders', 'order_1'), {
            id: 'order_1', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: DRIVER,
            status: 'Order Placed', totalAmount: 200, payment_method: 'razorpay',
            cashback: { id: 'cb1', cashbackValue: 10 },
        });
        await setDoc(doc(db, 'gift_purchases', 'gift_apna'), {
            id: 'gift_apna', userid: GRAHAK, giftCode: '1111', giftPin: '111', price: 100, redeem: false,
        });
        await setDoc(doc(db, 'gift_purchases', 'gift_kisi_aur_ka'), {
            id: 'gift_kisi_aur_ka', userid: GRAHAK2, giftCode: '2222', giftPin: '222', price: 500, redeem: false,
        });
        await setDoc(doc(db, 'restaurant_orders', 'order_chalu'), {
            id: 'order_chalu', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: DRIVER,
            status: 'Order Shipped', totalAmount: 200, payment_method: 'cod',
        });
        await setDoc(doc(db, 'restaurant_orders', 'order_poora'), {
            id: 'order_poora', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: DRIVER,
            status: 'Order Completed', totalAmount: 300, payment_method: 'razorpay',
        });
        await setDoc(doc(db, 'restaurant_orders', 'order_grahak_cancel'), {
            id: 'order_grahak_cancel', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Cancelled', totalAmount: 300, payment_method: 'razorpay',
        });
        await setDoc(doc(db, 'restaurant_orders', 'order_accepted'), {
            id: 'order_accepted', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Accepted', totalAmount: 300, payment_method: 'razorpay',
        });
        await setDoc(doc(db, 'restaurant_orders', 'order_driver_ko_poocha'), {
            id: 'order_driver_ko_poocha', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            driverRequestedTo: DRIVER, status: 'Driver Pending', totalAmount: 300, payment_method: 'cod',
            deliveryCharge: '30', tip_amount: '0',
        });
        await setDoc(doc(db, 'users', 'driver_2'), { id: 'driver_2', role: 'driver', wallet_amount: -500, firstName: 'Karzdar' });
        await setDoc(doc(db, 'users', 'naya_dukaan'), { id: 'naya_dukaan', role: 'vendor', vendorID: '', wallet_amount: 0 });
        await setDoc(doc(db, 'vendors', 'vendor_naya'), { id: 'vendor_naya', author: 'naya_dukaan', title: 'Nayi' });
        await setDoc(doc(db, 'withdraw_method', 'wm_driver'), { id: 'wm_driver', userId: DRIVER, upi: 'driver@upi' });
        await setDoc(doc(db, 'cashback_redeem', 'cr_1'), { id: 'cr_1', userId: GRAHAK, cashbackId: 'cb1', orderId: 'order_1' });
        await setDoc(doc(db, 'settings', 'emailSetting'), { host: 'smtp', password: 'gupt' });
        await setDoc(doc(db, 'settings', 'globalSettings'), { app_customer_color: '#F00000' });
        await setDoc(doc(db, 'chat_driver', 'c1', 'thread', 'm1'), { text: 'hi' });
        await setDoc(doc(db, 'restaurant_orders', 'order_cod'), {
            id: 'order_cod', authorID: GRAHAK, vendorID: DUKAAN_ID,
            status: 'Order Placed', totalAmount: 200, payment_method: 'cod',
        });
    });

    const grahak = testEnv.authenticatedContext(GRAHAK).firestore();
    const grahak2 = testEnv.authenticatedContext(GRAHAK2).firestore();
    const dukaan = testEnv.authenticatedContext(DUKAAN_MALIK).firestore();
    const driver = testEnv.authenticatedContext(DRIVER).firestore();
    const admin = testEnv.authenticatedContext('admin_1', { admin: true }).firestore();

    // =======================================================================
    console.log('\n[A] Naye chhed — ye ab BAND hone chahiye');
    // =======================================================================

    await jaanch('grahak apne user record par vendorID nahi likh sakta (dukaan ka maalik banna)', () =>
        assertFails(updateDoc(doc(grahak, 'users', GRAHAK), { vendorID: DUKAAN_ID })));

    await jaanch('grahak apna role nahi badal sakta', () =>
        assertFails(updateDoc(doc(grahak, 'users', GRAHAK), { role: 'vendor' })));

    await jaanch('grahak apne order ka totalAmount nahi badal sakta (nakli refund)', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'order_1'), { totalAmount: 50000 })));

    // cashback ab rules mein NAHI pakda jaata — app ka model use har save par
    // naye sire se banata hai, rules se pakadne par accept hi atak jaata tha
    // (30 Sep 2026). Iski jaanch walletCredits.js ko server par karni hai.

    // Asli chaal: COD ka order tha (paisa diya hi nahi), use "online" dikha kar
    // cancel kar do -> refund.js poora paisa wallet mein daal dega.
    // (Alag order par jaanch rahe hain kyunki niyam "value badli ya nahi" dekhta
    //  hai — wahi value dobara likhne se kuch badla hi nahi maana jaata.)
    await jaanch('grahak COD order ko "online" nahi dikha sakta (nakli refund)', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'order_cod'), { payment_method: 'razorpay' })));

    await jaanch('grahak khud order "Order Completed" nahi kar sakta', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'order_1'), { status: 'Order Completed' })));

    await jaanch('grahak apne order ko delete nahi kar sakta', () =>
        assertFails(deleteDoc(doc(grahak, 'restaurant_orders', 'order_1'))));

    await jaanch('doosra grahak kisi aur ka order nahi padh sakta', () =>
        assertFails(getDoc(doc(grahak2, 'restaurant_orders', 'order_1'))));

    // =======================================================================
    console.log('\n[B] App ka apna kaam — ye CHALTA rehna chahiye');
    // =======================================================================

    await jaanch('grahak apna order cancel kar sakta hai', () =>
        assertSucceeds(updateDoc(doc(grahak, 'restaurant_orders', 'order_1'), { status: 'Order Cancelled' })));

    await jaanch('grahak apna naam/phone badal sakta hai', () =>
        assertSucceeds(updateDoc(doc(grahak, 'users', GRAHAK), { firstName: 'Ram Kumar', phoneNumber: '9000000011' })));

    await jaanch('grahak naya order bana sakta hai', () =>
        assertSucceeds(setDoc(doc(grahak, 'restaurant_orders', 'order_naya'), {
            id: 'order_naya', authorID: GRAHAK, vendorID: DUKAAN_ID,
            status: 'Order Placed', totalAmount: 150, payment_method: 'cod',
        })));

    await jaanch('grahak apne order padh sakta hai', () =>
        assertSucceeds(getDoc(doc(grahak, 'restaurant_orders', 'order_1'))));

    await jaanch('grahak bina login menu dekh sakta hai (vendor_products)', () =>
        assertSucceeds(getDoc(doc(testEnv.unauthenticatedContext().firestore(), 'vendor_products', 'item_1'))));

    await jaanch('dukaan apne order ki poori list padh sakti hai (query)', () =>
        assertSucceeds(getDocs(query(collection(dukaan, 'restaurant_orders'), where('vendorID', '==', DUKAAN_ID)))));

    await jaanch('dukaan order accept kar sakti hai', () =>
        assertSucceeds(updateDoc(doc(dukaan, 'restaurant_orders', 'order_naya'), { status: 'Order Accepted' })));

    await jaanch('dukaan apna menu ka item badal sakti hai', () =>
        assertSucceeds(updateDoc(doc(dukaan, 'vendor_products', 'item_1'), { price: '35' })));

    await jaanch('dukaan apni working hours / khuli-band badal sakti hai', () =>
        assertSucceeds(updateDoc(doc(dukaan, 'vendors', DUKAAN_ID), { reststatus: false })));

    await jaanch('driver apna order padh sakta hai', () =>
        assertSucceeds(getDoc(doc(driver, 'restaurant_orders', 'order_1'))));

    // order_1 upar grahak cancel kar chuka hai — khatam hue order ka status ab
    // koi nahi badal sakta (neeche [E] mein). Isliye yahan chalta hua order.
    await jaanch('driver order ka status badal sakta hai', () =>
        assertSucceeds(updateDoc(doc(driver, 'restaurant_orders', 'order_chalu'), { status: 'In Transit' })));

    // =======================================================================
    console.log('\n[C] Purane taale — abhi bhi lage hone chahiye');
    // =======================================================================

    await jaanch('dukaan apna adminCommission nahi badal sakti', () =>
        assertFails(updateDoc(doc(dukaan, 'vendors', DUKAAN_ID), { adminCommission: { fix_commission: 0 } })));

    await jaanch('dukaan apna walletAmount nahi badal sakti', () =>
        assertFails(updateDoc(doc(dukaan, 'vendors', DUKAAN_ID), { walletAmount: 99999 })));

    await jaanch('grahak kisi aur ka user record nahi likh sakta', () =>
        assertFails(updateDoc(doc(grahak, 'users', GRAHAK2), { firstName: 'Hack' })));

    await jaanch('grahak wallet collection mein khud entry nahi daal sakta', () =>
        assertFails(setDoc(doc(grahak, 'wallet', 'nakli'), { user_id: GRAHAK, amount: 5000 })));

    await jaanch('grahak order_timings nahi padh sakta', () =>
        assertFails(getDoc(doc(grahak, 'order_timings', 'order_1'))));

    await jaanch('admin sab kar sakta hai (panel ka kaam na ruke)', () =>
        assertSucceeds(updateDoc(doc(admin, 'restaurant_orders', 'order_1'), { totalAmount: 250 })));

    // =======================================================================
    console.log('\n[D] Wallet — sabse badi khaami, ab band');
    // =======================================================================

    await jaanch('🔴 grahak apna wallet_amount KHUD nahi badal sakta', () =>
        assertFails(updateDoc(doc(grahak, 'users', GRAHAK), { wallet_amount: 1000000 })));

    await jaanch('grahak naam badalte waqt bhi wallet nahi ghusa sakta', () =>
        assertFails(updateDoc(doc(grahak, 'users', GRAHAK), { firstName: 'Ram', wallet_amount: 999 })));

    await jaanch('naam akela badalna abhi bhi chalta hai (app na toote)', () =>
        assertSucceeds(updateDoc(doc(grahak, 'users', GRAHAK), { firstName: 'Ram Prasad' })));

    await jaanch('grahak doosre ka gift card nahi padh sakta (code+pin churana)', () =>
        assertFails(getDoc(doc(grahak, 'gift_purchases', 'gift_kisi_aur_ka'))));

    await jaanch('grahak apna gift card padh sakta hai', () =>
        assertSucceeds(getDoc(doc(grahak, 'gift_purchases', 'gift_apna'))));

    await jaanch('grahak gift card par "redeem" ka nishaan khud nahi laga sakta', () =>
        assertFails(updateDoc(doc(grahak, 'gift_purchases', 'gift_apna'), { redeem: true })));


    // =======================================================================
    console.log('\n[E] 30 Sep 2026 audit ke ched — ab BAND hone chahiye');
    // =======================================================================
    const anjaan = testEnv.unauthenticatedContext().firestore();
    const driver2 = testEnv.authenticatedContext('driver_2').firestore();
    const nayaDukaan = testEnv.authenticatedContext('naya_dukaan').firestore();
    const chor = testEnv.authenticatedContext('chor_1').firestore();
    const panelPurana = testEnv.authenticatedContext('panel-1', { panelAdmin: true }).firestore();

    await jaanch('🔴 grahak seedha "Order Cancelled" order nahi bana sakta (nakli refund)', () =>
        assertFails(setDoc(doc(grahak, 'restaurant_orders', 'nakli_1'), {
            id: 'nakli_1', authorID: GRAHAK, vendorID: DUKAAN_ID,
            status: 'Order Cancelled', totalAmount: 50000, payment_method: 'razorpay' })));
    await jaanch('🔴 grahak seedha "Order Completed" order nahi bana sakta (nakli cashback)', () =>
        assertFails(setDoc(doc(grahak, 'restaurant_orders', 'nakli_2'), {
            id: 'nakli_2', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: GRAHAK,
            status: 'Order Completed', totalAmount: 500, payment_method: 'cod',
            cashback: { cashbackValue: 5000 } })));
    await jaanch('grahak naye order par pehle se driver nahi likh sakta', () =>
        assertFails(setDoc(doc(grahak, 'restaurant_orders', 'nakli_3'), {
            id: 'nakli_3', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: GRAHAK,
            status: 'Order Placed', totalAmount: 500, payment_method: 'cod' })));
    await jaanch('naya order jisme driverID: null ho — chalta hai (app yahi bhejta hai)', () =>
        assertSucceeds(setDoc(doc(grahak, 'restaurant_orders', 'order_null_driver'), {
            id: 'order_null_driver', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Placed', totalAmount: 150, payment_method: 'cod' })));
    await jaanch('🔴 grahak POORA HO CHUKA order cancel nahi kar sakta', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'order_poora'), { status: 'Order Cancelled' })));
    await jaanch('grahak dukaan ke accept karne ke baad cancel nahi kar sakta', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'order_accepted'), { status: 'Order Cancelled' })));
    await jaanch('🔴 dukaan grahak ke CANCEL kiye order ko accept nahi kar sakti', () =>
        assertFails(updateDoc(doc(dukaan, 'restaurant_orders', 'order_grahak_cancel'), { status: 'Order Accepted' })));
    await jaanch('🔴 driver cancel hue order ko "In Transit" nahi kar sakta', () =>
        assertFails(updateDoc(doc(driver, 'restaurant_orders', 'order_1'), { status: 'In Transit' })));
    await jaanch('driver poore order ka status dobara nahi chhed sakta', () =>
        assertFails(updateDoc(doc(driver, 'restaurant_orders', 'order_poora'), { status: 'In Transit' })));
    await jaanch('purani copy wahi status dobara likhe (kuch na badle) — chalta hai', () =>
        assertSucceeds(updateDoc(doc(driver, 'restaurant_orders', 'order_poora'), { status: 'Order Completed' })));
    await jaanch('🔴 driver COD order par doorQrPaid: true nahi likh sakta', () =>
        assertFails(updateDoc(doc(driver, 'restaurant_orders', 'order_chalu'), { doorQrPaid: true })));
    await jaanch('driver apna deliveryCharge nahi badha sakta', () =>
        assertFails(updateDoc(doc(driver, 'restaurant_orders', 'order_chalu'), { deliveryCharge: '5000' })));
    await jaanch('driver tip nahi badha sakta', () =>
        assertFails(updateDoc(doc(driver, 'restaurant_orders', 'order_chalu'), { tip_amount: '5000' })));
    await jaanch('dukaan order par adminCommission 0 nahi kar sakti', () =>
        assertFails(updateDoc(doc(dukaan, 'restaurant_orders', 'order_accepted'), { adminCommission: '0' })));
    // products bhi rules se nahi pakde jaate — upar cashback wali wajah.
    await jaanch('dukaan "Koi item nahi hai?" (itemHatao) likh sakti hai', () =>
        assertSucceeds(updateDoc(doc(dukaan, 'restaurant_orders', 'order_accepted'), { itemHatao: ['line_1'] })));
    await jaanch('driver order accept kar sakta hai (driverID khaali -> apna)', () =>
        assertSucceeds(updateDoc(doc(driver, 'restaurant_orders', 'order_driver_ko_poocha'), {
            status: 'Driver Accepted', driverID: DRIVER })));
    await jaanch('driver order par kisi aur ka driverID nahi likh sakta', () =>
        assertFails(updateDoc(doc(driver, 'restaurant_orders', 'order_chalu'), { driverID: 'driver_2' })));
    await jaanch('dukaan apna driver bhej sakti hai (self delivery)', () =>
        assertSucceeds(updateDoc(doc(dukaan, 'restaurant_orders', 'order_accepted'), { driverID: DRIVER })));

    await jaanch('🔴 driver apna perParcelRate nahi badal sakta', () =>
        assertFails(updateDoc(doc(driver, 'users', DRIVER), { perParcelRate: 5000 })));
    await jaanch('driver apna driverEarningType nahi badal sakta', () =>
        assertFails(updateDoc(doc(driver, 'users', DRIVER), { driverEarningType: 'affiliate' })));
    await jaanch('driver khud isDocumentVerify: true nahi kar sakta', () =>
        assertFails(updateDoc(doc(driver, 'users', DRIVER), { isDocumentVerify: true })));
    await jaanch('driver apni location likh sakta hai (app ka roz ka kaam)', () =>
        assertSucceeds(updateDoc(doc(driver, 'users', DRIVER), { location: { latitude: 22.7, longitude: 74.5 }, rotation: 10 })));

    await jaanch('🔴 naya record 10 lakh wallet ke saath nahi ban sakta', () =>
        assertFails(setDoc(doc(chor, 'users', 'chor_1'), { id: 'chor_1', role: 'customer', wallet_amount: 1000000 })));
    await jaanch('🔴 naya record kisi aur ki dukaan ke vendorID ke saath nahi ban sakta', () =>
        assertFails(setDoc(doc(chor, 'users', 'chor_1'), { id: 'chor_1', role: 'vendor', vendorID: DUKAAN_ID, wallet_amount: 0 })));
    await jaanch('naya record role "admin" ke saath nahi ban sakta', () =>
        assertFails(setDoc(doc(chor, 'users', 'chor_1'), { id: 'chor_1', role: 'admin', wallet_amount: 0 })));
    await jaanch('naya record perParcelRate ke saath nahi ban sakta', () =>
        assertFails(setDoc(doc(chor, 'users', 'chor_1'), { id: 'chor_1', role: 'driver', wallet_amount: 0, perParcelRate: 5000 })));
    await jaanch('aam naya grahak ban sakta hai (signup na toote)', () =>
        assertSucceeds(setDoc(doc(chor, 'users', 'chor_1'), { id: 'chor_1', role: 'customer', wallet_amount: 0, firstName: 'Naya' })));
    await jaanch('karz wala driver (wallet minus) apna record nahi mita sakta', () =>
        assertFails(deleteDoc(doc(driver2, 'users', 'driver_2'))));
    await jaanch('grahak apna account mita sakta hai (Play ki shart)', () =>
        assertSucceeds(deleteDoc(doc(chor, 'users', 'chor_1'))));
    await jaanch('nayi dukaan apne user par apna vendorID jod sakti hai (signup)', () =>
        assertSucceeds(updateDoc(doc(nayaDukaan, 'users', 'naya_dukaan'), { vendorID: 'vendor_naya' })));
    await jaanch('...par uske baad kisi aur dukaan ka id nahi', () =>
        assertFails(updateDoc(doc(nayaDukaan, 'users', 'naya_dukaan'), { vendorID: DUKAAN_ID })));
    await jaanch('Google login: bina login email se 1 user dhoondhna chalta hai', () =>
        assertSucceeds(getDocs(query(collection(anjaan, 'users'), where('email', '==', 'a@b.com'), limit(1)))));
    await jaanch('bina login saare users ki list nahi', () =>
        assertFails(getDocs(query(collection(anjaan, 'users'), where('role', '==', 'customer')))));

    await jaanch('🔴 grahak kisi driver ki bank/UPI details nahi padh sakta', () =>
        assertFails(getDoc(doc(grahak, 'withdraw_method', 'wm_driver'))));
    await jaanch('🔴 grahak kisi driver ki UPI apni se nahi badal sakta', () =>
        assertFails(updateDoc(doc(grahak, 'withdraw_method', 'wm_driver'), { upi: 'chor@upi' })));
    await jaanch('driver apni UPI padh sakta hai (query userId se)', () =>
        assertSucceeds(getDocs(query(collection(driver, 'withdraw_method'), where('userId', '==', DRIVER)))));
    await jaanch('driver apni UPI badal sakta hai', () =>
        assertSucceeds(updateDoc(doc(driver, 'withdraw_method', 'wm_driver'), { upi: 'naya@upi' })));

    await jaanch('grahak apna cashback_redeem mita kar hadd dobara nahi khol sakta', () =>
        assertFails(deleteDoc(doc(grahak, 'cashback_redeem', 'cr_1'))));
    await jaanch('grahak nayi cashback_redeem entry bana sakta hai', () =>
        assertSucceeds(setDoc(doc(grahak, 'cashback_redeem', 'cr_2'), { id: 'cr_2', userId: GRAHAK, cashbackId: 'cb1' })));
    await jaanch('dukaan reject par cashback_redeem mita sakti hai', () =>
        assertSucceeds(deleteDoc(doc(dukaan, 'cashback_redeem', 'cr_1'))));

    await jaanch('🔴 bina login email ka password (settings/emailSetting) nahi dikhta', () =>
        assertFails(getDoc(doc(anjaan, 'settings', 'emailSetting'))));
    await jaanch('bina login splash wali setting dikhti hai', () =>
        assertSucceeds(getDoc(doc(anjaan, 'settings', 'globalSettings'))));
    await jaanch('driver ki chat (chat_driver/.../thread) chalti hai', () =>
        assertSucceeds(getDoc(doc(driver, 'chat_driver', 'c1', 'thread', 'm1'))));
    await jaanch('purana panel token (sirf panelAdmin) bhi sab kar sakta hai', () =>
        assertSucceeds(updateDoc(doc(panelPurana, 'restaurant_orders', 'order_poora'), { status: 'Order Cancelled' })));
    await jaanch('panel bina naam wali collection bhi padh sakta hai (razorpay_intents)', () =>
        assertSucceeds(getDoc(doc(admin, 'razorpay_intents', 'x'))));
    await jaanch('grahak bina naam wali collection nahi padh sakta', () =>
        assertFails(getDoc(doc(grahak, 'razorpay_intents', 'x'))));


    // =======================================================================
    console.log('\n[F] App ka ASLI tareeka — model gayab field bharta hai, poora set() karta hai');
    //  30 Sep 2026: yahi na jaanchne se live par accept aur driver ka splash atka.
    // =======================================================================
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        // Panel ka banaya purana driver — isDocumentVerify/isAutoVerify/role/vendorID hai hi nahi
        await setDoc(doc(db, 'users', 'driver_purana'), { id: 'driver_purana', firstName: 'Purana', wallet_amount: -120, active: true });
        // Order jisme deliveryCharge khaali, tip null, aur server ka hataayeGayeItem
        await setDoc(doc(db, 'restaurant_orders', 'order_asli'), {
            id: 'order_asli', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Placed', totalAmount: 180, payment_method: 'cod',
            deliveryCharge: '', tip_amount: null, cashback: null, adminCommission: '10',
            adminCommissionType: 'Percent', couponId: '', discount: 0,
            hataayeGayeItem: ['line_9'], products: [{ id: 'p1', price: '60', quantity: 3 }],
        });
        await setDoc(doc(db, 'restaurant_orders', 'order_asli_driver'), {
            id: 'order_asli_driver', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            driverRequestedTo: 'driver_purana', status: 'Driver Pending', totalAmount: 180,
            payment_method: 'cod', deliveryCharge: '30', tip_amount: '', adminCommission: '10',
        });
    });
    const driverPurana = testEnv.authenticatedContext('driver_purana').firestore();

    await jaanch('purana driver splash par updateUser (merge, model ke default) kar sakta hai', () =>
        assertSucceeds(setDoc(doc(driverPurana, 'users', 'driver_purana'), {
            id: 'driver_purana', firstName: 'Purana', fcmToken: 'tok', role: 'user',
            isDocumentVerify: false, isAutoVerify: null, vendorID: '', active: true,
        }, { merge: true })));
    await jaanch('...par wahi driver isDocumentVerify: true nahi kar sakta', () =>
        assertFails(setDoc(doc(driverPurana, 'users', 'driver_purana'), { isDocumentVerify: true }, { merge: true })));
    await jaanch('dukaan poora order set() se accept kar sakti hai (model ne "0.0" bhara, hataayeGayeItem mita)', () =>
        assertSucceeds(setDoc(doc(dukaan, 'restaurant_orders', 'order_asli'), {
            id: 'order_asli', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Accepted', totalAmount: 180, payment_method: 'cod',
            deliveryCharge: '0.0', tip_amount: '0.0', cashback: null, adminCommission: '10',
            adminCommissionType: 'Percent', couponId: '', discount: 0,
            products: [{ id: 'p1', price: '60', quantity: 3, extras: [] }],
            estimatedTimeToPrepare: '00:20',
        })));
    await jaanch('driver poora order set() se accept kar sakta hai (tip "" -> "0.0")', () =>
        assertSucceeds(setDoc(doc(driverPurana, 'restaurant_orders', 'order_asli_driver'), {
            id: 'order_asli_driver', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: 'driver_purana',
            driverRequestedTo: 'driver_purana', status: 'Driver Accepted', totalAmount: 180,
            payment_method: 'cod', deliveryCharge: '30', tip_amount: '0.0', adminCommission: '10',
            cashback: null,
        })));
    await jaanch('...par set() mein deliveryCharge badha nahi sakta', () =>
        assertFails(setDoc(doc(driverPurana, 'restaurant_orders', 'order_asli_driver'), {
            id: 'order_asli_driver', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: 'driver_purana',
            driverRequestedTo: 'driver_purana', status: 'In Transit', totalAmount: 180,
            payment_method: 'cod', deliveryCharge: '300', tip_amount: '0.0', adminCommission: '10',
        })));
    await jaanch('...aur set() mein doorQrPaid: true nahi likh sakta', () =>
        assertFails(setDoc(doc(driverPurana, 'restaurant_orders', 'order_asli_driver'), {
            id: 'order_asli_driver', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: 'driver_purana',
            driverRequestedTo: 'driver_purana', status: 'In Transit', totalAmount: 180,
            payment_method: 'cod', deliveryCharge: '30', tip_amount: '0.0', adminCommission: '10',
            doorQrPaid: true,
        })));
    await jaanch('naya grahak signup — model isAutoVerify: null, isDocumentVerify: false bhejta hai', () =>
        assertSucceeds(setDoc(doc(testEnv.authenticatedContext('naya_grahak').firestore(), 'users', 'naya_grahak'), {
            id: 'naya_grahak', role: 'customer', wallet_amount: 0, isAutoVerify: null,
            isDocumentVerify: false, vendorID: '', firstName: 'N',
        })));
    // 12 Dec 2026 (A6): bina setting (= verification chalu) isDocumentVerify:true mana
    await jaanch('🔴 verification chalu: naya driver signup isDocumentVerify: true nahi likh sakta', () =>
        assertFails(setDoc(doc(testEnv.authenticatedContext('naya_driver').firestore(), 'users', 'naya_driver'), {
            id: 'naya_driver', role: 'driver', wallet_amount: 0, isAutoVerify: null,
            isDocumentVerify: true, vendorID: '', firstName: 'D',
        })));

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        await setDoc(doc(ctx.firestore(), 'payouts', 'po_1'), { id: 'po_1', vendorID: DUKAAN_ID, amount: 500, paidDate: 1 });
    });
    await jaanch('dukaan apni payout history (vendorID = dukaan ka id) padh sakti hai', () =>
        assertSucceeds(getDocs(query(collection(dukaan, 'payouts'), where('vendorID', '==', DUKAAN_ID)))));
    await jaanch('grahak dukaan ki payout history nahi padh sakta', () =>
        assertFails(getDocs(query(collection(grahak, 'payouts'), where('vendorID', '==', DUKAAN_ID)))));

    // ------------------------------------------------------------------
    //  4 Oct 2026 — teen naye pehre (feature jaanch se nikle)
    // ------------------------------------------------------------------
    const signupKaro = (uid, role) => setDoc(doc(testEnv.authenticatedContext(uid).firestore(), 'users', uid), {
        id: uid, role, wallet_amount: 0, isAutoVerify: true, isDocumentVerify: false, vendorID: '', firstName: 'N',
    });
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        await setDoc(doc(ctx.firestore(), 'settings', 'document_verification_settings'),
            { isDriverVerification: false, isRestaurantVerification: false });
    });
    await jaanch('🔴 verification band: naya driver isAutoVerify:true ke saath signup kar sakta hai (app yahi bhejta hai)', () =>
        assertSucceeds(signupKaro('sv_driver_1', 'driver')));
    await jaanch('verification band: naya driver isDocumentVerify:true ke saath signup kar sakta hai (app yahi bhejta hai)', () =>
        assertSucceeds(setDoc(doc(testEnv.authenticatedContext('sv_driver_dv').firestore(), 'users', 'sv_driver_dv'), {
            id: 'sv_driver_dv', role: 'driver', wallet_amount: 0, isAutoVerify: true,
            isDocumentVerify: true, vendorID: '', firstName: 'D',
        })));
    await jaanch('🔴 verification band: nayi dukaan isAutoVerify:true ke saath signup kar sakti hai', () =>
        assertSucceeds(signupKaro('sv_vendor_1', 'vendor')));
    await jaanch('grahak khud isAutoVerify:true nahi likh sakta (uske liye verification hoti hi nahi)', () =>
        assertFails(signupKaro('sv_grahak_1', 'customer')));
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        await setDoc(doc(ctx.firestore(), 'settings', 'document_verification_settings'),
            { isDriverVerification: true, isRestaurantVerification: true });
    });
    await jaanch('verification chalu: driver khud ko verified (isAutoVerify:true) nahi likh sakta', () =>
        assertFails(signupKaro('sv_driver_2', 'driver')));
    await jaanch('verification chalu: dukaan khud ko verified nahi likh sakti', () =>
        assertFails(signupKaro('sv_vendor_2', 'vendor')));

    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        await setDoc(doc(db, 'restaurant_orders', 'o4_grahak'), {
            id: 'o4_grahak', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Placed', totalAmount: 200, payment_method: 'cod', deliveryCharge: '30', tip_amount: '0',
        });
        await setDoc(doc(db, 'restaurant_orders', 'o4_dukaan'), {
            id: 'o4_dukaan', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Accepted', totalAmount: 200, payment_method: 'cod', deliveryCharge: '30', tip_amount: '0',
        });
    });
    await jaanch('🔴 grahak apne order par khud ko driver (driverID) nahi likh sakta', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'o4_grahak'), { driverID: GRAHAK })));
    await jaanch('🔴 grahak cancelFoodMade:true likh kar cancel nahi kar sakta (dukaan ko muft kamai)', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'o4_grahak'), { status: 'Order Cancelled', cancelFoodMade: true })));
    await jaanch('grahak ab bhi "Order Placed" par aam cancel kar sakta hai', () =>
        assertSucceeds(updateDoc(doc(grahak, 'restaurant_orders', 'o4_grahak'), { status: 'Order Cancelled' })));
    await jaanch('naya order cancelFoodMade:true ke saath nahi ban sakta', () =>
        assertFails(setDoc(doc(grahak, 'restaurant_orders', 'o4_nakli'), {
            id: 'o4_nakli', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Placed', totalAmount: 200, payment_method: 'cod', cancelFoodMade: true,
        })));
    await jaanch('dukaan cancelFoodMade likh sakti hai', () =>
        assertSucceeds(updateDoc(doc(dukaan, 'restaurant_orders', 'o4_dukaan'), { cancelFoodMade: true })));
    await jaanch('🔴 grahak itemHatao nahi likh sakta (sirf dukaan)', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'o4_dukaan'), { itemHatao: ['x'] })));

    // referral
    await jaanch('signup par referral record ban sakta hai (kisi aur ne bulaya)', () =>
        assertSucceeds(setDoc(doc(grahak, 'referral', GRAHAK), { id: GRAHAK, referralBy: GRAHAK2, referralCode: 'AB12' })));
    await jaanch('🔴 referralBy baad mein badal nahi sakte', () =>
        assertFails(updateDoc(doc(grahak, 'referral', GRAHAK), { referralBy: 'dost_ka_uid' })));
    await jaanch('🔴 khud ko referralBy nahi likh sakte', () =>
        assertFails(setDoc(doc(testEnv.authenticatedContext('naya_g').firestore(), 'referral', 'naya_g'),
            { id: 'naya_g', referralBy: 'naya_g', referralCode: 'CD34' })));
    await jaanch('bina referral wala signup (referralBy khaali) chalta hai', () =>
        assertSucceeds(setDoc(doc(testEnv.authenticatedContext('naya_g2').firestore(), 'referral', 'naya_g2'),
            { id: 'naya_g2', referralBy: '', referralCode: 'EF56' })));

    // ---- naya partner / rider: active = manzoori (8 Oct 2026) ----
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        const db = ctx.firestore();
        await setDoc(doc(db, 'settings', 'DriverNearBy'), { auto_approve_driver: false });
        await setDoc(doc(db, 'settings', 'restaurant'), { auto_approve_restaurant: false });
        await setDoc(doc(db, 'settings', 'document_verification_settings'), { isDriverVerification: false, isRestaurantVerification: false });
        await setDoc(doc(db, 'users', 'pending_rider'), { id: 'pending_rider', role: 'driver', active: false, applicationStatus: 'pending', wallet_amount: 0 });
    });
    const naya_r = testEnv.authenticatedContext('naya_rider').firestore();
    const naya_d = testEnv.authenticatedContext('naya_vendor').firestore();
    const pending = testEnv.authenticatedContext('pending_rider').firestore();
    await jaanch('naya rider active:false ke saath ban sakta hai', () =>
        assertSucceeds(setDoc(doc(naya_r, 'users', 'naya_rider'), { id: 'naya_rider', role: 'driver', active: false, isAutoVerify: true, wallet_amount: 0 })));
    await jaanch('🔴 naya rider khud active:true nahi bana sakta (auto-approve band)', () =>
        assertFails(setDoc(doc(testEnv.authenticatedContext('naya_rider2').firestore(), 'users', 'naya_rider2'), { id: 'naya_rider2', role: 'driver', active: true, wallet_amount: 0 })));
    await jaanch('🔴 nayi dukaan khud active:true nahi bana sakti', () =>
        assertFails(setDoc(doc(naya_d, 'users', 'naya_vendor'), { id: 'naya_vendor', role: 'vendor', active: true, wallet_amount: 0 })));
    await jaanch('grahak active:true ke saath signup kar sakta hai', () =>
        assertSucceeds(setDoc(doc(testEnv.authenticatedContext('naya_grahak9').firestore(), 'users', 'naya_grahak9'), { id: 'naya_grahak9', role: 'customer', active: true, wallet_amount: 0 })));
    await jaanch('purana grahak (active field nahi) active:true likh sakta hai', () =>
        assertSucceeds(setDoc(doc(testEnv.authenticatedContext('naya_grahak').firestore(), 'users', 'naya_grahak'), { id: 'naya_grahak', role: 'customer', active: true, wallet_amount: 0 }, { merge: true })));
    await jaanch('🔴 pending rider apna active:true nahi kar sakta', () =>
        assertFails(updateDoc(doc(pending, 'users', 'pending_rider'), { active: true })));
    await jaanch('pending rider gaadi + submit likh sakta hai', () =>
        assertSucceeds(updateDoc(doc(pending, 'users', 'pending_rider'), { carName: 'Bike', carNumber: 'MP45AB1234', applicationSubmittedAt: new Date() })));
    await jaanch('pending rider poora record (active:false wahi) merge kar sakta hai', () =>
        assertSucceeds(setDoc(doc(pending, 'users', 'pending_rider'), { id: 'pending_rider', role: 'driver', active: false, fcmToken: 'x' }, { merge: true })));
    await jaanch('purana driver apna naam badal sakta hai (active chhua nahi)', () =>
        assertSucceeds(updateDoc(doc(driver, 'users', DRIVER), { firstName: 'Driver Ji' })));
    await jaanch('admin rider ko active kar sakta hai', () =>
        assertSucceeds(updateDoc(doc(admin, 'users', 'pending_rider'), { active: true })));
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        await setDoc(doc(ctx.firestore(), 'settings', 'DriverNearBy'), { auto_approve_driver: true });
    });
    await jaanch('auto-approve chalu ho to naya rider active:true ban sakta hai', () =>
        assertSucceeds(setDoc(doc(testEnv.authenticatedContext('naya_rider3').firestore(), 'users', 'naya_rider3'), { id: 'naya_rider3', role: 'driver', active: true, wallet_amount: 0 })));

    // ---- rider ka kharcha (8 Oct 2026) ----
    const kharcha = { id: 'k1', driverId: DRIVER, driverName: 'Driver', amount: 200, note: 'Paid shop', status: 'pending', createdAt: new Date() };
    await jaanch('driver apni kharche ki request bana sakta hai', () =>
        assertSucceeds(setDoc(doc(driver, 'driver_expenses', 'k1'), kharcha)));
    await jaanch('driver apni request padh sakta hai', () =>
        assertSucceeds(getDoc(doc(driver, 'driver_expenses', 'k1'))));
    await jaanch('driver apni list (driverId se) padh sakta hai', () =>
        assertSucceeds(getDocs(query(collection(driver, 'driver_expenses'), where('driverId', '==', DRIVER)))));
    await jaanch('🔴 driver khud approved nahi kar sakta', () =>
        assertFails(updateDoc(doc(driver, 'driver_expenses', 'k1'), { status: 'approved' })));
    await jaanch('🔴 driver seedha approved request nahi bana sakta', () =>
        assertFails(setDoc(doc(driver, 'driver_expenses', 'k2'), { ...kharcha, id: 'k2', status: 'approved' })));
    await jaanch('🔴 kisi aur driver ke naam request nahi', () =>
        assertFails(setDoc(doc(driver, 'driver_expenses', 'k3'), { ...kharcha, id: 'k3', driverId: 'driver_2' })));
    await jaanch('🔴 grahak kharcha request nahi bana sakta', () =>
        assertFails(setDoc(doc(grahak, 'driver_expenses', 'k4'), { ...kharcha, id: 'k4', driverId: GRAHAK })));
    await jaanch('🔴 grahak driver ki request nahi padh sakta', () =>
        assertFails(getDoc(doc(grahak, 'driver_expenses', 'k1'))));
    await jaanch('🔴 minus/zero rakam nahi', () =>
        assertFails(setDoc(doc(driver, 'driver_expenses', 'k5'), { ...kharcha, id: 'k5', amount: -50 })));
    await jaanch('admin approve kar sakta hai', () =>
        assertSucceeds(updateDoc(doc(admin, 'driver_expenses', 'k1'), { status: 'approved' })));

    // ---- 14 Oct 2026: live dispatch `pendingDriverId` likhta hai, `driverRequestedTo` nahi ----
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        await setDoc(doc(ctx.firestore(), 'restaurant_orders', 'order_pending_driver'), {
            id: 'order_pending_driver', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            pendingDriverId: DRIVER, status: 'Driver Pending', totalAmount: 225, payment_method: 'cod',
            deliveryCharge: '35.0', tip_amount: '0.0', adminCommission: '10',
        });
        await setDoc(doc(ctx.firestore(), 'restaurant_orders', 'order_grahak_chaal'), {
            id: 'order_grahak_chaal', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: null,
            status: 'Order Accepted', totalAmount: 225, payment_method: 'cod',
        });
    });
    await jaanch('jise pendingDriverId se poocha, wo driver order padh sakta hai', () =>
        assertSucceeds(getDoc(doc(driver, 'restaurant_orders', 'order_pending_driver'))));
    await jaanch('🔴 doosra driver wo order nahi padh sakta', () =>
        assertFails(getDoc(doc(testEnv.authenticatedContext('driver_2').firestore(), 'restaurant_orders', 'order_pending_driver'))));
    await jaanch('pendingDriverId wala driver set() se accept kar sakta hai (pendingDriverId null)', () =>
        assertSucceeds(setDoc(doc(driver, 'restaurant_orders', 'order_pending_driver'), {
            id: 'order_pending_driver', authorID: GRAHAK, vendorID: DUKAAN_ID, driverID: DRIVER,
            pendingDriverId: null, status: 'Driver Accepted', totalAmount: 225, payment_method: 'cod',
            deliveryCharge: '35.0', tip_amount: '0.0', adminCommission: '10',
        })));
    await jaanch('🔴 grahak apne order par pendingDriverId mein apna naam nahi likh sakta', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'order_grahak_chaal'), { pendingDriverId: GRAHAK })));

    // ---- 27 Nov 2026: bahar ke business ke ad + unki ginti (ad_stats) ----
    console.log('\n[bahar ke ads]');
    const { increment } = require('firebase/firestore');
    // admin / dukaan / anjaan upar pehle se bane hain
    const baharAd = {
        id: 'ad_bahar', advertiserType: 'bahar', businessName: 'Sharma Mobile', vendorId: '',
        buttonType: 'call', buttonValue: '9000000005', jagah: ['line', 'list'],
        status: 'approved', paymentStatus: true, priority: '1',
    };
    await jaanch('admin bahar ka ad bana sakta hai', () =>
        assertSucceeds(setDoc(doc(admin, 'advertisements', 'ad_bahar'), baharAd)));
    await jaanch('bina login ke bhi ad padha ja sakta hai (app ki query)', () =>
        assertSucceeds(getDoc(doc(anjaan, 'advertisements', 'ad_bahar'))));
    await jaanch('dukaan apna aam ad ab bhi bana sakti hai', () =>
        assertSucceeds(setDoc(doc(dukaan, 'advertisements', 'ad_dukaan'), {
            id: 'ad_dukaan', vendorId: DUKAAN_ID, title: 'Thali', status: 'pending',
        })));
    await jaanch('🔴 dukaan apne ad ko "bahar" wala nahi bana sakti (link/call wala ad)', () =>
        assertFails(setDoc(doc(dukaan, 'advertisements', 'ad_dukaan2'), {
            id: 'ad_dukaan2', vendorId: DUKAAN_ID, advertiserType: 'bahar', buttonType: 'link', buttonValue: 'https://x.com',
        })));
    await jaanch('🔴 dukaan apne mojooda ad par "bahar" nahi likh sakti', () =>
        assertFails(updateDoc(doc(dukaan, 'advertisements', 'ad_dukaan'), { advertiserType: 'bahar' })));
    await jaanch('🔴 grahak bahar ka ad nahi badal sakta', () =>
        assertFails(updateDoc(doc(grahak, 'advertisements', 'ad_bahar'), { buttonValue: '1111111111' })));

    await jaanch('grahak ad ki pehli ginti (views +1) likh sakta hai', () =>
        assertSucceeds(setDoc(doc(grahak, 'ad_stats', 'ad_bahar'), { views: increment(1) }, { merge: true })));
    await jaanch('doosra grahak views +1 aur clicks +1 kar sakta hai', async () => {
        await assertSucceeds(setDoc(doc(grahak2, 'ad_stats', 'ad_bahar'), { views: increment(1) }, { merge: true }));
        await assertSucceeds(setDoc(doc(grahak2, 'ad_stats', 'ad_bahar'), { clicks: increment(1) }, { merge: true }));
    });
    await jaanch('🔴 grahak ek baar mein +100 nahi kar sakta', () =>
        assertFails(setDoc(doc(grahak, 'ad_stats', 'ad_bahar'), { views: increment(100) }, { merge: true })));
    await jaanch('🔴 grahak ginti ghata nahi sakta', () =>
        assertFails(setDoc(doc(grahak, 'ad_stats', 'ad_bahar'), { views: increment(-1) }, { merge: true })));
    await jaanch('🔴 grahak ginti mein koi aur field nahi daal sakta', () =>
        assertFails(setDoc(doc(grahak, 'ad_stats', 'ad_bahar'), { naqli: 5 }, { merge: true })));
    await jaanch('🔴 jo ad hai hi nahi uski ginti nahi ban sakti', () =>
        assertFails(setDoc(doc(grahak, 'ad_stats', 'ad_naqli'), { views: increment(1) }, { merge: true })));
    await jaanch('🔴 bina login ke ginti nahi likh sakte', () =>
        assertFails(setDoc(doc(anjaan, 'ad_stats', 'ad_bahar'), { views: increment(1) }, { merge: true })));
    await jaanch('🔴 grahak ginti padh nahi sakta (business ka hisaab sirf admin)', () =>
        assertFails(getDoc(doc(grahak, 'ad_stats', 'ad_bahar'))));
    await jaanch('admin ginti padh sakta hai, aur ginti sahi hai (views 2, clicks 1)', async () => {
        const s = await assertSucceeds(getDoc(doc(admin, 'ad_stats', 'ad_bahar')));
        const d = s.data();
        if (d.views !== 2 || d.clicks !== 1) throw new Error(`ginti galat: ${JSON.stringify(d)}`);
    });

    // =======================================================================
    console.log('\n[12 Dec 2026] Jaanch ke fix — A1/A2/A4/A5/A6');
    // =======================================================================
    const { deleteField } = require('firebase/firestore');
    const naya12 = (extra) => Object.assign({
        authorID: GRAHAK, vendorID: DUKAAN_ID, status: 'Order Placed', totalAmount: 500,
        payment_method: 'razorpay', driverID: null,
    }, extra);
    await jaanch('🔴 A1: grahak order BANTE waqt itemHatao nahi likh sakta', () =>
        assertFails(setDoc(doc(grahak, 'restaurant_orders', 'd12_a'), naya12({ itemHatao: ['x'] }))));
    await jaanch('🔴 A1: create par hataayeGayeItem nahi', () =>
        assertFails(setDoc(doc(grahak, 'restaurant_orders', 'd12_b'), naya12({ hataayeGayeItem: [{ id: 'x' }] }))));
    await jaanch('🔴 A1: create par itemHataneKaWaqt nahi', () =>
        assertFails(setDoc(doc(grahak, 'restaurant_orders', 'd12_c'), naya12({ itemHataneKaWaqt: 1 }))));
    await jaanch('🔴 create par doorQrPaid: true nahi', () =>
        assertFails(setDoc(doc(grahak, 'restaurant_orders', 'd12_d'), naya12({ doorQrPaid: true }))));
    await jaanch('A4: create par razorpay_payment_id/order_id/signature chalta hai', () =>
        assertSucceeds(setDoc(doc(grahak, 'restaurant_orders', 'd12_rzp'), naya12({
            razorpay_payment_id: 'pay_1', razorpay_order_id: 'order_rz_1', razorpay_signature: 'sig',
            specialDiscount: { special_discount: 0 }, platformFee: '5', subTotal: 400, totalTax: 20,
            takeAway: false, isFreeDelivery: false,
        }))));
    await jaanch('🔴 A4: baad mein razorpay_payment_id badla nahi ja sakta', () =>
        assertFails(updateDoc(doc(grahak, 'restaurant_orders', 'd12_rzp'), { razorpay_payment_id: 'pay_doosra' })));
    await jaanch('A4: app ka set() razorpay_* mita de to chalta hai', () =>
        assertSucceeds(updateDoc(doc(dukaan, 'restaurant_orders', 'd12_rzp'), {
            razorpay_payment_id: deleteField(), razorpay_order_id: deleteField(), razorpay_signature: deleteField(),
        })));
    await jaanch('🔴 A2: dukaan specialDiscount nahi badal sakti', () =>
        assertFails(updateDoc(doc(dukaan, 'restaurant_orders', 'd12_rzp'), { specialDiscount: { special_discount: 9999 } })));
    await jaanch('🔴 A2: dukaan platformFee nahi badal sakti', () =>
        assertFails(updateDoc(doc(dukaan, 'restaurant_orders', 'd12_rzp'), { platformFee: '500' })));
    await jaanch('🔴 A2: takeAway false -> true nahi', () =>
        assertFails(updateDoc(doc(dukaan, 'restaurant_orders', 'd12_rzp'), { takeAway: true })));
    await jaanch('A2: dukaan ka poora set() (wahi value) chalta hai', async () => {
        const cur = (await getDoc(doc(dukaan, 'restaurant_orders', 'd12_rzp'))).data();
        return assertSucceeds(setDoc(doc(dukaan, 'restaurant_orders', 'd12_rzp'), Object.assign({}, cur, { status: 'Order Accepted' })));
    });
    await jaanch('🔴 A2: dukaan delivery order ko seedha "Order Completed" nahi kar sakti', () =>
        assertFails(updateDoc(doc(dukaan, 'restaurant_orders', 'd12_rzp'), { status: 'Order Completed' })));
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        await setDoc(doc(ctx.firestore(), 'restaurant_orders', 'd12_take'), naya12({ status: 'Order Accepted', takeAway: true }));
        await setDoc(doc(ctx.firestore(), 'restaurant_orders', 'd12_drv'), naya12({ status: 'In Transit', driverID: DRIVER }));
    });
    await jaanch('A2: takeaway order dukaan "Order Completed" kar sakti hai', () =>
        assertSucceeds(updateDoc(doc(dukaan, 'restaurant_orders', 'd12_take'), { status: 'Order Completed' })));
    await jaanch('A2: driver apna order "Order Completed" kar sakta hai', () =>
        assertSucceeds(updateDoc(doc(driver, 'restaurant_orders', 'd12_drv'), { status: 'Order Completed' })));
    await jaanch('🔴 order_paisa koi app nahi padh/likh sakta', () =>
        assertFails(getDoc(doc(grahak, 'order_paisa', 'd12_rzp'))));

    // A5
    await testEnv.withSecurityRulesDisabled(async (ctx) => {
        await setDoc(doc(ctx.firestore(), 'users', 'p12'), { id: 'p12', role: 'vendor', vendorID: 'v12', active: false, applicationStatus: 'pending' });
        await setDoc(doc(ctx.firestore(), 'vendors', 'v12'), { id: 'v12', author: 'p12', zoneId: '', pendingZoneId: 'z1' });
        await setDoc(doc(ctx.firestore(), 'users', 'p12b'), { id: 'p12b', role: 'driver', active: false });
    });
    const p12 = testEnv.authenticatedContext('p12').firestore();
    await jaanch('🔴 A5: pending partner khud applicationStatus "approved" nahi kar sakta', () =>
        assertFails(updateDoc(doc(p12, 'users', 'p12'), { applicationStatus: 'approved' })));
    await jaanch('A5: signup ke baad khaali -> "pending" chalta hai (NayaPartner.shuru)', () =>
        assertSucceeds(updateDoc(doc(testEnv.authenticatedContext('p12b').firestore(), 'users', 'p12b'), { applicationStatus: 'pending' })));
    await jaanch('🔴 A5: pending dukaan khud zoneId wapas nahi daal sakti', () =>
        assertFails(updateDoc(doc(p12, 'vendors', 'v12'), { zoneId: 'z1' })));
    await jaanch('🔴 A5: pending dukaan pendingZoneId nahi mita sakti', () =>
        assertFails(updateDoc(doc(p12, 'vendors', 'v12'), { pendingZoneId: deleteField() })));
    await jaanch('A5: pending dukaan apna naam badal sakti hai', () =>
        assertSucceeds(updateDoc(doc(p12, 'vendors', 'v12'), { title: 'Naya naam' })));
    await jaanch('🔴 A6: signup par applicationStatus "approved" nahi', () =>
        assertFails(setDoc(doc(testEnv.authenticatedContext('p12c').firestore(), 'users', 'p12c'), {
            id: 'p12c', role: 'driver', wallet_amount: 0, vendorID: '', applicationStatus: 'approved',
        })));

    await testEnv.cleanup();

    console.log('\n' + '='.repeat(64));
    console.log(`  Nateeja: ${pass} theek, ${fail} fail`);
    if (fail) {
        console.log('\n  Jo fail hue:');
        failures.forEach(f => console.log(`    - ${f}`));
    }
    console.log('='.repeat(64) + '\n');
    process.exit(fail ? 1 : 0);
}

main().catch((e) => {
    console.error('Jaanch chal hi nahi payi:', e);
    process.exit(1);
});
