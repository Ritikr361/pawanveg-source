// Order khatam hone par driver ki list saaf — JAANCH (bina Firebase ke).
//
// `functions/products/driverListSaaf.js` ki ASLI file chalti hai; Firebase aur
// `functions` naqli lagaye jaate hain, isliye kisi asli data ko nahi chhoota.
//
// Chalane ka tarika:
//   node "D:\Pawanveg Food With Claude\firebase\tools\test-driver-list-saaf.js"

const Module = require('module');
const path = require('path');

// ---- Naqli users collection ----
let users;
const naqliAdmin = {
  firestore: Object.assign(() => ({
    collection: () => ({
      where: (field, op, val) => ({
        get: async () => ({
          docs: Object.keys(users)
            .filter(id => (users[id][field] || []).includes(val))
            .map(id => ({
              id,
              ref: {
                update: async (u) => {
                  for (const f of Object.keys(u)) {
                    users[id][f] = users[id][f].filter(x => !u[f].hatao.includes(x));
                  }
                },
              },
            })),
        }),
      }),
    }),
  }), {
    FieldValue: { arrayRemove: (...h) => ({ hatao: h }) },
  }),
};
const naqliFunctions = {
  region: () => ({
    firestore: { document: () => ({ onWrite: fn => fn }) },
    pubsub: { schedule: () => ({ timeZone: () => ({ onRun: fn => fn }), onRun: fn => fn }) },
  }),
};

const asliLoad = Module._load;
Module._load = function (req, ...rest) {
  if (req === 'firebase-admin') return naqliAdmin;
  if (req === 'firebase-functions/v1') return naqliFunctions;
  return asliLoad.call(this, req, ...rest);
};
const { driverListSaaf } = require(path.join(__dirname, '..', 'functions', 'products', 'driverListSaaf.js'));

const doc = d => d ? { exists: true, data: () => d } : { exists: false };
const chalao = (before, after) =>
  driverListSaaf({ before: doc(before), after: doc(after) }, { params: { orderID: 'O1' } });

let pass = 0, fail = 0;
const jaancho = (naam, sahi) => { sahi ? pass++ : fail++; console.log(`${sahi ? 'PASS' : 'FAIL'}  ${naam}`); };
const taaza = () => {
  users = {
    A: { inProgressOrderID: ['O1', 'O2'], orderRequestData: [] },
    B: { inProgressOrderID: ['O1'], orderRequestData: ['O1', 'O3'] },
    C: { inProgressOrderID: ['O2'], orderRequestData: [] },
  };
};

(async () => {
  taaza();
  await chalao({ status: 'Order Shipped' }, { status: 'Order Cancelled' });
  jaancho('cancel par A se O1 hata, O2 bacha', JSON.stringify(users.A.inProgressOrderID) === '["O2"]');
  jaancho('cancel par B ki dono list se O1 hata (driverID na ho tab bhi)',
    users.B.inProgressOrderID.length === 0 && JSON.stringify(users.B.orderRequestData) === '["O3"]');
  jaancho('C ko nahi chhuaa', JSON.stringify(users.C.inProgressOrderID) === '["O2"]');

  for (const s of ['Order Rejected', 'Order Completed']) {
    taaza();
    await chalao({ status: 'Order Shipped' }, { status: s });
    jaancho(`${s} par bhi hata`, JSON.stringify(users.A.inProgressOrderID) === '["O2"]');
  }

  taaza();
  await chalao({ status: 'Order Accepted' }, { status: 'Order Shipped' });
  jaancho('chalte order (Shipped) par kuch nahi hata', users.A.inProgressOrderID.length === 2 && users.B.inProgressOrderID.length === 1);

  taaza();
  await chalao({ status: 'Order Cancelled' }, { status: 'Order Cancelled' });
  jaancho('status na badla to nahi chala', users.A.inProgressOrderID.length === 2);

  taaza();
  await chalao({ status: 'Order Cancelled' }, null);
  jaancho('order mita to kuch nahi', users.A.inProgressOrderID.length === 2);

  console.log(`\n${pass} pass, ${fail} fail`);
  process.exit(fail ? 1 : 0);
})();
