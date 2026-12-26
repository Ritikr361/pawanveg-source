// Number masking ka hisaab — bina net, bina Firebase.
//   node firebase/tools/test-masked-call.js
const assert = require('assert');
const L = require('../functions/products/maskedCallLogic');

let pass = 0;
function t(naam, fn) {
    try { fn(); pass++; console.log('PASS', naam); }
    catch (e) { console.error('FAIL', naam, '-', e.message); process.exitCode = 1; }
}

const order = { authorID: 'g1', driverID: 'd1', status: 'In Transit' };

t('number: har roop +91 ban jata hai', () => {
    assert.equal(L.numberSaaf('+91', '98765 43210'), '+919000000005');
    assert.equal(L.numberSaaf('', '09876543210'), '+919000000005');
    assert.equal(L.numberSaaf(null, '919000000005'), '+919000000005');
});
t('number: galat number mana', () => {
    for (const [c, n] of [['+91', '12345'], ['+91', '1234567890'], ['+1', '9000000005'], ['', ''], [null, null]]) {
        assert.equal(L.numberSaaf(c, n), null);
    }
});
t('jod: driver -> grahak', () => assert.equal(L.kaunKisko(order, 'd1').saamneWala, 'g1'));
t('jod: grahak -> driver', () => assert.equal(L.kaunKisko(order, 'g1').saamneWala, 'd1'));
t('jod: bahar wala mana', () => assert.equal(L.kaunKisko(order, 'x').galti, 'permission-denied'));
t('jod: bina login mana', () => assert.equal(L.kaunKisko(order, '').galti, 'unauthenticated'));
t('jod: order khatam to mana', () => {
    for (const status of ['Order Completed', 'Order Cancelled', 'Order Rejected', 'Order Placed', 'Driver Pending']) {
        assert.equal(L.kaunKisko({ ...order, status }, 'd1').galti, 'failed-precondition');
    }
});
t('jod: bina driver ke mana', () => assert.equal(L.kaunKisko({ ...order, driverID: '' }, 'g1').galti, 'failed-precondition'));
t('had: pehli call theek', () => assert.ok(L.hadJaancho({}, 0, 1000).ok));
t('had: 30 sec ke andar mana', () => assert.equal(L.hadJaancho({ count: 1, lastAtMs: 1000 }, 1, 20000).wajah, 'gap'));
t('had: 30 sec baad theek', () => assert.ok(L.hadJaancho({ count: 1, lastAtMs: 1000 }, 1, 31000).ok));
t('had: order ki had', () => assert.equal(L.hadJaancho({ count: 6 }, 6, 99999999).wajah, 'order'));
t('had: din ki had', () => assert.equal(L.hadJaancho({}, 500, 1000).wajah, 'roz'));
t('tareekh: IST mein din badalta hai', () => {
    assert.equal(L.aajKiTareekh(Date.UTC(2026, 10, 18, 18, 29)), '2026-11-18');
    assert.equal(L.aajKiTareekh(Date.UTC(2026, 10, 18, 18, 31)), '2026-11-19');
});
t('exotel form: sahi field', () => {
    const f = L.exotelForm({ from: '+919000000007', to: '+919000000010', callerId: '07300000000', callId: 'abc', statusUrl: 'https://x/y' });
    assert.equal(f.get('From'), '+919000000007');
    assert.equal(f.get('To'), '+919000000010');
    assert.equal(f.get('Record'), 'false');
    assert.equal(f.get('TimeLimit'), '300');
    assert.equal(f.get('CustomField'), 'abc');
    assert.equal(f.get('StatusCallbackContentType'), 'application/json');
});
t('log: number chhup jata hai', () => {
    const s = L.numberChhupao('Invalid To +919000000005 and 09876 543210');
    assert.ok(!/\d{5}/.test(s), s);
});
t('webhook: sahi data', () => {
    const k = L.webhookPadho({ CustomField: 'abcDEF12345', Status: 'completed', CallSid: 's1', ConversationDuration: '42' });
    assert.deepEqual(k, { callId: 'abcDEF12345', status: 'completed', exotelSid: 's1', durationSec: 42 });
});
t('webhook: kachra mana', () => {
    assert.equal(L.webhookPadho({ CustomField: '../x', Status: 'completed' }), null);
    assert.equal(L.webhookPadho({ CustomField: 'abcDEF12345', Status: 'hacked' }), null);
    assert.equal(L.webhookPadho(null), null);
});

console.log(`\n${pass} pass`);
