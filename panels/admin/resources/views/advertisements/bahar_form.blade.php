@extends('layouts.app')
{{--
    27 Nov 2026 — BAHAR KE BUSINESS KA AD (naya / edit)

    Mobile shop, coaching, kapde ki dukaan jaise business jo PawanVeg par list
    nahi hain, par grahak app par apna ad chalwana chahte hain. Paisa Sachin
    seedha business se lete hain — app mein koi payment nahi.

    Data wahi `advertisements` collection mein jaata hai jisse grahak app ad
    padhta hai. Pehchaan: `advertiserType: 'bahar'`. Dukaan wale ad se farak:
      - `vendorId` khaali — ad dabane par dukaan ka menu nahi khulta
      - `buttonType` (call / whatsapp / link) + `buttonValue` — dabane par yahi khulta hai
      - `jagah` — ['line'] home ki ad wali line, ['list'] dukaanon ki list ke beech, ya dono

    ⚠️ App sirf woh ad dikhata hai jisme status 'approved', paymentStatus true,
    aur aaj ki date startDate-endDate ke beech ho. Isliye "Paisa mila" ka tick
    na ho to ad app par nahi aayega — ye jaan-boojh kar hai.
--}}
@section('content')
    <div class="page-wrapper">
        <div class="row page-titles">
            <div class="col-md-5 align-self-center">
                <h3 class="text-themecolor" id="page-title">External Ad</h3>
            </div>
            <div class="col-md-7 align-self-center">
                <ol class="breadcrumb">
                    <li class="breadcrumb-item"><a href="{{ url('/dashboard') }}">{{ trans('lang.dashboard') }}</a></li>
                    <li class="breadcrumb-item"><a href="{{ route('external.ads') }}">External Ads</a></li>
                    <li class="breadcrumb-item active" id="crumb">New</li>
                </ol>
            </div>
        </div>
        <div class="container-fluid">
            <div class="row">
                <div class="col-lg-7 col-md-12">
                    <div class="card pb-4">
                        <div class="card-body">
                            <div class="error_top alert alert-danger" style="display:none"></div>
                            <fieldset>
                                <legend>Business</legend>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Ad kind *</label>
                                    <div class="col-8">
                                        <select class="form-control" id="kism">
                                            <option value="ad">Sponsored ad (paid by an outside business)</option>
                                            <option value="notice">PawanVeg announcement (our own offer or news)</option>
                                        </select>
                                        <div class="form-text text-muted">Sponsored ads carry a yellow "Ad" label. Announcements carry a "PawanVeg" label and need no payment.</div>
                                    </div>
                                </div>
                                <div class="form-group row">
                                    <label class="col-3 control-label" id="businessNameLabel">Business name *</label>
                                    <div class="col-8"><input type="text" class="form-control" id="businessName" placeholder="e.g. Sharma Mobile Shop"></div>
                                </div>
                                <div class="form-group row sirf-ad">
                                    <label class="col-3 control-label">Business phone</label>
                                    <div class="col-8">
                                        <input type="text" class="form-control" id="businessPhone" placeholder="For your records only">
                                        <div class="form-text text-muted">Not shown in the app. Use it to share reports or follow up on payment.</div>
                                    </div>
                                </div>
                                <div class="form-group row sirf-ad">
                                    <label class="col-3 control-label">Amount received (₹)</label>
                                    <div class="col-8"><input type="number" min="0" class="form-control" id="amount"></div>
                                </div>
                                <div class="form-group row sirf-ad">
                                    <label class="col-3 control-label">Payment received</label>
                                    <div class="col-8">
                                        <input type="checkbox" id="paymentStatus">
                                        <label for="paymentStatus">Yes, payment has been received</label>
                                        <div class="form-text text-muted">The ad will <b>not</b> run in the app until this is ticked.</div>
                                    </div>
                                </div>
                            </fieldset>

                            <fieldset class="mt-3">
                                <legend>Ad</legend>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Headline *</label>
                                    <div class="col-8"><input type="text" maxlength="60" class="form-control" id="title" placeholder="e.g. 10% off on new phones"></div>
                                </div>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Short description</label>
                                    <div class="col-8"><textarea rows="2" maxlength="120" class="form-control" id="description" placeholder="e.g. Rajwada Chowk, Jhabua"></textarea></div>
                                </div>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Offer tag</label>
                                    <div class="col-8">
                                        <input type="text" maxlength="16" class="form-control" id="offerTag" placeholder="e.g. 10% OFF">
                                        <div class="form-text text-muted">Optional. Shown as a red ribbon on the image. Keep it very short.</div>
                                    </div>
                                </div>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Media type *</label>
                                    <div class="col-8">
                                        <select class="form-control" id="type">
                                            <option value="restaurant_promotion">Image</option>
                                            <option value="video_promotion">Video</option>
                                        </select>
                                    </div>
                                </div>
                                <div class="form-group row photo-div">
                                    <label class="col-3 control-label">Ad image *</label>
                                    <div class="col-8">
                                        <input type="file" id="coverFile" accept="image/*">
                                        <div class="mt-2" id="coverThumb"></div>
                                        <div class="form-text text-muted">Landscape image, e.g. 1200x600 (2:1), max 1 MB. The top and bottom may be cropped slightly. For the full-screen app-open ad a portrait image (1080x1920) looks best; landscape images are shown in full with a blurred background.</div>
                                    </div>
                                </div>
                                <div class="form-group row photo-div">
                                    <label class="col-3 control-label">Logo</label>
                                    <div class="col-8">
                                        <input type="file" id="logoFile" accept="image/*">
                                        <div class="mt-2" id="logoThumb"></div>
                                    </div>
                                </div>
                                <div class="form-group row video-div d-none">
                                    <label class="col-3 control-label">Video *</label>
                                    <div class="col-8">
                                        <input type="file" id="videoFile" accept="video/mp4,video/webm">
                                        <div class="mt-2" id="videoThumb"></div>
                                        <div class="form-text text-muted">MP4, max 10 MB, landscape.</div>
                                    </div>
                                </div>
                            </fieldset>

                            <fieldset class="mt-3">
                                <legend>When a customer taps the ad</legend>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Button *</label>
                                    <div class="col-8">
                                        <select class="form-control" id="buttonType">
                                            <option value="call">Call</option>
                                            <option value="whatsapp">WhatsApp</option>
                                            <option value="link">Website link</option>
                                            <option value="none">No button (just show the ad)</option>
                                        </select>
                                    </div>
                                </div>
                                <div class="form-group row button-div">
                                    <label class="col-3 control-label" id="buttonValueLabel">Phone number *</label>
                                    <div class="col-8"><input type="text" class="form-control" id="buttonValue"></div>
                                </div>
                                <div class="form-group row button-div">
                                    <label class="col-3 control-label">Button text</label>
                                    <div class="col-8">
                                        <input type="text" maxlength="24" class="form-control" id="ctaText">
                                        <div class="form-text text-muted">Optional. Leave empty to use the default: "Call now", "Chat on WhatsApp" or "Learn more". e.g. "Book a free demo", "Get offer".</div>
                                    </div>
                                </div>
                            </fieldset>

                            <fieldset class="mt-3">
                                <legend>Placement and schedule</legend>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Placement *</label>
                                    <div class="col-8">
                                        <div><input type="checkbox" id="jagahLine" checked> <label for="jagahLine">Home ad row ("Highlights for you")</label></div>
                                        <div><input type="checkbox" id="jagahList" checked> <label for="jagahList">Between restaurants in the list (large card)</label></div>
                                        <div><input type="checkbox" id="jagahOpen"> <label for="jagahOpen">Full screen when the app opens (skippable)</label></div>
                                        <div><input type="checkbox" id="jagahOrder"> <label for="jagahOrder">After an order is placed</label></div>
                                    </div>
                                </div>
                                <div class="form-group row open-div d-none">
                                    <label class="col-3 control-label">Full-screen image</label>
                                    <div class="col-8">
                                        <input type="file" id="openFile" accept="image/*">
                                        <div class="mt-2" id="openThumb"></div>
                                        <div class="form-text text-muted">Optional. Portrait 1080x1920 (9:16), max 1 MB. Used only for the full-screen app-open ad. Keep important text in the top half; the headline and button are shown over the bottom part.</div>
                                    </div>
                                </div>
                                <div class="form-group row open-div d-none">
                                    <label class="col-3 control-label">Skip button after</label>
                                    <div class="col-8">
                                        <select class="form-control" id="skipAfter">
                                            <option value="3">3 seconds</option>
                                            <option value="5" selected>5 seconds (recommended)</option>
                                            <option value="7">7 seconds</option>
                                            <option value="10">10 seconds</option>
                                        </select>
                                    </div>
                                </div>
                                <div class="form-group row open-div d-none">
                                    <label class="col-3 control-label">Show to a customer</label>
                                    <div class="col-8">
                                        <select class="form-control" id="capHours">
                                            <option value="6">At most once every 6 hours</option>
                                            <option value="12">At most once every 12 hours</option>
                                            <option value="24" selected>At most once a day (recommended)</option>
                                            <option value="48">At most once every 2 days</option>
                                            <option value="168">At most once a week</option>
                                        </select>
                                        <div class="form-text text-muted">Only one full-screen ad is shown per app open. If several are running, the one with the highest priority goes first.</div>
                                    </div>
                                </div>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Priority</label>
                                    <div class="col-8">
                                        <select class="form-control" id="priority">
                                            <option value="1">1 (highest)</option>
                                            <option value="2" selected>2</option>
                                            <option value="3">3</option>
                                        </select>
                                    </div>
                                </div>
                                <div class="form-group row">
                                    <label class="col-3 control-label">Start date *</label>
                                    <div class="col-8"><input type="date" class="form-control" id="startDate"></div>
                                </div>
                                <div class="form-group row">
                                    <label class="col-3 control-label">End date *</label>
                                    <div class="col-8">
                                        <input type="date" class="form-control" id="endDate">
                                        <div class="form-text text-muted">Runs until 11:59 PM on this date.</div>
                                    </div>
                                </div>
                            </fieldset>
                        </div>
                        <div class="form-group col-12 text-center btm-btn">
                            <button type="button" class="btn btn-primary" id="saveBtn"><i class="fa fa-save"></i> Save</button>
                            <a href="{{ route('external.ads') }}" class="btn btn-default"><i class="fa fa-undo"></i> Back</a>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>
