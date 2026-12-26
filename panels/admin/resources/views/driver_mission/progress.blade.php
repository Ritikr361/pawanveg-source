@extends('layouts.app')
@section('content')
<div class="page-wrapper">
    @include('driver_mission._head', ['title' => 'Driver Progress'])
    <div class="container-fluid">
        <div class="card border">
            <div class="card-body">
                <p class="text-muted">Counted by the server from delivered orders (since missions started). Week runs Monday to Sunday.</p>
                <div class="table-responsive">
                    <table class="table table-hover table-striped table-bordered">
                        <thead><tr><th>#</th><th>Driver</th><th>Today</th><th>This week</th><th>Total</th><th>Next gift</th><th>Last order</th></tr></thead>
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
    $(async function () {
        try {
            var s = await missionSettings();
            var gifts = (s.gift || []).slice().sort(function (a, b) { return a.orders - b.orders; });
            var din = missionDin(), hafta = missionHafta();
            var snap = await database.collection('driver_mission').get();
            var list = snap.docs.map(function (d) {
                var x = d.data();
                return { naam: x.naam, aaj: x.din === din ? Number(x.dinCount || 0) : 0, hafta: x.hafta === hafta ? Number(x.haftaCount || 0) : 0, kul: Number(x.kulCount || 0), at: x.updatedAt };
            }).sort(function (a, b) { return b.hafta - a.hafta || b.kul - a.kul; });
            $('#rows').html(list.map(function (x, i) {
                var agla = gifts.find(function (g) { return x.kul < g.orders; });
                return '<tr><td>' + (i + 1) + '</td><td>' + mEsc(x.naam) + '</td><td>' + x.aaj + '</td><td><b>' + x.hafta + '</b></td><td>' + x.kul + '</td><td>' +
                    (agla ? mEsc(agla.naam) + ' — ' + (agla.orders - x.kul) + ' more' : 'All gifts done') + '</td><td>' + mTareekh(x.at) + '</td></tr>';
            }).join('') || '<tr><td colspan="7">No delivered orders counted yet.</td></tr>');
        } catch (e) { console.log(e); $('#rows').html('<tr><td colspan="7">Could not load.</td></tr>'); }
    });
</script>
@endsection
