import 'package:restaurant/guide/guides.dart';
import 'package:restaurant/guide/guide_core.dart';
import 'package:bottom_picker/resources/extensions.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:restaurant/app/Home_screen/item_hatao_dialog.dart';
import 'package:restaurant/app/dukaan_order_screen/dukaan_order_screen.dart';
import 'package:provider/provider.dart';
import 'package:restaurant/app/Home_screen/order_details_screen.dart';
import 'package:restaurant/app/add_restaurant_screen/add_restaurant_screen.dart';
import 'package:restaurant/app/chat_screens/chat_screen.dart';
import 'package:restaurant/app/chat_screens/restaurant_inbox_screen.dart';
import 'package:restaurant/app/driver_screens/add_driver_screen.dart';
import 'package:restaurant/app/product_rating_view_screen/product_rating_view_screen.dart';
import 'package:restaurant/app/verification_screen/verification_screen.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/constant/send_notification.dart';
import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/controller/dash_board_controller.dart';
import 'package:restaurant/controller/home_controller.dart';
import 'package:restaurant/models/cart_product_model.dart';
import 'package:restaurant/models/order_model.dart';
import 'package:restaurant/models/user_model.dart';
import 'package:restaurant/models/vendor_model.dart';
import 'package:restaurant/service/audio_player_service.dart';
import 'package:restaurant/service/order_awaaz.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/utils/dark_theme_provider.dart';
import 'package:restaurant/widget/notification_band_patti.dart';

import 'package:restaurant/utils/fire_store_utils.dart';
import 'package:restaurant/utils/network_image_widget.dart';
import 'package:restaurant/utils/translation_notifier.dart';
import 'package:restaurant/widget/my_separator.dart';
import 'package:restaurant/widget/translated_text.dart';

