@extends('layouts.app')
@section('content')
<div class="page-wrapper">
    @include('driver_mission._head', ['title' => 'Mission Settings'])
    <div class="container-fluid">
        <div class="card border">
            <div class="card-body">
                <p class="text-muted">Changes apply in the driver app right away — no app update needed. Leave a row's orders empty to remove it.</p>
                <div class="form-group row">
                    <label class="col-md-4">Missions on</label>
                    <div class="col-md-4"><input type="checkbox" id="chalu"> <small class="text-muted">Off = orders are not counted</small></div>
                </div>
                <div class="form-group row">
                    <label class="col-md-4">Max counted orders from one customer per day</label>
                    <input type="number" min="1" class="form-control col-md-2" id="ekGrahakRozHadd">
                </div>

                <h4 class="mt-3">Daily targets</h4>
                <table class="table table-sm table-bordered" style="max-width:520px">
                    <thead><tr><th>ID</th><th>Orders in a day</th><th>₹ bonus</th></tr></thead>
                    <tbody id="roz"></tbody>
                </table>

                <h4 class="mt-3">Rush hour</h4>
                <table class="table table-sm table-bordered" style="max-width:820px">
                    <thead><tr><th>ID</th><th>Name</th><th>From hour (0-23)</th><th>To hour</th><th>Orders</th><th>₹ bonus</th></tr></thead>
                    <tbody id="rush"></tbody>
                </table>

                <h4 class="mt-3">Weekly targets (Mon–Sun)</h4>
                <table class="table table-sm table-bordered" style="max-width:520px">
                    <thead><tr><th>ID</th><th>Orders in a week</th><th>₹ bonus</th></tr></thead>
                    <tbody id="hafta"></tbody>
                </table>

                <h4 class="mt-3">Big gifts (total orders)</h4>
                <table class="table table-sm table-bordered" style="max-width:960px">
                    <thead><tr><th>ID</th><th>Gift name</th><th>Photo URL (https, optional)</th><th>Total orders</th></tr></thead>
                    <tbody id="gift"></tbody>
                </table>

                <button class="btn btn-primary rounded-full" id="save"><i class="mdi mdi-content-save mr-1"></i>Save settings</button>
                <span id="saved" class="ml-3 text-success" style="display:none">Saved ✓</span>
            </div>
        </div>
    </div>
</div>
@endsection
@section('scripts')
@include('driver_mission._common')
<script>
    // driver_mission_settings/main — har table mein 2 khaali line naye mission ke liye.
    // ID badalna = naya mission (purana inaam dobara ban sakta hai) — isliye ID mat badlo.
    var COLS = {
        roz: [['id', 'text'], ['orders', 'number'], ['rupaye', 'number']],
        rush: [['id', 'text'], ['naam', 'text'], ['shuru', 'number'], ['khatam', 'number'], ['orders', 'number'], ['rupaye', 'number']],
        hafta: [['id', 'text'], ['orders', 'number'], ['rupaye', 'number']],
        gift: [['id', 'text'], ['naam', 'text'], ['photo', 'url'], ['orders', 'number']]
    };

    function table(k, rows) {
        var khaali = {};
        $('#' + k).html(rows.concat([khaali, khaali]).map(function (r) {
            return '<tr>' + COLS[k].map(function (c) {
                return '<td><input type="' + c[1] + '" class="form-control form-control-sm" data-c="' + c[0] + '" value="' + mEsc(r[c[0]] != null ? r[c[0]] : '') + '"></td>';
            }).join('') + '</tr>';
        }).join(''));
    }

    function padho(k) {
        var out = [];
        $('#' + k + ' tr').each(function () {
            var r = {};
            $(this).find('input').each(function () {
                var c = $(this).data('c'), v = $(this).val().trim(), num = $(this).attr('type') === 'number';
                r[c] = num ? (v === '' ? null : Number(v)) : v;
            });
            if (!(r.orders > 0)) return;
            if (!r.id) r.id = k + r.orders;
            r.id = String(r.id).replace(/[^a-zA-Z0-9]/g, '');
            out.push(r);
        });
        return out;
    }

    $(async function () {
        var s = await missionSettings();
        $('#chalu').prop('checked', s.chalu !== false);
        $('#ekGrahakRozHadd').val(s.ekGrahakRozHadd);
        Object.keys(COLS).forEach(function (k) { table(k, s[k] || []); });

        $('#save').on('click', async function () {
            var data = { chalu: $('#chalu').is(':checked'), ekGrahakRozHadd: Number($('#ekGrahakRozHadd').val() || 3) };
            Object.keys(COLS).forEach(function (k) { data[k] = padho(k); });
            var galat = data.rush.find(function (r) { return !(r.shuru >= 0 && r.khatam <= 24 && r.shuru < r.khatam); });
            if (galat) { alert('Rush hour "' + galat.id + '": From hour must be less than To hour (0-24).'); return; }
            var photo = data.gift.find(function (g) { return g.photo && !/^https:\/\//.test(g.photo); });
            if (photo) { alert('Gift "' + photo.id + '": photo link must start with https://'); return; }
            var bada = data.roz.concat(data.rush, data.hafta).find(function (r) { return !(r.rupaye > 0 && r.rupaye <= 5000); });
            if (bada) { alert('"' + bada.id + '": bonus must be between ₹1 and ₹5000.'); return; }
            data.updatedAt = firebase.firestore.FieldValue.serverTimestamp();
            $(this).prop('disabled', true);
            try {
                await database.collection('driver_mission_settings').doc('main').set(data);
                Object.keys(COLS).forEach(function (k) { table(k, data[k]); });
                $('#saved').show().delay(2000).fadeOut();
            } catch (e) { alert('Could not save: ' + e.message); }
            $(this).prop('disabled', false);
        });
    });
</script>
@endsection
