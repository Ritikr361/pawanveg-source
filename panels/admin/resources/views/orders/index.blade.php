@extends('layouts.app')
@section('content')
    <div class="page-wrapper">
        <div class="row page-titles">
            <div class="col-md-5 align-self-center">
                <h3 class="text-themecolor">{{ trans('lang.order_plural') }}</h3>
            </div>
            <div class="col-md-7 align-self-center">
                <ol class="breadcrumb">
                    <li class="breadcrumb-item"><a href="{{ url('/dashboard') }}">{{ trans('lang.dashboard') }}</a></li>
                    <li class="breadcrumb-item active">{{ trans('lang.order_table') }}</li>
                </ol>
            </div>
            <div>
            </div>
        </div>
        <div class="container-fluid">
            <div class="admin-top-section">
                <div class="row">
                    <div class="col-12">
                        <div class="d-flex top-title-section pb-4 justify-content-between">
                            <div class="d-flex top-title-left align-self-center">
                                <span class="icon mr-3"><img src="{{ asset('images/order.png') }}"></span>
                                <h3 class="mb-0">{{ trans('lang.order_plural') }}</h3>
                                <span class="counter ml-3 order_count"></span>
                            </div>
                            <div class="d-flex top-title-right align-self-center">
                                <div class="d-flex top-title-right align-self-center">
                                    <div class="select-box pl-3">
                                        <select class="form-control zone_selector filteredRecords">
                                            <option value="" selected>{{ trans('lang.select_zone') }}</option>
                                        </select>
                                    </div>
                                    <div class="select-box pl-3">
                                        <select class="form-control status_selector filteredRecords">
                                            <option value="" selected>{{ trans('lang.status') }}</option>
                                            <option value="Order Placed">{{ trans('lang.order_placed') }}</option>
                                            <option value="Order Accepted">{{ trans('lang.order_accepted') }}</option>
                                            <option value="Order Rejected">{{ trans('lang.order_rejected') }}</option>
                                            <option value="Driver Pending">{{ trans('lang.driver_pending') }}</option>
                                            <option value="Driver Rejected">{{ trans('lang.driver_rejected') }}</option>
                                            <option value="Order Shipped">{{ trans('lang.order_shipped') }}</option>
                                            <option value="In Transit">{{ trans('lang.in_transit') }}</option>
                                            <option value="Order Completed">{{ trans('lang.order_completed') }}</option>
                                            <option value="Order Cancelled">{{ trans('lang.order_canceled') }}</option>
                                        </select>
                                    </div>
                                    <div class="select-box pl-3">
                                        <select class="form-control order_type_selector filteredRecords">
                                            <option value="" selected>{{ trans('lang.order_type') }}</option>
                                            <option value="takeaway">{{ trans('lang.order_takeaway') }}</option>
                                            <option value="delivery">{{ trans('lang.delivery') }}</option>
                                        </select>
                                    </div>
                                    <div class="select-box pl-3">
                                        <div id="daterange"><i class="fa fa-calendar"></i>&nbsp;
                                            <span></span>&nbsp; <i class="fa fa-caret-down"></i>
                                        </div>
                                    </div>
                                </div>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
            <div class="table-list">
                <div class="row">
                    <div class="col-12">
                        <div class="menu-tab d-none vendorMenuTab">
                            <ul>
                                <li>
                                    <a href="{{ route('restaurants.view', $id) }}">{{ trans('lang.tab_basic') }}</a>
                                </li>
                                <li>
                                    <a href="{{ route('restaurants.foods', $id) }}">{{ trans('lang.tab_foods') }}</a>
                                </li>
                                <li class="active">
                                    <a href="{{ route('restaurants.orders', $id) }}">{{ trans('lang.tab_orders') }}</a>
                                </li>
                                <li>
                                    <a href="{{ route('restaurants.coupons', $id) }}">{{ trans('lang.tab_promos') }}</a>
                                </li>
                                <li>
                                    <a href="{{ route('restaurants.payout', $id) }}">{{ trans('lang.tab_payouts') }}</a>
                                </li>
                                <li>
                                    <a href="{{ route('payoutRequests.restaurants.view', $id) }}">{{ trans('lang.tab_payout_request') }}</a>
                                </li>
                                <li>
                                    <a href="{{ route('restaurants.booktable', $id) }}">{{ trans('lang.dine_in_future') }}</a>
                                </li>
                                <li id="restaurant_wallet"></li>
                                <li id="subscription_plan"></li>
                                <li>
                                    <a href="{{ route('restaurants.advertisements', $id) }}">{{ trans('lang.advertisement_plural') }}</a>
                                </li>
                                <li>
                                    <a href="{{ route('restaurants.deliveryman', $id) }}">{{ trans('lang.deliveryman') }}</a>
                                </li>
                            </ul>
                        </div>
                        @if (request()->has('driverId'))
                            <div class="menu-tab d-none driverMenuTab">
                                <ul>
                                    <li>
                                        <a href="{{ route('drivers.view', request()->query('driverId')) }}">{{ trans('lang.tab_basic') }}</a>
                                    </li>
                                    <li class="active">
                                        <a href="{{ route('orders') }}?driverId={{ request()->query('driverId') }}">{{ trans('lang.tab_orders') }}</a>
                                    </li>
                                    <li>
                                        <a href="{{ route('driver.payout', request()->query('driverId')) }}">{{ trans('lang.tab_payouts') }}</a>
                                    </li>
                                    <li>
                                        <a href="{{ route('payoutRequests.drivers.view', request()->query('driverId')) }}">{{ trans('lang.tab_payout_request') }}</a>
                                    </li>
                                    <li>
                                        <a href="{{ route('users.walletstransaction', request()->query('driverId')) }}">{{ trans('lang.wallet_transaction') }}</a>
                                    </li>
                                </ul>
                            </div>
                        @endif
                        @if (request()->has('userId'))
                            <div class="menu-tab d-none userMenuTab">
                                <ul>
                                    <li>
                                        <a href="{{ route('users.view', request()->query('userId')) }}">{{ trans('lang.tab_basic') }}</a>
                                    </li>
                                    <li class="active">
                                        <a href="{{ route('orders', 'userId=' . request()->query('userId')) }}">{{ trans('lang.tab_orders') }}</a>
                                    </li>
                                    <li>
                                        <a href="{{ route('users.walletstransaction', request()->query('userId')) }}">{{ trans('lang.wallet_transaction') }}</a>
                                    </li>
                                </ul>
                            </div>
                        @endif
                        <div class="card border">
                            <div class="card-header d-flex justify-content-between align-items-center border-0">
                                <div class="card-header-title">
                                    <h3 class="text-dark-2 mb-2 h4">{{ trans('lang.order_table') }}</h3>
                                    <p class="mb-0 text-dark-2">{{ trans('lang.order_table_text') }}</p>
                                </div>
                                <div class="card-header-right d-flex align-items-center">
                                    <div class="card-header-btn mr-3">
                                        <!-- <a class="btn-primary btn rounded-full" href="{!! route('users.create') !!}"><i class="mdi mdi-plus mr-2"></i>{{ trans('lang.user_create') }}</a> -->
                                    </div>
                                </div>
                            </div>
                            <div class="card-body">
                                <div class="table-responsive m-t-10">
                                    <table id="orderTable" class="display nowrap table table-hover table-striped table-bordered table table-striped" cellspacing="0" width="100%">
                                        <thead>
                                            <tr>
                                                <?php if (in_array('orders.delete', json_decode(@session('user_permissions'), true))) { ?>
                                                <th class="delete-all"><input type="checkbox" id="is_active"><label class="col-3 control-label" for="is_active">
                                                        <a id="deleteAll" class="do_not_delete" href="javascript:void(0)">
                                                            <i class="mdi mdi-delete"></i> {{ trans('lang.all') }}</a></label>
                                                </th>
                                                <?php } ?>
                                                <th>{{ trans('lang.order_id') }}</th>
                                                @if ($id == '')
                                                    <th>{{ trans('lang.restaurant') }}</th>
                                                @endif
                                                @if (isset($_GET['userId']))
                                                    <th class="driverClass">{{ trans('lang.driver_plural') }}</th>
                                                @elseif (isset($_GET['driverId']))
                                                    <th>{{ trans('lang.order_user_id') }}</th>
                                                @else
                                                    <th class="driverClass">{{ trans('lang.driver_plural') }}</th>
                                                    <th>{{ trans('lang.order_user_id') }}</th>
                                                @endif
                                                <th>{{ trans('lang.date') }}</th>
                                                <th>{{ trans('lang.restaurants_payout_amount') }}</th>
                                                <th>{{ trans('lang.order_type') }}</th>
                                                <th>{{ trans('lang.order_order_status_id') }}</th>
                                                <th>{{ trans('lang.actions') }}</th>
                                            </tr>
                                        </thead>
                                        <tbody id="append_list1">
                                        </tbody>
                                    </table>
                                </div>
                            </div>
                        </div>
                    </div>
                </div>
            </div>
        </div>
    </div>
    <!-- Driver Assignment Modal -->
    <div class="modal fade" id="assignDriverModal" tabindex="-1" aria-labelledby="assignDriverModalLabel" aria-hidden="true">
        <div class="modal-dialog modal-dialog-centered">
            <div class="modal-content">
                <div class="modal-header">
                    <h5 class="modal-title">{{ trans('lang.assign_driver') }}</h5>
                    <button type="button" class="close" data-dismiss="modal" aria-label="Close"></button>
                </div>
                <div class="modal-body">
                    <input type="hidden" id="currentOrderId">
                    {{-- 21 Aug 2026: pehle yahan sirf ek dropdown tha. Ab upar saaf
                         dikhta hai ki abhi order kis delivery man ka hai - warna
                         badalte waqt pata hi nahi chalta tha ki kya badla ja raha hai. --}}
                    <div id="current-driver-box" class="mb-3"></div>
                    <div class="mb-3">
                        <label for="driver-select" class="form-label">{{ trans('lang.select_driver') }}</label>
                        <select class="form-control" id="driver-select">
                        </select>
                    </div>
                    <div id="driver-info" class="mt-2"></div>
                    <div id="assign-error" class="mt-2" style="color:#c0392b"></div>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn btn-primary" id="assign-driver-btn">{{ trans('lang.assign') }}</button>
                    <button type="button" class="btn btn-secondary" data-dismiss="modal">{{ trans('lang.canceled') }}</button>
                </div>
            </div>
        </div>
    </div>
