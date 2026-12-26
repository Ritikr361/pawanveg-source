@extends('layouts.app')
@section('content')
<div class="page-wrapper">
    @include('khelo._head', ['title' => 'Coins'])
    <div class="container-fluid">
        <div class="card border mb-3">
            <div class="card-body">
                <form id="dhoondh" class="form-inline" style="gap:8px">
                    <input type="text" class="form-control" id="q" placeholder="Phone number or user ID" style="min-width:280px">
                    <button class="btn btn-primary rounded-full" type="submit"><i class="mdi mdi-magnify mr-1"></i>Search</button>
                </form>
                <div id="user" class="mt-3"></div>
            </div>
        </div>
        <div class="card border">
            <div class="card-header border-0"><h3 class="text-dark-2 mb-0 h4">Top 20 by coins</h3></div>
            <div class="card-body">
                <div class="table-responsive">
                    <table class="table table-hover table-striped table-bordered">
                        <thead><tr><th>#</th><th>Name</th><th>Phone</th><th>Coins</th><th>Earned</th><th>Spent</th><th>Streak</th></tr></thead>
                        <tbody id="top"><tr><td colspan="7">Loading…</td></tr></tbody>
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
    // Kisi grahak ke coins dekho / jodo-ghatao (kaaran ke saath, ledger mein 'admin')
    var abhiUid = null, abhiWallet = null;

    function phoneSaaf(p) { return String(p || '').replace(/\D/g, '').slice(-10); }

    async function uidDhoondho(q) {
        q = q.trim();
        var d = await database.collection('khelo_wallet').doc(q).get();
        if (d.exists) return q;
        var ph = phoneSaaf(q);
        if (ph.length !== 10) return null;
        // wallet mein phone jaise bhi likha ho — dono roop dekho
        var tries = [ph, '+91' + ph, '91' + ph];
        for (var i = 0; i < tries.length; i++) {
            var s = await database.collection('khelo_wallet').where('phone', '==', tries[i]).limit(1).get();
            if (!s.empty) return s.docs[0].id;
        }
        var u = await database.collection('users').where('phoneNumber', 'in', tries).limit(1).get();
        return u.empty ? null : u.docs[0].id;
    }

    async function userDikhao(uid) {
        abhiUid = uid;
        var w = await database.collection('khelo_wallet').doc(uid).get();
        abhiWallet = w.exists ? w.data() : {};
        var x = abhiWallet;
        var led = await database.collection('khelo_ledger').where('uid', '==', uid).orderBy('createdAt', 'desc').limit(50).get();
        var rows = led.docs.map(function (d) {
            var l = d.data();
            return '<tr><td>' + kheloTareekh(l.createdAt) + '</td><td>' + kheloEsc(l.kya) + '</td><td>' + kheloEsc(l.source) +
                '</td><td class="' + (l.c > 0 ? 'text-success' : 'text-danger') + '">' + (l.c > 0 ? '+' : '') + l.c + '</td></tr>';
        }).join('');
        $('#user').html(
            '<div class="row">' +
            '<div class="col-md-5"><div class="card border"><div class="card-body">' +
            '<h4 class="mb-1">' + kheloEsc(x.naam || uid) + '</h4><p class="text-muted mb-2">' + kheloEsc(x.phone) + ' · ' + kheloEsc(uid) + '</p>' +
            '<h2 class="mb-1">🪙 ' + (x.coins || 0) + '</h2>' +
            '<p class="mb-3">Earned ' + (x.kamaye || 0) + ' · Spent ' + (x.kharche || 0) + ' · Streak ' + (x.streak || 0) + '</p>' +
            '<h5>Adjust coins</h5><div class="d-flex" style="gap:6px">' +
            '<input type="number" id="adjC" class="form-control" placeholder="+50 or -50" style="width:120px">' +
            '<input type="text" id="adjR" class="form-control" placeholder="Reason">' +
            '<button class="btn btn-primary" id="adjBtn">Save</button></div>' +
            '</div></div></div>' +
            '<div class="col-md-7"><div class="table-responsive"><table class="table table-sm table-bordered"><thead><tr><th>Date</th><th>What</th><th>Source</th><th>Coins</th></tr></thead><tbody>' +
            (rows || '<tr><td colspan="4">No coin history.</td></tr>') + '</tbody></table></div></div></div>');
    }

    async function topLaao() {
        var s = await database.collection('khelo_wallet').orderBy('coins', 'desc').limit(20).get();
        $('#top').html(s.docs.map(function (d, i) {
            var x = d.data();
            return '<tr><td>' + (i + 1) + '</td><td><a href="#" class="khol" data-uid="' + d.id + '">' + kheloEsc(x.naam || d.id) + '</a></td><td>' +
                kheloEsc(x.phone) + '</td><td>' + (x.coins || 0) + '</td><td>' + (x.kamaye || 0) + '</td><td>' + (x.kharche || 0) + '</td><td>' + (x.streak || 0) + '</td></tr>';
        }).join('') || '<tr><td colspan="7">No players yet.</td></tr>');
    }

    $(function () {
        topLaao().catch(function (e) { console.log(e); $('#top').html('<tr><td colspan="7">Could not load.</td></tr>'); });

        $('#dhoondh').on('submit', async function (e) {
            e.preventDefault();
            $('#user').html('Searching…');
            try {
                var uid = await uidDhoondho($('#q').val());
                if (!uid) { $('#user').html('<p class="text-danger">No customer found.</p>'); return; }
                await userDikhao(uid);
            } catch (er) { console.log(er); $('#user').html('<p class="text-danger">' + kheloEsc(er.message) + '</p>'); }
        });

        $('#top').on('click', 'a.khol', function (e) { e.preventDefault(); userDikhao($(this).data('uid')); window.scrollTo(0, 0); });

        // Coins badlo — wallet aur ledger ek saath (batch)
        $('#user').on('click', '#adjBtn', async function () {
            var c = parseInt($('#adjC').val(), 10), reason = $('#adjR').val().trim();
            if (!c || !reason) { alert('Enter coins (+/-) and a reason.'); return; }
            if ((abhiWallet.coins || 0) + c < 0) { alert('Coins cannot go below 0.'); return; }
            var inc = firebase.firestore.FieldValue.increment;
            var b = database.batch();
            var wRef = database.collection('khelo_wallet').doc(abhiUid);
            var upd = { coins: inc(c), updatedAt: firebase.firestore.FieldValue.serverTimestamp() };
            if (c > 0) upd.kamaye = inc(c); else upd.kharche = inc(-c);
            b.set(wRef, upd, { merge: true });
            b.set(database.collection('khelo_ledger').doc(), {
                uid: abhiUid, naam: abhiWallet.naam || '', phone: abhiWallet.phone || '', c: c,
                kya: 'Admin: ' + reason, source: 'admin', createdAt: firebase.firestore.FieldValue.serverTimestamp()
            });
            try { await b.commit(); await userDikhao(abhiUid); topLaao(); } catch (e) { alert('Could not save: ' + e.message); }
        });
    });
</script>
@endsection
