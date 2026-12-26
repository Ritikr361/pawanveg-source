// Proxy ki jaanch: is PC par proxy chala kar Cashfree SANDBOX tak (asli test key se).
const { spawn } = require('child_process');
const fs = require('fs'); const path = require('path'); const crypto = require('crypto');
const env = {};
fs.readFileSync(path.join(__dirname, '../../functions/.env.pawanveg-test'), 'utf8').split(/\r?\n/).forEach((l) => { const m = l.match(/^(CASHFREE_[A-Z_]+)=(.*)$/); if (m) env[m[1]] = m[2].trim(); });
if (env.CASHFREE_ENV !== 'test') { console.error('sirf test key'); process.exit(2); }
const KEY = crypto.randomBytes(24).toString('hex'); const PORT = 18787;
const p = spawn(process.execPath, [path.join(__dirname, 'proxy.js')], { env: { ...process.env, PROXY_KEY: KEY, PORT, UPSTREAM: 'https://sandbox.cashfree.com' } });
let log = ''; p.stdout.on('data', (d) => { log += d; }); p.stderr.on('data', (d) => { log += d; });
let pass = 0, fail = 0; const ok = (c, m) => { c ? pass++ : fail++; console.log(`  ${c ? '✅' : '❌'} ${m}`); };
const H = (extra) => ({ 'x-client-id': env.CASHFREE_CLIENT_ID, 'x-client-secret': env.CASHFREE_CLIENT_SECRET, 'x-api-version': '2024-01-01', 'content-type': 'application/json', ...extra });
const call = async (method, u, headers, body) => { const r = await fetch(`http://127.0.0.1:${PORT}${u}`, { method, headers, body }); let j = null; try { j = await r.json(); } catch (e) {} return { s: r.status, j }; };
(async () => {
    await new Promise((r) => setTimeout(r, 800));
    let r = await call('GET', '/payout/transfers?transfer_id=pvnahihai123', H({ 'x-pv-proxy-key': KEY }));
    ok(r.s === 404 && r.j && r.j.code === 'transfer_id_not_found', `sahi chaabi: Cashfree tak pahuncha (${r.s} ${r.j && r.j.code})`);
    r = await call('GET', '/payout/transfers?transfer_id=x', H({}));
    ok(r.s === 403, 'bina chaabi 403');
    r = await call('GET', '/payout/transfers?transfer_id=x', H({ 'x-pv-proxy-key': KEY + 'a' }));
    ok(r.s === 403, 'galat chaabi 403');
    r = await call('GET', '/pg/orders', H({ 'x-pv-proxy-key': KEY }));
    ok(r.s === 404 && r.j.code === 'proxy_404', 'payout ke alawa raasta band');
    r = await call('GET', '/payout/../pg/orders', H({ 'x-pv-proxy-key': KEY }));
    ok(r.s === 404, '../ wala raasta band');
    const kachcha = (u) => new Promise((res) => require('http').get({ host: '127.0.0.1', port: PORT, path: u, headers: { 'x-pv-proxy-key': KEY } }, (x) => { x.resume(); res(x.statusCode); }));
    ok(await kachcha('/payout/../pg/orders') === 404, 'kachcha ../ (bina normalize) bhi band');
    ok(await kachcha('/payout//x') === 404, '// band');
    r = await call('DELETE', '/payout/beneficiary?beneficiary_id=x', H({ 'x-pv-proxy-key': KEY }));
    ok(r.s === 405, 'DELETE band');
    r = await call('GET', '/payout/transfers?transfer_id=x', H({ 'x-pv-proxy-key': KEY, 'x-client-secret': 'galat' }));
    ok(r.s === 401, `galat Cashfree secret ka 401 waisa hi lauta (${r.s})`);
    r = await call('POST', '/payout/transfers', H({ 'x-pv-proxy-key': KEY }), 'x'.repeat(70000));
    ok(r.s === 413, 'badi body 413');
    ok(!log.includes(env.CASHFREE_CLIENT_SECRET) && !log.includes(KEY), 'log mein secret/chaabi nahi');
    p.kill();
    console.log(`\n${fail ? '🔴' : '✅'} ${pass} pass, ${fail} fail`); process.exit(fail ? 1 : 0);
})().catch((e) => { console.error(e); p.kill(); process.exit(1); });