@endsection
@section('scripts')
    <script>
        var database = firebase.firestore();
        var adId = @json($id ?? '');
        var purana = {}; // edit ke waqt purana data — photo/video na badle to wahi rakhte hain

        function galti(msg) {
            $('.error_top').text(msg).show();
            window.scrollTo(0, 0);
        }

        function dikhaoKism() {
            var video = $('#type').val() === 'video_promotion';
            $('.photo-div').toggleClass('d-none', video);
            $('.video-div').toggleClass('d-none', !video);
        }
        $('#type').on('change', dikhaoKism);

        function dikhaoButton() {
            var t = $('#buttonType').val();
            if (t === 'link') {
                $('#buttonValueLabel').text('Link *');
                $('#buttonValue').attr('placeholder', 'https://...');
            } else {
                $('#buttonValueLabel').text(t === 'call' ? 'Phone number *' : 'WhatsApp number *');
                $('#buttonValue').attr('placeholder', '10-digit number, e.g. 9876543210');
            }
        }
        $('#buttonType').on('change', dikhaoButton);
        dikhaoButton();

        function dikhaoBaaki() {
            var notice = $('#kism').val() === 'notice';
            $('.sirf-ad').toggleClass('d-none', notice);
            $('#businessNameLabel').text(notice ? 'Shown as' : 'Business name *');
            $('#businessName').attr('placeholder', notice ? 'PawanVeg' : 'e.g. Sharma Mobile Shop');
            $('.button-div').toggleClass('d-none', $('#buttonType').val() === 'none');
            $('.open-div').toggleClass('d-none', !$('#jagahOpen').is(':checked'));
        }
        $('#kism, #buttonType, #jagahOpen').on('change', dikhaoBaaki);
        dikhaoBaaki();

        function thumb(el, url, video) {
            $(el).empty();
            if (!url) return;
            if (video) {
                $('<video controls style="max-width:260px">').attr('src', url).appendTo(el);
            } else {
                $('<img class="rounded" style="max-width:160px">').attr('src', url).appendTo(el);
            }
        }
        // 27 Nov 2026: test mein 2.8 MB ki photo phone par der se aayi — grahak ko
        // utni der grey dabba dikhta hai. Isliye hadd (1 MB) lagayi.
        function photoHadd(input, el) {
            var f = input.files[0];
            if (!f) return;
            if (f.size > 1024 * 1024) {
                galti('The image is larger than 1 MB (' + (f.size / 1024 / 1024).toFixed(1) + ' MB). Please compress it (e.g. tinypng.com) and choose it again.');
                input.value = '';
                $(el).empty();
                return;
            }
            $('.error_top').hide();
            thumb(el, URL.createObjectURL(f));
        }
        $('#coverFile').on('change', function() { photoHadd(this, '#coverThumb'); });
        $('#logoFile').on('change', function() { photoHadd(this, '#logoThumb'); });
        $('#openFile').on('change', function() { photoHadd(this, '#openThumb'); });
        $('#videoFile').on('change', function() {
            var f = this.files[0];
            if (!f) return;
            if (f.size > 10 * 1024 * 1024) { galti('The video is larger than 10 MB.'); this.value = ''; return; }
            thumb('#videoThumb', URL.createObjectURL(f), true);
        });

        function dateInput(ts) {
            if (!ts) return '';
            return moment(ts.toDate()).format('YYYY-MM-DD');
        }

        // Edit: purana ad bharo
        if (adId) {
            $('#page-title').text('Edit External Ad');
            $('#crumb').text('Edit');
            database.collection('advertisements').doc(adId).get().then(function(snap) {
                if (!snap.exists) { galti('Ad not found.'); return; }
                purana = snap.data();
                $('#businessName').val(purana.businessName || '');
                $('#businessPhone').val(purana.businessPhone || '');
                $('#amount').val(purana.amount || '');
                $('#paymentStatus').prop('checked', purana.paymentStatus === true);
                $('#title').val(purana.title || '');
                $('#description').val(purana.description || '');
                $('#type').val(purana.type || 'restaurant_promotion');
                $('#buttonType').val(purana.buttonType || 'call');
                $('#buttonValue').val(purana.buttonValue || '');
                var jagah = purana.jagah || ['line', 'list'];
                $('#jagahLine').prop('checked', jagah.indexOf('line') >= 0);
                $('#jagahList').prop('checked', jagah.indexOf('list') >= 0);
                $('#jagahOpen').prop('checked', jagah.indexOf('open') >= 0);
                $('#jagahOrder').prop('checked', jagah.indexOf('order') >= 0);
                $('#kism').val(purana.kism || 'ad');
                $('#offerTag').val(purana.offerTag || '');
                $('#ctaText').val(purana.ctaText || '');
                $('#skipAfter').val(String(purana.skipAfter || 5));
                $('#capHours').val(String(purana.capHours || 24));
                $('#priority').val(purana.priority || '2');
                $('#startDate').val(dateInput(purana.startDate));
                $('#endDate').val(dateInput(purana.endDate));
                thumb('#coverThumb', purana.coverImage);
                thumb('#logoThumb', purana.profileImage);
                thumb('#openThumb', purana.openImage);
                thumb('#videoThumb', purana.video, true);
                dikhaoKism();
                dikhaoButton();
                dikhaoBaaki();
            });
        } else {
            $('#startDate').val(moment().format('YYYY-MM-DD'));
            $('#endDate').val(moment().add(30, 'days').format('YYYY-MM-DD'));
        }

        async function chadhao(file, folder) {
            var naam = 'bahar_ad_' + Date.now() + '_' + file.name.replace(/[^a-zA-Z0-9._-]/g, '');
            var task = await firebase.storage().ref(folder).child(naam).put(file, { contentType: file.type });
            return await task.ref.getDownloadURL();
        }

        // Number se sirf ank bachao; 10 ank ho to aage 91
        function saafNumber(v) {
            var n = (v || '').replace(/\D/g, '');
            if (n.length === 12 && n.indexOf('91') === 0) n = n.substring(2);
            return n;
        }

        $('#saveBtn').on('click', async function() {
            $('.error_top').hide();
            var kism = $('#kism').val();
            var businessName = $('#businessName').val().trim();
            if (kism === 'notice' && !businessName) businessName = 'PawanVeg';
            var title = $('#title').val().trim();
            var type = $('#type').val();
            var buttonType = $('#buttonType').val();
            var buttonValue = $('#buttonValue').val().trim();
            var jagah = [];
            if ($('#jagahLine').is(':checked')) jagah.push('line');
            if ($('#jagahList').is(':checked')) jagah.push('list');
            if ($('#jagahOpen').is(':checked')) jagah.push('open');
            if ($('#jagahOrder').is(':checked')) jagah.push('order');
            var start = $('#startDate').val();
            var end = $('#endDate').val();

            if (!businessName) return galti('Please enter the business name.');
            if (!title) return galti('Please enter a headline.');
            if (jagah.length === 0) return galti('Please select at least one placement.');
            if (!start || !end) return galti('Please select both the start and end dates.');
            if (end < start) return galti('The end date cannot be before the start date.');

            if (buttonType === 'none') {
                buttonValue = '';
            } else if (buttonType === 'link') {
                if (!/^https?:\/\/\S+\.\S+/i.test(buttonValue)) return galti('The link must start with https://');
            } else {
                buttonValue = saafNumber(buttonValue);
                if (buttonValue.length !== 10) return galti('The number must have 10 digits.');
            }

            var coverFile = $('#coverFile')[0].files[0];
            var logoFile = $('#logoFile')[0].files[0];
            var videoFile = $('#videoFile')[0].files[0];
            var openFile = $('#openFile')[0].files[0];
            if (type === 'restaurant_promotion' && !coverFile && !purana.coverImage) return galti('Please choose an ad image.');
            if (type === 'video_promotion' && !videoFile && !purana.video) return galti('Please choose a video.');

            $('#saveBtn').prop('disabled', true).text('Saving...');
            try {
                var coverImage = purana.coverImage || null;
                var profileImage = purana.profileImage || null;
                var video = purana.video || null;
                if (coverFile) coverImage = await chadhao(coverFile, 'images');
                if (logoFile) profileImage = await chadhao(logoFile, 'images');
                if (videoFile) video = await chadhao(videoFile, 'videos');
                var openImage = purana.openImage || null;
                if (openFile) openImage = await chadhao(openFile, 'images');
                if (type === 'restaurant_promotion') video = null;

                var id = adId || database.collection('tmp').doc().id;
                var amount = parseFloat($('#amount').val());
                var data = {
                    id: id,
                    advertiserType: 'bahar',
                    businessName: businessName,
                    businessPhone: saafNumber($('#businessPhone').val()),
                    amount: isNaN(amount) ? 0 : amount,
                    title: title,
                    description: $('#description').val().trim(),
                    type: type,
                    coverImage: coverImage,
                    profileImage: profileImage,
                    video: video,
                    vendorId: '',
                    buttonType: buttonType,
                    buttonValue: buttonValue,
                    jagah: jagah,
                    kism: kism,
                    offerTag: $('#offerTag').val().trim(),
                    ctaText: buttonType === 'none' ? '' : $('#ctaText').val().trim(),
                    skipAfter: parseInt($('#skipAfter').val(), 10) || 5,
                    capHours: parseInt($('#capHours').val(), 10) || 24,
                    openImage: openImage,
                    priority: $('#priority').val(),
                    showRating: false,
                    showReview: false,
                    startDate: firebase.firestore.Timestamp.fromDate(moment(start, 'YYYY-MM-DD').startOf('day').toDate()),
                    endDate: firebase.firestore.Timestamp.fromDate(moment(end, 'YYYY-MM-DD').endOf('day').toDate()),
                    status: 'approved',
                    // Apni suchna ka paisa nahi hota — par app sirf paymentStatus true wale ad dikhata hai
                    paymentStatus: kism === 'notice' ? true : $('#paymentStatus').is(':checked'),
                    updatedAt: firebase.firestore.FieldValue.serverTimestamp(),
                };
                if (!adId) {
                    data.createdAt = firebase.firestore.FieldValue.serverTimestamp();
                    data.isPaused = false;
                }
                await database.collection('advertisements').doc(id).set(data, { merge: true });
                window.location.href = '{{ route('external.ads') }}';
            } catch (e) {
                console.log(e);
                galti('Could not save: ' + (e.message || e));
                $('#saveBtn').prop('disabled', false).html('<i class="fa fa-save"></i> Save');
            }
        });
    </script>
@endsection
