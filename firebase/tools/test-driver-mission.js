// Driver Mission & Inaam — JAANCH (bina Firebase ke).
//
// `functions/products/driverMission.js` ki ASLI file chalti hai; Firestore
// naqli (memory mein) hai, isliye kisi asli data ko nahi chhoota.
//
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-driver-mission.js"

const Module = require('module');
const path = require('path');

let db = {};
function ref(col, id) {
    const key = `${col}/${id}`;
    return {
        key, id,
        get: async () => snap(key),
        set: async (d, opt) => { db[key] = opt && opt.merge ? milao(db[key] || {}, d) : JSON.parse(JSON.stringify(d)); },
        update: async (d) => { db[key] = Object.assign({}, db[key], JSON.parse(JSON.stringify(d))); },
    };
}
// merge:true + increment (naqli)
function milao(purana, naya) {
    const out = Object.assign({}, purana);
    for (const [k, v] of Object.entries(naya)) {
        if (v && v.__inc != null) out[k] = (Number(out[k]) || 0) + v.__inc;
        else if (v && typeof v === 'object' && !Array.isArray(v)) out[k] = milao(out[k] || {}, v);
        else out[k] = v;
    }
    return out;
}
function snap(key) { return db[key] ? { exists: true, data: () => JSON.parse(JSON.stringify(db[key])) } : { exists: false, data: () => undefined }; }
const naqliFirestore = {
    collection: (col) => ({ doc: (id) => ref(col, id) }),
    runTransaction: async (fn) => {
        const t = {
            get: async (r) => snap(r.key),
            set: (r, d) => { db[r.key] = JSON.parse(JSON.stringify(d)); },
            update: (r, d) => { db[r.key] = Object.assign({}, db[r.key], JSON.parse(JSON.stringify(d))); },
        };
        return fn(t);
    },
};
const naqliAdmin = { firestore: () => naqliFirestore };
const naqliFs = { FieldValue: { serverTimestamp: () => 'ABHI', increment: (n) => ({ __inc: n }) }, Timestamp: { now: () => 'ABHI' } };
const naqliFunctions = {
    region: () => ({ firestore: { document: () => ({ onWrite: (fn) => fn, onUpdate: (fn) => fn }) } }),
};
const asliLoad = Module._load;
Module._load = function (req, ...rest) {
    if (req === 'firebase-admin') return naqliAdmin;
    if (req === 'firebase-admin/firestore') return naqliFs;
    if (req === 'firebase-functions/v1') return naqliFunctions;
    return asliLoad.call(this, req, ...rest);
};
const m = require(path.join(__dirname, '..', 'functions', 'products', 'driverMission.js'));

let fail = 0;
function jaanch(naam, sahi) { console.log(`${sahi ? 'OK  ' : 'FAIL'} ${naam}`); if (!sahi) fail++; }

let n = 0;
async function deliver(driverID, authorID, status = 'Order Completed') {
    n++;
    const id = `o${n}`;
    await m.driverMissionGinti(
        { before: { exists: true, data: () => ({ status: 'In Transit' }) }, after: { exists: true, data: () => ({ status, driverID, authorID }) } },
        { params: { orderID: id } });
    return id;
}
const inaam = () => Object.keys(db).filter((k) => k.startsWith('driver_inaam/'));

