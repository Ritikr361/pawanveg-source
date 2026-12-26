/*
 * CASHFREE PROXY — KVM2 par chalta hai (16 Dec 2026 bana, abhi laga NAHI).
 * Cashfree live mein sirf whitelist IP se baat karta hai. Cloud Function ka IP
 * badalta rehta hai, KVM2 ka (46.202.160.182) pakka hai. Isliye:
 *   Cloud Function --(x-pv-proxy-key)--> ye proxy --> api.cashfree.com
 *
 * Pehre:
 *  - sirf /payout/... raasta, sirf GET aur POST
 *  - x-pv-proxy-key na mile ya galat ho to 403 (seedha timing-safe milaan)
 *  - aage sirf zaroori header jaate hain, proxy ki chaabi nahi
 *  - body 64 KB se badi to 413; Cashfree 25 sec mein na bole to 504
 *  - log mein na secret, na body — sirf raasta, status, waqt
 * Chalana:  PROXY_KEY=... PORT=8787 node proxy.js   (UPSTREAM default api.cashfree.com)
 */
const http = require('http');
const https = require('https');
const crypto = require('crypto');

const KEY = String(process.env.PROXY_KEY || '');
const PORT = Number(process.env.PORT || 8787);
const HOST = process.env.BIND || '127.0.0.1';
const UPSTREAM = new URL(process.env.UPSTREAM || 'https://api.cashfree.com');
if (KEY.length < 32) { console.error('PROXY_KEY kam se kam 32 akshar ki chahiye'); process.exit(1); }
const keyBuf = crypto.createHash('sha256').update(KEY).digest();
const chaabiSahi = (k) => crypto.timingSafeEqual(crypto.createHash('sha256').update(String(k || '')).digest(), keyBuf);
const AAGE_JAANE_WALE = ['x-client-id', 'x-client-secret', 'x-api-version', 'content-type', 'x-request-id', 'x-idempotency-key'];

function jawab(res, code, msg) {
    res.writeHead(code, { 'content-type': 'application/json' });
    res.end(JSON.stringify({ code: 'proxy_' + code, message: msg }));
}

http.createServer((req, res) => {
    const shuru = Date.now();
    const raasta = req.url || '';
    const likho = (s) => console.log(`${new Date().toISOString()} ${req.method} ${raasta.split('?')[0]} ${s} ${Date.now() - shuru}ms`);
    if (!/^\/payout\/[A-Za-z0-9/_\-?=&.%]*$/.test(raasta)) { likho(404); return jawab(res, 404, 'raasta nahi'); }
    if (raasta.includes('..') || raasta.includes('//')) { likho(404); return jawab(res, 404, 'raasta nahi'); }
    if (!['GET', 'POST'].includes(req.method)) { likho(405); return jawab(res, 405, 'method nahi'); }
    if (!chaabiSahi(req.headers['x-pv-proxy-key'])) { likho(403); return jawab(res, 403, 'chaabi galat'); }

    const parts = []; let size = 0; let bada = false;
    req.on('data', (c) => {
        if (bada) return;
        size += c.length;
        if (size > 65536) { bada = true; parts.length = 0; likho(413); res.setHeader('connection', 'close'); jawab(res, 413, 'body badi'); } else parts.push(c);
    });
    req.on('end', () => {
        if (bada) return;
        const body = Buffer.concat(parts);
        const headers = {};
        for (const h of AAGE_JAANE_WALE) if (req.headers[h]) headers[h] = req.headers[h];
        if (body.length) headers['content-length'] = body.length;
        const up = https.request({ hostname: UPSTREAM.hostname, port: UPSTREAM.port || 443, path: raasta, method: req.method, headers, timeout: 25000 }, (u) => {
            res.writeHead(u.statusCode, { 'content-type': u.headers['content-type'] || 'application/json' });
            u.pipe(res);
            u.on('end', () => likho(u.statusCode));
        });
        up.on('timeout', () => up.destroy(new Error('timeout')));
        up.on('error', (e) => { likho('502 ' + e.message); if (!res.headersSent) jawab(res, e.message === 'timeout' ? 504 : 502, 'cashfree tak nahi pahunche'); else res.end(); });
        up.end(body);
    });
    req.on('error', () => {});
}).listen(PORT, HOST, () => console.log(`cashfree proxy ${HOST}:${PORT} -> ${UPSTREAM.origin}`));
