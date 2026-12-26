@extends('layouts.app')
@section('content')
<div class="page-wrapper">
    @include('khelo._head', ['title' => 'Khelo Dashboard'])
    <div class="container-fluid">
        <p class="text-muted mb-3">This month (from the 1st). Numbers load from Firestore.</p>
        <div class="row" id="kheloCards">
            @foreach ([['players', 'Players (games)'], ['given', 'Coins given'], ['spent', 'Coins spent'], ['inaam', 'Rewards redeemed'], ['creator', 'Creator paid'], ['pending', 'Reels to review']] as $c)
                <div class="col-md-4 col-lg-2 mb-3">
                    <div class="card border h-100">
                        <div class="card-body">
                            <p class="text-dark-2 mb-1">{{ $c[1] }}</p>
                            <h3 class="mb-0" id="k_{{ $c[0] }}">…</h3>
                            <small class="text-muted" id="k_{{ $c[0] }}_sub"></small>
                        </div>
                    </div>
                </div>
            @endforeach
        </div>
        <div class="card border">
            <div class="card-header border-0">
                <h3 class="text-dark-2 mb-0 h4">Latest coin activity</h3>
            </div>
            <div class="card-body">
                <div class="table-responsive">
                    <table class="table table-hover table-striped table-bordered">
                        <thead><tr><th>Date</th><th>Name</th><th>Phone</th><th>What</th><th>Source</th><th>Coins</th></tr></thead>
                        <tbody id="kheloLedger"><tr><td colspan="6">Loading…</td></tr></tbody>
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
    // Mahine ka hisaab — ek baar padh kar yahin jodte hain (data chhota hai)
    $(async function () {
        var s = await kheloSettings();
        var shuru = kheloMahinaShuru();

        try {
            var led = await database.collection('khelo_ledger').where('createdAt', '>=', shuru).get();
            var players = {}, given = 0, spent = 0;
            led.forEach(function (d) {
                var x = d.data();
                if (x.source === 'game') players[x.uid] = 1;
                if (x.c > 0) given += x.c; else spent += -x.c;
            });
            $('#k_players').text(Object.keys(players).length);
            $('#k_given').text(given.toLocaleString('en-IN'));
            $('#k_spent').text(spent.toLocaleString('en-IN'));
        } catch (e) { console.log(e); $('#k_players,#k_given,#k_spent').text('—'); }

        try {
            var red = await database.collection('khelo_redemptions').where('createdAt', '>=', shuru).get();
            var rs = 0;
            red.forEach(function (d) { rs += Number(d.data().rupaye || 0); });
            $('#k_inaam').text(red.size);
            $('#k_inaam_sub').text(kheloRs(rs) + ' of ' + kheloRs(s.gameBudget) + ' budget');
        } catch (e) { console.log(e); $('#k_inaam').text('—'); }

        try {
            var paid = await database.collection('creator_reels').where('status', '==', 'paid').get();
            var cr = 0;
            paid.forEach(function (d) {
                var x = d.data();
                if (x.paidAt && x.paidAt.toMillis() >= shuru.toMillis()) cr += Number(x.rupaye || 0);
            });
            $('#k_creator').text(kheloRs(cr));
            $('#k_creator_sub').text('of ' + kheloRs(s.creatorBudget) + ' budget');
            var pend = await database.collection('creator_reels').where('status', '==', 'pending').get();
            $('#k_pending').html('<a href="{{ url('khelo/reels') }}">' + pend.size + '</a>');
        } catch (e) { console.log(e); $('#k_creator,#k_pending').text('—'); }

        try {
            var last = await database.collection('khelo_ledger').orderBy('createdAt', 'desc').limit(20).get();
            var html = '';
            last.forEach(function (d) {
                var x = d.data();
                html += '<tr><td>' + kheloTareekh(x.createdAt) + '</td><td>' + kheloEsc(x.naam) + '</td><td>' + kheloEsc(x.phone) +
                    '</td><td>' + kheloEsc(x.kya) + '</td><td>' + kheloEsc(x.source) + '</td><td class="' + (x.c > 0 ? 'text-success' : 'text-danger') + '">' +
                    (x.c > 0 ? '+' : '') + x.c + '</td></tr>';
            });
            $('#kheloLedger').html(html || '<tr><td colspan="6">No activity yet.</td></tr>');
        } catch (e) { console.log(e); $('#kheloLedger').html('<tr><td colspan="6">Could not load.</td></tr>'); }
    });
</script>
@endsection
