@extends('layouts.app')
@section('content')
<div class="page-wrapper">
    @include('khelo._head', ['title' => 'Creator Reels'])
    <div class="container-fluid">
        <div class="card border">
            <div class="card-header d-flex justify-content-between align-items-center border-0 flex-wrap">
                <div class="card-header-title">
                    <h3 class="text-dark-2 mb-2 h4">Creator Reels</h3>
                    <p class="mb-0 text-dark-2" id="budgetLine">This month creator budget: …</p>
                </div>
                <div class="btn-group" id="reelTabs">
                    <button class="btn btn-sm btn-primary" data-f="pending">Pending</button>
                    <button class="btn btn-sm btn-outline-primary" data-f="approved">Approved + Paid</button>
                    <button class="btn btn-sm btn-outline-primary" data-f="rejected">Rejected</button>
                    <button class="btn btn-sm btn-outline-primary" data-f="budget-full">Budget full</button>
                    <button class="btn btn-sm btn-outline-primary" data-f="all">All</button>
                </div>
            </div>
            <div class="card-body">
                <div class="table-responsive">
                    <table class="table table-hover table-striped table-bordered">
                        <thead><tr><th>Date</th><th>Name</th><th>Phone</th><th>Platform</th><th>Link</th><th>Status</th><th>Views</th><th>₹</th><th>Action</th></tr></thead>
                        <tbody id="reelRows"><tr><td colspan="9">Loading…</td></tr></tbody>
                    </table>
                </div>
            </div>
        </div>
    </div>
</div>
@endsection
@section('scripts')
@include('khelo._common')
<script>
    // Reel ki jaanch — views daalo, ₹ apne aap tier se, Approve/Reject.
    // Approve ke baad server (khelo.js trigger) budget dekh kar wallet mein paisa daalta hai.
    var settings = KHELO_DEFAULT, sabReels = [], filter = 'pending';

    function rowHtml(r) {
        var x = r.data, kaam = '';
        if (x.status === 'pending' || x.status === 'budget-full') {
            kaam = '<div class="d-flex" style="gap:6px;min-width:330px">' +
                '<input type="number" min="0" class="form-control form-control-sm v" placeholder="Views" value="' + (x.views || '') + '" style="width:100px">' +
                '<input type="number" min="0" class="form-control form-control-sm r" placeholder="₹" value="' + (x.rupaye || '') + '" style="width:90px">' +
                '<button class="btn btn-sm btn-success ok">Approve</button>' +
                '<button class="btn btn-sm btn-danger no">Reject</button></div>';
        } else if (x.status === 'rejected') {
            kaam = '<small class="text-muted">' + kheloEsc(x.reason) + '</small>';
        }
        var link = String(x.link || '');
        var safe = /^https?:\/\//i.test(link) ? link : '#';
        return '<tr data-id="' + r.id + '"><td>' + kheloTareekh(x.createdAt) + '</td><td>' + kheloEsc(x.naam) + '</td><td>' + kheloEsc(x.phone) +
            '</td><td>' + kheloEsc(x.platform) + '</td><td><a href="' + kheloEsc(safe) + '" target="_blank" rel="noopener noreferrer">Open ↗</a></td><td>' +
            kheloBadge(x.status) + '</td><td>' + (x.views != null ? Number(x.views).toLocaleString('en-IN') : '') + '</td><td>' +
            (x.rupaye ? kheloRs(x.rupaye) : '') + '</td><td>' + kaam + '</td></tr>';
    }

    function dikhao() {
        var list = sabReels.filter(function (r) {
            var s = r.data.status;
            if (filter === 'all') return true;
            if (filter === 'approved') return s === 'approved' || s === 'paid';
            return s === filter;
        });
        $('#reelRows').html(list.map(rowHtml).join('') || '<tr><td colspan="9">Nothing here.</td></tr>');
    }

    async function laao() {
        var snap = await database.collection('creator_reels').orderBy('createdAt', 'desc').limit(300).get();
        sabReels = snap.docs.map(function (d) { return { id: d.id, data: d.data() }; });
        var shuru = kheloMahinaShuru().toMillis(), used = 0;
        sabReels.forEach(function (r) {
            if (r.data.status === 'paid' && r.data.paidAt && r.data.paidAt.toMillis() >= shuru) used += Number(r.data.rupaye || 0);
        });
        $('#budgetLine').text('This month creator budget: ' + kheloRs(used) + ' used of ' + kheloRs(settings.creatorBudget));
        dikhao();
    }

    $(async function () {
        settings = await kheloSettings();
        try { await laao(); } catch (e) { console.log(e); $('#reelRows').html('<tr><td colspan="9">Could not load.</td></tr>'); }

        $('#reelTabs').on('click', 'button', function () {
            filter = $(this).data('f');
            $('#reelTabs button').removeClass('btn-primary').addClass('btn-outline-primary');
            $(this).removeClass('btn-outline-primary').addClass('btn-primary');
            dikhao();
        });

        // views likhte hi ₹ ka sujhaav
        $('#reelRows').on('input', 'input.v', function () {
            var v = parseInt($(this).val() || '0', 10);
            $(this).closest('tr').find('input.r').val(kheloTier(v, settings.creatorTier) || '');
        });

        $('#reelRows').on('click', 'button.ok', async function () {
            var tr = $(this).closest('tr'), id = tr.data('id');
            var views = parseInt(tr.find('input.v').val() || '0', 10);
            var rs = parseInt(tr.find('input.r').val() || '0', 10);
            if (!(rs > 0)) { alert('Enter the ₹ amount (views below 1,000 get no reward — use Reject).'); return; }
            if (!confirm('Approve this reel for ' + kheloRs(rs) + '? Money goes to the customer wallet.')) return;
            $(this).prop('disabled', true);
            try {
                await database.collection('creator_reels').doc(id).update({
                    status: 'approved', views: views, rupaye: rs,
                    reviewedAt: firebase.firestore.FieldValue.serverTimestamp(), reason: firebase.firestore.FieldValue.delete()
                });
                await laao();
            } catch (e) { alert('Could not save: ' + e.message); $(this).prop('disabled', false); }
        });

        $('#reelRows').on('click', 'button.no', async function () {
            var id = $(this).closest('tr').data('id');
            var reason = prompt('Why reject? (customer will see this)');
            if (!reason) return;
            try {
                await database.collection('creator_reels').doc(id).update({
                    status: 'rejected', reason: reason, reviewedAt: firebase.firestore.FieldValue.serverTimestamp()
                });
                await laao();
            } catch (e) { alert('Could not save: ' + e.message); }
        });
    });
</script>
@endsection
