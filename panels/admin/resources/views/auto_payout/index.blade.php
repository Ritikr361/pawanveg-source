@extends('layouts.app')
@section('content')
{{-- 16 Dec 2026: Auto Payout (Cashfree Payouts). Paisa server bhejta hai; yeh page sirf
     Approve / Rok / khaata manzoor / settings likhta hai. --}}
<div class="page-wrapper">
    <div class="row page-titles">
        <div class="col-md-5 align-self-center"><h3 class="text-themecolor">Auto Payout</h3></div>
        <div class="col-md-7 align-self-center">
            <ol class="breadcrumb">
                <li class="breadcrumb-item"><a href="{{ url('/dashboard') }}">{{ trans('lang.dashboard') }}</a></li>
                <li class="breadcrumb-item active">Auto Payout</li>
            </ol>
        </div>
    </div>
    <div class="container-fluid">
        <div class="alert" id="haal" style="display:none"></div>

        <div class="card border">
            <div class="card-header d-flex justify-content-between align-items-center border-0 flex-wrap">
                <div>
                    <h3 class="text-dark-2 mb-1 h4">Daily payout list</h3>
                    <p class="mb-0 text-muted">The list is made every night at 11 PM. Money goes only after you press Approve.</p>
                </div>
                <select class="form-control" id="din" style="max-width:260px"></select>
            </div>
            <div class="card-body">
                <p id="dinSaar" class="mb-2"></p>
                <div class="mb-3" id="dinButton"></div>
                <div class="table-responsive">
                    <table class="table table-hover table-striped table-bordered">
                        <thead><tr><th>Name</th><th>Type</th><th>Amount</th><th>Account</th><th>Status</th><th>Details</th><th>Action</th></tr></thead>
                        <tbody id="rows"><tr><td colspan="7">Loading…</td></tr></tbody>
                    </table>
                </div>
                <div id="chhode"></div>
            </div>
        </div>

        <div class="card border">
            <div class="card-header border-0"><h3 class="text-dark-2 mb-1 h4">Accounts to check</h3>
                <p class="mb-0 text-muted">Bank name did not match, or UPI. Check the details with the person on call before you approve.</p></div>
            <div class="card-body">
                <div class="table-responsive">
                    <table class="table table-bordered">
                        <thead><tr><th>Name given</th><th>Name in bank</th><th>Type</th><th>Account</th><th>Reason</th><th>Status</th><th>Action</th></tr></thead>
                        <tbody id="khaate"><tr><td colspan="7">Loading…</td></tr></tbody>
                    </table>
                </div>
            </div>
        </div>

        <div class="card border">
            <div class="card-header border-0"><h3 class="text-dark-2 mb-1 h4">Settings</h3></div>
            <div class="card-body">
                <div class="row">
                    <div class="col-md-4 mb-2"><label><input type="checkbox" id="s_chalu"> <b>Auto payout ON</b> (off = nothing is made or sent)</label></div>
                    <div class="col-md-4 mb-2"><label><input type="checkbox" id="s_manzooriChahiye"> Needs my Approve every day</label></div>
                    <div class="col-md-2 mb-2"><label><input type="checkbox" id="s_dukaan"> Stores</label></div>
                    <div class="col-md-2 mb-2"><label><input type="checkbox" id="s_driver"> Drivers</label></div>
                </div>
                <div class="row">
                    <div class="col-md-2 mb-2"><label>Minimum (₹)</label><input type="number" min="1" class="form-control" id="s_minRakam"></div>
                    <div class="col-md-2 mb-2"><label>Keep in wallet (₹)</label><input type="number" min="0" class="form-control" id="s_rokRakam"></div>
                    <div class="col-md-2 mb-2"><label>Max per person/day (₹)</label><input type="number" min="0" class="form-control" id="s_ekAadmiHadd"></div>
                    <div class="col-md-2 mb-2"><label>Max per day total (₹)</label><input type="number" min="0" class="form-control" id="s_ekDinHadd"></div>
                    <div class="col-md-2 mb-2"><label>Hold after bank change (hours)</label><input type="number" min="0" class="form-control" id="s_khaataBadlaRokGhante"></div>
                    <div class="col-md-2 mb-2"><label>&nbsp;</label><button class="btn btn-primary btn-block" id="sSave">Save</button></div>
                </div>
            </div>
        </div>
    </div>