import '../../themes/round_button_fill.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  // ==========================================================================
  //  DUKAAN KA SAAF HOME — 16 Oct 2026 (driver app ke saaf home jaisa)
  // --------------------------------------------------------------------------
  //  Pehle: upar 5 tab (New / Accepted / Completed / Rejected / Cancelled) —
  //  dukaanwala tab badalta reh jaata, naya order dusre tab mein chhoot jaata.
  //  Ab ek hi lambi screen: upar Khuli/Band ka bada card + aaj ka hisaab,
  //  phir "New orders" (sabse upar, dhadakta bindu), phir "In kitchen", aur
  //  purane order "Order history" mein (wahi purane tab, alag screen).
  //
  //  Order ke card aur unke button (Accept, Reject, item hatao, self delivery,
  //  taiyari ka samay, driver, Delivered...) PURANE hi hain — logic chhua nahi.
  // ==========================================================================
  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return ValueListenableBuilder(
        valueListenable: TranslationNotifier.refresh,
        builder: (_, __, ___) {
          return GetX(
              init: HomeController(),
              builder: (controller) {
                if (controller.isLoading.value) return Constant.loader();
                final orderDekhe = Constant.getEmployeeRolePermission(module: "Manage Order") == true;
                return Scaffold(
                  backgroundColor: const Color(0xFFF3F5FA),
                  // Dukaan khud order banaye (7 Oct 2026) — phone/counter wala grahak
                  floatingActionButton: GuideTarget(
                      id: 'home.newOrder',
                      child: FloatingActionButton.extended(
                        heroTag: 'dukaan-naya-order',
                        backgroundColor: AppThemeData.secondary300,
                        foregroundColor: Colors.white,
                        onPressed: () => Get.to(() => const DukaanOrderScreen()),
                        icon: const Icon(Icons.add_shopping_cart),
                        label: const Text('New Order', style: TextStyle(fontWeight: FontWeight.w800)),
                      )),
                  appBar: AppBar(
                    backgroundColor: AppThemeData.secondary300,
                    surfaceTintColor: AppThemeData.secondary300,
                    centerTitle: false,
                    title: Row(children: [
                      InkWell(
                        splashColor: Colors.transparent,
                        onTap: () {
                          DashBoardController dashBoardController = Get.find<DashBoardController>();
                          if (Constant.isDineInEnable && controller.vendermodel.value.subscriptionPlan?.features?.dineIn != false) {
                            dashBoardController.selectedIndex.value = 4;
                          } else {
                            dashBoardController.selectedIndex.value = 3;
                          }
                        },
                        child: ClipOval(
                          child: NetworkImageWidget(imageUrl: controller.userModel.value.profilePictureURL.toString(), height: 42, width: 42, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Your store', style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12, fontFamily: AppThemeData.semiBold)),
                          Text(controller.vendermodel.value.title ?? controller.userModel.value.fullName(),
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontFamily: AppThemeData.bold)),
                        ]),
                      ),
                    ]),
                    actions: [
                      GuideHelpButton(guide: Guides.home),
                      if (controller.userModel.value.role == Constant.userRoleVendor && controller.userModel.value.subscriptionPlan?.features?.chat != false)
                        IconButton(
                          onPressed: () => Get.to(const RestaurantInboxScreen()),
                          icon: SvgPicture.asset("assets/icons/ic_chat.svg", colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn)),
                        ),
                    ],
                  ),
                  body: Column(children: [
                    // Notification band ho to sabse upar laal patti.
                    const NotificationBandPatti(),
                    Expanded(
                      child: controller.userModel.value.isAutoVerify == false && controller.userModel.value.isDocumentVerify == false
                          ? _khaaliParda(Icons.badge_rounded, "Document Verification in Pending",
                              "Your documents are being reviewed. We will notify you once the verification is complete.", "View Status", () {
                              Get.to(const VerificationScreen());
                            })
                          : controller.userModel.value.vendorID == null || controller.userModel.value.vendorID?.isEmpty == true
                              ? _khaaliParda(Icons.storefront_rounded, "Add Your First Restaurant",
                                  "Get started by adding your restaurant details to manage your menu, orders, and reservations.", "Add Restaurant", () {
                                  Get.to(const AddRestaurantScreen())?.then((v) {
                                    controller.getUserProfile(location: v);
                                  });
                                })
                              : MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: 1.15,
                                  child: ListView(
                                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 96),
                                    children: [
                                      GuideTarget(id: 'home.khuli', child: _dukaanKhuliSwitch(controller)),
                                      const SizedBox(height: 12),
                                      _aajKaHisaab(controller),
                                      if (!orderDekhe) ...[
                                        const SizedBox(height: 40),
                                        Constant.showEmptyView(message: "You don’t have permission to view orders."),
                                      ] else ...[
                                        _khaana('New orders', controller.newOrderList.length, AppThemeData.danger300, dhadkan: controller.newOrderList.isNotEmpty),
                                        if (controller.newOrderList.isEmpty) ...[
                                          _chhotaKhaali(Icons.notifications_active_rounded, 'No new order right now',
                                              controller.dukaanKhuli.value ? 'You will hear a ring when an order comes.' : 'Your shop is closed. Open it to get orders.'),
                                          const SizedBox(height: 8),
                                          const _AwaazPatti(),
                                        ]
                                        else
                                          for (final o in controller.newOrderList) newOrderWidget(themeChange, context, o, controller),
                                        _khaana('In kitchen / with driver', controller.acceptedOrderList.length, const Color(0xFFE8620C)),
                                        if (controller.acceptedOrderList.isEmpty)
                                          _chhotaKhaali(Icons.soup_kitchen_rounded, 'Nothing cooking right now', 'Accepted orders show here until they are delivered.')
                                        else
                                          for (final o in controller.acceptedOrderList) acceptedWidget(themeChange, context, o, controller),
                                        const SizedBox(height: 14),
                                        _historyButton(controller),
                                        // 27 Oct 2026: "New Order" ka button history ki line dhak leta tha
                                        const SizedBox(height: 90),
                                      ],
                                    ],
                                  ),
                                ),
                    ),
                  ]),
                );
              });
        });
  }

  /// Aaj ke din ke order (IST phone ka samay)
  static bool _aaj(OrderModel o) {
    final d = o.createdAt?.toDate();
    final n = DateTime.now();
    return d != null && d.year == n.year && d.month == n.month && d.day == n.day;
  }

  Widget _aajKaHisaab(HomeController c) {
    final poore = c.completedOrderList.where(_aaj).toList();
    final bikri = poore.fold<double>(0, (s, o) => s + (o.totalAmount ?? 0).toDouble());
    Widget dabba(String upar, String bada, Color rang) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(upar, style: const TextStyle(fontSize: 12, fontFamily: AppThemeData.semiBold, color: Color(0xFF5A6578))),
              const SizedBox(height: 2),
              Text(bada, maxLines: 1, style: TextStyle(fontSize: 21, fontFamily: AppThemeData.black, color: rang)),
            ]),
          ),
        );
    return Row(children: [
      dabba('Today orders', '${poore.length}', const Color(0xFF14213A)),
      const SizedBox(width: 8),
      dabba('Today sales', Constant.amountShow(amount: bikri.toStringAsFixed(0)), AppThemeData.success400),
      const SizedBox(width: 8),
      dabba('Waiting', '${c.newOrderList.length}', c.newOrderList.isEmpty ? const Color(0xFF8A94A6) : AppThemeData.danger300),
    ]);
  }

  Widget _khaana(String naam, int ginti, Color rang, {bool dhadkan = false}) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
        child: Row(children: [
          if (dhadkan) ...[_Dhadkan(rang: rang), const SizedBox(width: 8)],
          Text(naam, style: const TextStyle(fontSize: 18, fontFamily: AppThemeData.black, color: Color(0xFF14213A))),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(color: ginti > 0 ? rang : const Color(0xFFDDE1EA), borderRadius: BorderRadius.circular(12)),
            child: Text('$ginti', style: const TextStyle(fontSize: 13, fontFamily: AppThemeData.black, color: Colors.white)),
          ),
        ]),
      );

  Widget _chhotaKhaali(IconData ic, String upar, String neeche) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppThemeData.secondary300.withValues(alpha: 0.08), shape: BoxShape.circle),
            child: Icon(ic, color: AppThemeData.secondary300),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(upar, style: const TextStyle(fontSize: 15.5, fontFamily: AppThemeData.bold, color: Color(0xFF14213A))),
              Text(neeche, style: const TextStyle(fontSize: 13, fontFamily: AppThemeData.medium, color: Color(0xFF5A6578))),
            ]),
          ),
        ]),
      );

  Widget _historyButton(HomeController c) {
    final aajRadd = c.rejectedOrderList.where(_aaj).length + c.cancelledOrderList.where(_aaj).length;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Get.to(() => OrderHistoryScreen(home: this)),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          const Icon(Icons.history_rounded, color: Color(0xFF5A6578)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Order history', style: TextStyle(fontSize: 15.5, fontFamily: AppThemeData.bold, color: Color(0xFF14213A))),
              Text('Completed ${c.completedOrderList.length} · Rejected / cancelled today $aajRadd',
                  style: const TextStyle(fontSize: 12.5, fontFamily: AppThemeData.medium, color: Color(0xFF5A6578))),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: Color(0xFFA7AFC0)),
        ]),
      ),
    );
  }

  Widget _khaaliParda(IconData ic, String upar, String neeche, String button, VoidCallback tap) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(color: AppThemeData.secondary300.withValues(alpha: 0.08), shape: BoxShape.circle),
              child: Icon(ic, color: AppThemeData.secondary300, size: 42),
            ),
            const SizedBox(height: 14),
            TranslatedText(upar, textAlign: TextAlign.center, style: const TextStyle(fontSize: 21, fontFamily: AppThemeData.bold, color: Color(0xFF14213A))),
            const SizedBox(height: 6),
            TranslatedText(neeche, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14.5, fontFamily: AppThemeData.medium, color: Color(0xFF5A6578))),
            const SizedBox(height: 20),
            RoundedButtonFill(title: button, width: 60, height: 6, color: AppThemeData.secondary300, textColor: Colors.white, onPress: tap),
          ]),
        ),
      );

  /// Dukaan "Khuli / Band" — ab bada card (pehle AppBar ki chhoti goli thi)
  ///
  /// Rang jaan-boojh kar bahut saaf rakhe hain — hara matlab khuli, laal
  /// matlab band. Dukaan wale ko ek nazar mein dikhna chahiye, padhna na pade.
  ///
  /// Band karte waqt ek baar poocha jaata hai. Galti se band ho jaye to us
  /// waqt tak koi order nahi aayega aur kisi ko pata bhi nahi chalega —
  /// isliye ye ek sawaal zaroori hai. Kholte waqt nahi poochte, kyunki dukaan
  /// khulna kabhi nuksaan nahi karta.
  Widget _dukaanKhuliSwitch(HomeController controller) {
    return Obx(() {
      final khuli = controller.dukaanKhuli.value;
      return InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () async {
          if (khuli) {
            final pakka = await Get.dialog<bool>(
              AlertDialog(
                title: const Text("Close the shop?"),
                content: const Text(
                  "Customers will see your shop as 'Closed' and no new orders will "
                  "come in. Orders already received will continue.",
                ),
                actions: [
                  TextButton(onPressed: () => Get.back(result: false), child: const Text("Cancel")),
                  TextButton(
                    onPressed: () => Get.back(result: true),
                    child: const Text("Yes, close", style: TextStyle(color: AppThemeData.danger300)),
                  ),
                ],
              ),
            );
            if (pakka != true) return;
          }
          await controller.dukaanKhuliBadlo(!khuli);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: khuli ? const [Color(0xFF0E9F6E), Color(0xFF12C27E)] : const [Color(0xFFB2262B), Color(0xFFFF3B47)],
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [BoxShadow(color: (khuli ? const Color(0xFF10B271) : const Color(0xFFFF3B47)).withValues(alpha: 0.3), blurRadius: 14, offset: const Offset(0, 6))],
          ),
          child: Row(children: [
            Icon(khuli ? Icons.storefront_rounded : Icons.store_mall_directory_outlined, color: Colors.white, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(khuli ? 'Shop is OPEN' : 'Shop is CLOSED', style: const TextStyle(color: Colors.white, fontSize: 19, fontFamily: AppThemeData.black)),
                Text(khuli ? 'Orders are coming in · tap to close' : 'No new orders · tap to open',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 13, fontFamily: AppThemeData.semiBold)),
              ]),
            ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              width: 56,
              height: 34,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.28), borderRadius: BorderRadius.circular(20)),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                alignment: khuli ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: Icon(khuli ? Icons.check_rounded : Icons.close_rounded, size: 17, color: khuli ? const Color(0xFF10B271) : const Color(0xFFFF3B47)),
                ),
              ),
            ),
          ]),
        ),
      );
    });
  }

  InkWell newOrderWidget(themeChange, BuildContext context, OrderModel orderModel, HomeController controller) {
    double totalAmount = 0.0;
    double subTotal = 0.0;
    double adminCommission = 0.0;
    double totalTaxAmount = 0.0;
    double orderTaxAmount = 0.0;
    double packagingTaxAmount = 0.0;
    double productTaxAmount = 0.0;
    double specialDiscountAmount = 0.0;
    double couponAmount = 0.0;
    double packagingCharge = 0.0;

    // Reset
    subTotal = 0.0;
    specialDiscountAmount = 0.0;
    couponAmount = 0.0;

    productTaxAmount = 0.0;
    orderTaxAmount = 0.0;
    packagingTaxAmount = 0.0;
    totalTaxAmount = 0.0;

    /// ---------------- SUBTOTAL ----------------
    for (var element in orderModel.products!) {
      if (double.parse(element.discountPrice.toString()) <= 0) {
        subTotal =
            subTotal + double.parse(element.price.toString()) * double.parse(element.quantity.toString()) + (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
      } else {
        subTotal = subTotal +
            double.parse(element.discountPrice.toString()) * double.parse(element.quantity.toString()) +
            (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
      }
    }

    /// ---------------- DISCOUNTS ----------------
    couponAmount = double.parse(orderModel.discount.toString());

    if (orderModel.specialDiscount != null && orderModel.specialDiscount!['special_discount'] != null) {
      specialDiscountAmount = double.parse(orderModel.specialDiscount!['special_discount'].toString());
    }

    final double totalDiscount = couponAmount + specialDiscountAmount;

    /// ---------------- DISCOUNT RATIO ----------------
    double discountRatio = 0.0;
    if (subTotal > 0 && totalDiscount > 0) {
      discountRatio = totalDiscount / subTotal;
    }

    /// ---------------- PRODUCT TAX (AFTER DISCOUNT) ----------------
    if (orderModel.taxScope == "product") {
      for (var element in orderModel.products!) {
        final double price = (double.parse(element.discountPrice.toString()) > 0) ? double.parse(element.discountPrice.toString()) : double.parse(element.price.toString());

        final double qty = double.parse(element.quantity.toString());
        final double extras = double.parse(element.extrasPrice.toString());

        final double itemAmount = (price * qty) + (extras * qty);

        final double discountedItemAmount = itemAmount - (itemAmount * discountRatio);

        for (var taxElement in element.taxSetting!) {
          if (taxElement.type == "fix") {
            productTaxAmount += Constant.calculateTax(
                  amount: discountedItemAmount.toString(),
                  taxModel: taxElement,
                ) *
                qty;
          } else {
            productTaxAmount += Constant.calculateTax(
              amount: discountedItemAmount.toString(),
              taxModel: taxElement,
            );
          }
        }
      }
    }

    /// ---------------- ORDER LEVEL TAX ----------------
    if (orderModel.taxScope == "order") {
      for (var taxElement in orderModel.taxSetting ?? []) {
        orderTaxAmount += Constant.calculateTax(
          amount: (subTotal - totalDiscount).toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- PACKAGING CHARGE ----------------
    packagingCharge = double.parse(orderModel.vendor!.packagingCharge.toString());

    /// ---------------- PACKAGING TAX ----------------
    if (packagingCharge > 0) {
      for (var taxElement in orderModel.packagingTax ?? []) {
        packagingTaxAmount += Constant.calculateTax(
          amount: packagingCharge.toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- TOTAL TAX ----------------
    totalTaxAmount = productTaxAmount + orderTaxAmount + packagingTaxAmount;

    /// ---------------- FINAL TOTAL ----------------
    totalAmount = (subTotal - totalDiscount) + totalTaxAmount + packagingCharge;

    // Yahan pehle 	otalRejectAmount ka hisaab hota tha - refund kitna karna
    // hai. Ab refund Cloud Function karta hai aur wo seedha order.totalAmount
    // wapas karta hai (jo grahak ne sach mein diya tha), isliye ye lamba
    // hisaab yahan se hata diya gaya. Do jagah do hisaab rakhna sabse bada
    // khatra hota - kabhi bhi ek doosre se alag ho jaate hain.

    if (orderModel.adminCommissionType == 'Percent') {
      double basePrice = subTotal / (1 + (double.parse(orderModel.adminCommission!) / 100));
      adminCommission = subTotal - basePrice;
    } else {
      adminCommission = double.parse(orderModel.adminCommission!);
    }

    return InkWell(
      splashColor: Colors.transparent,
      onTap: () async {
        Get.to(const OrderDetailsScreen(), arguments: {"orderModel": orderModel});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Container(
          decoration: ShapeDecoration(
            color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipOval(
                      child: NetworkImageWidget(
                        imageUrl: orderModel.author!.profilePictureURL.toString(),
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TranslatedText(
                            orderModel.author!.fullName().toString(),
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                              fontSize: 14,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                          orderModel.takeAway == true
                              ? TranslatedText(
                                  "Take Away",
                                  style: TextStyle(
                                    color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    fontSize: 12,
                                    fontFamily: AppThemeData.medium,
                                  ),
                                )
                              : TranslatedText(
                                  orderModel.address?.getFullAddress() ?? '',
                                  style: TextStyle(
                                    color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    fontSize: 12,
                                    fontFamily: AppThemeData.medium,
                                  ),
                                ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right)
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: MySeparator(color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                ),
                ListView.separated(
                  shrinkWrap: true,
                  itemCount: orderModel.products!.length,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    CartProductModel product = orderModel.products![index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TranslatedText(
                                "${product.quantity}x ${product.name}",
                                style: TextStyle(
                                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: AppThemeData.semiBold,
                                ),
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  double.parse(product.discountPrice ?? "0.0") <= 0
                                      ? Constant.amountShow(amount: (double.parse(product.price.toString()) * double.parse(product.quantity.toString())).toString())
                                      : Constant.amountShow(amount: (double.parse(product.discountPrice.toString()) * double.parse(product.quantity.toString())).toString()),
                                  style: TextStyle(
                                    color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w500,
                                    fontFamily: AppThemeData.semiBold,
                                  ),
                                ),
                                InkWell(
                                  splashColor: Colors.transparent,
                                  onTap: () {
                                    Get.to(const ProductRatingViewScreen(), arguments: {"orderModel": orderModel, "productId": product.id});
                                  },
                                  child: TranslatedText(
                                    "View Ratings",
                                    style: TextStyle(
                                      color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                                      fontWeight: FontWeight.w500,
                                      decoration: TextDecoration.underline,
                                      fontFamily: AppThemeData.semiBold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        product.variantInfo == null || product.variantInfo!.variantOptions!.isEmpty
                            ? Container()
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TranslatedText(
                                      "Variants",
                                      textAlign: TextAlign.start,
                                      style: TextStyle(
                                        fontFamily: AppThemeData.semiBold,
                                        color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 5,
                                    ),
                                    Wrap(
                                      spacing: 6.0,
                                      runSpacing: 6.0,
                                      children: List.generate(
                                        product.variantInfo!.variantOptions!.length,
                                        (i) {
                                          return Container(
                                            decoration: ShapeDecoration(
                                              color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                                              child: TranslatedText(
                                                "${product.variantInfo!.variantOptions!.keys.elementAt(i)} : ${product.variantInfo!.variantOptions![product.variantInfo!.variantOptions!.keys.elementAt(i)]}",
                                                textAlign: TextAlign.start,
                                                style: TextStyle(
                                                  fontFamily: AppThemeData.medium,
                                                  color: themeChange.getThem() ? AppThemeData.grey500 : AppThemeData.grey400,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ).toList(),
                                    ),
                                  ],
                                ),
                              ),
                        product.extras == null || product.extras!.isEmpty
                            ? const SizedBox()
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TranslatedText(
                                          "Addons",
                                          textAlign: TextAlign.start,
                                          style: TextStyle(
                                            fontFamily: AppThemeData.semiBold,
                                            color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        Constant.amountShow(amount: (double.parse(product.extrasPrice.toString()) * double.parse(product.quantity.toString())).toString()),
                                        textAlign: TextAlign.start,
                                        style: TextStyle(
                                          fontFamily: AppThemeData.semiBold,
                                          color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Wrap(
                                    spacing: 6.0,
                                    runSpacing: 6.0,
                                    children: List.generate(
                                      product.extras!.length,
                                      (i) {
                                        return Container(
                                          decoration: ShapeDecoration(
                                            color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                                            child: TranslatedText(
                                              product.extras![i].toString(),
                                              textAlign: TextAlign.start,
                                              style: TextStyle(
                                                fontFamily: AppThemeData.medium,
                                                color: themeChange.getThem() ? AppThemeData.grey500 : AppThemeData.grey400,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ).toList(),
                                  ),
                                ],
                              ),
                      ],
                    );
                  },
                  separatorBuilder: (BuildContext context, int index) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 10),
                      child: MySeparator(color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                    );
                  },
                ),
                const SizedBox(
                  height: 10,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TranslatedText(
                        "Order Date",
                        style: TextStyle(
                          color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          fontFamily: AppThemeData.regular,
                        ),
                      ),
                    ),
                    TranslatedText(
                      Constant.timestampToDateTime(orderModel.createdAt!),
                      style: TextStyle(
                        color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        fontFamily: AppThemeData.semiBold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 5,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TranslatedText(
                        "Total Amount",
                        style: TextStyle(
                          color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          fontFamily: AppThemeData.regular,
                        ),
                      ),
                    ),
                    Text(
                      Constant.amountShow(amount: totalAmount.toString()),
                      style: TextStyle(
                        color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        fontFamily: AppThemeData.semiBold,
                      ),
                    ),
                  ],
                ),
                Visibility(
                  visible: Constant.adminCommission?.isEnabled == true,
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 5,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TranslatedText(
                              "Admin Commissions",
                              style: TextStyle(
                                color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                fontFamily: AppThemeData.regular,
                              ),
                            ),
                          ),
                          Text(
                            "-${Constant.amountShow(amount: adminCommission.toString())}",
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.danger300 : AppThemeData.danger300,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  height: 5,
                ),
                orderModel.scheduleTime == null
                    ? const SizedBox()
                    : Row(
                        children: [
                          Expanded(
                            child: TranslatedText(
                              "Schedule Time",
                              style: TextStyle(
                                color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                fontFamily: AppThemeData.regular,
                              ),
                            ),
                          ),
                          TranslatedText(
                            Constant.timestampToDateTime(orderModel.scheduleTime!),
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                        ],
                      ),
                const SizedBox(
                  height: 5,
                ),
                orderModel.notes == null || orderModel.notes!.isEmpty
                    ? const SizedBox()
                    : InkWell(
                        splashColor: Colors.transparent,
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (BuildContext context) {
                              return viewRemarkDialog(controller, themeChange, orderModel);
                            },
                          );
                        },
                        child: TranslatedText(
                          "View Remarks",
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            fontFamily: AppThemeData.regular,
                            decoration: TextDecoration.underline,
                            color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                            fontSize: 16,
                          ),
                        ),
                      ),
                // ============================================================
                //  "KOI ITEM NAHI HAI?" — 2 Sep 2026
                // ------------------------------------------------------------
                //  Pehle ek bhi item na hone par POORA order cancel karna padta
                //  tha — baaki item ka dhandha bhi gaya, grahak ka khana bhi.
                //  Ab wo item nikal kar baaki order aage badh sakta hai.
                //
                //  Naya total SERVER banata hai (`orderItemRemoval.js`) — yahan
                //  se paise ka koi hisaab nahi hota. Poori wajah
                //  `item_hatao_dialog.dart` ke upar likhi hai.
                //
                //  Sirf tab dikhta hai jab order abhi naya ho aur ek se zyada
                //  item hon — ek hi item wale order par "hatao" ka matlab
                //  order cancel hi hai, wo kaam "Reject" ka hai.
                // ============================================================
                if (Constant.getEmployeeRolePermission(module: "Manage Order") == true &&
                    (orderModel.products?.length ?? 0) > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: GuideTarget(id: 'home.itemHatao0', child: InkWell(
                      splashColor: Colors.transparent,
                      onTap: () => itemHataoKholo(context, orderModel, themeChange.getThem()),
                      child: Row(
                        children: [
                          const Icon(Icons.remove_circle_outline, size: 18, color: AppThemeData.danger300),
                          const SizedBox(width: 6),
                          TranslatedText(
                            "Some item unavailable?",
                            style: const TextStyle(
                              fontFamily: AppThemeData.semiBold,
                              decoration: TextDecoration.underline,
                              color: AppThemeData.danger300,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    )),
                  ),
                if (Constant.getEmployeeRolePermission(module: "Manage Order") == true)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: GuideTarget(id: 'home.reject0', child: RoundedButtonFill(
                            title: "Reject",
                            color: AppThemeData.danger300,
                            textColor: AppThemeData.grey50,
                            height: 5,
                            onPress: () async {
                              ShowToastDialog.showLoader('Please wait...');
                              // Sirf status likhte hain (12 Dec C1) — poora order nahi
                              final bool hoGaya = await FireStoreUtils.updateOrderFields(orderModel.id, {'status': Constant.orderRejected});
                              if (!hoGaya) {
                                ShowToastDialog.closeLoader();
                                ShowToastDialog.showToast("Could not reject the order. Check your internet and try again.");
                                return;
                              }
                              orderModel.status = Constant.orderRejected;
                              if (orderModel.cashback?.id != null && orderModel.cashback?.cashbackValue != null) {
                                await FireStoreUtils.deleteCashbackRedeem(orderModel);
                              }
                              SendNotification.sendFcmMessage(Constant.restaurantRejected, orderModel.author!.fcmToken.toString(), {});

                              // ---------------------------------------------------------
                              //  Refund ab yahan se NAHI hota — Cloud Function karta hai
                              //
                              //  Pehle yahan app khud grahak ke wallet mein paisa daalta
                              //  tha. Do wajah se wo hata diya gaya:
                              //
                              //  1. Suraksha ke naye niyam app ko `wallet` aur doosre ke
                              //     `users` par likhne hi nahi dete (aur dena bhi nahi
                              //     chahiye — warna koi bhi apna wallet bada kar leta).
                              //     Yaani ye code chal hi nahi raha tha: dukaan reject
                              //     karti, grahak ka paisa kahin nahi jaata, aur kisi ko
                              //     koi error tak nahi dikhta tha.
                              //
                              //  2. App beech mein band ho jaye ya net chala jaye to
                              //     aadha kaam hokar ruk jaata tha.
                              //
                              //  Ab order ka status badalte hi `refundOnOrderCancel`
                              //  (firebase/functions/products/refund.js) apne aap chalta
                              //  hai — chahe app band ho. Wo `order.totalAmount` wapas
                              //  karta hai, yaani jo grahak ne sach mein diya tha.
                              // ---------------------------------------------------------

                              ShowToastDialog.closeLoader();
                              controller.getOrder();
                              await AudioPlayerService.playSound(false);
                              Get.back();
                            },
                          )),
                        ),
                        const SizedBox(
                          width: 10,
                        ),
                        Expanded(
                            child: Constant.isSelfDeliveryFeature == true && controller.vendermodel.value.isSelfDelivery == true && orderModel.takeAway == false
                                ? RoundedButtonFill(
                                    title: "Self Delivery",
                                    height: 5,
                                    color: AppThemeData.success400,
                                    textColor: AppThemeData.grey50,
                                    onPress: () async {
                                      if ((Constant.isSubscriptionModelApplied == true || Constant.adminCommission?.isEnabled == true) && controller.vendermodel.value.subscriptionPlan != null) {
                                        if (controller.vendermodel.value.subscriptionTotalOrders == '0' || controller.vendermodel.value.subscriptionTotalOrders == null) {
                                          ShowToastDialog.closeLoader();
                                          ShowToastDialog.showToast(
                                              "You have reached the maximum order capacity for your current plan. Upgrade your subscription to continue accepting orders seamlessly!.");
                                          return;
                                        }
                                      }

                                      if (orderModel.scheduleTime != null) {
                                        if (DateTime.now().isAtSameMomentOrAfter(Constant.checkScheduleTime(scheduleDate: orderModel.scheduleTime!.toDate()))) {
                                          showDialog(
                                            context: context,
                                            builder: (BuildContext context) {
                                              return estimatedTimeDialog(controller, themeChange, orderModel, context);
                                            },
                                          );
                                        } else {
                                          await AudioPlayerService.playSound(false);
                                          ShowToastDialog.showToast(
                                              "${"You can accept order on".tr} ${Constant.timestampToDateTime(Timestamp.fromDate(Constant.checkScheduleTime(scheduleDate: orderModel.scheduleTime!.toDate())))}.");
                                        }
                                      } else {
                                        controller.driverUserList.clear();
                                        controller.selectDriverUser.value = UserModel();

                                        showDialog(
                                          context: context,
                                          builder: (BuildContext context) {
                                            return estimatedTimeDialog(controller, themeChange, orderModel, context);
                                          },
                                        );
                                      }
                                    },
                                  )
                                : GuideTarget(id: 'home.accept0', child: RoundedButtonFill(
                                    title: "Accept",
                                    height: 5,
                                    color: AppThemeData.success400,
                                    textColor: AppThemeData.grey50,
                                    onPress: () async {
                                      // if ((Constant.isSubscriptionModelApplied == true || Constant.adminCommission?.isEnabled == true) &&
                                      //     Constant.userModel?.subscriptionPlan?.type != 'free' &&
                                      //     Constant.userModel?.subscriptionPlan?.orderLimit != '-1' &&
                                      //     int.parse(Constant.userModel?.subscriptionPlan?.orderLimit ?? '0') <= controller.totalOrderList.length) {
                                      //   ShowToastDialog.showToast("Your current subscription plan has reached its maximum order limit. Upgrade now to accept more order.");
                                      //   return;
                                      // }

                                      if ((Constant.isSubscriptionModelApplied == true || Constant.adminCommission?.isEnabled == true) && controller.vendermodel.value.subscriptionPlan != null) {
                                        if (controller.vendermodel.value.subscriptionTotalOrders == '0' || controller.vendermodel.value.subscriptionTotalOrders == null) {
                                          ShowToastDialog.closeLoader();
                                          ShowToastDialog.showToast(
                                              "You have reached the maximum order capacity for your current plan. Upgrade your subscription to continue accepting orders seamlessly!.");
                                          return;
                                        }
                                      }
                                      if (orderModel.scheduleTime != null) {
                                        if (DateTime.now().isAtSameMomentOrAfter(Constant.checkScheduleTime(scheduleDate: orderModel.scheduleTime!.toDate()))) {
                                          showDialog(
                                            context: context,
                                            builder: (BuildContext context) {
                                              return estimatedTimeDialog(controller, themeChange, orderModel, context);
                                            },
                                          );
                                        } else {
                                          await AudioPlayerService.playSound(false);
                                          ShowToastDialog.showToast(
                                              "${"You can accept order on".tr} ${Constant.timestampToDateTime(Timestamp.fromDate(Constant.checkScheduleTime(scheduleDate: orderModel.scheduleTime!.toDate())))}.");
                                        }
                                      } else {
                                        showDialog(
                                          context: context,
                                          builder: (BuildContext context) {
                                            return estimatedTimeDialog(controller, themeChange, orderModel, context);
                                          },
                                        );
                                      }
                                    },
                                  )))
                      ],
                    ),
                  )
              ],
            ),
          ),
        ),
      ),
    );
  }

  InkWell acceptedWidget(themeChange, BuildContext context, OrderModel orderModel, HomeController controller) {
    double totalAmount = 0.0;
    double subTotal = 0.0;
    double adminCommission = 0.0;
    double totalTaxAmount = 0.0;
    double orderTaxAmount = 0.0;
    double packagingTaxAmount = 0.0;
    double productTaxAmount = 0.0;
    double specialDiscountAmount = 0.0;
    double couponAmount = 0.0;
    double packagingCharge = 0.0;

    // Reset
    subTotal = 0.0;
    specialDiscountAmount = 0.0;
    couponAmount = 0.0;

    productTaxAmount = 0.0;
    orderTaxAmount = 0.0;
    packagingTaxAmount = 0.0;
    totalTaxAmount = 0.0;

    /// ---------------- SUBTOTAL ----------------
    for (var element in orderModel.products!) {
      if (double.parse(element.discountPrice.toString()) <= 0) {
        subTotal =
            subTotal + double.parse(element.price.toString()) * double.parse(element.quantity.toString()) + (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
      } else {
        subTotal = subTotal +
            double.parse(element.discountPrice.toString()) * double.parse(element.quantity.toString()) +
            (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
      }
    }

    /// ---------------- DISCOUNTS ----------------
    couponAmount = double.parse(orderModel.discount.toString());

    if (orderModel.specialDiscount != null && orderModel.specialDiscount!['special_discount'] != null) {
      specialDiscountAmount = double.parse(orderModel.specialDiscount!['special_discount'].toString());
    }

    final double totalDiscount = couponAmount + specialDiscountAmount;

    /// ---------------- DISCOUNT RATIO ----------------
    double discountRatio = 0.0;
    if (subTotal > 0 && totalDiscount > 0) {
      discountRatio = totalDiscount / subTotal;
    }

    /// ---------------- PRODUCT TAX (AFTER DISCOUNT) ----------------
    if (orderModel.taxScope == "product") {
      for (var element in orderModel.products!) {
        final double price = (double.parse(element.discountPrice.toString()) > 0) ? double.parse(element.discountPrice.toString()) : double.parse(element.price.toString());

        final double qty = double.parse(element.quantity.toString());
        final double extras = double.parse(element.extrasPrice.toString());

        final double itemAmount = (price * qty) + (extras * qty);

        final double discountedItemAmount = itemAmount - (itemAmount * discountRatio);

        for (var taxElement in element.taxSetting!) {
          if (taxElement.type == "fix") {
            productTaxAmount += Constant.calculateTax(
                  amount: discountedItemAmount.toString(),
                  taxModel: taxElement,
                ) *
                qty;
          } else {
            productTaxAmount += Constant.calculateTax(
              amount: discountedItemAmount.toString(),
              taxModel: taxElement,
            );
          }
        }
      }
    }

    /// ---------------- ORDER LEVEL TAX ----------------
    if (orderModel.taxScope == "order") {
      for (var taxElement in orderModel.taxSetting ?? []) {
        orderTaxAmount += Constant.calculateTax(
          amount: (subTotal - totalDiscount).toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- PACKAGING CHARGE ----------------
    packagingCharge = double.parse(orderModel.vendor!.packagingCharge.toString());

    /// ---------------- PACKAGING TAX ----------------
    if (packagingCharge > 0) {
      for (var taxElement in orderModel.packagingTax ?? []) {
        packagingTaxAmount += Constant.calculateTax(
          amount: packagingCharge.toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- TOTAL TAX ----------------
    totalTaxAmount = productTaxAmount + orderTaxAmount + packagingTaxAmount;

    /// ---------------- FINAL TOTAL ----------------
    totalAmount = (subTotal - totalDiscount) + totalTaxAmount + packagingCharge;

    // Yahan pehle 	otalRejectAmount ka hisaab hota tha - refund kitna karna
    // hai. Ab refund Cloud Function karta hai aur wo seedha order.totalAmount
    // wapas karta hai (jo grahak ne sach mein diya tha), isliye ye lamba
    // hisaab yahan se hata diya gaya. Do jagah do hisaab rakhna sabse bada
    // khatra hota - kabhi bhi ek doosre se alag ho jaate hain.

    if (orderModel.adminCommissionType == 'Percent') {
      double basePrice = subTotal / (1 + (double.parse(orderModel.adminCommission!) / 100));
      adminCommission = subTotal - basePrice;
    } else {
      adminCommission = double.parse(orderModel.adminCommission!);
    }

    return InkWell(
      splashColor: Colors.transparent,
      onTap: () async {
        Get.to(const OrderDetailsScreen(), arguments: {"orderModel": orderModel});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Container(
          decoration: ShapeDecoration(
            color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                Row(
                  children: [
                    ClipOval(
                      child: NetworkImageWidget(
                        imageUrl: orderModel.author!.profilePictureURL.toString(),
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TranslatedText(
                            orderModel.author!.fullName().toString(),
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                              fontSize: 14,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                          orderModel.takeAway == true
                              ? TranslatedText(
                                  "Take Away",
                                  style: TextStyle(
                                    color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    fontSize: 12,
                                    fontFamily: AppThemeData.medium,
                                  ),
                                )
                              : TranslatedText(
                                  orderModel.address?.getFullAddress() ?? '',
                                  style: TextStyle(
                                    color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    fontSize: 12,
                                    fontFamily: AppThemeData.medium,
                                  ),
                                ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right)
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: MySeparator(color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                ),
                ListView.builder(
                  shrinkWrap: true,
                  itemCount: orderModel.products!.length,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    CartProductModel product = orderModel.products![index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TranslatedText(
                                "${product.quantity}x ${product.name}",
                                style: TextStyle(
                                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: AppThemeData.semiBold,
                                ),
                              ),
                            ),
                            Text(
                              double.parse(product.discountPrice ?? "0.0") <= 0
                                  ? Constant.amountShow(amount: (double.parse(product.price.toString()) * double.parse(product.quantity.toString())).toString())
                                  : Constant.amountShow(amount: (double.parse(product.discountPrice.toString()) * double.parse(product.quantity.toString())).toString()),
                              style: TextStyle(
                                color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                fontFamily: AppThemeData.semiBold,
                              ),
                            ),
                          ],
                        ),
                        product.variantInfo == null || product.variantInfo!.variantOptions!.isEmpty
                            ? Container()
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TranslatedText(
                                      "Variants",
                                      textAlign: TextAlign.start,
                                      style: TextStyle(
                                        fontFamily: AppThemeData.semiBold,
                                        color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 5,
                                    ),
                                    Wrap(
                                      spacing: 6.0,
                                      runSpacing: 6.0,
                                      children: List.generate(
                                        product.variantInfo!.variantOptions!.length,
                                        (i) {
                                          return Container(
                                            decoration: ShapeDecoration(
                                              color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                                              child: TranslatedText(
                                                "${product.variantInfo!.variantOptions!.keys.elementAt(i)} : ${product.variantInfo!.variantOptions![product.variantInfo!.variantOptions!.keys.elementAt(i)]}",
                                                textAlign: TextAlign.start,
                                                style: TextStyle(
                                                  fontFamily: AppThemeData.medium,
                                                  color: themeChange.getThem() ? AppThemeData.grey500 : AppThemeData.grey400,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ).toList(),
                                    ),
                                  ],
                                ),
                              ),
                        product.extras == null || product.extras!.isEmpty
                            ? const SizedBox()
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(
                                    height: 10,
                                  ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TranslatedText(
                                          "Addons",
                                          textAlign: TextAlign.start,
                                          style: TextStyle(
                                            fontFamily: AppThemeData.semiBold,
                                            color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        Constant.amountShow(amount: (double.parse(product.extrasPrice.toString()) * double.parse(product.quantity.toString())).toString()),
                                        textAlign: TextAlign.start,
                                        style: TextStyle(
                                          fontFamily: AppThemeData.semiBold,
                                          color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Wrap(
                                    spacing: 6.0,
                                    runSpacing: 6.0,
                                    children: List.generate(
                                      product.extras!.length,
                                      (i) {
                                        return Container(
                                          decoration: ShapeDecoration(
                                            color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                                            child: TranslatedText(
                                              product.extras![i].toString(),
                                              textAlign: TextAlign.start,
                                              style: TextStyle(
                                                fontFamily: AppThemeData.medium,
                                                color: themeChange.getThem() ? AppThemeData.grey500 : AppThemeData.grey400,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ).toList(),
                                  ),
                                ],
                              ),
                      ],
                    );
                  },
                ),
                const SizedBox(
                  height: 10,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TranslatedText(
                        "Order Date",
                        style: TextStyle(
                          color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          fontFamily: AppThemeData.regular,
                        ),
                      ),
                    ),
                    TranslatedText(
                      Constant.timestampToDateTime(orderModel.createdAt!),
                      style: TextStyle(
                        color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        fontFamily: AppThemeData.semiBold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 5,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TranslatedText(
                        "Total Amount",
                        style: TextStyle(
                          color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          fontFamily: AppThemeData.regular,
                        ),
                      ),
                    ),
                    Text(
                      Constant.amountShow(amount: totalAmount.toString()),
                      style: TextStyle(
                        color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        fontFamily: AppThemeData.semiBold,
                      ),
                    ),
                  ],
                ),
                Visibility(
                  visible: Constant.adminCommission?.isEnabled == true,
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 5,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TranslatedText(
                              "Admin Commissions",
                              style: TextStyle(
                                color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                fontFamily: AppThemeData.regular,
                              ),
                            ),
                          ),
                          Text(
                            "-${Constant.amountShow(amount: adminCommission.toString())}",
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.danger300 : AppThemeData.danger300,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  height: 5,
                ),
                orderModel.scheduleTime == null
                    ? const SizedBox()
                    : Row(
                        children: [
                          Expanded(
                            child: TranslatedText(
                              "Schedule Time",
                              style: TextStyle(
                                color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                fontFamily: AppThemeData.regular,
                              ),
                            ),
                          ),
                          TranslatedText(
                            Constant.timestampToDateTime(orderModel.scheduleTime!),
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                        ],
                      ),
                const SizedBox(
                  height: 5,
                ),
                orderModel.notes == null || orderModel.notes!.isEmpty
                    ? const SizedBox()
                    : InkWell(
                        splashColor: Colors.transparent,
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (BuildContext context) {
                              return viewRemarkDialog(controller, themeChange, orderModel);
                            },
                          );
                        },
                        child: TranslatedText(
                          "View Remarks",
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            fontFamily: AppThemeData.regular,
                            decoration: TextDecoration.underline,
                            color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                            fontSize: 16,
                          ),
                        ),
                      ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: RoundedButtonFill(
                          title: "Cancel Order",
                          color: AppThemeData.danger300,
                          textColor: AppThemeData.grey50,
                          height: 5,
                          onPress: () async {
                            ShowToastDialog.showLoader('Please wait...');
                            // Sirf status likhte hain (12 Dec C1) — poora order nahi
                            final bool hoGaya = await FireStoreUtils.updateOrderFields(orderModel.id, {'status': Constant.orderCancelled});
                            if (!hoGaya) {
                              ShowToastDialog.closeLoader();
                              ShowToastDialog.showToast("Could not cancel the order. Check your internet and try again.");
                              return;
                            }
                            orderModel.status = Constant.orderCancelled;
                            if (orderModel.cashback?.id != null && orderModel.cashback?.cashbackValue != null) {
                              await FireStoreUtils.deleteCashbackRedeem(orderModel);
                            }
                            if (orderModel.driver?.id != null) {
                              // Sirf ek field (arrayRemove) — pehle driver ka POORA record
                              // purani copy se likha jaata tha. Niyam abhi ise rokte hain;
                              // server ka `driverListSaaf` cancel hua order list se hata deta hai.
                              await FireStoreUtils.driverKiListBadlo(orderModel.driver!.id, orderModel.id, hatao: true);
                            }

                            SendNotification.sendFcmMessage(Constant.restaurantCancelled, orderModel.author!.fcmToken.toString(), {});

                            // ---------------------------------------------------------
                            //  Refund ab yahan se NAHI hota — Cloud Function karta hai
                            //
                            //  Yahan pehle do kaam hote the, aur DONO mein gadbad thi:
                            //
                            //  1. Grahak ko paisa wapas — ye ab
                            //     `refundOnOrderCancel` karta hai (refund.js). App ko
                            //     ab `wallet` par likhne ki ijaazat hai hi nahi, aur
                            //     honi bhi nahi chahiye.
                            //
                            //  2. DUKAAN ka wallet GHATAYA jaata tha — ye saaf galat
                            //     tha. Dukaan ko us order ka paisa MILA HI NAHI hota:
                            //     `restaurantVendorWalletSet()` sirf "Order Completed"
                            //     par chalta hai. Yaani cancel karne par dukaan ka
                            //     wallet bina wajah minus mein chala jaata tha.
                            //     (Aur wo `getCurrentUid()` ka wallet ghatata tha —
                            //      employee login ho to USKA wallet ghat jaata, dukaan
                            //      ka nahi.)
                            //
                            //  Isliye ab yahan paise ka koi kaam nahi hota.
                            // ---------------------------------------------------------

                            ShowToastDialog.closeLoader();
                            controller.getOrder();
                            await AudioPlayerService.playSound(false);
                            Get.back();
                          },
                        ),
                      ),
                      const SizedBox(
                        width: 10,
                      ),
                      Expanded(
                        child: orderModel.takeAway == true
                            ? RoundedButtonFill(
                                title: "Delivered",
                                color: AppThemeData.secondary300,
                                textColor: AppThemeData.grey50,
                                height: 5,
                                onPress: () async {
                                  ShowToastDialog.showLoader('Please wait...');

                                  // Cashback ab yahan se nahi jaata — `onOrderCompleted`
                                  // Cloud Function karta hai (walletCredits.js). Pehle
                                  // yahi kaam driver ke app mein bhi likha tha, yaani ek
                                  // hi cheez do jagah. Ab ek hi jagah, aur do baar paisa
                                  // jaane ka darr bhi nahi.
                                  //
                                  // Dukaan ki apni kamai bhi ab yahan se nahi jaati —
                                  // `onOrderCompletedEarnings` (earnings.js) status
                                  // "Order Completed" hote hi apne aap daal deta hai.
                                  // Sirf status (12 Dec C1). Niyam: dukaan sirf takeaway
                                  // order ko "Completed" kar sakti hai.
                                  final bool hoGaya = await FireStoreUtils.updateOrderFields(orderModel.id, {'status': Constant.orderCompleted});
                                  if (!hoGaya) {
                                    ShowToastDialog.closeLoader();
                                    ShowToastDialog.showToast("Could not mark it delivered. Check your internet and try again.");
                                    return;
                                  }
                                  orderModel.status = Constant.orderCompleted;
                                  SendNotification.sendFcmMessage(Constant.takeawayCompleted, orderModel.author!.fcmToken.toString(), {});

                                  ShowToastDialog.closeLoader();
                                },
                              )
                            : RoundedButtonFill(
                                title: orderModel.status.toString(),
                                color: AppThemeData.secondary300,
                                textColor: AppThemeData.grey50,
                                height: 5,
                                onPress: () async {},
                              ),
                      ),
                      Visibility(
                        visible: controller.userModel.value.subscriptionPlan?.features?.chat != false,
                        child: Row(
                          children: [
                            const SizedBox(
                              width: 10,
                            ),
                            IconButton(
                              onPressed: () async {
                                ShowToastDialog.showLoader("Please wait");
                                UserModel? customer = await FireStoreUtils.getUserById(orderModel.authorID.toString());
                                UserModel? restaurantUser = await FireStoreUtils.getUserProfile(orderModel.vendor!.author.toString());
                                VendorModel? vendorModel = await FireStoreUtils.getVendorById(orderModel.vendorID.toString());
                                ShowToastDialog.closeLoader();
                                Get.to(const ChatScreen(), arguments: {
                                  "senderId": restaurantUser!.id,
                                  "senderName": vendorModel!.title,
                                  "senderProfileUrl": vendorModel.photo,
                                  "receivedName": customer!.fullName(),
                                  "receivedId": customer.id,
                                  "receivedProfileUrl": customer.profilePictureURL,
                                  "orderId": "${Constant.userRoleVendor}${orderModel.id}",
                                  "token": restaurantUser.fcmToken,
                                  "chatType": Constant.userRoleVendor,
                                });
                              },
                              icon: Container(
                                  decoration: ShapeDecoration(
                                    color: AppThemeData.secondary50,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(8.0),
                                    child: SvgPicture.asset("assets/icons/ic_message.svg"),
                                  )),
                            )
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  InkWell completedAndRejectedWidget(themeChange, BuildContext context, OrderModel orderModel, HomeController controller) {
    double totalAmount = 0.0;
    double subTotal = 0.0;
    double taxAmount = 0.0;
    double specialDiscount = 0.0;
    double adminCommission = 0.0;

    for (var element in orderModel.products!) {
      if (double.parse(element.discountPrice.toString()) <= 0) {
        subTotal =
            subTotal + double.parse(element.price.toString()) * double.parse(element.quantity.toString()) + (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
      } else {
        subTotal = subTotal +
            double.parse(element.discountPrice.toString()) * double.parse(element.quantity.toString()) +
            (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
      }
    }

    if (orderModel.specialDiscount != null && orderModel.specialDiscount!['special_discount'] != null) {
      specialDiscount = double.parse(orderModel.specialDiscount!['special_discount'].toString());
    }

    if (orderModel.taxSetting != null) {
      for (var element in orderModel.taxSetting!) {
        taxAmount = taxAmount + Constant.calculateTax(amount: (subTotal - double.parse(orderModel.discount.toString()) - specialDiscount).toString(), taxModel: element);
      }
    }

    totalAmount = subTotal - double.parse(orderModel.discount.toString()) - specialDiscount + taxAmount;

    if (orderModel.adminCommissionType == 'Percent') {
      double basePrice = subTotal / (1 + (double.parse(orderModel.adminCommission!) / 100));
      adminCommission = subTotal - basePrice;
    } else {
      adminCommission = double.parse(orderModel.adminCommission!);
    }

    return InkWell(
      onTap: () async {
        Get.to(const OrderDetailsScreen(), arguments: {"orderModel": orderModel});
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Container(
          decoration: ShapeDecoration(
            color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                Row(
                  children: [
                    ClipOval(
                      child: NetworkImageWidget(
                        imageUrl: orderModel.author!.profilePictureURL.toString(),
                        width: 40,
                        height: 40,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TranslatedText(
                            orderModel.author!.fullName().toString(),
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                              fontSize: 14,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                          orderModel.takeAway == true
                              ? TranslatedText(
                                  "Take Away",
                                  style: TextStyle(
                                    color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    fontSize: 12,
                                    fontFamily: AppThemeData.medium,
                                  ),
                                )
                              : TranslatedText(
                                  orderModel.address?.getFullAddress() ?? '',
                                  style: TextStyle(
                                    color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    fontSize: 12,
                                    fontFamily: AppThemeData.medium,
                                  ),
                                ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right)
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: MySeparator(color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                ),
                ListView.builder(
                  shrinkWrap: true,
                  itemCount: orderModel.products!.length,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    CartProductModel product = orderModel.products![index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: TranslatedText(
                                "${product.quantity}x ${product.name}",
                                style: TextStyle(
                                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  fontFamily: AppThemeData.semiBold,
                                ),
                              ),
                            ),
                            Text(
                              double.parse(product.discountPrice ?? "0.0") <= 0
                                  ? Constant.amountShow(amount: (double.parse(product.price.toString()) * double.parse(product.quantity.toString())).toString())
                                  : Constant.amountShow(amount: (double.parse(product.discountPrice.toString()) * double.parse(product.quantity.toString())).toString()),
                              style: TextStyle(
                                color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                fontFamily: AppThemeData.semiBold,
                              ),
                            ),
                          ],
                        ),
                        product.variantInfo == null || product.variantInfo!.variantOptions!.isEmpty
                            ? Container()
                            : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TranslatedText(
                                      "Variants",
                                      textAlign: TextAlign.start,
                                      style: TextStyle(
                                        fontFamily: AppThemeData.semiBold,
                                        color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 5,
                                    ),
                                    Wrap(
                                      spacing: 6.0,
                                      runSpacing: 6.0,
                                      children: List.generate(
                                        product.variantInfo!.variantOptions!.length,
                                        (i) {
                                          return Container(
                                            decoration: ShapeDecoration(
                                              color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                                              child: TranslatedText(
                                                "${product.variantInfo!.variantOptions!.keys.elementAt(i)} : ${product.variantInfo!.variantOptions![product.variantInfo!.variantOptions!.keys.elementAt(i)]}",
                                                textAlign: TextAlign.start,
                                                style: TextStyle(
                                                  fontFamily: AppThemeData.medium,
                                                  color: themeChange.getThem() ? AppThemeData.grey500 : AppThemeData.grey400,
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ).toList(),
                                    ),
                                  ],
                                ),
                              ),
                        product.extras == null || product.extras!.isEmpty
                            ? const SizedBox()
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(
                                    height: 10,
                                  ),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TranslatedText(
                                          "Addons",
                                          textAlign: TextAlign.start,
                                          style: TextStyle(
                                            fontFamily: AppThemeData.semiBold,
                                            color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        Constant.amountShow(amount: (double.parse(product.extrasPrice.toString()) * double.parse(product.quantity.toString())).toString()),
                                        textAlign: TextAlign.start,
                                        style: TextStyle(
                                          fontFamily: AppThemeData.semiBold,
                                          color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Wrap(
                                    spacing: 6.0,
                                    runSpacing: 6.0,
                                    children: List.generate(
                                      product.extras!.length,
                                      (i) {
                                        return Container(
                                          decoration: ShapeDecoration(
                                            color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                                            child: TranslatedText(
                                              product.extras![i].toString(),
                                              textAlign: TextAlign.start,
                                              style: TextStyle(
                                                fontFamily: AppThemeData.medium,
                                                color: themeChange.getThem() ? AppThemeData.grey500 : AppThemeData.grey400,
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ).toList(),
                                  ),
                                ],
                              ),
                      ],
                    );
                  },
                ),
                const SizedBox(
                  height: 10,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TranslatedText(
                        "Order Date",
                        style: TextStyle(
                          color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          fontFamily: AppThemeData.regular,
                        ),
                      ),
                    ),
                    TranslatedText(
                      Constant.timestampToDateTime(orderModel.createdAt!),
                      style: TextStyle(
                        color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        fontFamily: AppThemeData.semiBold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(
                  height: 5,
                ),
                Row(
                  children: [
                    Expanded(
                      child: TranslatedText(
                        "Total Amount",
                        style: TextStyle(
                          color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                          fontSize: 16,
                          fontWeight: FontWeight.w400,
                          fontFamily: AppThemeData.regular,
                        ),
                      ),
                    ),
                    Text(
                      Constant.amountShow(amount: totalAmount.toString()),
                      style: TextStyle(
                        color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        fontFamily: AppThemeData.semiBold,
                      ),
                    ),
                  ],
                ),
                Visibility(
                  visible: Constant.adminCommission?.isEnabled == true,
                  child: Column(
                    children: [
                      const SizedBox(
                        height: 5,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TranslatedText(
                              "Admin Commissions",
                              style: TextStyle(
                                color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                fontFamily: AppThemeData.regular,
                              ),
                            ),
                          ),
                          Text(
                            "-${Constant.amountShow(amount: adminCommission.toString())}",
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.danger300 : AppThemeData.danger300,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(
                  height: 5,
                ),
                orderModel.scheduleTime == null
                    ? const SizedBox()
                    : Row(
                        children: [
                          Expanded(
                            child: TranslatedText(
                              "Schedule Time",
                              style: TextStyle(
                                color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                fontSize: 16,
                                fontWeight: FontWeight.w400,
                                fontFamily: AppThemeData.regular,
                              ),
                            ),
                          ),
                          TranslatedText(
                            Constant.timestampToDateTime(orderModel.scheduleTime!),
                            style: TextStyle(
                              color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                              fontSize: 16,
                              fontWeight: FontWeight.w500,
                              fontFamily: AppThemeData.semiBold,
                            ),
                          ),
                        ],
                      ),
                const SizedBox(
                  height: 5,
                ),
                orderModel.notes == null || orderModel.notes!.isEmpty
                    ? const SizedBox()
                    : InkWell(
                        splashColor: Colors.transparent,
                        onTap: () {
                          showDialog(
                            context: context,
                            builder: (BuildContext context) {
                              return viewRemarkDialog(controller, themeChange, orderModel);
                            },
                          );
                        },
                        child: TranslatedText(
                          "View Remarks",
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            fontFamily: AppThemeData.regular,
                            decoration: TextDecoration.underline,
                            color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                            fontSize: 16,
                          ),
                        ),
                      ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: RoundedButtonFill(
                    title: orderModel.status.toString(),
                    color: orderModel.status == Constant.orderRejected ? AppThemeData.danger300 : AppThemeData.secondary300,
                    textColor: AppThemeData.grey50,
                    height: 5,
                    onPress: () async {},
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Dialog showListOfDeliverymenDialog(HomeController controller, themeChange, OrderModel orderModel) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.all(10),
      clipBehavior: Clip.antiAliasWithSaveLayer,
      backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
      child: SizedBox(
        width: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: TranslatedText(
                      "Select the delivery man",
                      textAlign: TextAlign.start,
                      style: TextStyle(
                        fontFamily: AppThemeData.semiBold,
                        color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  TextButton(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: TranslatedText(
                        'Add Delivery Man',
                        style: TextStyle(color: AppThemeData.secondary300, fontFamily: AppThemeData.medium),
                      ),
                    ),
                    onPressed: () {
                      Get.to(AddDriverScreen())?.then((value) async {
                        if (value == true) {
                          Get.back();
                          ShowToastDialog.showToastDuration("Please ensure that the deliveryman is signed in and has an active status to assign the delivery.", duration: Duration(seconds: 4));
                        }
                      });
                    },
                  ),
                ],
              ),
            ),
            SizedBox(height: 10),
            Obx(() => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: DropdownSearch<UserModel>(
                  items: (String s, LoadProps? data) => controller.driverUserList,
                  selectedItem: controller.selectDriverUser.value,
                  compareFn: (UserModel a, UserModel b) => a.id == b.id,
                  itemAsString: (UserModel? user) => user == null || user.id == null ? "Select Delivery Man" : "${user.firstName} ${user.lastName}",
                  popupProps: PopupProps.menu(
                    showSearchBox: true,
                    searchFieldProps: TextFieldProps(
                      decoration: InputDecoration(
                        labelText: "Search Delivery Man",
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.search),
                        contentPadding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                      ),
                    ),
                    itemBuilder: (context, UserModel driver, bool isSelected, bool check) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              flex: 5,
                              child: TranslatedText(
                                "${driver.firstName} ${driver.lastName}",
                                style: TextStyle(
                                  fontFamily: AppThemeData.medium,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                            if (Constant.singleOrderReceive == true)
                              Expanded(
                                flex: 1,
                                child: driver.inProgressOrderID?.isEmpty == true
                                    ? TranslatedText(
                                        'Assign',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: AppThemeData.medium,
                                          fontSize: 12,
                                          color: AppThemeData.secondary300,
                                        ),
                                      )
                                    : TranslatedText(
                                        'Occupied',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontFamily: AppThemeData.medium,
                                          fontSize: 12,
                                          color: AppThemeData.danger300,
                                        ),
                                      ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  decoratorProps: DropDownDecoratorProps(
                    decoration: InputDecoration(
                      labelText: "Select Delivery Man",
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                    ),
                  ),
                  onSelected: (UserModel? value) {
                    if (value == null) return;

                    if (Constant.singleOrderReceive == true && value.inProgressOrderID?.isNotEmpty == true) {
                      ShowToastDialog.showToast(
                        "This delivery man is already assigned. Kindly select a different one.",
                      );
                      return;
                    }

                    controller.selectDriverUser.value = value;
                  },
                ))),
            SizedBox(height: 20),
            PreferredSize(
              preferredSize: const Size.fromHeight(4.0),
              child: Container(
                color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200,
                height: 3.0,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: RoundedButtonFill(
                          title: "Cancel",
                          color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200,
                          textColor: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                          onPress: () async {
                            Get.back();
                          },
                        ),
                      ),
                      const SizedBox(
                        width: 10,
                      ),
                      Expanded(
                        child: RoundedButtonFill(
                          title: "Order Assign",
                          color: AppThemeData.secondary300,
                          textColor: AppThemeData.grey50,
                          onPress: () async {
                            if (controller.selectDriverUser.value.id != null && controller.selectDriverUser.value.id != '') {
                              Get.back();
                              ShowToastDialog.showLoader('Please wait...');
                              await AudioPlayerService.playSound(false);
                              // ------------------------------------------------------
                              //  12 Dec 2026 (C8): pehle DRIVER ki list, phir order.
                              //  Pehle order "In Transit" likh diya jaata tha aur driver
                              //  ka record (doosre user ka) niyam chup-chaap rok dete the
                              //  — order atak jaata, driver ko kabhi dikhta hi nahi, aur
                              //  subscription ki ginti bhi ghat jaati. Ab driver tak na
                              //  pahunche to order aur ginti dono jaise the waise rehte hain.
                              //  Pakka ilaaj: server function (dukaan ka driver assign).
                              // ------------------------------------------------------
                              final String? driverId = controller.selectDriverUser.value.id;
                              final bool driverTakPahuncha = await FireStoreUtils.driverKiListBadlo(driverId, orderModel.id);
                              if (!driverTakPahuncha) {
                                ShowToastDialog.closeLoader();
                                ShowToastDialog.showToast("Could not assign your own delivery man right now. The order was not changed. Please let the app find a driver, or contact support.");
                                return;
                              }
                              final bool orderBadla = await FireStoreUtils.updateOrderFields(orderModel.id, {
                                'notes': "",
                                'driverID': driverId,
                                'driver': controller.selectDriverUser.value.toJson(),
                                'status': Constant.orderInTransit,
                                'estimatedTimeToPrepare': orderModel.estimatedTimeToPrepare,
                                'estimatedTimeSetAt': orderModel.estimatedTimeSetAt,
                              });
                              if (!orderBadla) {
                                await FireStoreUtils.driverKiListBadlo(driverId, orderModel.id, hatao: true);
                                ShowToastDialog.closeLoader();
                                ShowToastDialog.showToast("Could not assign the order. Check your internet and try again.");
                                return;
                              }
                              orderModel.notes = "";
                              orderModel.driverID = driverId;
                              orderModel.driver = controller.selectDriverUser.value;
                              orderModel.status = Constant.orderInTransit;
                              if ((Constant.isSubscriptionModelApplied == true || Constant.adminCommission?.isEnabled == true) && controller.vendermodel.value.subscriptionPlan != null) {
                                if (controller.vendermodel.value.subscriptionTotalOrders != '-1' && controller.vendermodel.value.subscriptionTotalOrders != null) {
                                  controller.vendermodel.value.subscriptionTotalOrders = (int.parse(controller.vendermodel.value.subscriptionTotalOrders!) - 1).toString();
                                  await FireStoreUtils.updateVendor(controller.vendermodel.value);
                                }
                              }
                              await AudioPlayerService.playSound(false);
                              // Dukaan ki kamai yahan se HATA DI GAYI.
                              // Pehle order "In Transit" hote hi paisa mil jaata tha —
                              // yaani delivery hone se pehle. Ab
                              // `onOrderCompletedEarnings` (earnings.js) order poora
                              // hone par deta hai.
                              SendNotification.sendFcmMessage(Constant.restaurantAccepted, orderModel.author!.fcmToken.toString(), {});
                              SendNotification.sendFcmMessage(Constant.newDeliveryOrder, orderModel.driver?.fcmToken ?? '', {});
                              await AudioPlayerService.playSound(false);
                              ShowToastDialog.closeLoader();
                            } else {
                              ShowToastDialog.showToast("Please select the delivery man");
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Dialog estimatedTimeDialog(HomeController controller, themeChange, OrderModel orderModel, BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.all(10),
      clipBehavior: Clip.antiAliasWithSaveLayer,
      backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
      child: SizedBox(
        width: 500,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: TranslatedText(
                "Estimate time to prepare",
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontFamily: AppThemeData.semiBold,
                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                  fontSize: 18,
                ),
              ),
            ),
            PreferredSize(
              preferredSize: const Size.fromHeight(4.0),
              child: Container(
                color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200,
                height: 3.0,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  const SizedBox(
                    height: 20,
                  ),
                  GuideAuto(guide: Guides.prepTime, child: GuideTarget(id: 'prep.field', child: TaiyarTimeChunav(controller: controller.estimatedTimeController.value))),
                  Row(
                    children: [
                      Expanded(
                        child: RoundedButtonFill(
                          title: "Cancel",
                          color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200,
                          textColor: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                          onPress: () async {
                            Get.back();
                          },
                        ),
                      ),
                      const SizedBox(
                        width: 10,
                      ),
                      Expanded(
                        child: GuideTarget(id: 'prep.ok', child: RoundedButtonFill(
                          title: "Shipped order",
                          color: AppThemeData.secondary300,
                          textColor: AppThemeData.grey50,
                          onPress: () async {
                            if (controller.estimatedTimeController.value.text.isNotEmpty) {
                              if (Constant.isSelfDeliveryFeature == true && controller.vendermodel.value.isSelfDelivery == true && orderModel.takeAway == false) {
                                ShowToastDialog.showLoader('Please wait...');
                                await controller.getAllDriverList();
                                ShowToastDialog.closeLoader();
                                orderModel.estimatedTimeToPrepare = controller.estimatedTimeController.value.text;
                                // Grahak ko ghatta hua time dikhane ke liye shuruaat ka
                                // waqt bhi chahiye (7 Sep 2026). Ye usi likhne mein jaata
                                // hai jisme status jaata hai — alag write nahi, warna order
                                // par lage saare Cloud Function dobara jaag jaate.
                                orderModel.estimatedTimeSetAt = Timestamp.now();
                                Get.back();
                                showDialog(
                                  // ignore: use_build_context_synchronously
                                  context: context,
                                  builder: (BuildContext context) {
                                    return showListOfDeliverymenDialog(controller, themeChange, orderModel);
                                  },
                                );
                              } else {
                                ShowToastDialog.showLoader('Please wait...');
                                orderModel.estimatedTimeToPrepare = controller.estimatedTimeController.value.text;
                                // Grahak ko ghatta hua time dikhane ke liye shuruaat ka
                                // waqt bhi chahiye (7 Sep 2026). Ye usi likhne mein jaata
                                // hai jisme status jaata hai — alag write nahi, warna order
                                // par lage saare Cloud Function dobara jaag jaate.
                                orderModel.estimatedTimeSetAt = Timestamp.now();
                                await AudioPlayerService.playSound(false);
                                // Sirf badle hue teen field (12 Dec C1) — poora order nahi
                                final bool hoGaya = await FireStoreUtils.updateOrderFields(orderModel.id, {
                                  'status': Constant.orderAccepted,
                                  'estimatedTimeToPrepare': orderModel.estimatedTimeToPrepare,
                                  'estimatedTimeSetAt': orderModel.estimatedTimeSetAt,
                                });
                                if (!hoGaya) {
                                  ShowToastDialog.closeLoader();
                                  ShowToastDialog.showToast("Could not accept the order. Check your internet and try again.");
                                  return;
                                }
                                orderModel.status = Constant.orderAccepted;
                                // Subscription ki ginti order sach mein accept hone ke BAAD ghatti hai
                                if ((Constant.isSubscriptionModelApplied == true || Constant.adminCommission?.isEnabled == true) && controller.vendermodel.value.subscriptionPlan != null) {
                                  if (controller.vendermodel.value.subscriptionTotalOrders != '-1' && controller.vendermodel.value.subscriptionTotalOrders != null) {
                                    controller.vendermodel.value.subscriptionTotalOrders = (int.parse(controller.vendermodel.value.subscriptionTotalOrders!) - 1).toString();
                                    await FireStoreUtils.updateVendor(controller.vendermodel.value);
                                  }
                                }
                                // ⚠️ Dukaan ki kamai yahan se HATA DI GAYI — aur ye
                                // sabse zaroori badlaav hai.
                                //
                                // Ye jagah "Order Accepted" hai. Yaani dukaan ko paisa
                                // order LETE HI mil jaata tha, khana banne aur delivery
                                // hone se bahut pehle. Aur agar wahi order baad mein
                                // cancel ho jaata, to paisa wapas lene ka koi rasta hi
                                // nahi tha (cancel par dukaan ka wallet jaan-boojh kar
                                // nahi chheda jaata) — dukaan ke paas cancel hue order
                                // ka paisa pada rah jaata tha.
                                //
                                // Ab `onOrderCompletedEarnings` (earnings.js) sirf
                                // "Order Completed" par paisa deta hai.
                                SendNotification.sendFcmMessage(Constant.restaurantAccepted, orderModel.author!.fcmToken.toString(), {});
                                ShowToastDialog.closeLoader();
                                await AudioPlayerService.playSound(false);
                                Get.back();
                              }
                            } else {
                              ShowToastDialog.showToast("Please enter estimated time");
                            }
                          },
                        )),
                      ),
                    ],
                  ),
                  const SizedBox(
                    height: 20,
                  ),
                ],
              ),
            )
          ],
        ),
      ),
    );
  }

  Dialog viewRemarkDialog(HomeController controller, themeChange, OrderModel orderModel) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.all(10),
      clipBehavior: Clip.antiAliasWithSaveLayer,
      backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
      child: SizedBox(
        width: 500,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                child: TranslatedText(
                  orderModel.notes.toString(),
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    fontFamily: AppThemeData.semiBold,
                    color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                    fontSize: 18,
                  ),
                ),
              ),
              RoundedButtonFill(
                title: "Cancel",
                color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200,
                textColor: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                onPress: () async {
                  Get.back();
                },
              ),
              const SizedBox(
                height: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}


/// Naye order ke khaane ka dhadakta laal bindu
class _Dhadkan extends StatefulWidget {
  final Color rang;

  const _Dhadkan({required this.rang});

  @override
  State<_Dhadkan> createState() => _DhadkanState();
}

class _DhadkanState extends State<_Dhadkan> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 16,
        height: 16,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Stack(alignment: Alignment.center, children: [
            Container(
              width: 6 + 10 * _c.value,
              height: 6 + 10 * _c.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: widget.rang.withValues(alpha: 0.45 * (1 - _c.value))),
            ),
            Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: widget.rang)),
          ]),
        ),
      );
}

/// Purane order — wahi purane tab (Completed / Rejected / Cancelled), alag screen.
/// Card wahi HomeScreen.completedAndRejectedWidget.
class OrderHistoryScreen extends StatelessWidget {
  final HomeScreen home;

  const OrderHistoryScreen({super.key, required this.home});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    final c = Get.find<HomeController>();
    Widget suchi(List<OrderModel> list, String khaali) => Obx(() => list.isEmpty
        ? Constant.showEmptyView(message: khaali)
        : ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
            itemCount: list.length,
            itemBuilder: (context, i) => home.completedAndRejectedWidget(themeChange, context, list[i], c),
          ));
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F5FA),
        appBar: AppBar(
          backgroundColor: AppThemeData.secondary300,
          foregroundColor: Colors.white,
          title: const Text('Order history', style: TextStyle(fontFamily: AppThemeData.bold)),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            dividerColor: Colors.transparent,
            labelStyle: const TextStyle(fontFamily: AppThemeData.bold),
            tabs: [Tab(text: 'Completed'.tr), Tab(text: 'Rejected'.tr), Tab(text: 'Cancelled'.tr)],
          ),
        ),
        body: TabBarView(children: [
          suchi(c.completedOrderList, "Completed Orders Not found"),
          suchi(c.rejectedOrderList, "Rejected Orders Not found"),
          suchi(c.cancelledOrderList, "Cancelled Orders Not found"),
        ]),
      ),
    );
  }
}


/// Order bol kar batana — chalu/band + "Awaaz test karein" (16 Oct 2026)
class _AwaazPatti extends StatefulWidget {
  const _AwaazPatti();

  @override
  State<_AwaazPatti> createState() => _AwaazPattiState();
}

class _AwaazPattiState extends State<_AwaazPatti> {
  bool chalu = OrderAwaaz.chaluHai;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          Icon(Icons.record_voice_over_rounded, color: AppThemeData.secondary300),
          const SizedBox(width: 10),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Speak new orders aloud', style: TextStyle(fontSize: 15, fontFamily: AppThemeData.bold, color: Color(0xFF14213A))),
              Text('Phone reads the items in Hindi', style: TextStyle(fontSize: 12.5, fontFamily: AppThemeData.medium, color: Color(0xFF5A6578))),
            ]),
          ),
          TextButton(
            onPressed: OrderAwaaz.namoona,
            child: Text('Test', style: TextStyle(fontFamily: AppThemeData.bold, color: AppThemeData.secondary300)),
          ),
          Switch(
            value: chalu,
            activeTrackColor: AppThemeData.secondary300,
            onChanged: (v) async {
              await OrderAwaaz.setChalu(v);
              setState(() => chalu = v);
            },
          ),
        ]),
      );
}

/// Order lete waqt khana banne ka time — 15/30/45/60 min ke button, 30 pehle se chuna hua.
/// Grahak ka app "HH:mm" padhta hai, isliye 60 min = "01:00".
class TaiyarTimeChunav extends StatefulWidget {
  const TaiyarTimeChunav({super.key, required this.controller});

  final TextEditingController controller;

  @override
  State<TaiyarTimeChunav> createState() => _TaiyarTimeChunavState();
}

class _TaiyarTimeChunavState extends State<TaiyarTimeChunav> {
  static const List<int> _minute = [15, 30, 45, 60];
  int _chuna = 30;

  @override
  void initState() {
    super.initState();
    widget.controller.text = _hhmm(_chuna);
  }

  String _hhmm(int min) => '${(min ~/ 60).toString().padLeft(2, '0')}:${(min % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final bool dark = Provider.of<DarkThemeProvider>(context).getThem();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        children: [
          for (final int min in _minute)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() {
                    _chuna = min;
                    widget.controller.text = _hhmm(min);
                  }),
                  child: Container(
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: _chuna == min ? AppThemeData.secondary300 : (dark ? AppThemeData.grey700 : AppThemeData.grey100),
                    ),
                    child: Text(
                      '$min min',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppThemeData.semiBold,
                        fontSize: 15,
                        color: _chuna == min ? AppThemeData.grey50 : (dark ? AppThemeData.grey100 : AppThemeData.grey800),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
