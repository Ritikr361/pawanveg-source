@extends('layouts.app')
@section('content')
    <div class="page-wrapper">
        <div class="row page-titles">
            <div class="col-md-5 align-self-center">
                <h3 class="text-themecolor">Monthly Restaurant Settlements</h3>
            </div>
            <div class="col-md-7 align-self-center">
                <ol class="breadcrumb">
                    <li class="breadcrumb-item"><a href="{{url('/dashboard')}}">{{trans('lang.dashboard')}}</a></li>
                    <li class="breadcrumb-item">Reports</li>
                    <li class="breadcrumb-item active">Monthly Settlements</li>
                </ol>
            </div>
        </div>
        <div class="container-fluid">
            <div class="card pb-4">
                <div class="card-body">
                    <div class="row restaurant_payout_create">
                        <div class="restaurant_payout_create-inner">
                            <fieldset>
                                <legend>Filters</legend>
                                <div class="form-group row width-50">
                                    <label class="col-3 control-label">{{trans('lang.select_restaurant')}}</label>
                                    <div class="col-7">
                                        <select class="form-control restaurant">
                                            <option value="">{{trans('lang.all')}}</option>
                                        </select>
                                    </div>
                                </div>
                                <div class="form-group row width-50">
                                    <label class="col-3 control-label">Select Month</label>
                                    <div class="col-7">
                                        <input type="month" class="form-control select_month" value="{{ date('Y-m') }}">
                                    </div>
                                </div>
                            </fieldset>
                        </div>
                    </div>
                    <div class="form-group col-12 text-center btm-btn">
                        <button type="button" class="btn btn-primary calculate-report"><i class="fa fa-refresh"></i> Generate Report</button>
                    </div>
                </div>
            </div>

            <!-- Report Results Section -->
            <div class="card border mt-4">
                <div class="card-header border-0">
                    <h3 class="text-dark-2 mb-2 h4">Settlement Summary</h3>
                </div>
                <div class="card-body">
                    <div class="table-responsive m-t-10">
                        <table id="settlementReportTable" class="display nowrap table table-hover table-striped table-bordered" cellspacing="0" width="100%">
                            <thead>
                                <tr>
                                    <th>Restaurant Name</th>
                                    <th>Total Orders</th>
                                    <th>Total Food Sales</th>
                                    <th>Target Profit Share (10%)</th>
                                    <th>Commission Deducted</th>
                                    <th>Net Payout Remaining</th>
                                </tr>
                            </thead>
                            <tbody id="settlement_rows">
                                <tr>
                                    <td colspan="6" class="text-center">Please select filters and click "Generate Report"</td>
                                </tr>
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
        var restaurantRef = database.collection('vendors').orderBy('title');
        
        // Load Restaurants Dropdown
        restaurantRef.get().then(function (snapShots) {
            if (snapShots.docs.length > 0) {
                snapShots.docs.forEach((listval) => {
                    var data = listval.data();
                    $('.restaurant').append('<option value="' + data.id + '">' + pvEsc(data.title) + '</option>');
                });
            }
        });

        var currentCurrency = '';
        var currencyAtRight = false;
        var decimal_degits = 2;
        database.collection('currencies').where('isActive', '==', true).get().then(async function (snapshots) {
            if(snapshots.docs.length > 0) {
                var currencyData = snapshots.docs[0].data();
                currentCurrency = currencyData.symbol;
                currencyAtRight = currencyData.symbolAtRight;
                if (currencyData.decimal_degits) {
                    decimal_degits = currencyData.decimal_degits;
                }
            }
        });

        function formatVal(amount) {
            if(currencyAtRight) {
                return parseFloat(amount).toFixed(decimal_degits) + "" + currentCurrency;
            } else {
                return currentCurrency + "" + parseFloat(amount).toFixed(decimal_degits);
            }
        }

        $(document).on('click', '.calculate-report', async function () {
            var selectedRestaurant = $(".restaurant :selected").val();
            var selectedMonthVal = $(".select_month").val(); // Format YYYY-MM
            
            if(!selectedMonthVal) {
                alert("Please select a valid month.");
                return;
            }

            jQuery("#data-table_processing").show();
            $('#settlement_rows').html('<tr><td colspan="6" class="text-center">Processing...</td></tr>');

            // Parse Date Boundaries using standard JS Dates (Firestore Web SDK auto-converts Date to Timestamp)
            var year = parseInt(selectedMonthVal.split("-")[0]);
            var month = parseInt(selectedMonthVal.split("-")[1]) - 1; // JS months are 0-11
            var startDate = new Date(year, month, 1, 0, 0, 0);
            var endDate = new Date(year, month + 1, 0, 23, 59, 59);

            try {
                // Fetch Orders for completed status in date range
                var query = database.collection('restaurant_orders')
                    .where('status', '==', 'Order Completed')
                    .where('createdAt', '>=', startDate)
                    .where('createdAt', '<=', endDate);

                if (selectedRestaurant !== "") {
                    query = query.where('vendorID', '==', selectedRestaurant);
                }

                const orderSnapshots = await query.get();
                
                if (orderSnapshots.empty) {
                    $('#settlement_rows').html('<tr><td colspan="6" class="text-center">No completed orders found for the selected range.</td></tr>');
                    jQuery("#data-table_processing").hide();
                    return;
                }

                // Group data by Vendor
                var vendorDataMap = {};

                orderSnapshots.docs.forEach((doc) => {
                    var order = doc.data();
                    var vendorId = order.vendorID;
                    if (!vendorId) return;
                    var vendorName = order.vendor && order.vendor.title ? order.vendor.title : 'Unknown Store';
                    
                    if(!vendorDataMap[vendorId]) {
                        vendorDataMap[vendorId] = {
                            name: vendorName,
                            orderCount: 0,
                            foodTotal: 0,
                            commissionDeducted: 0
                        };
                    }

                    // Calculate Food items total (excluding delivery fee, tip)
                    let foodSubtotal = 0;
                    if(order.products) {
                        order.products.forEach(p => {
                            let price = parseFloat(p.discountPrice) > 0 ? parseFloat(p.discountPrice) : parseFloat(p.price || 0);
                            let qty = parseInt(p.quantity || 0);
                            let extras = parseFloat(p.extras_price || 0);
                            foodSubtotal += (price + extras) * qty;
                        });
                    }

                    // Apply discounts if any
                    let discount = parseFloat(order.discount || 0);
                    if (order.specialDiscount && order.specialDiscount.special_discount) {
                        discount += parseFloat(order.specialDiscount.special_discount);
                    }
                    foodSubtotal = Math.max(0, foodSubtotal - discount);

                    // Calculate target commission and actual commission
                    let actualCommission = 0;
                    let commissionVal = parseFloat(order.adminCommission || 0);
                    if(order.adminCommissionType === "Percent") {
                        actualCommission = (foodSubtotal * commissionVal) / 100;
                    } else {
                        actualCommission = commissionVal;
                    }

                    vendorDataMap[vendorId].orderCount += 1;
                    vendorDataMap[vendorId].foodTotal += foodSubtotal;
                    vendorDataMap[vendorId].commissionDeducted += actualCommission;
                });

                // Generate table rows HTML
                var html = '';
                Object.keys(vendorDataMap).forEach(vendorId => {
                    var info = vendorDataMap[vendorId];
                    var targetProfit = info.foodTotal * 0.10; // Target Profit (10% flat)
                    var netPayout = info.foodTotal - info.commissionDeducted; // Vendor gets remaining amount

                    html += '<tr>';
                    html += '<td>' + pvEsc(info.name) + '</td>';
                    html += '<td>' + info.orderCount + '</td>';
                    html += '<td>' + formatVal(info.foodTotal) + '</td>';
                    html += '<td>' + formatVal(targetProfit) + '</td>';
                    html += '<td>' + formatVal(info.commissionDeducted) + '</td>';
                    html += '<td class="text-success"><strong>' + formatVal(netPayout) + '</strong></td>';
                    html += '</tr>';
                });

                $('#settlement_rows').html(html);

            } catch (err) {
                console.error("Error generating report:", err);
                $('#settlement_rows').html('<tr><td colspan="6" class="text-center text-danger">An error occurred while loading settlement data.</td></tr>');
            }

            jQuery("#data-table_processing").hide();
        });
    </script>
@endsection
