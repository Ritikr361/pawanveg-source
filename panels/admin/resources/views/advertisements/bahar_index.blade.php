@extends('layouts.app')
{{--
    27 Nov 2026 — BAHAR KE ADS ki list

    Har ad ke saath uski ginti: kitni baar dikha (views) aur kitni baar dabaya
    (clicks). Ginti grahak app `ad_stats/<adId>` mein likhta hai — ek grahak
    ek baar app kholne par ek ad ko ek hi baar "dekha" ginta hai.
    Yahi ginti business ko dikhane ke kaam aati hai ("aapka ad 3,200 logon ne dekha").
--}}
@section('content')
    <div class="page-wrapper">
        <div class="row page-titles">
            <div class="col-md-5 align-self-center">
                <h3 class="text-themecolor">External Ads</h3>
            </div>
            <div class="col-md-7 align-self-center">
                <ol class="breadcrumb">
                    <li class="breadcrumb-item"><a href="{{ url('/dashboard') }}">{{ trans('lang.dashboard') }}</a></li>
                    <li class="breadcrumb-item active">External Ads</li>
                </ol>
            </div>
        </div>
        <div class="container-fluid">
            <div class="card">
                <div class="card-header d-flex justify-content-between align-items-center">
                    <div>Ads from businesses that are not listed on PawanVeg (mobile shops, coaching centres, etc.) and PawanVeg's own announcements, shown in the customer app.</div>
                    <a href="{{ route('external.ads.form') }}" class="btn btn-primary"><i class="fa fa-plus"></i> New Ad</a>
                </div>
                <div class="card-body">
                    <div class="error_top alert alert-danger" style="display:none"></div>
                    <div class="table-responsive">
                        <table class="table table-striped">
                            <thead>
                                <tr>
                                    <th>Business / Headline</th>
                                    <th>Button</th>
                                    <th>Placement</th>
                                    <th>Ends</th>
                                    <th>Status</th>
                                    <th class="text-right">Views</th>
                                    <th class="text-right">Clicks</th>
                                    <th class="text-right">Amount (₹)</th>
                                    <th></th>
                                </tr>
                            </thead>
                            <tbody id="rows">
                                <tr><td colspan="9">Loading...</td></tr>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>
        </div>
    </div>
@endsection
@section('scripts')
    <script>
        var database = firebase.firestore();

        function td(text, cls) {
            return $('<td>').addClass(cls || '').text(text == null ? '' : text);
        }

        function haal(d) {
            var aaj = new Date();
            if (d.isPaused === true) return ['Paused', 'badge-secondary'];
            if (d.paymentStatus !== true) return ['Payment pending (not live)', 'badge-warning'];
            if (d.endDate && d.endDate.toDate() < aaj) return ['Expired', 'badge-dark'];
            if (d.startDate && d.startDate.toDate() > aaj) return ['Scheduled', 'badge-info'];
            return ['Running', 'badge-success'];
        }

        var BUTTON = { call: 'Call', whatsapp: 'WhatsApp', link: 'Link' };

        async function load() {
            var snap = await database.collection('advertisements').where('advertiserType', '==', 'bahar').get();
            var ads = snap.docs.map(function(doc) { var d = doc.data(); d.id = doc.id; return d; });
            ads.sort(function(a, b) {
                return (b.endDate ? b.endDate.seconds : 0) - (a.endDate ? a.endDate.seconds : 0);
            });

            // Har ad ki ginti ek saath
            var stats = await Promise.all(ads.map(function(a) {
                return database.collection('ad_stats').doc(a.id).get().then(function(s) { return s.exists ? s.data() : {}; }).catch(function() { return {}; });
            }));

            var $rows = $('#rows').empty();
            if (ads.length === 0) {
                $rows.append('<tr><td colspan="9">No ads yet. Click "New Ad" to create one.</td></tr>');
                return;
            }
            ads.forEach(function(d, i) {
                var s = stats[i] || {};
                var views = s.views || 0;
                var clicks = s.clicks || 0;
                var h = haal(d);
                var $tr = $('<tr>');
                $('<td>')
                    .append(d.kism === 'notice' ? '<span class="badge badge-primary mr-1">Announcement</span>' : '')
                    .append($('<b>').text(d.businessName || '-'))
                    .append('<br>')
                    .append($('<span class="text-muted">').text(d.title || ''))
                    .appendTo($tr);
                $tr.append(td(d.buttonType === 'none' ? 'No button' : (BUTTON[d.buttonType] || '-') + ' · ' + (d.buttonValue || '')));
                var jagah = d.jagah || ['line', 'list'];
                var JAGAH = { line: 'Home row', list: 'Restaurant list', open: 'App open (full screen)', order: 'After order' };
                $tr.append(td(jagah.map(function(j) { return JAGAH[j] || j; }).join(', ')));
                $tr.append(td(d.endDate ? moment(d.endDate.toDate()).format('D MMM YYYY') : '-'));
                $('<td>').append($('<span class="badge">').addClass(h[1]).text(h[0])).appendTo($tr);
                $tr.append(td(views.toLocaleString('en-IN'), 'text-right'));
                var ctr = views > 0 ? ' (' + (clicks * 100 / views).toFixed(1) + '%)' : '';
                $tr.append(td(clicks.toLocaleString('en-IN') + ctr, 'text-right'));
                $tr.append(td(d.amount ? d.amount.toLocaleString('en-IN') : '-', 'text-right'));

                var $act = $('<td class="text-nowrap">');
                $('<a class="btn btn-sm btn-info mr-1">Edit</a>')
                    .attr('href', '{{ url('external-ads/form') }}/' + encodeURIComponent(d.id))
                    .appendTo($act);
                $('<button class="btn btn-sm btn-secondary mr-1">')
                    .text(d.isPaused === true ? 'Resume' : 'Pause')
                    .on('click', function() {
                        database.collection('advertisements').doc(d.id)
                            .update({ isPaused: !(d.isPaused === true), updatedAt: firebase.firestore.FieldValue.serverTimestamp() })
                            .then(load);
                    })
                    .appendTo($act);
                $('<button class="btn btn-sm btn-danger">Delete</button>')
                    .on('click', function() {
                        if (!confirm('Permanently delete the ad for "' + (d.businessName || '') + '"?')) return;
                        database.collection('advertisements').doc(d.id).delete().then(load);
                    })
                    .appendTo($act);
                $tr.append($act);
                $rows.append($tr);
            });
        }

        load().catch(function(e) {
            console.log(e);
            $('.error_top').text('Could not load the list: ' + (e.message || e)).show();
        });
    </script>
@endsection