(async () => {
    db['users/D1'] = { firstName: 'Sandeep', lastName: 'Parmar', phoneNumber: '9000000007', wallet_amount: -500 };
    // chhote target taaki jaanch jaldi ho
    db['driver_mission_settings/main'] = {
        roz: [{ id: 'roz3', orders: 3, rupaye: 20 }],
        rush: [{ id: 'sab', naam: 'All day', shuru: 0, khatam: 24, orders: 2, rupaye: 10 }],
        hafta: [{ id: 'h4', orders: 4, rupaye: 50 }],
        gift: [{ id: 'helmet', naam: 'Helmet', emoji: '⛑️', orders: 5 }],
        ekGrahakRozHadd: 3,
    };

    await deliver('D1', 'G1');
    jaanch('pehla order gina', db['driver_mission/D1'].dinCount === 1 && db['driver_mission/D1'].kulCount === 1);
    jaanch('grahak ki ID driver_mission mein nahi', !JSON.stringify(db['driver_mission/D1']).includes('G1'));
    await deliver('D1', 'G2');
    jaanch('2 order → rush inaam bana', !!db[`driver_inaam/rush_sab_${m._test.istDin(Date.now())}_D1`]);
    const id3 = await deliver('D1', 'G3');
    const rozId = `driver_inaam/roz_roz3_${m._test.istDin(Date.now())}_D1`;
    jaanch('3 order → roz ka ₹20 pending', db[rozId] && db[rozId].status === 'pending' && db[rozId].rupaye === 20);

    // wahi order dobara Completed likha gaya → dobara nahi ginna
    await m.driverMissionGinti(
        { before: { exists: true, data: () => ({ status: 'Order Shipped' }) }, after: { exists: true, data: () => ({ status: 'Order Completed', driverID: 'D1', authorID: 'G3' }) } },
        { params: { orderID: id3 } });
    jaanch('ek order do baar nahi gina', db['driver_mission/D1'].dinCount === 3);

    await deliver('D1', 'D1');
    jaanch('driver ka apna order nahi gina', db['driver_mission/D1'].dinCount === 3);

    await deliver('D1', 'G1'); await deliver('D1', 'G1');
    jaanch('G1 ke 3 order tak gine', db['driver_mission/D1'].dinCount === 5);
    await deliver('D1', 'G1');
    jaanch('G1 ka 4tha order nahi gina (hadd 3)', db['driver_mission/D1'].dinCount === 5);
    jaanch('4 order → hafte ka inaam', inaam().some((k) => k.includes('hafta_h4')));
    jaanch('5 order → helmet gift', db['driver_inaam/gift_helmet_D1'] && db['driver_inaam/gift_helmet_D1'].type === 'gift');
    jaanch('cancel order nahi gina', (await deliver('D1', 'G9', 'Order Cancelled'), db['driver_mission/D1'].dinCount === 5));

    // ---- Approve → wallet ----
    const id = rozId.split('/')[1];
    const pehle = Object.assign({}, db[rozId]);
    db[rozId].status = 'approved';
    const chg = { before: { data: () => pehle }, after: { data: () => db[rozId], ref: ref('driver_inaam', id) } };
    await m.driverInaamPaisa(chg, { params: { id } });
    jaanch('Approve → wallet -500 se -480', db['users/D1'].wallet_amount === -480);
    jaanch('wallet history entry', db[`wallet/mission_${id}`] && db[`wallet/mission_${id}`].payment_method === 'Bonus');
    jaanch('status paid', db[rozId].status === 'paid');
    await m.driverInaamPaisa(chg, { params: { id } });
    jaanch('do baar Approve → paisa ek hi baar', db['users/D1'].wallet_amount === -480);

    const gid = 'gift_helmet_D1', gp = Object.assign({}, db[`driver_inaam/${gid}`]);
    db[`driver_inaam/${gid}`].status = 'approved';
    await m.driverInaamPaisa({ before: { data: () => gp }, after: { data: () => db[`driver_inaam/${gid}`], ref: ref('driver_inaam', gid) } }, { params: { id: gid } });
    jaanch('gift Approve → wallet nahi chhua', db['users/D1'].wallet_amount === -480);

    // dukaan ka apna driver
    db['users/D2'] = { firstName: 'Dukaan', lastName: 'Wala', vendorID: 'V1' };
    await deliver('D2', 'G1');
    jaanch('dukaan ka driver nahi gina', !db['driver_mission/D2']);

    // band
    db['driver_mission_settings/main'].chalu = false;
    await deliver('D1', 'G7');
    jaanch('chalu=false → ginti ruki', db['driver_mission/D1'].dinCount === 5);

    console.log(fail ? `\n${fail} FAIL` : '\nSab OK');
    process.exit(fail ? 1 : 0);
})();