@endsection

@section('scripts')
    <script type="text/javascript">
        var database = firebase.firestore();
        var vendor_id = '<?php echo $id; ?>';
        var append_list = '';
        var redData = ref;
        var currentCurrency = '';
        var currencyAtRight = false;
        var decimal_degits = 0;
        var refCurrency = database.collection('currencies').where('isActive', '==', true);
        refCurrency.get().then(async function(snapshots) {
            var currencyData = snapshots.docs[0].data();
            currentCurrency = currencyData.symbol;
            currencyAtRight = currencyData.symbolAtRight;
            if (currencyData.decimal_degits) {
                decimal_degits = currencyData.decimal_degits;
            }
        });
        var user_permissions = '<?php echo @session('user_permissions'); ?>';
        user_permissions = Object.values(JSON.parse(user_permissions));
        var checkDeletePermission = false;
        if ($.inArray('orders.delete', user_permissions) >= 0) {
            checkDeletePermission = true;
        }
        // ======================= SABSE BADA BUG (20 Aug 2026) =======================
        // `#order_status` aur `#search` naam ke element is page par HAIN HI NAHI.
        // Isliye .val() se `undefined` aata tha. Aur JavaScript mein:
        //
        //     undefined != ''   ->  TRUE
        //
        // Neeche jo shart hai:
        //     if ((order_status == 'All' || order_status != '') && search != '')
        //         ref = refData;                              // koi orderBy NAHI
        //     else
        //         ref = refData.orderBy('createdAt', 'desc'); // tareekh se
        //
        // ...wo HAMESHA pehli taraf jaati thi. Yaani query bina orderBy ke chalti thi.
        // Bina orderBy ke Firestore order **document ID** ke hisaab se deta hai,
        // tareekh se nahi. `limit` lagne par wo ID se pehle N order uthata hai -
        // 6,151 mein se lagbhag random. Aaj ke order ki ID random hoti hai, isliye
        // wo list mein aate hi nahi the.
        //
        // Ilaaj: element na mile to khaali maano. Tab shart jhoothi hoti hai aur
        // sahi wali (orderBy createdAt desc) chalti hai. Ye chaaron raaston par
        // asar karta hai - grahak, driver, dukaan aur "saare order".
        // ============================================================================
        var order_status = jQuery('#order_status').val() || '';
        var search = jQuery("#search").val() || '';
        // DHYAN (20 Aug 2026): pehle yahan .where('isPosOrder','==',false) lagi thi.
        // Firestore aise documents ko CHHOD deta hai jinme wo field hai hi nahi -
        // aur grahak ki app order banate waqt ye field likhti hi nahi. Wo tab judta hai
        // jab dukaan order accept karti hai (poora order dobara likha jaata hai).
        // Natija: naye 'Order Placed' order panel mein DIKHTE HI NAHI THE.
        // Ab shart hata di hai aur POS wale order neeche chhaan liye jaate hain.
        var refData = database.collection('restaurant_orders');
        var ref = '';
        $(document.body).on('change', '#order_status', function() {
            order_status = jQuery(this).val();
        });
        $(document.body).on('keyup', '#search', function() {
            search = jQuery(this).val();
        });
        var getId = '<?php echo $id; ?>';
        var userID = '<?php if (isset($_GET['userId'])) {
            echo $_GET['userId'];
        } else {
            echo '';
        } ?>';
        var driverID = '<?php if (isset($_GET['driverId'])) {
            echo $_GET['driverId'];
        } else {
            echo '';
        } ?>';
        var orderStatus = '<?php if (isset($_GET['status'])) {
            echo $_GET['status'];
        } else {
            echo '';
        } ?>';
        if (userID) {
            const getUserName = getUserNameFunction(userID);
            $('.userMenuTab').removeClass('d-none');
            if ((order_status == 'All' || order_status != '') && search != '') {
                ref = refData.where('authorID', '==', userID);
            } else {
                ref = refData.orderBy('createdAt', 'desc').where('authorID', '==', userID);
            }
        } else if (driverID) {
            const getUserName = getUserNameFunction(driverID);
            $('.driverMenuTab').removeClass('d-none');
            if ((order_status == 'All' || order_status != '') && search != '') {
                ref = refData.where('driverID', '==', driverID);
            } else {
                ref = refData.orderBy('createdAt', 'desc').where('driverID', '==', driverID);
            }
        } else if (orderStatus) {
            if (orderStatus == 'order-placed') {
                ref = refData.orderBy('createdAt', 'desc').where('status', '==', 'Order Placed');
            } else if (orderStatus == 'order-confirmed') {
                ref = refData.orderBy('createdAt', 'desc').where('status', 'in', ['Order Accepted', 'Driver Accepted']);
            } else if (orderStatus == 'order-shipped') {
                ref = refData.orderBy('createdAt', 'desc').where('status', 'in', ['Order Shipped', 'In Transit']);
            } else if (orderStatus == 'order-completed') {
                ref = refData.orderBy('createdAt', 'desc').where('status', '==', 'Order Completed');
            } else if (orderStatus == 'order-canceled') {
                ref = refData.orderBy('createdAt', 'desc').where('status', '==', 'Order Rejected');
            } else if (orderStatus == 'order-failed') {
                ref = refData.orderBy('createdAt', 'desc').where('status', '==', 'Driver Rejected');
            } else if (orderStatus == 'order-pending') {
                ref = refData.orderBy('createdAt', 'desc').where('status', '==', 'Driver Pending');
            } else {
                ref = refData.orderBy('createdAt', 'desc');
            }
        } else if (getId != '') {
            $('.vendorMenuTab').removeClass('d-none');
            database.collection('vendors').where("id", "==", getId).get().then(async function(snapshots) {
                var vendorData = snapshots.docs[0].data();
                walletRoute = "{{ route('users.walletstransaction', ':id') }}";
                walletRoute = walletRoute.replace(":id", vendorData.author);
                $('#restaurant_wallet').append('<a href="' + walletRoute + '">{{ trans('lang.wallet_transaction') }}</a>');
                $('#subscription_plan').append('<a href="' + "{{ route('vendor.subscriptionPlanHistory', ':id') }}".replace(':id', vendorData.author) + '">' + '{{ trans('lang.subscription_history') }}' + '</a>');
            });
            const getStoreName = getStoreNameFunction(getId);
            if ((order_status == 'All' || order_status != '') && search != '') {
                ref = refData.where('vendorID', '==', getId);
            } else {
                ref = refData.orderBy('createdAt', 'desc').where('vendorID', '==', getId);
            }
        } else {
            if ((order_status == 'All' || order_status != '') && search != '') {
                ref = refData;
            } else {
                ref = refData.orderBy('createdAt', 'desc');
            }
        }
        database.collection('zone').where('publish', '==', true).orderBy('name', 'asc').get().then(async function(snapshots) {
            snapshots.docs.forEach((listval) => {
                var data = listval.data();
                $('.zone_selector').append($("<option></option>")
                    .attr("value", data.id)
                    .text(data.name));
            })
        });
        $('.status_selector').select2({
            placeholder: '{{ trans('lang.status') }}',
            minimumResultsForSearch: Infinity,
            allowClear: true
        });
        $('.zone_selector').select2({
            placeholder: '{{ trans('lang.select_zone') }}',
            minimumResultsForSearch: Infinity,
            allowClear: true
        });
        $('.order_type_selector').select2({
            placeholder: '{{ trans('lang.order_type') }}',
            minimumResultsForSearch: Infinity,
            allowClear: true
        });
        $('select').on("select2:unselecting", function(e) {
            var self = $(this);
            setTimeout(function() {
                self.select2('close');
            }, 0);
        });

        function setDate() {
            $('#daterange span').html('{{ trans('lang.select_range') }}');
            $('#daterange').daterangepicker({
                autoUpdateInput: false,
            }, function(start, end) {
                $('#daterange span').html(start.format('MMMM D, YYYY') + ' - ' + end.format('MMMM D, YYYY'));
                $('.filteredRecords').trigger('change');
            });
            $('#daterange').on('apply.daterangepicker', function(ev, picker) {
                $('#daterange span').html(picker.startDate.format('MMMM D, YYYY') + ' - ' + picker.endDate.format('MMMM D, YYYY'));
                $('.filteredRecords').trigger('change');
            });
            $('#daterange').on('cancel.daterangepicker', function(ev, picker) {
                $('#daterange span').html('{{ trans('lang.select_range') }}');
                $('.filteredRecords').trigger('change');
            });
        }
        setDate();
        var initialRef = ref;
        $('.filteredRecords').change(async function() {
            var status = $('.status_selector').val();
            var zoneValue = $('.zone_selector').val();
            var orderType = $('.order_type_selector').val();
            var daterangepicker = $('#daterange').data('daterangepicker');
            var refData = initialRef;
            if (zoneValue) {
                refData = refData.where('zoneId', '==', zoneValue);
            }
            if (status) {
                refData = refData.where('status', '==', status);
            }
            if (orderType) {
                refData = (orderType == 'takeaway') ? refData.where('takeAway', '==', true) : refData.where('takeAway', '==', false);
            }
            if ($('#daterange span').html() != '{{ trans('lang.select_range') }}' && daterangepicker) {
                var from = moment(daterangepicker.startDate).toDate();
                var to = moment(daterangepicker.endDate).toDate();
                if (from && to) {
                    var fromDate = firebase.firestore.Timestamp.fromDate(new Date(from));
                    refData = refData.where('createdAt', '>=', fromDate);
                    var toDate = firebase.firestore.Timestamp.fromDate(new Date(to));
                    refData = refData.where('createdAt', '<=', toDate);
                }
            }
            ref = refData;
            $('#orderTable').DataTable().ajax.reload();
        });
        $(document).ready(function() {
            jQuery('#search').hide();
            $(document.body).on('click', '.redirecttopage', function() {
                var url = $(this).attr('data-url');
                window.location.href = url;
            });
            jQuery("#data-table_processing").show();
            $(document).on('click', '.dt-button-collection .dt-button', function() {
                $('.dt-button-collection').hide();
                $('.dt-button-background').hide();
            });
            $(document).on('click', function(event) {
                if (!$(event.target).closest('.dt-button-collection, .dt-buttons').length) {
                    $('.dt-button-collection').hide();
                    $('.dt-button-background').hide();
                }
            });
            var fieldConfig = {
                columns: [{
                        key: 'id',
                        header: "{{ trans('lang.order_id') }}"
                    },
                    {
                        key: 'driverName',
                        header: "{{ trans('lang.driver_plural') }}"
                    },
                    {
                        key: 'client',
                        header: "{{ trans('lang.order_user_id') }}"
                    },
                    {
                        key: 'status',
                        header: "{{ trans('lang.order_order_status_id') }}"
                    },
                    {
                        key: 'orderType',
                        header: "{{ trans('lang.order_type') }}"
                    },
                    {
                        key: 'amount',
                        header: "{{ trans('lang.amount') }}"
                    },
                    {
                        key: 'createdAt',
                        header: "{{ trans('lang.created_at') }}"
                    },
                ],
                fileName: "{{ trans('lang.order_table') }}",
            };
            const table = $('#orderTable').DataTable({
                pageLength: 10, // Number of rows per page
                processing: false, // Show processing indicator
                serverSide: true, // Enable server-side processing
                responsive: true,
                ajax: async function(data, callback, settings) {
                    const start = data.start;
                    const length = data.length;
                    const searchValue = data.search.value.toLowerCase();
                    const orderColumnIndex = data.order[0].column;
                    const orderDirection = data.order[0].dir;
                    if (getId != '') {
                        var orderableColumns = (checkDeletePermission) ? ['', 'id', 'driverName', 'client', 'createdAt', 'amount', 'orderType', 'status', ''] : ['id', 'drivers', 'client', 'createdAt', 'amount', 'orderType', 'status', '']; // Ensure this matches the actual column names
                    } else if (driverID) {
                        var orderableColumns = (checkDeletePermission) ? ['', 'id', 'restaurants', 'client', 'createdAt', 'amount', 'orderType', 'status', ''] : ['id', 'restaurants', 'client', 'createdAt', 'amount', 'orderType', 'status', '']; // Ensure this matches the actual column names
                    } else if (userID) {
                        var orderableColumns = (checkDeletePermission) ? ['', 'id', 'restaurants', 'driverName', 'createdAt', 'amount', 'orderType', 'status', ''] : ['id', 'restaurants', 'driver', 'createdAt', 'amount', 'orderType', 'status', '']; // Ensure this matches the actual column names
                    } else {
                        var orderableColumns = (checkDeletePermission) ? ['', 'id', 'restaurants', 'driverName', 'client', 'createdAt', 'amount', 'orderType', 'status', ''] : ['id', 'restaurants', 'driver', 'client', 'createdAt', 'amount', 'orderType', 'status', '']; // Ensure this matches the actual column names
                    }
                    let orderByField = orderableColumns[orderColumnIndex]; // Adjust the index to match your table
                    let pvDirection = orderDirection;

                    // DHYAN (20 Aug 2026): DataTable mein default sort set hi nahi hai,
                    // isliye wo column 0 par sort karta tha - jo yahan 'id' (Order ID) hai.
                    // Natija: list Order ID se lagti thi aur aaj ke naye order kisi beech ke
                    // page par chale jaate the. Random UUID se sort karne ka koi matlab bhi nahi.
                    // Ab: aisa ho to tareekh se (nayi se purani) lagao.
                    if (!orderByField || orderByField === 'id') {
                        orderByField = 'createdAt';
                        pvDirection = 'desc';
                    }
                    if (searchValue.length >= 3 || searchValue.length === 0) {
                        $('#data-table_processing').show();
                    }
                    // DHYAN (20 Aug 2026): yahan `limit` lagana ZAROORI hai.
                    // Pehle poore 6,000+ order kheenche jaate the (16+ second) aur list
                    // khaali reh jaati thi. Ab sirf sabse naye 1,000 aate hain - 3 second,
                    // aur wo sirf `createdAt` wala index istemal karta hai jo pehle se hai.
                    // (Purani query `isPosOrder` + `createdAt` maangti thi, jiska index
                    // bana hi nahi tha - isliye list fail hoti thi.)
                    await ref.limit(1000).get().then(async function(querySnapshot) {
                        if (querySnapshot.empty) {
                            $('.order_count').text(0);
                            console.error("No data found in Firestore.");
                            $('#data-table_processing').hide(); // Hide loader
                            callback({
                                draw: data.draw,
                                recordsTotal: 0,
                                recordsFiltered: 0,
                                filteredData: [],
                                data: [] // No data
                            });
                            return;
                        }
                        let records = [];
                        let filteredRecords = [];
                        // POS wale order yahan nahi dikhane - unka apna alag page hai.
                        // (=== true likha hai, taaki jin order mein ye field hai hi nahi wo bhi aayein)
                        const pvDocs = querySnapshot.docs.filter(function (d) {
                            return d.data().isPosOrder !== true;
                        });
                        await Promise.all(pvDocs.map(async (doc) => {
                          // DHYAN (20 Aug 2026): pehle yahan koi try/catch nahi tha.
                          // Ek bhi order ka data adhoora ho (jaise RtfLWNM4 - 7 July,
                          // usme `author` hai hi nahi) to childData.author.firstName par
                          // error aata tha, Promise.all poora gir jaata tha, aur PURI LIST
                          // "No Record Found" dikhati thi. Ek kharab order 75 order chhupa
                          // raha tha. Ab wo akela chhoot jayega, baaki sab dikhenge.
                          try {
                            let childData = doc.data();
                            if (childData.vendor && childData.vendor.title) {
                                childData.restaurants = childData.vendor.title;
                            } else {
                                // Log the ID and the issue for debugging
                                console.warn(`Missing vendor or vendor.title in doc ID: ${doc.id}`);
                                
                            }

                            //childData.restaurants = childData.vendor.title;
                            childData.driverName = '';
                            if (childData.hasOwnProperty('driver') && childData.driver != null && childData.driver != '') {
                                childData.driverName = childData.driver.firstName + ' ' + childData.driver.lastName;
                            }
                            // author gayab ho to bhi na toote
                            childData.client = childData.author ? ((childData.author.firstName || '') + ' ' + (childData.author.lastName || '')).trim() : '(naam nahi)'
                            if (childData.hasOwnProperty('takeAway') && childData.takeAway) {
                                childData.orderType = "{{ trans('lang.order_takeaway') }}"
                            } else {
                                childData.orderType = "{{ trans('lang.order_delivery') }}";
                            }
                            childData.amount = await buildHTMLProductstotal(childData);
                            childData.id = doc.id; // Ensure the document ID is included in the data              
                            if (searchValue) {
                                var date = '';
                                var time = '';
                                if (childData.hasOwnProperty("createdAt")) {
                                    try {
                                        date = childData.createdAt.toDate().toDateString();
                                        time = childData.createdAt.toDate().toLocaleTimeString('en-US');
                                    } catch (err) {}
                                }
                                var createdAt = date + ' ' + time;
                                if (
                                    (childData.id && childData.id.toLowerCase().toString().includes(searchValue)) ||
                                    (childData.restaurants && childData.restaurants.toLowerCase().toString().includes(searchValue)) ||
                                    (createdAt && createdAt.toString().toLowerCase().indexOf(searchValue) > -1) ||
                                    (childData.driverName && childData.driverName.toLowerCase().toString().includes(searchValue)) ||
                                    (childData.client && childData.client.toLowerCase().toString().includes(searchValue)) ||
                                    (childData.orderType && childData.orderType.toLowerCase().toString().includes(searchValue)) ||
                                    (childData.status && childData.status.toLowerCase().toString().includes(searchValue)) ||
                                    (childData.amount && childData.amount.toString().includes(searchValue))
                                ) {
                                    filteredRecords.push(childData);
                                }
                            } else {
                                filteredRecords.push(childData);
                            }
                          } catch (pvErr) {
                            console.warn('[PawanVeg] ye order chhoda gaya (data adhoora): ' + doc.id, pvErr && pvErr.message);
                          }
                        }));
                        // DHYAN (20 Aug 2026): jab table par koi column chuna nahi hota,
                        // `orderByField` KHAALI reh jaata hai. Aise mein purana code khaali
                        // field par sort karta tha - dono taraf '' aata tha, comparator hamesha
                        // -1 lautata tha, aur list BIKHAR jaati thi. Isi wajah se naye order
                        // pehle page par nahi aate the (kahin beech ke page par chale jaate the).
                        //
                        // Ab: column na chuna ho to nayi-se-purani (createdAt desc) lagao.
                        function pvSamay(x) {
                            try {
                                if (x && x.createdAt && x.createdAt.toDate) {
                                    return x.createdAt.toDate().getTime();
                                }
                                if (x && x.createdAt) { return new Date(x.createdAt).getTime() || 0; }
                            } catch (err) {}
                            return 0;
                        }
                        // Column chuna hi nahi gaya -> nayi-se-purani lagao aur BAS.
                        // (`else` zaroori hai. Bina uske neeche wala sort bhi chal jaata hai,
                        //  jahan a[''] undefined hota hai, dono taraf '' aata hai, comparator
                        //  hamesha -1 lautata hai aur list dobara bikher deta hai.)
                        if (!orderByField) {
                            filteredRecords.sort(function (a, b) { return pvSamay(b) - pvSamay(a); });
                        } else
                        filteredRecords.sort((a, b) => {
                            let aValue = a[orderByField] ? a[orderByField].toString().toLowerCase() : '';
                            let bValue = b[orderByField] ? b[orderByField].toString().toLowerCase() : '';
                            if (orderByField === 'createdAt') {
                                // DHYAN (20 Aug 2026): 41 purane order aise hain jinki createdAt
                                // Timestamp ki jagah TEXT mein hai. Purana code un par .toDate()
                                // chalata tha, wo toot-ta tha, aur aValue ek STRING reh jaata tha.
                                // Phir comparator kabhi number-vs-number aur kabhi
                                // string-vs-number compare karta tha - isse poori list BIKHAR
                                // jaati thi aur naye order pehle page par nahi aate the.
                                // pvSamay() dono soorat sambhal leta hai aur hamesha number deta hai.
                                aValue = pvSamay(a);
                                bValue = pvSamay(b);
                            }
                            if (orderByField === 'amount') {
                                aValue = a[orderByField].slice(1) ? parseInt(a[orderByField].slice(1)) : 0;
                                bValue = b[orderByField].slice(1) ? parseInt(b[orderByField].slice(1)) : 0;
                            }
                            if (pvDirection === 'asc') {
                                return (aValue > bValue) ? 1 : -1;
                            } else {
                                return (aValue < bValue) ? 1 : -1;
                            }
                        });
                        const totalRecords = filteredRecords.length;
                        $('.order_count').text(totalRecords);
                        const paginatedRecords = filteredRecords.slice(start, start + length);
                        await Promise.all(paginatedRecords.map(async (childData) => {
                            var getData = await buildHTML(childData);
                            records.push(getData);
                        }));
                        $('#data-table_processing').hide(); // Hide loader
                        callback({
                            draw: data.draw,
                            recordsTotal: totalRecords, // Total number of records in Firestore
                            recordsFiltered: totalRecords, // Number of records after filtering (if any)
                            filteredData: filteredRecords,
                            data: records // The actual data to display in the table
                        });
                    }).catch(function(error) {
                        console.error("Error fetching data from Firestore:", error);
                        $('#data-table_processing').hide(); // Hide loader
                        callback({
                            draw: data.draw,
                            recordsTotal: 0,
                            recordsFiltered: 0,
                            filteredData: [],
                            data: [] // No data due to error
                        });
                    });
                },
                order: (getId != '' || driverID || userID && checkDeletePermission) ? [
                    [4, 'desc']
                ] : (getId != '' || driverID || userID) ? ((checkDeletePermission) ? [
                    [4, 'desc']
                ] : [
                    [3, 'desc']
                ]) : ((checkDeletePermission) ? [
                    [5, 'desc']
                ] : [
                    [4, 'desc']
                ]),
                columnDefs: [{
                        targets: (getId != '' || driverID || userID && checkDeletePermission) ? 4 : (getId != '' || driverID || userID) ? ((checkDeletePermission) ? 4 : 3) : ((checkDeletePermission) ? 5 : 4),
                        type: 'date',
                        render: function(data) {
                            return data;
                        }
                    },
                    {
                        orderable: false,
                        targets: (getId != '' || driverID || userID && checkDeletePermission) ? [0, 8] : (getId != '' || driverID || userID) ? ((checkDeletePermission) ? [0, 8] : [7]) : (checkDeletePermission) ? [0, 9] : [8]
                    },
                ],
                "language": datatableLang,
                dom: 'lfrtipB',
                buttons: [{
                    extend: 'collection',
                    text: '<i class="mdi mdi-cloud-download"></i> {{trans("lang.export_as")}}',
                    className: 'btn btn-info',
                    buttons: [{
                            extend: 'excelHtml5',
                            text: '{{trans("lang.export_excel")}}',
                            action: function(e, dt, button, config) {
                                exportData(dt, 'excel', fieldConfig);
                            }
                        },
                        {
                            extend: 'pdfHtml5',
                            text: '{{trans("lang.export_pdf")}}',
                            action: function(e, dt, button, config) {
                                exportData(dt, 'pdf', fieldConfig);
                            }
                        },
                        {
                            extend: 'csvHtml5',
                            text: '{{trans("lang.export_csv")}}',
                            action: function(e, dt, button, config) {
                                exportData(dt, 'csv', fieldConfig);
                            }
                        }
                    ]
                }],
                initComplete: function() {
                    $(".dataTables_filter").append($(".dt-buttons").detach());
                    $('.dataTables_filter input').attr('placeholder', ' {{trans("lang.search_here")}}').attr('autocomplete', 'new-password').val('');
                    $('.dataTables_filter label').contents().filter(function() {
                        return this.nodeType === 3;
                    }).remove();
                }
            });

            function debounce(func, wait) {
                let timeout;
                const context = this;
                return function(...args) {
                    clearTimeout(timeout);
                    timeout = setTimeout(() => func.apply(context, args), wait);
                };
            }
            $('#search-input').on('input', debounce(function() {
                const searchValue = $(this).val();
                if (searchValue.length >= 3) {
                    $('#data-table_processing').show();
                    table.search(searchValue).draw();
                } else if (searchValue.length === 0) {
                    $('#data-table_processing').show();
                    table.search('').draw();
                }
            }, 300));
        });
        async function buildHTML(val) {
            var html = [];
            newdate = '';
            var id = val.id;
            var vendorID = val.vendorID;
            var user_id = val.authorID;
            var route1 = '{{ route('orders.edit', ':id') }}';
            route1 = route1.replace(':id', id);
            var printRoute = '{{ route('vendors.orderprint', ':id') }}';
            printRoute = printRoute.replace(':id', id);
            <?php if ($id != '') { ?>
            route1 = route1 + '?eid={{ $id }}';
            printRoute = printRoute + '?eid={{ $id }}';
            <?php } ?>
            var route_view = '{{ route('restaurants.view', ':id') }}';
            route_view = route_view.replace(':id', vendorID);
            var customer_view = '{{ route('users.view', ':id') }}';
            customer_view = customer_view.replace(':id', user_id);
            if (checkDeletePermission) {
                html.push('<td class="delete-all"><input type="checkbox" id="is_open_' + id + '" class="is_open" dataId="' + id + '"><label class="col-3 control-label"\n' +
                    'for="is_open_' + id + '" ></label></td>');
            }
            html.push('<a href="' + route1 + '" class="redirecttopage" title="'+val.id+'">' + (val.id.substring(0,7)) + '</a>');
            if (userID) {
                var title = '';
                if (val.hasOwnProperty('vendor') && val.vendor.title != undefined) {
                    title = val.vendor.title;
                }
                html.push('<a  href="' + route_view + '" >' + pvEsc(title) + '</a>');
                if (val.hasOwnProperty("driver") && val.driver != null && val.driver != '') {
                    var driverId = val.driver.id;
                    var diverRoute = '{{ route('drivers.view', ':id') }}';
                    diverRoute = diverRoute.replace(':id', driverId);
                    html.push('<a href="' + diverRoute + '" >' + pvEsc(val.driver.firstName) + ' ' + pvEsc(val.driver.lastName) + '</a>');
                } else {
                    html.push('');
                }
            } else if (driverID) {
                if (val.hasOwnProperty("author") && val.author != null && val.author != '') {
                    var driverId = val.author.id;
                    html.push('<a  href="' + customer_view + '" >' + pvEsc(val.author.firstName) + ' ' + pvEsc(val.author.lastName) + '</a>');
                } else {
                    html.push('');
                }
                var title = '';
                if (val.hasOwnProperty('vendor') && val.vendor.title != undefined) {
                    title = val.vendor.title;
                }
                html.push('<a  href="' + route_view + '" >' + pvEsc(title) + '</a>');
            } else if (getId != '') {
                if (val.hasOwnProperty("driver") && val.driver != null && val.driver != '') {
                    var driverId = val.driver.id;
                    var diverRoute = '{{ route('drivers.view', ':id') }}';
                    diverRoute = diverRoute.replace(':id', driverId);
                    html.push('<a  href="' + diverRoute + '" >' + pvEsc(val.driver.firstName) + ' ' + pvEsc(val.driver.lastName) + '</a>');
                } else {
                    html.push('');
                }
                if (val.hasOwnProperty("author") && val.author != null && val.author != '') {
                    var driverId = val.author.id;
                    html.push('<a  href="' + customer_view + '">' + pvEsc(val.author.firstName) + ' ' + pvEsc(val.author.lastName) + '</a>');
                } else {
                    html.push('');
                }
            } else {
                var title = '';
                if (val.hasOwnProperty('vendor') && val.vendor.title != undefined && val.vendor.title != '') {
                    title = val.vendor.title;
                }
                html.push('<a  href="' + route_view + '" >' + pvEsc(title) + '</a>');
                if (val.hasOwnProperty("driver") && val.driver != null && val.driver != '') {
                    var driverId = val.driver.id;
                    var diverRoute = '{{ route('drivers.view', ':id') }}';
                    diverRoute = diverRoute.replace(':id', driverId);
                    html.push('<a  href="' + diverRoute + '">' + pvEsc(val.driver.firstName) + ' ' + pvEsc(val.driver.lastName) + '</a>');
                } else {
                    html.push('');
                }
                if (val.hasOwnProperty("author") && val.author != null) {
                    var driverId = val.author.id;
                    html.push('<a  href="' + customer_view + '" class="redirecttopage">' + pvEsc(val.author.firstName) + ' ' + pvEsc(val.author.lastName) + '</a>');
                } else {
                    html.push('');
                }
            }
            var date = '';
            var time = '';
            if (val.hasOwnProperty("createdAt")) {
                try {
                    date = val.createdAt.toDate().toDateString();
                    time = val.createdAt.toDate().toLocaleTimeString('en-US');
                } catch (err) {}
                html.push('<span class="dt-time">' + date + '<br>' + time + '</span>');
            } else {
                html.push('');
            }
            html.push('<span class="text-green">' + pvEsc(val.amount) + '</span>');
            if (val.hasOwnProperty('takeAway') && val.takeAway) {
                html.push('{{ trans('lang.order_takeaway') }}');
            } else {
                html.push('{{ trans('lang.order_delivery') }}');
            }
            if (val.status == 'Order Placed') {
                html.push('<span class="order_placed"><span>' + pvEsc(val.status) + '</span></span>');
            } else if (val.status == 'Order Accepted') {
                html.push('<span class="order_accepted"><span>' + pvEsc(val.status) + '</span></span>');
            } else if (val.status == 'Order Rejected') {
                html.push('<span class="order_rejected"><span>' + pvEsc(val.status) + '</span></span>');
            } else if (val.status == 'Driver Pending') {
                html.push('<span class="driver_pending"><span>' + pvEsc(val.status) + '</span></span>');
            } else if (val.status == 'Driver Rejected') {
                html.push('<span class="driver_rejected"><span>' + pvEsc(val.status) + '</span></span>');
            } else if (val.status == 'Order Cancelled') {
                html.push('<span class="driver_rejected"><span>' + pvEsc(val.status) + '</span></span>');
            } else if (val.status == 'Order Shipped') {
                html.push('<span class="order_shipped"><span>' + pvEsc(val.status) + '</span></span>');
            } else if (val.status == 'In Transit') {
                html.push('<span class="in_transit"><span>' + pvEsc(val.status) + '</span></span>');
            } else {
                html.push('<span class="order_completed"><span>' + pvEsc(val.status) + '</span></span>');
            }
            var actionHtml = '';
            actionHtml += '<span class="action-btn"><a href="' + printRoute + '"><i class="fa fa-print" style="font-size:20px;"></i></a><a href="' + route1 + '"><i class="mdi mdi-lead-pencil" title=" {{trans("lang.edit")}}"></i></a>';
            // =================================================================
            //  21 Aug 2026 - ye button pehle SIRF 'Order Accepted' aur
            //  'Driver Rejected' par dikhta tha, yaani tabhi jab order abhi
            //  kisi driver ka tha hi nahi. Isliye "galti se galat delivery man
            //  ne order le liya" wali haalat me kuch kiya hi nahi ja sakta tha.
            //
            //  Ab har CHALU order par dikhta hai. Poore ho chuke, cancel ya
            //  reject ho chuke order par nahi (unme driver badalne se kamai ka
            //  hisaab bigad jayega), aur takeaway par bhi nahi (usme delivery
            //  man hota hi nahi).
            // =================================================================
            var assignHoSaktaHai = ['Order Accepted', 'Driver Pending', 'Driver Rejected',
                                    'Driver Accepted', 'Order Shipped', 'In Transit'];
            if (assignHoSaktaHai.indexOf(val.status) !== -1 && val.takeAway !== true) {
                var assignTitle = val.driverID ? 'Delivery man badlo' : 'Delivery man do';
                actionHtml += '<a id="' + val.id + '" class="order-assign-btn" name="order-assign" title="' + assignTitle + '" href="javascript:void(0)"><i class="mdi mdi-truck-delivery"></i></a>';
            }
            if (checkDeletePermission) {
                actionHtml += '<a id="' + val.id + '" data-status="' + pvEsc(val.status) + '" class="delete-btn" name="order-delete" title="Order mitao (hamesha ke liye)" style="margin-left:10px" href="javascript:void(0)"><i class="mdi mdi-delete"></i></a>';
            }
            actionHtml += '</span>';
            html.push(actionHtml);
            return html;
        }

        $("#is_active").click(function() {
            $("#orderTable .is_open").prop('checked', $(this).prop('checked'));
        });
        
        $("#deleteAll").click(function() {
            const checkedOrders = $('#orderTable .is_open:checked');
            if (!checkedOrders.length) {
                alert("{{ trans('lang.select_delete_alert') }}");
                return;
            }
            if (!confirm("{{ trans('lang.selected_delete_alert') }}")) return;
            const orderIds = [];
            checkedOrders.each(function() {
                orderIds.push($(this).attr('dataId'));
            });
            deleteOrders(orderIds);
        });

        // =================================================================
        //  5 Sep 2026 - yahan koi puchh-taachh thi hi nahi. Ek click aur order
        //  Firestore se HAMESHA ke liye mit jaata tha (deleteOrders -> .delete()),
        //  driver ke orderRequestData/inProgressOrderID se bhi nikal jaata tha.
        //  Trash ka icon truck (assign) wale icon se sata hua hai aur uspar
        //  title bhi nahi tha - ek zara si chook = live order gayab.
        //  (Aisa hi hua: order 3306635d Aditi Restaurant, Rs 257, mit gaya.)
        //
        //  Ab: order ka byora dikha kar pakki puchh, aur CHALU order par
        //  dooji puchh - kyunki wo grahak abhi khaana wait kar raha hota hai.
        // =================================================================
        $(document).on("click", "a[name='order-delete']", function(e) {
            const orderId = this.id;
            const $row    = $(this).closest('tr');
            const byora   = $row.find('td').eq(2).text().trim() + ' - ' +
                            $row.find('td').eq(4).text().trim() + ' - ' +
                            $row.find('td').eq(6).text().trim();
            // 12 Dec: column ginti page ke hisaab se badalti hai (eq(8) galat padta tha),
            // isliye status button par rakha data-status se lo.
            const status  = String($(this).attr('data-status') || $row.find('td').eq(-2).text()).trim();

            if (!confirm(`Order MITANA hai?

${byora}
Status: ${status}
ID: ${orderId}

Ye hamesha ke liye mit jayega. Wapas nahi aayega.`)) {
                return;
            }

            var chaluHai = ['Order Placed', 'Order Accepted', 'Driver Pending',
                            'Driver Rejected', 'Driver Accepted', 'Order Shipped',
                            'In Transit'];
            if (chaluHai.indexOf(status) !== -1 &&
                !confirm(`Ye order abhi CHALU hai (${status}).
Grahak abhi khaane ka intezaar kar raha hoga.

Phir bhi mitana hai?`)) {
                return;
            }

            deleteOrders([orderId]);
        });

        async function deleteOrders(orderIds) {
            if (!orderIds || !orderIds.length) return;
            jQuery("#data-table_processing").show();

            try {
                // Loop through each order
                for (let i = 0; i < orderIds.length; i++) {
                    const orderId = orderIds[i];

                    // Get drivers who have this order in orderRequestData
                    let snapshot1 = await database.collection("users")
                        .where("role", "==", "driver")
                        .where("orderRequestData", "array-contains", orderId)
                        .get();

                    // Get drivers who have this order in inProgressOrderID
                    let snapshot2 = await database.collection("users")
                        .where("role", "==", "driver")
                        .where("inProgressOrderID", "array-contains", orderId)
                        .get();

                    // Merge drivers (avoid duplicates)
                    let driversMap = new Map();
                    snapshot1.docs.concat(snapshot2.docs).forEach(doc => {
                        driversMap.set(doc.id, doc);
                    });

                    // Remove order ID from both arrays
                    let batch = database.batch();
                    driversMap.forEach((doc, driverId) => {
                        const driverRef = database.collection("users").doc(driverId);
                        batch.update(driverRef, {
                            orderRequestData: firebase.firestore.FieldValue.arrayRemove(orderId),
                            inProgressOrderID: firebase.firestore.FieldValue.arrayRemove(orderId)
                        });
                    });

                    await batch.commit();

                    // Delete the order itself
                    await database.collection('restaurant_orders').doc(orderId).delete();

                    console.log(`Order ${orderId} deleted and removed from all drivers`);
                }

                // Reload page after all orders processed
                setTimeout(() => {
                    window.location.reload();
                }, 1500);

            } catch (error) {
                console.error("Error deleting orders:", error);
                alert("Failed to delete some orders. Check console for details.");
            }
        }
        
        async function getStoreNameFunction(vendorId) {
            var vendorName = '';
            await database.collection('vendors').where('id', '==', vendorId).get().then(async function(snapshots) {
                if (!snapshots.empty) {
                    var vendorData = snapshots.docs[0].data();
                    vendorName = vendorData.title;
                    $('.orderTitle').html('{{ trans('lang.order_plural') }} - ' + pvEsc(vendorName));
                    if (vendorData.dine_in_active == true) {
                        $(".dine_in_future").show();
                    }
                }
            });
            return vendorName;
        }
        async function getUserNameFunction(userId) {
            var userName = '';
            await database.collection('users').where('id', '==', userId).get().then(async function(snapshots) {
                var user = snapshots.docs[0].data();
                userName = user.firstName + ' ' + user.lastName;
                $('.orderTitle').html('{{ trans('lang.order_plural') }} - ' + pvEsc(userName));
            });
            return userName;
        }

        function buildHTMLProductstotal(snapshotsProducts) {
            let order_subtotal = 0;
            let total_discount = 0;
            let total_tax_amount = 0;
            let tip_amount = parseFloat(snapshotsProducts.tip_amount || 0);
            let deliveryCharge = parseFloat(snapshotsProducts.deliveryCharge || 0);
            let platformFee = parseFloat(snapshotsProducts.platformFee || 0);
            let packagingCharge = parseFloat(snapshotsProducts.vendor.packagingCharge || 0);

            //  Calculate subtotal and product extras
            for (let i = 0; i < snapshotsProducts.products.length; i++) {
                let product = snapshotsProducts.products[i];
                let basePrice = (product.discountPrice && parseFloat(product.discountPrice) > 0) ? parseFloat(product.discountPrice) : parseFloat(product.price);
                let itemGross = (basePrice + parseFloat(product.extras_price || 0)) * parseInt(product.quantity);
                order_subtotal += itemGross;
            }

            // Total discounts
            let order_discount = parseFloat(snapshotsProducts.discount || 0);
            let special_discount = parseFloat(snapshotsProducts.specialDiscount?.special_discount || 0);
                total_discount = order_discount + special_discount;

            // Calculate item-level taxes (if product-level)
            if (snapshotsProducts.taxScope === "product") {
                let itemSubtotal = order_subtotal;
                snapshotsProducts.products.forEach(product => {
                    let basePrice = (product.discountPrice && parseFloat(product.discountPrice) > 0) ? parseFloat(product.discountPrice) : parseFloat(product.price);
                    let itemGross = (basePrice + parseFloat(product.extras_price || 0)) * parseInt(product.quantity);
                    let itemDiscount = (itemSubtotal > 0) ? (itemGross / itemSubtotal) * total_discount : 0;
                    let itemTaxable = Math.max(0, itemGross - itemDiscount);
                    let itemTaxes = product.taxSetting || [];
                    itemTaxes.forEach(tax => {
                        if (tax.enable) {
                            let taxAmount = 0;
                            if (tax.type === "percentage") {
                                taxAmount = (tax.tax / 100) * itemTaxable;
                            } else {
                                taxAmount = tax.tax;
                            }
                            total_tax_amount += parseFloat(taxAmount);
                        }
                    });
                });
            } 

            // Order-level taxes (if order-level)
            if (snapshotsProducts.taxScope === "order") {
                let orderTaxable = Math.max(0, order_subtotal - total_discount);
                (snapshotsProducts.taxSetting || []).forEach(tax => {
                    if (tax.enable) {
                        let taxAmount = 0;
                        if (tax.type === "percentage") {
                            taxAmount = (tax.tax / 100) * orderTaxable;
                        } else {
                            taxAmount = tax.tax;
                        }
                        total_tax_amount += parseFloat(taxAmount);
                    }
                });
            }

            // Delivery, packaging, platform taxes
            let extraCharges = [
                {amount: deliveryCharge, taxes: snapshotsProducts.driverDeliveryTax || []},
                {amount: packagingCharge, taxes: snapshotsProducts.packagingTax || []},
                {amount: platformFee, taxes: snapshotsProducts.platformTax || []},
            ];

            extraCharges.forEach(scope => {
                scope.taxes?.forEach(tax => {
                    if (tax.enable) {
                        let taxAmount = 0;
                        if (tax.type === "percentage") {
                            taxAmount = (tax.tax / 100) * scope.amount;
                        } else {
                            taxAmount = tax.tax;
                        }
                        total_tax_amount += parseFloat(taxAmount);
                    }
                });
            });

            //Final subtotal after discounts
            order_subtotal = order_subtotal - total_discount;

            // Final total
            let order_total = order_subtotal + deliveryCharge + tip_amount + packagingCharge + platformFee + total_tax_amount;

            if (currencyAtRight) {
                order_total_val = parseFloat(order_total).toFixed(decimal_degits) + '' + currentCurrency;
            } else {
                order_total_val = currentCurrency + '' + parseFloat(order_total).toFixed(decimal_degits);
            }

            return order_total_val;
        }

        // =====================================================================
        //  DELIVERY MAN DENA / BADALNA — 21 August 2026
        //
        //  PEHLE: ye poora kaam BROWSER karta tha — order par 'Driver Pending'
        //  likhta aur driver ke `orderRequestData` me order daal deta, bas.
        //  Do badi kami thi:
        //    1. PURANE driver ke phone se order hatta hi nahi tha — isliye
        //       "galti se galat delivery man ne le liya" wali haalat theek ho
        //       hi nahi sakti thi.
        //    2. Koi deadline nahi likhi jaati thi, to driver phone na dekhe to
        //       order wahin atak jaata tha.
        //
        //  AB: browser sirf panel ko batata hai (`orders/assign-driver`), aur
        //  panel Cloud Function `assignOrderToDriver` ko bulata hai. Wahi
        //  purane ke phone se hatata hai, naye ke phone par daalta hai, order
        //  par driver likhta hai aur dono ko khabar karta hai — bilkul waise
        //  hi jaise driver KHUD accept karta hai.
        //
        //  Isi wajah se delivery man ko naya APK dene ki zaroorat nahi padti.
        // =====================================================================
        $(document).on("click", ".order-assign-btn", async function(e) {

            jQuery("#data-table_processing").show();
            $('#assign-error').text('');
            $('#driver-info').html('');

            let orderId = this.id;
            $("#currentOrderId").val(orderId);

            try {
                let orderRef = await database.collection('restaurant_orders').doc(orderId).get();
                let orderData = orderRef.data() || {};

                // ---- Abhi order kiske paas hai ----
                let ab = orderData.driver || null;
                let abId = orderData.driverID || orderData.pendingDriverId || '';
                let abNaam = ab ? ((ab.firstName || '') + ' ' + (ab.lastName || '')).trim() : '';

                if (abId) {
                    $('#current-driver-box').html(
                        '<div class="alert alert-warning mb-0" style="padding:8px 12px">' +
                        'Abhi ye order <b>' + pvEsc(abNaam || abId) + '</b> ke paas hai.<br>' +
                        '<small>Naya chunte hi order unse hat jayega aur unhe khabar chali jayegi.</small>' +
                        '</div>');
                } else {
                    $('#current-driver-box').html(
                        '<div class="alert alert-info mb-0" style="padding:8px 12px">' +
                        'Is order par abhi koi delivery man nahi hai.</div>');
                }

                // ---- Duty par lage delivery man ----
                //  Pehle yahan zone, doori, wallet aur "pehle mana kar chuka hai"
                //  wale chhanne lage the — jinse wahi aadmi list se GAYAB ho jaata
                //  tha jise office jaan-boojh kar dena chahta ho. Ab sab dikhte
                //  hain, bas unke naam ke aage haal likh diya jaata hai.
                let driverSnapshots = await database.collection("users")
                    .where('role', '==', "driver")
                    .where('isActive', '==', true)
                    .get();

                let rejectedByDrivers = orderData.rejectedByDrivers || [];
                let vendorLoc = orderData.vendor || null;
                let list = [];

                driverSnapshots.docs.forEach((snapshot) => {
                    let d = snapshot.data();
                    if (snapshot.id === abId) return;   // jo pehle se hai, use dobara kyun dena
                    if (d.vendorID) return;             // dukaan ka apna aadmi nahi

                    let doori = null;
                    if (d.location && vendorLoc && vendorLoc.latitude && vendorLoc.longitude) {
                        doori = distanceRadius(d.location.latitude, d.location.longitude,
                            vendorLoc.latitude, vendorLoc.longitude);
                    }

                    let nishaan = [];
                    if (doori !== null) nishaan.push(doori.toFixed(1) + ' km');
                    if (Array.isArray(d.inProgressOrderID) && d.inProgressOrderID.length > 0) nishaan.push('vyast');
                    if (!d.fcmToken) nishaan.push('notification nahi jayega');
                    if (rejectedByDrivers.indexOf(snapshot.id) !== -1) nishaan.push('pehle mana kiya');

                    list.push({
                        id: snapshot.id,
                        naam: ((d.firstName || '') + ' ' + (d.lastName || '')).trim() || snapshot.id,
                        doori: (doori === null ? 9999 : doori),
                        nishaan: (nishaan.length ? '  —  ' + nishaan.join(', ') : '')
                    });
                });

                list.sort(function(a, b) { return a.doori - b.doori; });   // sabse paas wala sabse upar

                let dropdown = $("#driver-select");
                dropdown.empty();
                if (list.length > 0) {
                    dropdown.append('<option value="">{{ trans('lang.select_driver') }}</option>');
                    list.forEach(function(d) {
                        dropdown.append($('<option></option>').attr('value', d.id).text(d.naam + d.nishaan));
                    });
                } else {
                    dropdown.append('<option value="">Duty par koi delivery man nahi hai</option>');
                }

                $("#assignDriverModal").modal('show');

            } catch (err) {
                Swal.fire({
                    icon: 'error',
                    title: 'Order ki jaankari nahi mili',
                    text: String(err && err.message ? err.message : err)
                });
            } finally {
                jQuery("#data-table_processing").hide();
            }
        });

        $(document).on("click", "#assign-driver-btn", function() {

            let orderId = $("#currentOrderId").val();
            let driverId = $("#driver-select").val();
            $('#assign-error').text('');

            if (!driverId) {
                $('#assign-error').text('{{ trans('lang.select_driver') }}');
                return;
            }

            let btn = $(this);
            btn.prop('disabled', true);
            jQuery("#data-table_processing").show();

            $.ajax({
                type: 'POST',
                url: "{{ route('orders.assign-driver') }}",
                data: {
                    _token: '{{ csrf_token() }}',
                    orderId: orderId,
                    driverId: driverId
                },
                success: function(res) {
                    $("#assignDriverModal").modal('hide');
                    Swal.fire({
                        icon: 'success',
                        title: (res.badla === false ? 'Ye order pehle se hi unka hai' : 'Order de diya gaya'),
                        text: (res.driverName ? res.driverName + ' ko de diya gaya hai' : ''),
                        showConfirmButton: false,
                        timer: 1800
                    });
                    setTimeout(function() { window.location.reload(); }, 1200);
                },
                error: function(xhr) {
                    let msg = 'Order assign nahi ho paya.';
                    try { msg = xhr.responseJSON.error || msg; } catch (e) {}
                    $('#assign-error').text(msg);
                },
                complete: function() {
                    btn.prop('disabled', false);
                    jQuery("#data-table_processing").hide();
                }
            });
        });

    </script>

@endsection
