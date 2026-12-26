@extends('layouts.app')
@section('content')
<div class="page-wrapper">
    @include('khelo._head', ['title' => 'Khelo Settings'])
    <div class="container-fluid">
        <div class="card border">
            <div class="card-body">
                <p class="text-muted">Changes apply in the app right away — no app update needed.</p>
                <div class="row">
                    <div class="col-md-6">
                        <h4>Coins</h4>
                        <div class="form-group row"><label class="col-6">Daily game coin limit</label><input type="number" class="form-control col-4" id="gameRozHadd"></div>
                        <div class="form-group row"><label class="col-6">Coins per delivered order</label><input type="number" class="form-control col-4" id="orderCoins"></div>
                        <div class="form-group row"><label class="col-6">First order of the week bonus</label><input type="number" class="form-control col-4" id="hafteKaPehlaBonus"></div>
                        <div class="form-group row"><label class="col-6">7-day streak bonus</label><input type="number" class="form-control col-4" id="streakBonus"></div>
                        <h4 class="mt-4">Monthly budgets (₹)</h4>
                        <div class="form-group row"><label class="col-6">Game rewards budget</label><input type="number" class="form-control col-4" id="gameBudget"></div>
                        <div class="form-group row"><label class="col-6">Creator Club budget</label><input type="number" class="form-control col-4" id="creatorBudget"></div>
                        <div class="form-group row"><label class="col-6">Max creator rewards per person / month</label><input type="number" class="form-control col-4" id="creatorMahineMax"></div>
                    </div>
                    <div class="col-md-6">
                        <h4>Games</h4>
                        <table class="table table-sm table-bordered">
                            <thead><tr><th>Game</th><th>Max coins / play</th><th>Turned off</th></tr></thead>
                            <tbody id="games"></tbody>
                        </table>
                    </div>
                </div>
                <h4 class="mt-3">Rewards</h4>
                <table class="table table-sm table-bordered">
                    <thead><tr><th>ID</th><th>Name</th><th>Emoji</th><th>Coins needed</th><th>₹ to wallet</th></tr></thead>
                    <tbody id="inaam"></tbody>
                </table>
                <h4 class="mt-3">Creator reward tiers</h4>
                <table class="table table-sm table-bordered" style="max-width:420px">
                    <thead><tr><th>From views</th><th>₹ reward</th></tr></thead>
                    <tbody id="tier"></tbody>
                </table>
                <button class="btn btn-primary rounded-full" id="save"><i class="mdi mdi-content-save mr-1"></i>Save settings</button>
                <span id="saved" class="ml-3 text-success" style="display:none">Saved ✓</span>
            </div>
        </div>
    </div>
</div>
@endsection
@section('scripts')
@include('khelo._common')
<script>
    // khelo_settings/main — har field yahan se. Doc na ho to KHELO_DEFAULT.
    var NUM = ['gameRozHadd', 'orderCoins', 'hafteKaPehlaBonus', 'streakBonus', 'gameBudget', 'creatorBudget', 'creatorMahineMax'];

    $(async function () {
        var s = await kheloSettings();
        NUM.forEach(function (k) { $('#' + k).val(s[k]); });
        $('#games').html(Object.keys(KHELO_GAMES).map(function (g) {
            return '<tr data-g="' + g + '"><td>' + KHELO_GAMES[g] + '</td><td><input type="number" class="form-control form-control-sm mx" value="' +
                ((s.gameMax || {})[g] != null ? s.gameMax[g] : KHELO_DEFAULT.gameMax[g]) + '"></td><td><input type="checkbox" class="band" ' +
                ((s.gameBand || {})[g] ? 'checked' : '') + '></td></tr>';
        }).join(''));
        $('#inaam').html((s.inaam || KHELO_DEFAULT.inaam).map(function (r) {
            return '<tr data-id="' + kheloEsc(r.id) + '"><td>' + kheloEsc(r.id) + '</td>' +
                '<td><input class="form-control form-control-sm n" value="' + kheloEsc(r.naam) + '"></td>' +
                '<td><input class="form-control form-control-sm e" value="' + kheloEsc(r.emoji) + '" style="width:70px"></td>' +
                '<td><input type="number" class="form-control form-control-sm c" value="' + r.coins + '"></td>' +
                '<td><input type="number" class="form-control form-control-sm r" value="' + r.rupaye + '"></td></tr>';
        }).join(''));
        $('#tier').html((s.creatorTier || KHELO_DEFAULT.creatorTier).map(function (t) {
            return '<tr><td><input type="number" class="form-control form-control-sm v" value="' + t.views + '"></td>' +
                '<td><input type="number" class="form-control form-control-sm r" value="' + t.rupaye + '"></td></tr>';
        }).join(''));

        $('#save').on('click', async function () {
            var d = {};
            NUM.forEach(function (k) { d[k] = Number($('#' + k).val() || 0); });
            d.gameMax = {}; d.gameBand = {};
            $('#games tr').each(function () {
                var g = $(this).data('g');
                d.gameMax[g] = Number($(this).find('.mx').val() || 0);
                d.gameBand[g] = $(this).find('.band').is(':checked');
            });
            d.inaam = $('#inaam tr').map(function () {
                return { id: String($(this).data('id')), naam: $(this).find('.n').val(), emoji: $(this).find('.e').val(),
                    coins: Number($(this).find('.c').val() || 0), rupaye: Number($(this).find('.r').val() || 0) };
            }).get();
            d.creatorTier = $('#tier tr').map(function () {
                return { views: Number($(this).find('.v').val() || 0), rupaye: Number($(this).find('.r').val() || 0) };
            }).get().sort(function (a, b) { return a.views - b.views; });
            d.updatedAt = firebase.firestore.FieldValue.serverTimestamp();
            $(this).prop('disabled', true);
            try {
                await database.collection('khelo_settings').doc('main').set(d, { merge: true });
                $('#saved').show().delay(2000).fadeOut();
            } catch (e) { alert('Could not save: ' + e.message); }
            $(this).prop('disabled', false);
        });
    });
</script>
@endsection