</div>
@endsection
@section('scripts')
<script>
    var database = firebase.firestore();
    var ADMIN = @json(optional(Auth::user())->email);
    // functions/products/autoPayoutLogic.js ka DEFAULT_SETTINGS — dono saath badlo
    var AP_DEFAULT = { chalu: false, manzooriChahiye: true, dukaan: true, driver: true, minRakam: 100, rokRakam: 0, ekAadmiHadd: 25000, ekDinHadd: 200000, khaataBadlaRokGhante: 24 };
    var STATUS = {
        'manzoori-baaki': ['warning', 'Waiting for approve'], 'manzoor': ['info', 'Approved, sending'],
        'kata': ['info', 'Sending'], 'bheja': ['info', 'With bank'], 'processed': ['success', 'Paid'],
        'wapas': ['danger', 'Failed, back in wallet'], 'chhoda': ['secondary', 'Skipped'], 'roka': ['secondary', 'Stopped by you'],
        'atka': ['danger', 'STUCK - check Cashfree']
    };
    function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }
    function rs(n) { return '₹' + Number(n || 0).toLocaleString('en-IN'); }
    function badge(s) { var b = STATUS[s] || ['secondary', s]; return '<span class="badge badge-' + b[0] + '">' + esc(b[1]) + '</span>'; }
    function haal(msg, ok) { $('#haal').removeClass('alert-success alert-danger').addClass(ok ? 'alert-success' : 'alert-danger').text(msg).show(); window.scrollTo(0, 0); }

    var din = null, dinData = null, items = [];

    async function dinLaao() {
        var snap = await database.collection('auto_payout_din').orderBy('din', 'desc').limit(30).get();
        var opts = snap.docs.map(function (d) {
            var x = d.data();
            return '<option value="' + esc(d.id) + '">' + esc(d.id) + ' · ' + esc(x.status) + ' · ' + rs(x.kul) + (x.mode === 'live' ? '' : ' (TEST)') + '</option>';
        });
        $('#din').html(opts.join('') || '<option value="">No list yet</option>');
        if (din && snap.docs.some(function (d) { return d.id === din; })) $('#din').val(din);
        din = $('#din').val();
        await itemsLaao();
    }

    async function itemsLaao() {
        if (!din) { $('#rows').html('<tr><td colspan="7">No list yet.</td></tr>'); $('#dinSaar').text(''); $('#dinButton').html(''); return; }
        var d = await database.collection('auto_payout_din').doc(din).get();
        dinData = d.data() || {};
        var snap = await database.collection('auto_payout_items').where('din', '==', din).get();
        items = snap.docs.map(function (x) { return x.data(); }).sort(function (a, b) { return b.rakam - a.rakam; });
        var g = {};
        items.forEach(function (x) { g[x.status] = (g[x.status] || 0) + 1; });
        $('#dinSaar').html('<b>' + esc(din) + '</b> · ' + (dinData.mode === 'live' ? '<span class="badge badge-danger">LIVE money</span>' : '<span class="badge badge-secondary">TEST</span>') +
            ' · ' + items.length + ' payouts · total ' + rs(dinData.kul) + ' · ' + Object.keys(g).map(function (k) { return esc((STATUS[k] || [0, k])[1]) + ': ' + g[k]; }).join(', '));
        var baaki = items.filter(function (x) { return x.status === 'manzoori-baaki'; });
        var jod = baaki.reduce(function (s, x) { return s + Number(x.rakam || 0); }, 0);
        $('#dinButton').html(dinData.status === 'manzoori-baaki' && baaki.length
            ? '<button class="btn btn-success" id="approve">Approve and send ' + baaki.length + ' payouts (' + rs(jod) + ')</button>'
            : '');
        $('#rows').html(items.map(function (x) {
            var kaam = '';
            if (x.status === 'manzoori-baaki') kaam = '<button class="btn btn-sm btn-outline-danger roko" data-id="' + esc(x.id) + '">Stop this one</button>';
            if (x.status === 'atka' && !x.adminFaisla) kaam = '<button class="btn btn-sm btn-success atkaPaid" data-id="' + esc(x.id) + '">Money reached</button> ' +
                '<button class="btn btn-sm btn-danger atkaWapas" data-id="' + esc(x.id) + '">Not paid: back to wallet</button>';
            if (x.status === 'atka' && x.adminFaisla) kaam = '<small>Checking…</small>';
            var byora = x.utr ? 'UTR ' + esc(x.utr) : (x.adminFaislaNateeja || x.atkaKaaran || x.wapasKaaran || x.kaaran || x.galti || '');
            if (x.status === 'atka') byora += '<br><small class="text-danger">Cashfree transfer id: ' + esc(x.referenceId) + '</small>';
            return '<tr><td>' + esc(x.naam) + '</td><td>' + (x.role === 'driver' ? 'Driver' : 'Store') + '</td><td>' + rs(x.rakam) +
                '<br><small class="text-muted">wallet was ' + rs(x.balanceTab) + '</small></td><td>' + esc(x.khaataDikhao) + '</td><td>' + badge(x.status) +
                '</td><td><small>' + esc(byora) + '</small></td><td>' + kaam + '</td></tr>';
        }).join('') || '<tr><td colspan="7">Nothing in this list.</td></tr>');
        var ch = dinData.chhode || [];
        $('#chhode').html(ch.length ? '<h5 class="mt-3">Not in list (' + ch.length + ')</h5><ul>' + ch.map(function (c) {
            return '<li>' + esc(c.naam) + ': ' + rs(c.rakam) + ' — ' + esc(c.kaaran) + '</li>';
        }).join('') + '</ul>' : '');
    }

    async function khaateLaao() {
        var snap = await database.collection('payout_khaate').where('status', 'in', ['admin-jaanch', 'jaanch-chal-rahi', 'galat']).limit(100).get();
        $('#khaate').html(snap.docs.map(function (d) {
            var k = d.data(), j = k.jaanch || {};
            var kaam = k.status === 'admin-jaanch'
                ? '<button class="btn btn-sm btn-success kOk" data-id="' + esc(d.id) + '">Approve account</button> <button class="btn btn-sm btn-danger kNo" data-id="' + esc(d.id) + '">Wrong</button>' : '';
            return '<tr><td>' + esc(k.holderName) + '</td><td>' + esc(j.bankNaam || '-') + '</td><td>' + (k.role === 'driver' ? 'Driver' : 'Store') + ' · ' + esc(k.type) +
                '</td><td>' + esc(k.type === 'bank' ? '****' + k.last4 + ' ' + k.ifsc : k.vpa) + '</td><td>' + esc(j.kaaran || '') + '</td><td>' + esc(k.status) + '</td><td>' + kaam + '</td></tr>';
        }).join('') || '<tr><td colspan="7">Nothing to check.</td></tr>');
    }

    async function settingsLaao() {
        var d = await database.collection('settings').doc('autoPayout').get();
        var s = Object.assign({}, AP_DEFAULT, d.exists ? d.data() : {});
        ['chalu', 'manzooriChahiye', 'dukaan', 'driver'].forEach(function (k) { $('#s_' + k).prop('checked', s[k] === true); });
        ['minRakam', 'rokRakam', 'ekAadmiHadd', 'ekDinHadd', 'khaataBadlaRokGhante'].forEach(function (k) { $('#s_' + k).val(s[k]); });
    }

    $(async function () {
        try { await Promise.all([dinLaao(), khaateLaao(), settingsLaao()]); } catch (e) { console.log(e); haal('Could not load: ' + e.message, false); }

        $('#din').on('change', function () { din = $(this).val(); itemsLaao(); });

        $('#dinButton').on('click', '#approve', async function () {
            var baaki = items.filter(function (x) { return x.status === 'manzoori-baaki'; });
            var jod = baaki.reduce(function (s, x) { return s + Number(x.rakam || 0); }, 0);
            if (!confirm('Send ' + baaki.length + ' payouts, total ' + rs(jod) + (dinData.mode === 'live' ? ' of REAL money' : ' (test)') + '?\nThis cannot be undone.')) return;
            $(this).prop('disabled', true);
            try {
                var ref = database.collection('auto_payout_din').doc(din);
                await database.runTransaction(async function (t) {
                    var d = await t.get(ref);
                    if (!d.exists || d.data().status !== 'manzoori-baaki') throw new Error('Already approved or changed. Refresh the page.');
                    t.update(ref, { status: 'manzoor', manzoorBy: ADMIN || 'panel', manzoorAt: firebase.firestore.FieldValue.serverTimestamp() });
                });
                haal('Approved. Payouts are being sent — refresh in a minute to see the status.', true);
                setTimeout(itemsLaao, 4000);
            } catch (e) { haal('Not approved: ' + e.message, false); $(this).prop('disabled', false); }
        });

        $('#rows').on('click', 'button.roko', async function () {
            var id = $(this).data('id');
            if (!confirm('Stop this payout? The money stays in their wallet.')) return;
            $(this).prop('disabled', true);
            try {
                var ref = database.collection('auto_payout_items').doc(id);
                await database.runTransaction(async function (t) {
                    var d = await t.get(ref);
                    if (!d.exists || d.data().status !== 'manzoori-baaki') throw new Error('It is already being sent.');
                    t.update(ref, { status: 'roka', rokaBy: ADMIN || 'panel', updatedAt: firebase.firestore.FieldValue.serverTimestamp() });
                });
                await itemsLaao();
            } catch (e) { haal('Could not stop: ' + e.message, false); }
        });

        // Atka: paisa wallet se kat chuka, Cashfree ka haal pakka nahi.
        // Server 'wapas' se pehle Cashfree se dobara poochhta hai.
        async function atkaFaisla(btn, id, f, msg) {
            if (!confirm(msg)) return;
            $(btn).prop('disabled', true);
            try {
                var ref = database.collection('auto_payout_items').doc(id);
                await database.runTransaction(async function (t) {
                    var d = await t.get(ref);
                    if (!d.exists || d.data().status !== 'atka') throw new Error('Status changed. Refresh the page.');
                    t.update(ref, { adminFaisla: f, adminFaislaBy: ADMIN || 'panel', adminFaislaAt: firebase.firestore.FieldValue.serverTimestamp() });
                });
                haal('Saved. Refresh in a few seconds to see the result.', true);
                setTimeout(itemsLaao, 5000);
            } catch (e) { haal('Not saved: ' + e.message, false); $(btn).prop('disabled', false); }
        }
        $('#rows').on('click', 'button.atkaPaid', function () {
            atkaFaisla(this, $(this).data('id'), 'paid', 'Did you see this payout as SUCCESS in Cashfree (or the person confirmed)? It will be marked Paid.');
        });
        $('#rows').on('click', 'button.atkaWapas', function () {
            atkaFaisla(this, $(this).data('id'), 'wapas', 'Put the money back in their wallet? The server checks Cashfree first and refuses if a transfer is found.');
        });

        async function khaataBadlo(btn, id, status) {
            $(btn).prop('disabled', true);
            try {
                var ref = database.collection('payout_khaate').doc(id);
                await database.runTransaction(async function (t) {
                    var d = await t.get(ref);
                    if (!d.exists || d.data().status !== 'admin-jaanch') throw new Error('Status changed. Refresh the page.');
                    t.update(ref, { status: status, adminBy: ADMIN || 'panel', adminAt: firebase.firestore.FieldValue.serverTimestamp() });
                });
                await khaateLaao();
            } catch (e) { haal('Not saved: ' + e.message, false); $(btn).prop('disabled', false); }
        }
        $('#khaate').on('click', 'button.kOk', function () {
            if (!confirm('Did you confirm this account belongs to this person? Money will go here.')) return;
            khaataBadlo(this, $(this).data('id'), 'chalu');
        });
        $('#khaate').on('click', 'button.kNo', function () { khaataBadlo(this, $(this).data('id'), 'galat'); });

        $('#sSave').on('click', async function () {
            var s = {};
            ['chalu', 'manzooriChahiye', 'dukaan', 'driver'].forEach(function (k) { s[k] = $('#s_' + k).is(':checked'); });
            var galat = false;
            ['minRakam', 'rokRakam', 'ekAadmiHadd', 'ekDinHadd', 'khaataBadlaRokGhante'].forEach(function (k) {
                var v = Number($('#s_' + k).val());
                if (!isFinite(v) || v < 0 || $('#s_' + k).val() === '') galat = true; else s[k] = v;
            });
            if (galat) { haal('Enter a number (0 or more) in every box.', false); return; }
            if (s.minRakam < 1) { haal('Minimum must be at least ₹1.', false); return; }
            if (!s.manzooriChahiye && !confirm('Turn OFF daily approve? Payouts will go automatically every night.')) return;
            s.updatedBy = ADMIN || 'panel';
            s.updatedAt = firebase.firestore.FieldValue.serverTimestamp();
            try { await database.collection('settings').doc('autoPayout').set(s, { merge: true }); haal('Settings saved.', true); }
            catch (e) { haal('Not saved: ' + e.message, false); }
        });
    });
</script>
@endsection
