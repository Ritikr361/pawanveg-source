@extends('layouts.app')
@section('content')
<div class="page-wrapper">
    @include('driver_mission._head', ['title' => 'Driver Rewards'])
    <div class="container-fluid">
        <div class="card border">
            <div class="card-header d-flex justify-content-between align-items-center border-0 flex-wrap">
                <div class="card-header-title">
                    <h3 class="text-dark-2 mb-2 h4">Driver Rewards</h3>
                    <p class="mb-0 text-dark-2" id="summary">…</p>
                </div>
                <div class="btn-group" id="tabs">
                    <button class="btn btn-sm btn-primary" data-f="pending">Pending</button>
                    <button class="btn btn-sm btn-outline-primary" data-f="gift">Gifts to hand over</button>
                    <button class="btn btn-sm btn-outline-primary" data-f="done">Paid / Given</button>
                    <button class="btn btn-sm btn-outline-primary" data-f="rejected">Rejected</button>
                    <button class="btn btn-sm btn-outline-primary" data-f="all">All</button>
                </div>
            </div>
            <div class="card-body">
                <p class="text-muted mb-2">Bonus goes to the driver wallet only after you press Approve. Gifts: Approve, hand it over, then press Given.</p>
                <div class="table-responsive">
                    <table class="table table-hover table-striped table-bordered">
                        <thead><tr><th>Date</th><th>Driver</th><th>Phone</th><th>Mission</th><th>Reward</th><th>Status</th><th>Action</th></tr></thead>
                        <tbody id="rows"><tr><td colspan="7">Loading…</td></tr></tbody>
                    </table>
                </div>
            </div>
        </div>
    </div>
</div>
@endsection
@section('scripts')
@include('driver_mission._common')
<script>
    // driver_inaam — server target poora hone par 'pending' banata hai.
    // Bonus: Approve → server (driverInaamPaisa) wallet mein ₹ daal kar 'paid'.
    // Gift: Approve → haath se do → Given.
    var sab = [], filter = 'pending';

    function inaamText(x) {
        return x.type === 'gift' ? ('Gift: ' + mEsc(x.giftNaam)) : mRs(x.rupaye);
    }

    function rowHtml(r) {
        var x = r.data, kaam = '';
        if (x.status === 'pending') {
            kaam = '<button class="btn btn-sm btn-success ok">Approve</button> <button class="btn btn-sm btn-danger no">Reject</button>';
        } else if (x.status === 'approved' && x.type === 'gift') {
            kaam = '<button class="btn btn-sm btn-primary diya">Given ✓</button>';
        } else if (x.status === 'approved') {
            kaam = '<small class="text-muted">Adding to wallet…</small>';
        } else if (x.status === 'rejected') {
            kaam = '<small class="text-muted">' + mEsc(x.reason) + '</small>';
        }
        return '<tr data-id="' + mEsc(r.id) + '"><td>' + mTareekh(x.createdAt) + '</td><td>' + mEsc(x.naam) + '</td><td>' + mEsc(x.phone) +
            '</td><td>' + mEsc(x.title) + '</td><td>' + inaamText(x) + '</td><td>' + mBadge(x.status) + '</td><td>' + kaam + '</td></tr>';
    }

    function dikhao() {
        var list = sab.filter(function (r) {
            var s = r.data.status;
            if (filter === 'all') return true;
            if (filter === 'gift') return r.data.type === 'gift' && s === 'approved';
            if (filter === 'done') return s === 'paid' || s === 'given';
            return s === filter;
        });
        $('#rows').html(list.map(rowHtml).join('') || '<tr><td colspan="7">Nothing here.</td></tr>');
    }

    async function laao() {
        var snap = await database.collection('driver_inaam').orderBy('createdAt', 'desc').limit(500).get();
        sab = snap.docs.map(function (d) { return { id: d.id, data: d.data() }; });
        var pendingRs = 0, pendingGift = 0, mahinaRs = 0, n = new Date();
        var shuru = new Date(n.getFullYear(), n.getMonth(), 1).getTime();
        sab.forEach(function (r) {
            var x = r.data;
            if (x.status === 'pending' && x.type === 'bonus') pendingRs += Number(x.rupaye || 0);
            if (x.type === 'gift' && (x.status === 'pending' || x.status === 'approved')) pendingGift++;
            if (x.status === 'paid' && x.paidAt && x.paidAt.toMillis() >= shuru) mahinaRs += Number(x.rupaye || 0);
        });
        $('#summary').text('Pending bonus: ' + mRs(pendingRs) + ' · Gifts waiting: ' + pendingGift + ' · Bonus paid this month: ' + mRs(mahinaRs));
        dikhao();
    }

    $(async function () {
        try { await laao(); } catch (e) { console.log(e); $('#rows').html('<tr><td colspan="7">Could not load.</td></tr>'); }

        $('#tabs').on('click', 'button', function () {
            filter = $(this).data('f');
            $('#tabs button').removeClass('btn-primary').addClass('btn-outline-primary');
            $(this).removeClass('btn-outline-primary').addClass('btn-primary');
            dikhao();
        });

        async function badlo(btn, id, data) {
            $(btn).prop('disabled', true);
            try {
                data.reviewedAt = firebase.firestore.FieldValue.serverTimestamp();
                await database.collection('driver_inaam').doc(id).update(data);
                await laao();
            } catch (e) { alert('Could not save: ' + e.message); $(btn).prop('disabled', false); }
        }

        $('#rows').on('click', 'button.ok', function () {
            var id = $(this).closest('tr').data('id'), r = sab.find(function (x) { return x.id === id; });
            var msg = r.data.type === 'gift' ? 'Approve gift "' + r.data.giftNaam + '" for ' + r.data.naam + '?'
                : 'Approve ' + mRs(r.data.rupaye) + ' bonus for ' + r.data.naam + '? It goes to the driver wallet.';
            if (!confirm(msg)) return;
            badlo(this, id, { status: 'approved' });
        });
        $('#rows').on('click', 'button.no', function () {
            var id = $(this).closest('tr').data('id');
            var reason = prompt('Why reject? (driver will see this)');
            if (!reason) return;
            badlo(this, id, { status: 'rejected', reason: reason });
        });
        $('#rows').on('click', 'button.diya', function () {
            var id = $(this).closest('tr').data('id');
            if (!confirm('Gift handed over to the driver?')) return;
            badlo(this, id, { status: 'given', givenAt: firebase.firestore.FieldValue.serverTimestamp() });
        });
    });
</script>
@endsection
