@extends('layouts.app')
@section('content')
<div class="page-wrapper">
    @include('khelo._head', ['title' => 'Rewards redeemed'])
    <div class="container-fluid">
        <div class="card border">
            <div class="card-header border-0">
                <h3 class="text-dark-2 mb-2 h4">Rewards redeemed</h3>
                <p class="mb-0 text-dark-2" id="kul">…</p>
            </div>
            <div class="card-body">
                <div class="table-responsive">
                    <table class="table table-hover table-striped table-bordered">
                        <thead><tr><th>Date</th><th>Name</th><th>Phone</th><th>Reward</th><th>Coins</th><th>₹ to wallet</th></tr></thead>
                        <tbody id="rows"><tr><td colspan="6">Loading…</td></tr></tbody>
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
    // Kisne kaunsa inaam liya — har inaam ka ₹ grahak ke wallet mein gaya
    $(async function () {
        try {
            var s = await database.collection('khelo_redemptions').orderBy('createdAt', 'desc').limit(300).get();
            var shuru = kheloMahinaShuru().toMillis(), mahina = 0;
            $('#rows').html(s.docs.map(function (d) {
                var x = d.data();
                if (x.createdAt && x.createdAt.toMillis() >= shuru) mahina += Number(x.rupaye || 0);
                return '<tr><td>' + kheloTareekh(x.createdAt) + '</td><td>' + kheloEsc(x.naam) + '</td><td>' + kheloEsc(x.phone) + '</td><td>' +
                    kheloEsc(x.inaamNaam) + '</td><td>' + (x.coins || 0) + '</td><td>' + kheloRs(x.rupaye) + '</td></tr>';
            }).join('') || '<tr><td colspan="6">No rewards redeemed yet.</td></tr>');
            var st = await kheloSettings();
            $('#kul').text('This month: ' + kheloRs(mahina) + ' of ' + kheloRs(st.gameBudget) + ' budget');
        } catch (e) { console.log(e); $('#rows').html('<tr><td colspan="6">Could not load.</td></tr>'); }
    });
</script>
@endsection
