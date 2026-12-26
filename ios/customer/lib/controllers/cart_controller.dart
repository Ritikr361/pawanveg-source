import 'dart:convert';
import 'dart:developer';
import 'dart:io';
import 'dart:math' as maths;
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:customer/app/cart_screen/oder_placing_screens.dart';
import 'package:customer/app/wallet_screen/wallet_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/controllers/cashfree_service_controller.dart';
import 'package:customer/controllers/instamojo_service_controller.dart';
import 'package:customer/controllers/mtnmomo_controller.dart';
import 'package:customer/controllers/paymongo_controller.dart';
import 'package:customer/models/cart_product_model.dart';
import 'package:customer/models/cashbackModel.dart';
import 'package:customer/models/coupon_model.dart';
import 'package:customer/models/free_delivery_model.dart';
import 'package:customer/models/order_model.dart';
import 'package:customer/models/payment_model/cashfree_model.dart';
import 'package:customer/models/payment_model/cod_setting_model.dart';
import 'package:customer/models/payment_model/flutter_wave_model.dart';
import 'package:customer/models/payment_model/foloosi_model.dart';
import 'package:customer/models/payment_model/instamojo_model.dart';
import 'package:customer/models/payment_model/mercado_pago_model.dart';
import 'package:customer/models/payment_model/midtrans_model.dart';
import 'package:customer/models/payment_model/mtnmomo_model.dart';
import 'package:customer/models/payment_model/orange_money.dart';
import 'package:customer/models/payment_model/pay_fast_model.dart';
import 'package:customer/models/payment_model/pay_stack_model.dart';
import 'package:customer/models/payment_model/paymongo_model.dart';
import 'package:customer/models/payment_model/paypal_model.dart';
import 'package:customer/models/payment_model/paytm_model.dart';
import 'package:customer/models/payment_model/phonepe_model.dart';
import 'package:customer/models/payment_model/razorpay_model.dart';
import 'package:customer/models/payment_model/stripe_model.dart';
import 'package:customer/models/payment_model/wallet_setting_model.dart';
import 'package:customer/models/payment_model/xendit.dart';
import 'package:customer/models/product_model.dart';
import 'package:customer/models/user_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/models/wallet_transaction_model.dart';
import 'package:customer/payment/MercadoPagoScreen.dart';
import 'package:customer/payment/PayFastScreen.dart';
import 'package:customer/payment/getPaytmTxtToken.dart';
import 'package:customer/payment/midtrans_screen.dart';
import 'package:customer/payment/mtn_momo_payment_screen.dart';
import 'package:customer/payment/orangePayScreen.dart';
import 'package:customer/payment/paystack/pay_stack_screen.dart';
import 'package:customer/payment/paystack/pay_stack_url_model.dart';
import 'package:customer/payment/paystack/paystack_url_genrater.dart';
import 'package:customer/payment/weburlservicescreen.dart';
import 'package:customer/payment/xenditModel.dart';
import 'package:customer/payment/xenditScreen.dart';
import 'package:customer/services/cart_provider.dart';
import 'package:customer/services/database_helper.dart';
import 'package:customer/services/meta_events.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/preferences.dart';
import 'package:flutter/material.dart';

import 'package:flutter_paypal/flutter_paypal.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:customer/utils/wallet_service.dart';

class CartController extends GetxController {
  RxBool isCashbackApply = false.obs;
  Rx<CashbackModel> bestCashback = CashbackModel().obs;

  final CartProvider cartProvider = CartProvider();
  Rx<TextEditingController> reMarkController = TextEditingController().obs;
  Rx<TextEditingController> couponCodeController = TextEditingController().obs;
  Rx<TextEditingController> tipsController = TextEditingController().obs;

  Rx<ShippingAddress> selectedAddress = ShippingAddress().obs;
  Rx<VendorModel> vendorModel = VendorModel().obs;
  Rx<FreeDeliveryByAdminModel> freeDeliveryByAdminModel = FreeDeliveryByAdminModel().obs;
  RxBool isEnableFreeDeliveryByAdmin = false.obs;
  Rx<DeliveryCharge> deliveryChargeModel = DeliveryCharge().obs;
  Rx<UserModel> userModel = UserModel().obs;
  RxList<CouponModel> couponList = <CouponModel>[].obs;
  RxList<CouponModel> allCouponList = <CouponModel>[].obs;
  RxString selectedFoodType = "Delivery".obs;

  RxString selectedPaymentMethod = ''.obs;
  RxBool isOrderPlaced = false.obs;

  RxString deliveryType = "instant".obs;
  Rx<DateTime> scheduleDateTime = DateTime.now().obs;
  RxDouble totalDistance = 0.0.obs;
  RxDouble deliveryCharges = 0.0.obs;
  RxDouble subTotal = 0.0.obs;
  RxDouble packagingCharge = 0.0.obs;
  RxDouble platformFee = 0.0.obs;
  RxDouble couponAmount = 0.0.obs;

  RxDouble specialDiscountAmount = 0.0.obs;
  RxDouble specialDiscount = 0.0.obs;
  RxString specialType = "".obs;

  RxDouble deliveryTips = 0.0.obs;

  RxDouble productTaxAmount = 0.0.obs;
  RxDouble orderTaxAmount = 0.0.obs;
  RxDouble driverDeliveryTaxAmount = 0.0.obs;
  RxDouble packagingTaxAmount = 0.0.obs;
  RxDouble platformTaxAmount = 0.0.obs;
  RxDouble totalTaxAmount = 0.0.obs;

  RxDouble totalAmount = 0.0.obs;
  Rx<CouponModel> selectedCouponModel = CouponModel().obs;

  /// Ghar no. / landmark — pata ab sirf GPS se aata hai (13 Oct 2026), isliye
  /// driver ko ghar dhoondhne ke liye grahak yahan likhta hai. Phone par yaad
  /// rehta hai, agle order par dobara likhna na pade.
  static const String _landmarkKey = 'gharKaLandmark';
  final TextEditingController landmarkController = TextEditingController(text: Preferences.getString(_landmarkKey));

  void landmarkBadla(String text) {
    selectedAddress.value.landmark = text.trim();
    Preferences.setString(_landmarkKey, text.trim());
  }

  @override
  void onInit() {
    // TODO: implement onInit
    selectedAddress.value = Constant.selectedLocation;
    selectedAddress.value.landmark = landmarkController.text.trim();
    getPaymentSettings();
    getCartData();
    super.onInit();
  }

  // ==========================================================================
  //  🔴 1 Sep 2026 — ORDER GALAT DUKAAN PAR CHALA JAATA THA
  //
  //  Sachin: "kabhi Momo Street ka order kisi aur store se aata hai."
  //
  //  30 Aug ko live data mein do aise order mile: order
  //  "Venkatesh south indian food" par gaya, par uske CHAARON item Momo
  //  Street ke the (Salted Fries, Masala Sandwich, Sweet corn salted,
  //  Veg Pizza).
  //
  //  Wajah — do async jawab ki daud. `_cartLagao()` `cartItem` to TURANT
  //  badal deta hai, par dukaan `await getVendorById(...)` se BAAD mein
  //  aati hai. Ek hi global cart mein CHAAR alag `CartProvider` khabar
  //  bhejte hain (home, restaurant, cart, order), isliye do `_cartLagao`
  //  aaram se ek saath chal jaate hain:
  //
  //     cart = Venkatesh   -> getVendorById(Venkatesh) shuru  ......... dheema
  //     cart = Momo Street -> getVendorById(Momo)      shuru  ... tez, pehle aaya
  //     ... phir Venkatesh ka jawab aaya aur vendorModel UPAR CHADH GAYA
  //
  //  Ant mein cart Momo Street ki, par `vendorModel` Venkatesh ka. Aur
  //  order banate waqt `orderModel.vendorID = vendorModel.value.id` — bas
  //  wahi galat dukaan par chala gaya.
  //
  //  Do pehre lagaye hain:
  //    1. yahan — jawab aane par dobara dekho ki cart ab bhi USI dukaan ki
  //       hai jiske liye poocha tha; nahi to jawab phenk do
  //    2. `placeOrder()` mein — bhejne se theek pehle aakhri milaan
  //  ==========================================================================

  // Kis dukaan ke liye abhi poocha gaya hai. Har nayi maang ise badal deti
  // hai, isliye purani (dheemi) maang ka jawab aakar chip nahi sakta.
  String _kiskiDukaanPoochiHai = '';

  // Cart ki list lagane ki EK hi jagah — chahe wo stream se aayi ho ya seedha
  // database se padhi gayi ho.
  Future<void> _cartLagao(List<CartProductModel> saaman) async {
    cartItem.clear();
    cartItem.addAll(saaman);

    if (cartItem.isNotEmpty) {
      final String maangiGayiId = cartItem.first.vendorID.toString();
      _kiskiDukaanPoochiHai = maangiGayiId;

      final value = await FireStoreUtils.getVendorById(maangiGayiId);

      // Jawab aane tak cart badal chuki ho to ye jawab BAASI hai — lagaya to
      // dukaan aur saamaan alag-alag ho jayenge. Chup-chaap chhod do.
      if (_kiskiDukaanPoochiHai != maangiGayiId) return;
      if (cartItem.isEmpty || cartItem.first.vendorID.toString() != maangiGayiId) return;

      if (value != null) {
        vendorModel.value = value;
      }
    } else {
      _kiskiDukaanPoochiHai = '';
    }
    calculatePrice();
  }

  Future<void> getCartData() async {
    cartProvider.cartStream.listen(
      (event) async {
        await _cartLagao(event);
      },
    );

    // 🔴 CART KHAALI DIKHNE WALI SHIKAYAT KA HAL (25 Aug 2026)
    //
    // Cart ki screen `cartItem` naam ki EK global list par chalti hai, aur us
    // list ko CHAAR alag-alag `CartProvider` bharte hain (home, restaurant,
    // cart aur order wala controller — har ek apna banata hai). Har provider ka
    // apna broadcast stream hai, aur broadcast stream apna event YAAD NAHI
    // RAKHTA — jo us pal sun nahi raha tha, uske liye wo khabar hamesha ke liye
    // chali gayi. Isi wajah se kabhi-kabhi dukaan ke page par "2 items" dikhta
    // tha par cart kholte hi "Item Not available" aa jaata tha.
    //
    // Isliye ab cart ki screen khulte hi saaman SEEDHA database se bhi utha
    // lete hain. Jo `cart.db` mein sach mein save hai, wahi dikhega — kisi
    // stream ke bharose nahi.
    await _cartLagao(await DatabaseHelper.instance.fetchCartProducts());

    selectedFoodType.value = Preferences.getString(Preferences.foodDeliveryType, defaultValue: "Delivery");

    await FireStoreUtils.getUserProfile(FireStoreUtils.getCurrentUid()).then(
      (value) {
        if (value != null) {
          userModel.value = value;
        }
      },
    );

    await FireStoreUtils.getFreeDeliveryByAdminData().then(
      (value) {
        if (value != null) {
          freeDeliveryByAdminModel.value = value;
        }
      },
    );

    await FireStoreUtils.getDeliveryCharge().then(
      (value) {
        if (value != null) {
          deliveryChargeModel.value = value;
          calculatePrice();
        }
      },
    );

    await FireStoreUtils.getAllVendorPublicCoupons(vendorModel.value.id.toString()).then(
      (value) {
        couponList.value = value;
      },
    );

    await FireStoreUtils.getAllVendorCoupons(vendorModel.value.id.toString()).then(
      (value) {
        allCouponList.value = value;
      },
    );
  }

  Future<void> calculatePrice() async {
    // Reset values
    deliveryCharges.value = 0.0;
    subTotal.value = 0.0;
    couponAmount.value = 0.0;
    specialDiscountAmount.value = 0.0;

    productTaxAmount.value = 0.0;
    orderTaxAmount.value = 0.0;
    driverDeliveryTaxAmount.value = 0.0;
    packagingTaxAmount.value = 0.0;
    platformTaxAmount.value = 0.0;
    totalTaxAmount.value = 0.0;

    totalAmount.value = 0.0;
    packagingCharge.value = 0.0;
    platformFee.value = 0.0;

    // ==========================================================================
    //  DELIVERY CHARGE — 🔴 2 Sep 2026: "Bill Details mein sab 0" wala bug
    // --------------------------------------------------------------------------
    //  SHIKAYAT (Sachin, 2 Sep 2026, phone par):
    //  "cart mein item add kiye lekin bill details mein sab 0 bata raha hai"
    //
    //  Cart mein teen item the (₹100 + ₹1 + ₹1) aur screen par dikh bhi rahe
    //  the, par Item totals se lekar To Pay tak sab ₹0.00.
    //
    //  JAD: ye hissa subtotal se **pehle** chalta hai, aur ismein CHAAR-PAANCH
    //  jagah `!` (null check) lage hue the:
    //
    //      selectedAddress.value.location!            <- pata bina location ke
    //      deliveryChargeModel.value.minimum...!      <- setting abhi aayi hi nahi
    //      charge.deliveryChargesPerKm!               <- dukaan ka apna charge adhoora
    //
    //  Inme se ek bhi null ho to yahin exception aata hai aur `calculatePrice()`
    //  **wahin mar jaata hai** — subtotal, tax, total, kuch bhi nahi banta. Aur
    //  chhota ho ya bada, upar wale sab field abhi-abhi 0 par reset ho chuke
    //  hote hain. Isliye grahak ko poora bill 0 dikhta hai — bina kisi error ke.
    //
    //  ⚠️ Aur `calculatePrice()` ko bina `await` ke bulaya jaata hai, isliye ye
    //     exception kahin dikhta bhi nahi — na screen par, na logcat mein.
    //
    //  AB: delivery ka poora hisaab apne try/catch mein hai aur har `!` hata kar
    //  `?? 0` kar diya gaya hai. Delivery charge na nikle to wo 0 rahega —
    //  par **baaki bill banta rahega**. Ek cheez ka fail hona poore bill ko
    //  girata nahi.
    //
    //  Delivery charge 0 aana bhi galat hi hai, isliye wajah `debugPrint` se
    //  logcat mein saaf jaati hai (`adb logcat -s flutter:V`). `log()` release
    //  build mein logcat tak pahunchta hi nahi — isliye `debugPrint`.
    // ==========================================================================
    if (cartItem.isNotEmpty && selectedFoodType.value == "Delivery") {
      try {
        final ghar = selectedAddress.value.location;
        if (ghar?.latitude == null || ghar?.longitude == null) {
          debugPrint('[cart] pate par location hi nahi hai — delivery charge 0 maan rahe hain');
        } else if (vendorModel.value.latitude == null || vendorModel.value.longitude == null) {
          debugPrint('[cart] dukaan "${vendorModel.value.title}" ka lat/long nahi hai — delivery charge 0');
        } else {
          totalDistance.value = double.tryParse(Constant.getDistance(
                lat1: ghar!.latitude.toString(),
                lng1: ghar.longitude.toString(),
                lat2: vendorModel.value.latitude.toString(),
                lng2: vendorModel.value.longitude.toString(),
              )) ??
              0.0;

          if (vendorModel.value.isSelfDelivery == true && Constant.isSelfDeliveryFeature == true) {
            deliveryCharges.value = 0.0;
          } else {
            // Setting kehti hai dukaan apna charge rakh sakti hai to uska,
            // warna admin wala. Dono adhoore ho to 0 — par bill nahi rukta.
            final charge = deliveryChargeModel.value.vendorCanModify == true
                ? (vendorModel.value.deliveryCharge ?? deliveryChargeModel.value)
                : deliveryChargeModel.value;

            final kitneKmTak = (charge.minimumDeliveryChargesWithinKm ?? 0).toDouble();
            final pratiKm = (charge.deliveryChargesPerKm ?? 0).toDouble();
            final kamSeKam = (charge.minimumDeliveryCharges ?? 0).toDouble();

            deliveryCharges.value = totalDistance.value > kitneKmTak ? totalDistance.value * pratiKm : kamSeKam;
          }
        }
      } catch (e) {
        // Yahan aana matlab upar koi nayi cheez null hai. Bill phir bhi banega.
        deliveryCharges.value = 0.0;
        debugPrint('[cart] delivery charge nahi nikla ($e) — 0 maan kar bill aage bana rahe hain');
      }
    }

    /// ---------------- PACKAGING & PLATFORM ----------------
    packagingCharge.value = Constant.packagingChargeEnable == true && vendorModel.value.packagingCharge != null ? double.parse(vendorModel.value.packagingCharge.toString()) : 0.0;

    platformFee.value = Constant.calculatePlatFormMeModel(platFromFeeModel: Constant.platformFeeModel);

    /// ---------------- SUBTOTAL ----------------
    for (var element in cartItem) {
      final price = double.parse((element.discountPrice != null && double.parse(element.discountPrice.toString()) > 0) ? element.discountPrice.toString() : element.price.toString());

      final qty = double.parse(element.quantity.toString());
      final extras = double.parse(element.extrasPrice.toString());

      subTotal.value += (price * qty) + (extras * qty);
    }

    /// ---------------- FREE DELIVERY (₹X se upar) ----------------
    // 12 Dec 2026 (jaanch B3): `isEnableFreeDeliveryByAdmin` kabhi set hi nahi
    // hota tha (purana code comment pada tha), isliye ye offer kabhi laga hi
    // nahi — aur banner "₹-50 aur" jaisa ulta number dikhata tha.
    //
    // Shart: setting chalu + `freeDeliveryOver` > 0 + subtotal us se zyada ya
    // barabar. `freeDeliveryDistance` > 0 ho to wo DOORI KI HADD hai (usse door
    // ho to free nahi). Purana CodeCanyon code "doori ke andar = hamesha free"
    // (OR) maanta tha — wo har paas wale order ko muft kar deta, isliye nahi.
    //
    // Free lagne par delivery charge aur tip DONO 0 — `constant.dart` ka
    // `totalAmountData` aur server ka `grahakKaTotalNikalo()` yahi maante hain
    // (tip ka dabba bhi screen par free delivery par chhup jaata hai).
    isEnableFreeDeliveryByAdmin.value = _freeDeliveryLagti();
    if (isEnableFreeDeliveryByAdmin.value) {
      deliveryCharges.value = 0.0;
      deliveryTips.value = 0.0;
    }

    /// ---------------- COUPON ----------------
    if (selectedCouponModel.value.id != null) {
      couponAmount.value = Constant.calculateDiscount(
        amount: subTotal.value.toString(),
        offerModel: selectedCouponModel.value,
      );
    }

    /// ---------------- SPECIAL DISCOUNT ----------------
    if (vendorModel.value.specialDiscountEnable == true && Constant.specialDiscountOffer == true) {
      final now = DateTime.now();
      final day = DateFormat('EEEE', 'en_US').format(now);
      final date = DateFormat('dd-MM-yyyy').format(now);

      // `!` hata diya (2 Sep 2026) — `specialDiscountEnable` true ho par list
      // null ho to poora `calculatePrice()` yahin mar jaata tha aur bill 0 dikhta.
      for (var element in vendorModel.value.specialDiscount ?? []) {
        if (day == element.day.toString()) {
          for (var slot in element.timeslot ?? []) {
            if (slot.discountType == "delivery") {
              final start = DateFormat("dd-MM-yyyy HH:mm").parse("$date ${slot.from}");
              final end = DateFormat("dd-MM-yyyy HH:mm").parse("$date ${slot.to}");

              if (isCurrentDateInRange(start, end)) {
                specialDiscount.value = double.parse(slot.discount.toString());
                specialType.value = slot.type.toString();

                specialDiscountAmount.value = slot.type == "percentage" ? (subTotal.value * specialDiscount.value / 100) : specialDiscount.value;
              }
            }
          }
        }
      }
    }

    /// ---------------- DISCOUNT RATIO ----------------
    // AAKHRI PEHREDAAR (20 Aug 2026): chhoot kabhi khaane ki rakam se zyada na ho.
    //
    // Coupon aur "special discount" ALAG-ALAG lagte hain aur dono ek saath bhi
    // lag sakte hain. Dono ki apni-apni jaanch hai, par MILAKAR wo subTotal se
    // upar ja sakte the — tab `subTotal - totalDiscount` MINUS ho jaata aur kul
    // rakam bhi minus ho sakti thi. COD par iska matlab hota: driver grahak ko
    // paisa de kar aaye.
    //
    // Ye laakh koshish ke baad bhi aisa na ho, iski last line of defence hai.
    double totalDiscount = couponAmount.value + specialDiscountAmount.value;
    if (totalDiscount > subTotal.value) {
      totalDiscount = subTotal.value;
      // Dikhane wale number bhi sach bolein, warna bill mein hisaab nahi milega.
      if (couponAmount.value > subTotal.value) {
        couponAmount.value = subTotal.value;
        specialDiscountAmount.value = 0.0;
      } else {
        specialDiscountAmount.value = subTotal.value - couponAmount.value;
      }
    }
    double discountRatio = 0.0;

    if (subTotal.value > 0 && totalDiscount > 0) {
      discountRatio = totalDiscount / subTotal.value;
    }

    /// ---------------- PRODUCT TAX (AFTER DISCOUNT) ----------------
    if (Constant.taxScope == "product") {
      for (var element in cartItem) {
        final price = double.parse((element.discountPrice != null && double.parse(element.discountPrice.toString()) > 0) ? element.discountPrice.toString() : element.price.toString());

        final qty = double.parse(element.quantity.toString());
        final extras = double.parse(element.extrasPrice.toString());

        final itemAmount = (price * qty) + (extras * qty);
        final discountedItemAmount = itemAmount - (itemAmount * discountRatio);

        // `!` hata diya (2 Sep 2026) — jis item par taxSetting hai hi nahi, wo
        // yahan poora hisaab tod deta tha aur "To Pay" 0 reh jaata.
        for (var taxElement in element.taxSetting ?? []) {
          if (taxElement.type == "fix") {
            productTaxAmount.value += Constant.calculateTax(
                  amount: discountedItemAmount.toString(),
                  taxModel: taxElement,
                ) *
                qty;
          } else {
            productTaxAmount.value += Constant.calculateTax(
              amount: discountedItemAmount.toString(),
              taxModel: taxElement,
            );
          }
        }
      }
    }

    /// ---------------- ORDER TAX ----------------
    if (Constant.taxScope == "order") {
      for (var taxElement in Constant.orderProductTaxList ?? []) {
        orderTaxAmount.value += Constant.calculateTax(
          amount: (subTotal.value - totalDiscount).toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- DELIVERY TAX ----------------
    if (selectedFoodType.value != 'TakeAway' && vendorModel.value.isSelfDelivery != true) {
      for (var taxElement in Constant.driverDeliveryTaxList ?? []) {
        driverDeliveryTaxAmount.value += Constant.calculateTax(
          amount: deliveryCharges.value.toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- PACKAGING TAX ----------------
    if (Constant.packagingChargeEnable == true && packagingCharge.value > 0) {
      for (var taxElement in Constant.packagingTaxList ?? []) {
        packagingTaxAmount.value += Constant.calculateTax(
          amount: packagingCharge.value.toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- PLATFORM TAX ----------------
    if (Constant.platformFeeModel?.enable == true && platformFee.value > 0) {
      for (var taxElement in Constant.platformTaxList ?? []) {
        platformTaxAmount.value += Constant.calculateTax(
          amount: platformFee.value.toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- TOTAL ----------------
    totalTaxAmount.value = productTaxAmount.value + orderTaxAmount.value + driverDeliveryTaxAmount.value + packagingTaxAmount.value + platformTaxAmount.value;

    totalAmount.value =
        (subTotal.value - totalDiscount) + totalTaxAmount.value + (isEnableFreeDeliveryByAdmin.value ? 0 : deliveryCharges.value) + deliveryTips.value + packagingCharge.value + platformFee.value;

    getCashback();
  }

  // Future<void> calculatePrice() async {
  //   deliveryCharges.value = 0.0;
  //   subTotal.value = 0.0;
  //   couponAmount.value = 0.0;
  //   specialDiscountAmount.value = 0.0;

  //   productTaxAmount.value = 0.0;
  //   orderTaxAmount.value = 0.0;
  //   driverDeliveryTaxAmount.value = 0.0;
  //   packagingTaxAmount.value = 0.0;
  //   totalTaxAmount.value = 0.0;
  //   platformTaxAmount.value = 0.0;

  //   totalAmount.value = 0.0;
  //   packagingCharge.value = 0.0;
  //   platformFee.value = 0.0;

  //   if (cartItem.isNotEmpty) {
  //     if (selectedFoodType.value == "Delivery") {
  //       totalDistance.value = double.parse(Constant.getDistance(
  //           lat1: selectedAddress.value.location!.latitude.toString(),
  //           lng1: selectedAddress.value.location!.longitude.toString(),
  //           lat2: vendorModel.value.latitude.toString(),
  //           lng2: vendorModel.value.longitude.toString()));
  //       if (vendorModel.value.isSelfDelivery == true && Constant.isSelfDeliveryFeature == true) {
  //         deliveryCharges.value = 0.0;
  //       } else if (deliveryChargeModel.value.vendorCanModify == false) {
  //         if (totalDistance.value > deliveryChargeModel.value.minimumDeliveryChargesWithinKm!) {
  //           deliveryCharges.value = totalDistance.value * deliveryChargeModel.value.deliveryChargesPerKm!;
  //         } else {
  //           deliveryCharges.value = (deliveryChargeModel.value.minimumDeliveryCharges)!.toDouble();
  //         }
  //       } else {
  //         if (vendorModel.value.deliveryCharge != null) {
  //           if (totalDistance.value > vendorModel.value.deliveryCharge!.minimumDeliveryChargesWithinKm!) {
  //             deliveryCharges.value = (totalDistance.value * vendorModel.value.deliveryCharge!.deliveryChargesPerKm!).toDouble();
  //           } else {
  //             deliveryCharges.value = vendorModel.value.deliveryCharge!.minimumDeliveryCharges!.toDouble();
  //           }
  //         } else {
  //           if (totalDistance.value > deliveryChargeModel.value.minimumDeliveryChargesWithinKm!) {
  //             deliveryCharges.value = (totalDistance.value * deliveryChargeModel.value.deliveryChargesPerKm!).toDouble();
  //           } else {
  //             deliveryCharges.value = deliveryChargeModel.value.minimumDeliveryCharges!.toDouble();
  //           }
  //         }
  //       }
  //     } else {
  //       deliveryCharges.value = 0.0;
  //     }
  //   }

  //   packagingCharge.value = vendorModel.value.packagingCharge != null ? double.parse(vendorModel.value.packagingCharge.toString()) : 0.0;

  //   platformFee.value = Constant.calculatePlatFormMeModel(platFromFeeModel: Constant.platformFeeModel);

  //   for (var element in cartItem) {
  //     if (double.parse(element.discountPrice.toString()) <= 0) {
  //       subTotal.value = subTotal.value +
  //           double.parse(element.price.toString()) * double.parse(element.quantity.toString()) +
  //           (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));

  //       if (Constant.taxScope == "product") {
  //         for (var taxElement in element.taxSetting!) {
  //           if (taxElement.type == "fix") {
  //             productTaxAmount.value = productTaxAmount.value +
  //                 Constant.calculateTax(
  //                         amount: (double.parse(element.price.toString()) * double.parse(element.quantity.toString()) +
  //                                 (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString())))
  //                             .toString(),
  //                         taxModel: taxElement) *
  //                     double.parse(element.quantity.toString());
  //           } else {
  //             productTaxAmount.value = productTaxAmount.value +
  //                 Constant.calculateTax(
  //                     amount: (double.parse(element.price.toString()) * double.parse(element.quantity.toString()) +
  //                             (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString())))
  //                         .toString(),
  //                     taxModel: taxElement);
  //           }
  //         }
  //       }
  //     } else {
  //       subTotal.value = subTotal.value +
  //           double.parse(element.discountPrice.toString()) * double.parse(element.quantity.toString()) +
  //           (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
  //       if (Constant.taxScope == "product") {
  //         // ignore: unused_local_variable

  //         for (var taxElement in element.taxSetting!) {
  //           if (taxElement.type == "fix") {
  //             productTaxAmount.value = productTaxAmount.value +
  //                 Constant.calculateTax(
  //                         amount: (double.parse(element.price.toString()) * double.parse(element.quantity.toString()) +
  //                                 (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString())))
  //                             .toString(),
  //                         taxModel: taxElement) *
  //                     double.parse(element.quantity.toString());
  //           } else {
  //             productTaxAmount.value = productTaxAmount.value +
  //                 Constant.calculateTax(
  //                     amount: (double.parse(element.price.toString()) * double.parse(element.quantity.toString()) +
  //                             (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString())))
  //                         .toString(),
  //                     taxModel: taxElement);
  //           }
  //         }
  //       }
  //     }
  //   }

  //   if (freeDeliveryByAdminModel.value.isEnableFreeDelivery == true && (deliveryCharges.value != 0.0)) {
  //     if (totalDistance.value <= double.parse("${freeDeliveryByAdminModel.value.freeDeliveryDistance ?? 0.0}")) {
  //       isEnableFreeDeliveryByAdmin.value = true;
  //     } else if (subTotal.value > double.parse("${freeDeliveryByAdminModel.value.freeDeliveryOver ?? 0.0}")) {
  //       isEnableFreeDeliveryByAdmin.value = true;
  //     }
  //   }

  //   if (selectedCouponModel.value.id != null) {
  //     couponAmount.value = Constant.calculateDiscount(amount: subTotal.value.toString(), offerModel: selectedCouponModel.value);
  //   }

  //   if (vendorModel.value.specialDiscountEnable == true && Constant.specialDiscountOffer == true) {
  //     final now = DateTime.now();
  //     var day = DateFormat('EEEE', 'en_US').format(now);
  //     var date = DateFormat('dd-MM-yyyy').format(now);
  //     for (var element in vendorModel.value.specialDiscount!) {
  //       if (day == element.day.toString()) {
  //         if (element.timeslot!.isNotEmpty) {
  //           for (var element in element.timeslot!) {
  //             if (element.discountType == "delivery") {
  //               var start = DateFormat("dd-MM-yyyy HH:mm").parse("$date ${element.from}");
  //               var end = DateFormat("dd-MM-yyyy HH:mm").parse("$date ${element.to}");
  //               if (isCurrentDateInRange(start, end)) {
  //                 specialDiscount.value = double.parse(element.discount.toString());
  //                 specialType.value = element.type.toString();
  //                 if (element.type == "percentage") {
  //                   specialDiscountAmount.value = subTotal * specialDiscount.value / 100;
  //                 } else {
  //                   specialDiscountAmount.value = specialDiscount.value;
  //                 }
  //               }
  //             }
  //           }
  //         }
  //       }
  //     }
  //   } else {
  //     specialDiscount.value = double.parse("0");
  //     specialType.value = "amount";
  //   }

  //   if (Constant.taxScope == "order") {
  //     for (var taxElement in Constant.orderProductTaxList ?? []) {
  //       orderTaxAmount.value = orderTaxAmount.value + Constant.calculateTax(amount: (subTotal.value - couponAmount.value - specialDiscountAmount.value).toString(), taxModel: taxElement);
  //     }
  //   }

  //   if (selectedFoodType.value != 'TakeAway' && vendorModel.value.isSelfDelivery != true) {
  //     for (var taxElement in Constant.driverDeliveryTaxList ?? []) {
  //       driverDeliveryTaxAmount.value = driverDeliveryTaxAmount.value + Constant.calculateTax(amount: (deliveryCharges.value).toString(), taxModel: taxElement);
  //     }
  //   } else {
  //     driverDeliveryTaxAmount.value = 0.0;
  //   }

  //   if (Constant.packagingChargeEnable == true) {
  //     if (packagingCharge.value != 0.0) {
  //       for (var taxElement in Constant.packagingTaxList ?? []) {
  //         packagingTaxAmount.value = packagingTaxAmount.value + Constant.calculateTax(amount: (packagingCharge.value).toString(), taxModel: taxElement);
  //       }
  //     }
  //   } else {
  //     packagingTaxAmount.value = 0.0;
  //   }
  //   if (Constant.platformFeeModel?.enable == true) {
  //     if (platformFee.value != 0.0) {
  //       for (var taxElement in Constant.platformTaxList ?? []) {
  //         platformTaxAmount.value = platformTaxAmount.value + Constant.calculateTax(amount: (platformFee.value).toString(), taxModel: taxElement);
  //       }
  //     }
  //   } else {
  //     platformTaxAmount.value = 0.0;
  //   }

  //   print("::productTaxAmount.value ${productTaxAmount.value}");
  //   print("::orderTaxAmount.value ${orderTaxAmount.value}");
  //   print("::driverDeliveryTaxAmount.value ${driverDeliveryTaxAmount.value}");
  //   print("::packagingTaxAmount.value ${packagingTaxAmount.value}");
  //   log("::packagingTaxAmount.value ${productTaxAmount.value} + ${orderTaxAmount.value} + ${driverDeliveryTaxAmount.value} + ${packagingTaxAmount.value} + ${platformTaxAmount.value}");
  //   totalTaxAmount.value = productTaxAmount.value + orderTaxAmount.value + driverDeliveryTaxAmount.value + packagingTaxAmount.value + platformTaxAmount.value;

  //   print("::totalTaxAmounttotalTaxAmount.value ${totalTaxAmount.value}");
  //   if (isEnableFreeDeliveryByAdmin.value == false) {
  //     totalAmount.value =
  //         (subTotal.value - couponAmount.value - specialDiscountAmount.value) + totalTaxAmount.value + deliveryCharges.value + deliveryTips.value + packagingCharge.value + platformFee.value;
  //   } else {
  //     totalAmount.value = (subTotal.value - couponAmount.value - specialDiscountAmount.value) + totalTaxAmount.value + packagingCharge.value + platformFee.value;
  //   }
  //   getCashback();
  // }

  /// Free delivery ki setting is cart par lag sakti hai? (doori + delivery
  /// type) — rakam ki shart chhod kar. Banner aur asli faisla dono isi par.
  bool _freeDeliveryKiSharteinPoori() {
    final f = freeDeliveryByAdminModel.value;
    if (f.isEnableFreeDelivery != true) return false;
    if (cartItem.isEmpty || selectedFoodType.value != "Delivery") return false;
    // Delivery ka charge hi nahi (self-delivery / 0) to chhodne ko kuch nahi
    if (deliveryCharges.value <= 0) return false;
    final double over = (f.freeDeliveryOver ?? 0).toDouble();
    if (over <= 0) return false;
    final double hadd = (f.freeDeliveryDistance ?? 0).toDouble();
    if (hadd > 0 && totalDistance.value > hadd) return false;
    return true;
  }

  bool _freeDeliveryLagti() {
    if (!_freeDeliveryKiSharteinPoori()) return false;
    final double over = (freeDeliveryByAdminModel.value.freeDeliveryOver ?? 0).toDouble();
    return subTotal.value >= over;
  }

  /// "₹X aur ka lo, free delivery" — kitna aur. 0 matlab banner mat dikhao
  /// (pehle hi free hai, ya is order par free ho hi nahi sakti). Kabhi minus nahi.
  double get freeDeliveryKeLiyeAur {
    if (isEnableFreeDeliveryByAdmin.value) return 0;
    if (!_freeDeliveryKiSharteinPoori()) return 0;
    final double baaki = (freeDeliveryByAdminModel.value.freeDeliveryOver ?? 0).toDouble() - subTotal.value;
    return baaki > 0 ? baaki : 0;
  }

  bool get freeDeliveryBannerDikhe => freeDeliveryKeLiyeAur > 0;

  Future<void> getCashback() async {
    if (Constant.isCashbackActive == true) {
      final paymentMethod = selectedPaymentMethod.value;
      final orderTotal = subTotal.value;
      final now = DateTime.now();

      List<CashbackModel> eligibleCashbacks = [];
      double maxCashbackValue = 0.0;

      final cashbackModelList = await FireStoreUtils.getAllCashbak();

      for (final cashback in cashbackModelList) {
        final startDate = cashback.startDate;
        final endDate = cashback.endDate;

        if (startDate == null || endDate == null) continue;

        final withinDateRange = startDate.toDate().isBefore(now) && endDate.toDate().isAfter(now);
        final meetsMinAmount = orderTotal >= (cashback.minimumPurchaseAmount ?? 0);
        final allPayment = cashback.allPayment ?? false;
        final paymentMatch = allPayment || (cashback.paymentMethods ?? []).contains(paymentMethod);
        final allCustomer = cashback.allCustomer ?? false;
        final customerMatch = allCustomer || (cashback.customerIds ?? []).contains(FireStoreUtils.getCurrentUid());

        // 12 Dec 2026 (B7): app ab `cashback_redeem` mein nahi likhta — ginti
        // server ke diye cashback (wallet) + purani entries se. Asli hadd
        // server (`walletCredits.js`) lagata hai; ye sirf dikhane ke liye.
        final int kitniBaarMila = await FireStoreUtils.cashbackKitniBaarMila(cashback.id ?? '');
        final underLimit = kitniBaarMila < (cashback.redeemLimit ?? 0);

        if (withinDateRange && meetsMinAmount && paymentMatch && customerMatch && underLimit) {
          eligibleCashbacks.add(cashback);
        }
      }
      bestCashback.value = CashbackModel();
      for (final cashback in eligibleCashbacks) {
        double cashbackValue = 0.0;

        if (cashback.cashbackType == 'Percent') {
          final percentage = cashback.cashbackAmount ?? 0.0;
          cashbackValue = (percentage / 100.0) * orderTotal;
        } else if (cashback.cashbackType == 'Fixed') {
          cashbackValue = cashback.cashbackAmount ?? 0.0;
        }

        final maxDiscount = cashback.maximumDiscount ?? cashbackValue;
        if (cashbackValue > maxDiscount) cashbackValue = maxDiscount;

        if (cashbackValue > maxCashbackValue) {
          maxCashbackValue = cashbackValue;
          bestCashback.value = cashback;
        }
      }

      if (bestCashback.value.id != null) {
        final cashbackValue = maxCashbackValue;
        isCashbackApply.value = true;
        bestCashback.value.cashbackValue = cashbackValue;
      } else {
        bestCashback.value = CashbackModel();
        isCashbackApply.value = false;
      }
    } else {
      bestCashback.value = CashbackModel();
      isCashbackApply.value = false;
    }
  }

  void addToCart({required CartProductModel cartProductModel, required bool isIncrement, required int quantity}) {
    if (isIncrement) {
      cartProvider.addToCart(Get.context!, cartProductModel, quantity);
    } else {
      cartProvider.removeFromCart(cartProductModel, quantity);
    }
    update();
  }

  /// Cart ka saamaan aur `vendorModel` ek hi dukaan ke hain — ye pakka karta hai.
  ///
  /// Mel na khaye to sahi dukaan dobara laata hai. Wo bhi na mile to `false` —
  /// tab order rokna hi padta hai.
  ///
  /// ⚠️ ISE PAYMENT SE **PEHLE** BULANA ZAROORI HAI.
  ///
  /// `placeOrder()` kai jagah se bulaya jaata hai, aur unme se kuch payment ke
  /// BAAD hain (`handlePaymentSuccess`, Stripe, PhonePe...). Sirf wahan rokne
  /// ka matlab hota: paisa kat gaya aur order bana hi nahi. `paymentSweeper`
  /// use 20 minute mein wallet mein wapas daal deta hai, par grahak ko utni
  /// der pareshaani hoti hai. Isliye asli jagah "Pay Now" ka pehla kadam hai —
  /// wahan rokne par kuch nuksaan hi nahi hota.
  ///
  /// (Rokna phir bhi zaroori hai: galat dukaan par gaya order apne aap kabhi
  ///  theek nahi hota, jabki kata hua paisa apne aap wapas aa jaata hai.)
  ///
  /// [billDobaraBanao] = false — payment ke BAAD (Razorpay). Tab bill dobara
  /// nahi banta: order par wahi rakam jaani chahiye jo sach mein di gayi
  /// (12 Dec 2026, jaanch B1).
  Future<bool> dukaanPakkiKaro({bool billDobaraBanao = true}) async {
    if (cartItem.isEmpty) return true;

    final String cartKiDukaan = cartItem.first.vendorID.toString();
    if (vendorModel.value.id != null && vendorModel.value.id.toString() == cartKiDukaan) {
      // 🔴 11 Oct 2026 (purana bill bug, 4 Oct se khula): cart khuli rehte
      // dukaan ke page se item badhaya jaye to `cartItem` badal jaata hai par
      // CartController ko khabar nahi milti — bill purana reh jaata tha.
      // Order par naye products + purana subTotal/totalAmount chala jaata
      // (live: 5 Oct ko grahak se ₹120 zyada, 1 Oct ko ₹160 kam).
      // Payment se theek pehle bill hamesha dobara banao.
      if (billDobaraBanao) await calculatePrice();
      return true; // sab theek hai
    }

    final sahi = await FireStoreUtils.getVendorById(cartKiDukaan);
    if (sahi == null || sahi.id.toString() != cartKiDukaan) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast(
          "Dukaan ki jaankari nahi mil payi. Cart dobara kholkar koshish karein.");
      return false;
    }
    vendorModel.value = sahi;
    // Dukaan badli hai to bill banana hi padega — payment ke baad bhi.
    // Tab bhi order par rakam wahi jayegi jo di gayi (setOrder dekho).
    await calculatePrice();
    return true;
  }

  // ===========================================================================
  //  12 Dec 2026 (jaanch B5) — dukaan ki ORDER-LIMIT (subscription)
  //
  //  Pehle ye jaanch `setOrder()` mein `.then((vender) { ... return; })` ke
  //  andar thi. Wo `return` sirf andar wale function se nikalta tha — message
  //  aata tha par order PHIR BHI ban jaata tha. Aur limit ka field khaali
  //  (null) ho to bhi "maximum capacity" dikh jaata tha.
  //
  //  Ab: alag function jo sach mein `false` lautata hai. "Pay Now" par
  //  payment SE PEHLE chalta hai (Razorpay ka checkout khulne se pehle) —
  //  warna paisa kat jaata aur order rukta.
  // ===========================================================================
  Future<bool> orderLimitBachiHai() async {
    if (!((Constant.isSubscriptionModelApplied == true || Constant.adminCommission?.isEnabled == true) && vendorModel.value.subscriptionPlan != null)) {
      return true;
    }
    final String? vendorId = vendorModel.value.id;
    if (vendorId == null) return true;
    final vender = await FireStoreUtils.getVendorById(vendorId);
    final String limit = (vender?.subscriptionTotalOrders ?? '').toString().trim();
    // Khaali = koi limit set hi nahi; "-1" = unlimited. Sirf 0 par roko.
    if (limit.isNotEmpty && limit != 'null' && (num.tryParse(limit) ?? -1) == 0) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("This vendor has reached their maximum order capacity. Please select a different vendor or try again later.");
      return false;
    }
    return true;
  }

  // ===========================================================================
  //  12 Dec 2026 (jaanch B4) — PAY SE PEHLE CART KA DAAM TAAZA
  //
  //  Cart (`cart.db`) item daalte waqt ka daam yaad rakhta hai. Dukaan baad
  //  mein daam badle, item band kare ("Aaj Khatam" = publish false), ya
  //  grahak purane order se "Reorder" kare (purana daam copy hota hai) — to
  //  order purane daam par chala jaata tha, aur band item bhi order ho jaata.
  //
  //  Ab "Pay Now" par har line `vendor_products` se dobara padhi jaati hai,
  //  daam usi tarah banta hai jaise item daalte waqt (`productCommissionPrice`
  //  — commission daam ke andar), aur:
  //    - item band / gayab / variant ya add-on gayab -> order ROKO, naam batao
  //    - daam badla -> cart theek karo, bill dobara banao, ROKO (grahak naya
  //      bill dekh kar dobara Pay Now dabaye — bina dekhe zyada paisa na kate)
  //  `true` = sab theek, aage badho.
  // ===========================================================================
  Future<bool> cartKeDaamTaazaKaro() async {
    if (cartItem.isEmpty) return true;
    final List<String> bandItem = [];
    bool daamBadla = false;
    final Map<String, ProductModel?> padhe = {};

    String commission(String daam) {
      try {
        return Constant.productCommissionPrice(vendorModel.value, daam);
      } catch (e) {
        // adminCommission ki setting na mili ho to bina commission (purana
        // tarika bhi yahi karta jab isEnabled false ho)
        debugPrint('[cart-daam] commission nahi laga ($e) — seedha daam');
        return daam;
      }
    }

    bool alag(String? a, String b) => ((double.tryParse(a ?? '') ?? 0) - (double.tryParse(b) ?? 0)).abs() > 0.009;

    try {
      for (final CartProductModel line in List<CartProductModel>.from(cartItem)) {
        final String pooriId = line.id ?? '';
        final String productId = pooriId.split('~').first;
        if (!padhe.containsKey(productId)) {
          padhe[productId] = await FireStoreUtils.getProductById(productId);
        }
        final ProductModel? p = padhe[productId];
        final String naam = (line.name ?? 'Item').toString();

        if (p == null || p.publish != true) {
          bandItem.add(naam);
          continue;
        }

        String nayaDaam;
        String nayaDiscount;
        if (pooriId.contains('~')) {
          final String variantId = pooriId.split('~').last;
          final variants = p.itemAttribute?.variants ?? [];
          final mile = variants.where((v) => v.variantId == variantId).toList();
          if (mile.isEmpty) {
            bandItem.add(naam);
            continue;
          }
          nayaDaam = commission(mile.first.variantPrice ?? '0');
          nayaDiscount = "0";
          line.variantInfo?.variantPrice = mile.first.variantPrice;
        } else {
          nayaDaam = commission((p.price ?? '0').toString());
          final double dis = double.tryParse((p.disPrice ?? '0').toString()) ?? 0;
          nayaDiscount = dis <= 0 ? "0" : commission((p.disPrice ?? '0').toString());
        }

        // Add-on: wahi tarika jo restaurant_details_controller.addToCart mein hai
        String nayaExtras = "0";
        bool addOnGayab = false;
        final List<dynamic> chune = line.extras ?? [];
        final List<dynamic> titles = p.addOnsTitle ?? [];
        final List<dynamic> prices = p.addOnsPrice ?? [];
        for (final dynamic chuna in chune) {
          final int i = titles.indexOf(chuna);
          if (i < 0 || i >= prices.length) {
            addOnGayab = true;
            break;
          }
          if (prices[i].toString() != '0') {
            nayaExtras = ((double.tryParse(nayaExtras) ?? 0) + (double.tryParse(commission(prices[i].toString())) ?? 0)).toString();
          }
        }
        if (addOnGayab) {
          bandItem.add(naam);
          continue;
        }

        if (alag(line.price, nayaDaam) || alag(line.discountPrice, nayaDiscount) || alag(line.extrasPrice ?? '0', nayaExtras)) {
          debugPrint('[cart-daam] $naam: ${line.price}/${line.discountPrice}/${line.extrasPrice} -> $nayaDaam/$nayaDiscount/$nayaExtras');
          line.price = nayaDaam;
          line.discountPrice = nayaDiscount;
          line.extrasPrice = nayaExtras;
          daamBadla = true;
          try {
            await DatabaseHelper.instance.updateCartProduct(line);
          } catch (e) {
            debugPrint('[cart-daam] cart.db mein naya daam nahi likha: $e');
          }
        }
      }
    } catch (e) {
      // Padh hi nahi paye (net) — purane daam par order mat jaane do
      debugPrint('[cart-daam] jaanch nahi ho payi: $e');
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Item ki jaankari nahi aa payi. Internet check karke dobara koshish karein.");
      return false;
    }

    if (bandItem.isNotEmpty) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Ye item abhi nahi mil rahe: ${bandItem.join(', ')}. Inhe cart se hata kar dobara Pay Now dabayein.");
      return false;
    }
    if (daamBadla) {
      cartItem.refresh();
      await calculatePrice();
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Kuch item ka daam badal gaya hai. Naya bill dekh kar dobara Pay Now dabayein.");
      return false;
    }
    return true;
  }

  /// Cart row par "+" ke liye product ka taaza haal (stock). Null = nahi mila.
  Future<ProductModel?> cartLineKaProduct(CartProductModel line) async {
    final String id = (line.id ?? '').split('~').first;
    if (id.isEmpty) return null;
    return FireStoreUtils.getProductById(id);
  }

  /// [diyaHuaPaisa] — Razorpay se SACH MEIN kitna diya gaya (checkout ki
  /// rakam). Diya ho to bill dobara nahi banta aur order par yahi rakam
  /// jaati hai (12 Dec 2026, jaanch B1).
  Future<void> placeOrder({double? diyaHuaPaisa}) async {
    // 14 Dec 2026 — dohra order: placeOrder 20+ jagah se bulta hai (payment
    // ke callback bhi). Ek chal raha ho to doosra andar hi na aaye.
    if (_orderBanRaha) return;
    _orderBanRaha = true;
    try {
      await _placeOrderAsli(diyaHuaPaisa: diyaHuaPaisa);
    } finally {
      _orderBanRaha = false;
    }
  }

  bool _orderBanRaha = false;
  bool _payNowChal = false;

  /// "Pay Now" ka poora kaam ek waqt mein ek hi baar (14 Dec 2026, dohra order).
  Future<void> payNowEkHiBaar(Future<void> Function() kaam) async {
    if (_payNowChal) return;
    _payNowChal = true;
    try {
      await kaam();
    } finally {
      _payNowChal = false;
    }
  }

  Future<void> _placeOrderAsli({double? diyaHuaPaisa}) async {
    final bool paisaDiyaJaChuka = diyaHuaPaisa != null;
    // Agar tax ki list hi load nahi ho payi to order mat jaane do.
    // Pehle aisi haalat mein order chupchaap BINA TAX ke chala jaata tha,
    // aur kisi ko pata bhi nahi chalta tha ki paisa kam liya gaya.
    // (Payment ke baad nahi rokte — bill pehle hi tay ho chuka, aur rokne par
    //  paisa kata aur order bana hi nahi.)
    if (Constant.taxLoadFailed && !paisaDiyaJaChuka) {
      ShowToastDialog.showToast(
          "Tax ki jaankari nahi aa payi. Thodi der baad dobara koshish karein.");
      return;
    }

    // 🔴 Aakhri pehra — cart ka saamaan aur dukaan ek hi honi chahiye.
    // (Pehla pehra `dukaanPakkiKaro()` payment SHURU hone se pehle hi chalta
    //  hai — cart_screen ke "Pay Now" par. Ye doosra isliye hai ki placeOrder
    //  kai raaston se bulaya jaata hai.)
    if (!await dukaanPakkiKaro(billDobaraBanao: !paisaDiyaJaChuka)) return;

    ShowToastDialog.showLoader("Please wait");
    if (selectedPaymentMethod.value == PaymentGateway.wallet.name) {
      if (double.parse(userModel.value.walletAmount.toString()) >= totalAmount.value) {
        await setOrder();
      } else {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("You don't have sufficient wallet balance to place order");
      }
    } else {
      await setOrder(diyaHuaPaisa: diyaHuaPaisa);
    }
  }

  Future<void> setOrder({double? diyaHuaPaisa}) async {
    ShowToastDialog.closeLoader();
    ShowToastDialog.showLoader("Please wait");
    // B5: order-limit. Payment ke baad nahi — Razorpay par ye checkout
    // khulne se PEHLE ("Pay Now" par) ho chuka hai.
    if (diyaHuaPaisa == null) {
      if (!await orderLimitBachiHai()) return;
    }

    // Jin item par add-on ka daam 0 hai, unki khaali add-on list hata do.
    // (Pehle ye `tempProduc` naam ki list mein bhi jaate the — stock ghatane
    //  ke liye — jo kabhi saaf hi nahi hoti thi. Stock wala hissa hata diya, B6.)
    for (CartProductModel cartProduct in cartItem) {
      if (cartProduct.extrasPrice == '0') {
        cartProduct.extras = [];
      }
    }

    Map<String, dynamic> specialDiscountMap = {'special_discount': specialDiscountAmount.value, 'special_discount_label': specialDiscount.value, 'specialType': specialType.value};

    OrderModel orderModel = OrderModel();
    orderModel.id = Constant.getUuid();
    orderModel.address = selectedAddress.value;
    orderModel.authorID = FireStoreUtils.getCurrentUid();
    orderModel.author = userModel.value;
    orderModel.vendorID = vendorModel.value.id;
    orderModel.vendor = vendorModel.value;
    orderModel.adminCommission = vendorModel.value.adminCommission != null ? vendorModel.value.adminCommission!.amount : Constant.adminCommission!.amount;
    orderModel.adminCommissionType = vendorModel.value.adminCommission != null ? vendorModel.value.adminCommission!.commissionType : Constant.adminCommission!.commissionType;
    orderModel.status = Constant.orderPlaced;
    orderModel.discount = couponAmount.value;
    orderModel.couponId = selectedCouponModel.value.id;
    orderModel.paymentMethod = selectedPaymentMethod.value;
    orderModel.products = cartItem;
    orderModel.specialDiscount = specialDiscountMap;
    orderModel.couponCode = selectedCouponModel.value.code;
    orderModel.deliveryCharge = deliveryCharges.value.toString();
    orderModel.tipAmount = deliveryTips.value.toString();
    orderModel.notes = reMarkController.value.text;
    orderModel.takeAway = selectedFoodType.value == "Delivery" ? false : true;
    orderModel.createdAt = Timestamp.now();
    orderModel.scheduleTime = deliveryType.value == "schedule" ? Timestamp.fromDate(scheduleDateTime.value) : null;
    orderModel.cashback = bestCashback.value.id == null ? null : bestCashback.value;
    orderModel.isFreeDelivery = isEnableFreeDeliveryByAdmin.value;
    orderModel.taxSetting = Constant.taxScope == "order" ? Constant.orderProductTaxList : [];
    orderModel.driverDeliveryTax = Constant.driverDeliveryTaxList;
    orderModel.packagingTax = Constant.packagingTaxList;
    orderModel.platformTax = Constant.platformTaxList;
    orderModel.taxScope = Constant.taxScope;
    orderModel.platformFee = platformFee.value.toString();
    orderModel.isPosOrder = false;
    orderModel.vendor?.packagingCharge = packagingCharge.value.toString();

    // Jo rakam is waqt customer ko dikhi aur usne manzoor ki, wahi order par
    // jama kar do. Aage tax/commission ki setting badle to bhi ye nahi badlegi.
    orderModel.subTotal = subTotal.value;
    orderModel.totalTax = totalTaxAmount.value;
    orderModel.totalAmount = totalAmount.value;

    // =====================================================================
    //  12 Dec 2026 (jaanch B1) — RAZORPAY: jo diya, wahi order par
    //
    //  Pehle payment ke baad bill DOBARA banta tha aur payment id phenk di
    //  jaati thi. Diya ₹200, bill ban gaya ₹220 -> order ₹220 ka; sweeper
    //  milaan nahi kar paata aur ₹200 wallet mein bhi daal deta (khana +
    //  paisa dono). Ab:
    //    - order ka totalAmount = checkout par bheji gayi rakam
    //    - Razorpay ki teeno pehchaan order BANTE waqt likhi jaati hai
    //      (rules ise baad mein badalne nahi dete; model jaisa-ka-taisa
    //       lautata hai)
    // =====================================================================
    if (diyaHuaPaisa != null) {
      if ((diyaHuaPaisa - totalAmount.value).abs() > 0.009) {
        debugPrint('[razorpay] bill $totalAmount tha par diya $diyaHuaPaisa — order par diya hua likh rahe hain');
      }
      orderModel.totalAmount = diyaHuaPaisa;
      final PaymentSuccessResponse? jawab = _razorpayJawab;
      if (jawab != null) {
        orderModel.razorpayPaymentId = jawab.paymentId;
        orderModel.razorpayOrderId = jawab.orderId ?? _razorpayOrderId;
        orderModel.razorpaySignature = jawab.signature;
      }
    }

    // =====================================================================
    //  ORDER SABSE PEHLE FIRESTORE MEIN LIKHO
    //
    //  PEHLE KYA THA: order sabse AAKHIR mein likha jaata tha. Usse pehle
    //  wallet se paisa kat jaata tha, stock ghat jaata tha, cashback lag
    //  jaata tha, email aur notification chale jaate the.
    //
    //  Beech mein net gaya ya koi ek call fail hui, to POORA FUNCTION wahin
    //  ruk jaata tha aur order kabhi banta hi nahi tha. Grahak ka paisa kat
    //  chuka hota, stock ghat chuka hota — par order kahin dikhta hi nahi.
    //  Na dukaan ko, na grahak ko, na aapko. Sabse mehnga bug yahi tha.
    //
    //  AB: order pehle ban jaata hai. Uske baad ki koi cheez fail bhi ho
    //  jaye, to kam se kam order maujood hai — dikhta hai, dhoondha ja
    //  sakta hai, theek kiya ja sakta hai.
    //
    //  Order na ban paya to yahin ruk jaate hain — abhi tak kuch chheda hi
    //  nahi hai, isliye grahak ka kuch nahi jaata.
    // =====================================================================
    final bool? orderBanGaya = await FireStoreUtils.setOrder(orderModel);
    if (orderBanGaya != true) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast(diyaHuaPaisa != null
          ? "Order nahi ban paya. Aapka kata hua paisa 20-30 minute mein wallet mein wapas aa jayega."
          : "Order nahi ban paya. Internet check karke dobara koshish karein.");
      log("Order Firestore mein likha hi nahi ja saka — aage ka kuch nahi kiya (paisa/stock surakshit)");
      return;
    }

    if (selectedPaymentMethod.value == PaymentGateway.wallet.name) {
      // ===================================================================
      //  Wallet se paisa katna — ab SERVER karta hai
      //
      //  Pehle app khud `wallet_amount` ghatata tha. Wahi ijaazat ulti taraf
      //  se BADHANE ke liye bhi istemaal ho sakti thi — yaani koi bhi apna
      //  balance jitna marzi bada leta.
      //
      //  Ab Cloud Function `walletSpendForOrder` karta hai. Do faayde:
      //    1. Rakam wo ORDER se padhta hai, app ke bheje number se nahi.
      //    2. Balance ki jaanch transaction ke andar hai — do phone se ek
      //       saath order karo to bhi balance minus mein nahi ja sakta.
      //
      //  Ye order BAN JAANE ke baad hota hai. Katne mein gadbad ho to order
      //  aise hi chalte rehna galat hoga — dukaan bina paise wala order
      //  banane lagegi. Isliye us haalat mein order cancel kar dete hain.
      // ===================================================================
      bool paisaKatGaya = false;
      String? kyunNahiKata;
      try {
        final res = await WalletService.spendForOrder(orderModel.id.toString());
        paisaKatGaya = res.ok;
        kyunNahiKata = res.error;
      } catch (e) {
        log("Wallet se paisa katne mein gadbad: $e");
      }

      if (!paisaKatGaya) {
        orderModel.status = Constant.orderCancelled;
        orderModel.notes = "${orderModel.notes ?? ''}\n[Apne aap cancel: wallet se paisa nahi kat paya]".trim();
        // 12 Dec 2026 (C1): sirf ye do field (update) — poora set() nahi.
        // Fail bhi ho to server ka `walletOrderPehredaar` 3 min mein bina kate
        // paise wala wallet order cancel kar deta hai.
        await FireStoreUtils.orderUpdateKaro(orderModel.id.toString(), {
          'status': orderModel.status,
          'notes': orderModel.notes,
        });
        ShowToastDialog.closeLoader();
        // Server ka apna sandesh dikhao ("Wallet mein itna paisa nahi hai"
        // jaisa) — warna grahak ko pata hi nahi chalta ki hua kya.
        ShowToastDialog.showToast(kyunNahiKata != null
            ? "$kyunNahiKata Order cancel kar diya gaya."
            : "Wallet se paisa nahi kat paya, isliye order cancel kar diya. Dobara koshish karein.");
        log("Wallet fail — order ${orderModel.id} cancel kar diya ($kyunNahiKata)");
        return;
      }
    }
    // ---------------------------------------------------------------------
    //  Yahan se aage ka sab kuch "achha hota to sahi" wali shreni mein hai.
    //
    //  Order ban chuka hai aur paisa kat chuka hai — asli kaam ho gaya.
    //  Ab stock, cashback ya email mein koi gadbad ho to grahak ko atkana
    //  galat hoga. Isliye har hissa apne alag bachaav (try/catch) mein hai:
    //  ek fail ho to baaki chalte rahenge aur grahak ko order ki screen
    //  dikh jayegi.
    //
    //  Pehle ye sab order banne se PEHLE hota tha aur bina bachaav ke — ek
    //  bhi cheez fail hone par order banta hi nahi tha.
    // ---------------------------------------------------------------------
    // 12 Dec 2026 (jaanch B6): yahan grahak ka app `vendor_products` par poora
    // product dobara likh kar stock ghatata tha. Rules grahak ko wo likhne hi
    // nahi dete — har order par chup-chaap fail hota tha (aur har item par ek
    // faltu read). Hata diya. ⚠️ Stock ka hisaab ab KAHIN nahi hota — chahiye
    // to server par (order create trigger) banana padega. Dukaan "Aaj Khatam"
    // se item band karti hai, wahi abhi ka tarika hai.

    // 12 Dec 2026 (jaanch B7): `cashback_redeem` ki entry yahan (order BANTE
    // hi) likhna band. Wo cancel hue order par bhi "use ho gaya" gin leti thi,
    // aur `redeemLimit` sirf app mein jaancha jaata tha. Ab cashback dete waqt
    // server (`walletCredits.js`) hi hadd lagata hai aur wallet entry par
    // `cashbackId` likhta hai — ginti wahin se (`cashbackKitniBaarMila`).
    // Order par `cashback` field pehle ki tarah jaata hai.

    try {
      Constant.sendOrderEmail(orderModel: orderModel);
    } catch (e) {
      log("Order ka email bhejne mein gadbad: $e");
    }

    // Dukaan ko notification ab Cloud Function "orderNotifications" bhejta
    // hai (order bante hi, status "Order Placed" par). Ye purani line ab
    // kuch karti nahi — SendNotification jaan-boojh kar band kiya gaya hai,
    // kyunki uske liye Firebase ki master chaabi phone tak bhejni padti thi.
    // Isliye ise hata diya gaya hai.

    // Meta ko order ki khabar. Yahan isliye — order ban chuka hai aur paisa
    // settle ho chuka hai. Upar (setOrder ke turant baad) rakhte to wallet
    // fail hone par cancel hue order bhi Purchase gin liye jaate.
    MetaEvents.logOrderPlaced(
      orderId: orderModel.id.toString(),
      amount: orderModel.totalAmount,
    );

    ShowToastDialog.closeLoader();
    Get.off(const OrderPlacingScreen(), arguments: {"orderModel": orderModel});
  }

  Rx<WalletSettingModel> walletSettingModel = WalletSettingModel().obs;
  Rx<CodSettingModel> cashOnDeliverySettingModel = CodSettingModel().obs;
  Rx<PayFastModel> payFastModel = PayFastModel().obs;
  Rx<MercadoPagoModel> mercadoPagoModel = MercadoPagoModel().obs;
  Rx<PayPalModel> payPalModel = PayPalModel().obs;
  Rx<StripeModel> stripeModel = StripeModel().obs;
  Rx<FlutterWaveModel> flutterWaveModel = FlutterWaveModel().obs;
  Rx<PayStackModel> payStackModel = PayStackModel().obs;
  Rx<PaytmModel> paytmModel = PaytmModel().obs;
  Rx<RazorPayModel> razorPayModel = RazorPayModel().obs;

  Rx<MidTrans> midTransModel = MidTrans().obs;
  Rx<OrangeMoney> orangeMoneyModel = OrangeMoney().obs;
  Rx<Xendit> xenditModel = Xendit().obs;
  Rx<MtnMomo> mtnMomoModel = MtnMomo().obs;
  Rx<PhonePe> phonePeModel = PhonePe().obs;
  Rx<Instamojo> instamojoModel = Instamojo().obs;
  Rx<Foloosi> foloosiModel = Foloosi().obs;
  Rx<PayMongo> payMongoModel = PayMongo().obs;
  Rx<Cashfree> cashfreeModel = Cashfree().obs;
  RxBool isLoading = true.obs;

  Future<void> getPaymentSettings() async {
    await FireStoreUtils.getPaymentSettingsData().then(
      (value) async {
        isLoading.value = false;
        stripeModel.value = StripeModel.fromJson(Preferences.getJson(Preferences.stripeSettings));
        payPalModel.value = PayPalModel.fromJson(Preferences.getJson(Preferences.paypalSettings));
        payStackModel.value = PayStackModel.fromJson(Preferences.getJson(Preferences.payStack));
        mercadoPagoModel.value = MercadoPagoModel.fromJson(Preferences.getJson(Preferences.mercadoPago));
        flutterWaveModel.value = FlutterWaveModel.fromJson(Preferences.getJson(Preferences.flutterWave));
        paytmModel.value = PaytmModel.fromJson(Preferences.getJson(Preferences.paytmSettings));
        payFastModel.value = PayFastModel.fromJson(Preferences.getJson(Preferences.payFastSettings));
        razorPayModel.value = RazorPayModel.fromJson(Preferences.getJson(Preferences.razorpaySettings));
        midTransModel.value = MidTrans.fromJson(Preferences.getJson(Preferences.midTransSettings));
        orangeMoneyModel.value = OrangeMoney.fromJson(Preferences.getJson(Preferences.orangeMoneySettings));
        xenditModel.value = Xendit.fromJson(Preferences.getJson(Preferences.xenditSettings));
        mtnMomoModel.value = MtnMomo.fromJson(Preferences.getJson(Preferences.mtnMomoSettings));
        phonePeModel.value = PhonePe.fromJson(Preferences.getJson(Preferences.phonePaySettings));
        instamojoModel.value = Instamojo.fromJson(Preferences.getJson(Preferences.instamojoSettings));
        foloosiModel.value = Foloosi.fromJson(Preferences.getJson(Preferences.foloosiSettings));
        payMongoModel.value = PayMongo.fromJson(Preferences.getJson(Preferences.payMongoSettings));
        cashfreeModel.value = Cashfree.fromJson(Preferences.getJson(Preferences.cashFreeSettings));
        walletSettingModel.value = WalletSettingModel.fromJson(Preferences.getJson(Preferences.walletSettings));
        cashOnDeliverySettingModel.value = CodSettingModel.fromJson(Preferences.getJson(Preferences.codSettings));

        if (walletSettingModel.value.isEnabled == true) {
          selectedPaymentMethod.value = PaymentGateway.wallet.name;
        } else if (cashOnDeliverySettingModel.value.isEnabled == true) {
          selectedPaymentMethod.value = PaymentGateway.cod.name;
        } else if (stripeModel.value.isEnabled == true) {
          selectedPaymentMethod.value = PaymentGateway.stripe.name;
        } else if (payPalModel.value.isEnabled == true) {
          selectedPaymentMethod.value = PaymentGateway.paypal.name;
        } else if (payStackModel.value.isEnable == true) {
          selectedPaymentMethod.value = PaymentGateway.payStack.name;
        } else if (mercadoPagoModel.value.isEnabled == true) {
          selectedPaymentMethod.value = PaymentGateway.mercadoPago.name;
        } else if (flutterWaveModel.value.isEnable == true) {
          selectedPaymentMethod.value = PaymentGateway.flutterWave.name;
        } else if (paytmModel.value.isEnabled == true) {
          selectedPaymentMethod.value = PaymentGateway.paytm.name;
        } else if (payFastModel.value.isEnable == true) {
          selectedPaymentMethod.value = PaymentGateway.payFast.name;
        } else if (razorPayModel.value.isEnabled == true) {
          selectedPaymentMethod.value = PaymentGateway.razorpay.name;
        } else if (midTransModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.midTrans.name;
        } else if (orangeMoneyModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.orangeMoney.name;
        } else if (xenditModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.xendit.name;
        } else if (mtnMomoModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.phonePe.name;
        } else if (xenditModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.xendit.name;
        } else if (mtnMomoModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.mtnMomo.name;
        } else if (phonePeModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.phonePe.name;
        } else if (instamojoModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.instamojo.name;
        } else if (foloosiModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.foloosi.name;
        } else if (payMongoModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.payMongo.name;
        } else if (cashfreeModel.value.enable == true) {
          selectedPaymentMethod.value = PaymentGateway.cashfree.name;
        }
        // 21 Aug 2026: Stripe band ho (asli project me hai) to uski key khali
        // rehti hai, aur `applySettings()` PlatformException phenk deta hai:
        //   "Invalid Publishable Key: You must use a valid Stripe API key"
        // Us crash se NEECHE ka saara kaam ruk jaata tha (setRef, Razorpay ke
        // listener). Ab Stripe band ho to use chup-chaap chhod dete hain.
        try {
          final String stripeKey = stripeModel.value.clientpublishableKey?.toString() ?? '';
          if (stripeModel.value.isEnabled == true && stripeKey.trim().isNotEmpty) {
            Stripe.publishableKey = stripeKey;
            Stripe.merchantIdentifier = 'Pawanveg';
            Stripe.instance.applySettings();
          }
        } catch (e) {
          log('Stripe set nahi hua (band hai ya key galat hai): $e');
        }
        setRef();

        razorPay.on(Razorpay.EVENT_PAYMENT_SUCCESS, handlePaymentSuccess);
        razorPay.on(Razorpay.EVENT_EXTERNAL_WALLET, handleExternalWaller);
        razorPay.on(Razorpay.EVENT_PAYMENT_ERROR, handlePaymentError);
      },
    );
  }

  // Strip
  Future<void> stripeMakePayment({required String amount}) async {
    log(double.parse(amount).toStringAsFixed(0));
    try {
      ShowToastDialog.showLoader("Please wait");
      await Stripe.instance.resetPaymentSheetCustomer();
      Map<String, dynamic>? paymentIntentData = await createStripeIntent(amount: amount);
      log("stripe Responce====>$paymentIntentData");
      if (paymentIntentData!.containsKey("error")) {
        Get.back();
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("Something went wrong, please contact admin.");
      } else {
        await Stripe.instance.initPaymentSheet(
            paymentSheetParameters: SetupPaymentSheetParameters(
                paymentIntentClientSecret: paymentIntentData['client_secret'],
                allowsDelayedPaymentMethods: false,
                googlePay: const PaymentSheetGooglePay(
                  merchantCountryCode: 'US',
                  testEnv: true,
                  currencyCode: "USD",
                ),
                customFlow: true,
                style: ThemeMode.system,
                appearance: PaymentSheetAppearance(
                  colors: PaymentSheetAppearanceColors(
                    primary: AppThemeData.primary300,
                  ),
                ),
                merchantDisplayName: 'Pawanveg'));
        ShowToastDialog.closeLoader();
        await displayStripePaymentSheet(amount: amount);
      }
    } catch (e, s) {
      log("$e \n$s");
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("exception:$e \n$s");
    }
  }

  Future<void> displayStripePaymentSheet({required String amount}) async {
    try {
      await Stripe.instance.presentPaymentSheet();
      ShowToastDialog.showToast("Payment successfully");
      placeOrder();
    } on StripeException catch (e) {
      if (e.error.code == FailureCode.Canceled) {
        ShowToastDialog.showToast("Payment cancelled");
      } else {
        ShowToastDialog.showToast(e.error.localizedMessage ?? "Payment failed");
      }
    } catch (e) {
      ShowToastDialog.showToast(e.toString());
    }
  }

  Future<dynamic> createStripeIntent({required String amount}) async {
    try {
      Map<String, dynamic> body = {
        'amount': ((double.parse(amount) * 100).round()).toString(),
        'currency': "USD",
        'payment_method_types[]': 'card',
        "description": "Strip Payment",
        "shipping[name]": userModel.value.fullName(),
        "shipping[address][line1]": "510 Townsend St",
        "shipping[address][postal_code]": "98140",
        "shipping[address][city]": "San Francisco",
        "shipping[address][state]": "CA",
        "shipping[address][country]": "US",
      };
      var stripeSecret = stripeModel.value.stripeSecret;
      var response =
          await http.post(Uri.parse('https://api.stripe.com/v1/payment_intents'), body: body, headers: {'Authorization': 'Bearer $stripeSecret', 'Content-Type': 'application/x-www-form-urlencoded'});

      return jsonDecode(response.body);
    } catch (e) {
      ShowToastDialog.closeLoader();
      log(e.toString());
    }
  }

  //mercadoo
  Future<Null> mercadoPagoMakePayment({required BuildContext context, required String amount}) async {
    ShowToastDialog.showLoader("Please wait");
    final headers = {
      'Authorization': 'Bearer ${mercadoPagoModel.value.accessToken}',
      'Content-Type': 'application/json',
    };

    final body = jsonEncode({
      "items": [
        {
          "title": "Test",
          "description": "Test Payment",
          "quantity": 1,
          "currency_id": "BRL", // or your preferred currency
          "unit_price": double.parse(amount),
        }
      ],
      "payer": {"email": userModel.value.email},
      "back_urls": {
        "failure": "${Constant.globalUrl}payment/failure",
        "pending": "${Constant.globalUrl}payment/pending",
        "success": "${Constant.globalUrl}payment/success",
      },
      "auto_return": "approved" // Automatically return after payment is approved
    });

    final response = await http.post(
      Uri.parse("https://api.mercadopago.com/checkout/preferences"),
      headers: headers,
      body: body,
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final data = jsonDecode(response.body);

      Get.to(MercadoPagoScreen(initialURl: data['init_point']))!.then((value) {
        ShowToastDialog.closeLoader();
        if (value == true) {
          ShowToastDialog.showToast("Payment Successful!!");
          placeOrder();
        } else {
          ShowToastDialog.showToast("Payment UnSuccessful!!");
        }
      });
    } else {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Unable to initialize payment, credentials are invalid or not authorized.Please check credentials, environment (sandbox/live), and account region.");
      print('Error creating preference: ${response.body}');
      return null;
    }
  }

//Paypal
  void paypalPaymentSheet(String amount, context) {
    String amountData = double.parse(amount).toStringAsFixed(Constant.currencyModel?.decimalDigits ?? 2);
    ShowToastDialog.closeLoader();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (BuildContext context) => UsePaypal(
            sandboxMode: payPalModel.value.isLive == true ? false : true,
            clientId: payPalModel.value.paypalClient ?? '',
            secretKey: payPalModel.value.paypalSecret ?? '',
            returnURL: "com.parkme://paypalpay",
            cancelURL: "com.parkme://paypalpay",
            transactions: [
              {
                "amount": {
                  "total": amountData,
                  "currency": "USD",
                  "details": {"subtotal": amountData}
                },
              }
            ],
            note: "Contact us for any questions on your order.",
            onSuccess: (Map params) async {
              placeOrder();
              ShowToastDialog.showToast("Payment Successful!!");
            },
            onError: (error) {
              Get.back();
              ShowToastDialog.showToast("Payment UnSuccessful!!");
            },
            onCancel: (params) {
              Get.back();
              ShowToastDialog.showToast("Payment UnSuccessful!!");
            }),
      ),
    );
  }

  ///PayStack Payment Method
  Future<void> payStackPayment(String totalAmount) async {
    ShowToastDialog.showLoader("Please wait");
    await PayStackURLGen.payStackURLGen(amount: (double.parse(totalAmount) * 100).toStringAsFixed(0), currency: "ZAR", secretKey: payStackModel.value.secretKey.toString(), userModel: userModel.value)
        .then((value) async {
      if (value != null) {
        PayStackUrlModel payStackModel0 = value;
        Get.to<bool>(() => PayStackScreen(
              secretKey: payStackModel.value.secretKey ?? '',
              callBackUrl: payStackModel.value.callbackURL ?? '',
              initialURl: payStackModel0.data.authorizationUrl,
              amount: totalAmount,
              reference: payStackModel0.data.reference,
            ))?.then((value) {
          ShowToastDialog.closeLoader();
          if (value == true) {
            ShowToastDialog.showToast("Payment Successful!!");
            placeOrder();
          } else {
            ShowToastDialog.closeLoader();
            ShowToastDialog.showToast("Payment Unsuccessful!!");
          }
        });
      } else {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("Something went wrong, please contact admin.");
      }
    });
  }

  //flutter wave Payment Method
  Future<Null> flutterWaveInitiatePayment({required BuildContext context, required String amount}) async {
    ShowToastDialog.showLoader("Please wait");
    final url = Uri.parse('https://api.flutterwave.com/v3/payments');
    final headers = {
      'Authorization': 'Bearer ${flutterWaveModel.value.secretKey}',
      'Content-Type': 'application/json',
    };

    final body = jsonEncode({
      "tx_ref": _ref,
      "amount": amount,
      "currency": "NGN",
      "redirect_url": "${Constant.globalUrl}payment/success",
      "payment_options": "ussd, card, barter, payattitude",
      "customer": {
        "email": userModel.value.email.toString(),
        "phonenumber": userModel.value.phoneNumber, // Add a real phone number
        "name": userModel.value.fullName(), // Add a real customer name
      },
      "customizations": {
        "title": "Payment for Services",
        "description": "Payment for XYZ services",
      }
    });

    final response = await http.post(url, headers: headers, body: body);

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      Get.to(MercadoPagoScreen(initialURl: data['data']['link']))!.then((value) {
        ShowToastDialog.closeLoader();
        if (value == true) {
          ShowToastDialog.showToast("Payment Successful!!");
          placeOrder();
        } else {
          ShowToastDialog.showToast("Payment UnSuccessful!!");
        }
      });
    } else {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Unable to initialize payment, credentials are invalid or not authorized.Please check credentials, environment (sandbox/live), and account region.");
      return null;
    }
  }

  String? _ref;

  void setRef() {
    maths.Random numRef = maths.Random();
    int year = DateTime.now().year;
    int refNumber = numRef.nextInt(20000);
    if (Platform.isAndroid) {
      _ref = "AndroidRef$year$refNumber";
    } else if (Platform.isIOS) {
      _ref = "IOSRef$year$refNumber";
    }
  }

  // payFast
  void payFastPayment({required BuildContext context, required String amount}) {
    ShowToastDialog.showLoader("Please wait");
    PayStackURLGen.getPayHTML(payFastSettingData: payFastModel.value, amount: amount.toString(), userModel: userModel.value).then((String? value) async {
      bool isDone = await Get.to(PayFastScreen(htmlData: value!, payFastSettingData: payFastModel.value));
      ShowToastDialog.closeLoader();
      if (isDone) {
        ShowToastDialog.showToast("Payment successfully");
        placeOrder();
      } else {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("Payment Failed");
      }
    });
  }

  ///Paytm payment function
  Future<void> getPaytmCheckSum(context, {required double amount}) async {
    final String orderId = DateTime.now().millisecondsSinceEpoch.toString();
    String getChecksum = "${Constant.globalUrl}payments/getpaytmchecksum";

    final response = await http.post(
        Uri.parse(
          getChecksum,
        ),
        headers: {},
        body: {
          "mid": paytmModel.value.paytmMID.toString(),
          "order_id": orderId,
          "key_secret": paytmModel.value.pAYTMMERCHANTKEY.toString(),
        });

    final data = jsonDecode(response.body);
    await verifyCheckSum(checkSum: data["code"], amount: amount, orderId: orderId).then((value) {
      initiatePayment(amount: amount, orderId: orderId).then((value) {
        if (value != null) {
          String callback = "";
          if (paytmModel.value.isSandboxEnabled == true) {
            callback = "${callback}https://securegw-stage.paytm.in/theia/paytmCallback?ORDER_ID=$orderId";
          } else {
            callback = "${callback}https://securegw.paytm.in/theia/paytmCallback?ORDER_ID=$orderId";
          }

          GetPaymentTxtTokenModel result = value;
          startTransaction(context, txnTokenBy: result.body.txnToken, orderId: orderId, amount: amount, callBackURL: callback, isStaging: paytmModel.value.isSandboxEnabled);
        }
      });
    });
  }

  Future<void> startTransaction(context, {required String txnTokenBy, required orderId, required double amount, required callBackURL, required isStaging}) async {
    // try {
    //   var response = AllInOneSdk.startTransaction(
    //     paytmModel.value.paytmMID.toString(),
    //     orderId,
    //     amount.toString(),
    //     txnTokenBy,
    //     callBackURL,
    //     isStaging,
    //     true,
    //     true,
    //   );
    //
    //   response.then((value) {
    //     if (value!["RESPMSG"] == "Txn Success") {
    //       print("txt done!!");
    //       ShowToastDialog.showToast("Payment Successful!!");
    //       placeOrder();
    //     }
    //   }).catchError((onError) {
    //     if (onError is PlatformException) {
    //       Get.back();
    //
    //       ShowToastDialog.showToast(onError.message.toString());
    //     } else {
    //       log("======>>2");
    //       Get.back();
    //       ShowToastDialog.showToast(onError.message.toString());
    //     }
    //   });
    // } catch (err) {
    //   Get.back();
    //   ShowToastDialog.showToast(err.toString());
    // }
  }

  Future verifyCheckSum({required String checkSum, required double amount, required orderId}) async {
    String getChecksum = "${Constant.globalUrl}payments/validatechecksum";
    final response = await http.post(
        Uri.parse(
          getChecksum,
        ),
        headers: {},
        body: {
          "mid": paytmModel.value.paytmMID.toString(),
          "order_id": orderId,
          "key_secret": paytmModel.value.pAYTMMERCHANTKEY.toString(),
          "checksum_value": checkSum,
        });
    final data = jsonDecode(response.body);
    return data['status'];
  }

  Future<dynamic> initiatePayment({required double amount, required orderId}) async {
    String initiateURL = "${Constant.globalUrl}payments/initiatepaytmpayment";
    String callback = "";
    if (paytmModel.value.isSandboxEnabled == true) {
      callback = "${callback}https://securegw-stage.paytm.in/theia/paytmCallback?ORDER_ID=$orderId";
    } else {
      callback = "${callback}https://securegw.paytm.in/theia/paytmCallback?ORDER_ID=$orderId";
    }
    final response = await http.post(Uri.parse(initiateURL), headers: {}, body: {
      "mid": paytmModel.value.paytmMID,
      "order_id": orderId,
      "key_secret": paytmModel.value.pAYTMMERCHANTKEY,
      "amount": amount.toString(),
      "currency": "INR",
      "callback_url": callback,
      "custId": FireStoreUtils.getCurrentUid(),
      "issandbox": paytmModel.value.isSandboxEnabled == true ? "1" : "2",
    });
    log(response.body);
    final data = jsonDecode(response.body);
    if (data["body"]["txnToken"] == null || data["body"]["txnToken"].toString().isEmpty) {
      ShowToastDialog.showToast("something went wrong, please contact admin.");
      return null;
    }
    return GetPaymentTxtTokenModel.fromJson(data);
  }

  ///RazorPay payment function
  final Razorpay razorPay = Razorpay();

  /// Razorpay ka checkout kholo.
  ///
  /// ==========================================================================
  ///  🔴 YAHAN EK BAHUT KHATARNAAK BUG THA — "Razorpay chalta hi nahi"
  /// --------------------------------------------------------------------------
  ///  Pehle `amount` ka koi type likha hi nahi tha (yaani `dynamic`), aur
  ///  neeche seedha `amount * 100` kar diya jaata tha.
  ///
  ///  Bulane wali saari jagah rakam **String** bhejti hain
  ///  (`.toString()` ya text box ka `.text`). Aur Dart mein
  ///  **String ko number se guna karna = us string ko utni baar dohra dena**:
  ///
  ///      '94.9' * 100  ->  "94.994.994.994.9..."   (400 akshar ka kachra!)
  ///
  ///  Ye chup-chaap hota tha — na error, na chetavni, kyunki Dart ke liye ye
  ///  bilkul jaayaz kaam hai. Razorpay ko rakam ki jagah 400 akshar ka kachra
  ///  jaata tha aur checkout kaam hi nahi karta tha.
  ///
  ///  AB: rakam pehle number banti hai, phir paison mein badalti hai.
  ///  Aur `amount` ka type ab `String` likha hua hai, taaki galti se koi
  ///  number bheje to Dart wahin roak de.
  /// ==========================================================================
  // B1: checkout kholte waqt ki rakam + Razorpay ka jawab — order inhi se banta hai
  double? _razorpayKiRakam;
  String? _razorpayOrderId;
  PaymentSuccessResponse? _razorpayJawab;

  void openCheckout({required String amount, required orderId}) async {
    // Razorpay rakam PAISON mein leta hai (100 = ₹1)
    final int paise = ((double.tryParse(amount) ?? 0) * 100).round();
    // Jo rakam Razorpay ko gayi, wahi order par jayegi (paise se wapas rupaye,
    // taaki gol karne ka farak bhi na rahe)
    _razorpayKiRakam = paise / 100.0;
    _razorpayOrderId = orderId?.toString();
    _razorpayJawab = null;

    var options = {
      'key': razorPayModel.value.razorpayKey,
      'amount': paise,
      'name': 'Pawanveg',
      'order_id': orderId,
      "currency": "INR",
      'description': 'Khaane ka order',
      'retry': {'enabled': true, 'max_count': 1},
      'send_sms_hash': true,
      'prefill': {
        'contact': userModel.value.phoneNumber,
        'email': userModel.value.email,
      },
      'external': {
        'wallets': ['paytm']
      }
    };

    try {
      ShowToastDialog.closeLoader();
      razorPay.open(options);
    } catch (e) {
      ShowToastDialog.closeLoader();
      debugPrint('Error: $e');
    }
  }

  void handlePaymentSuccess(PaymentSuccessResponse response) {
    ShowToastDialog.showToast("Payment Successful!!");
    // B1: jawab rakho (order par pehchaan jaati hai) aur bill dobara mat
    // banao — order par wahi rakam jo Razorpay ko bheji thi.
    _razorpayJawab = response;
    final double? diya = _razorpayKiRakam;
    if (diya == null) {
      debugPrint('[razorpay] checkout ki rakam yaad nahi — abhi ka bill $totalAmount maan rahe hain');
    }
    placeOrder(diyaHuaPaisa: diya ?? totalAmount.value);
  }

  void handleExternalWaller(ExternalWalletResponse response) {
    ShowToastDialog.showToast("Payment Processing!! via");
  }

  void handlePaymentError(PaymentFailureResponse response) {
    ShowToastDialog.showToast("Payment Failed!!");
  }

  bool isCurrentDateInRange(DateTime startDate, DateTime endDate) {
    final currentDate = DateTime.now();
    return currentDate.isAfter(startDate) && currentDate.isBefore(endDate);
  }

  //Midtrans payment
  Future<void> midtransMakePayment({required String amount, required BuildContext context}) async {
    ShowToastDialog.showLoader("Please wait");
    await createPaymentLink(amount: amount).then((url) async {
      if (url != '') {
        final result = await Get.to(() => MidtransScreen(initialURl: url));
        ShowToastDialog.closeLoader();
        if (result == true) {
          ShowToastDialog.showToast("Payment Successful!!");
          placeOrder();
        } else {
          ShowToastDialog.closeLoader();
          ShowToastDialog.showToast("Payment Failed or Cancelled!");
        }
      }
    });
  }

  Future<String> createPaymentLink({required var amount}) async {
    var ordersId = const Uuid().v1();
    final url = Uri.parse(midTransModel.value.isSandbox! ? 'https://api.sandbox.midtrans.com/v1/payment-links' : 'https://api.midtrans.com/v1/payment-links');

    final response = await http.post(
      url,
      headers: {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        'Authorization': generateBasicAuthHeader(midTransModel.value.serverKey!),
      },
      body: jsonEncode({
        'transaction_details': {
          'order_id': ordersId,
          'gross_amount': double.parse(amount.toString()).toInt(),
        },
        'usage_limit': 2,
        "callbacks": {"finish": "https://www.google.com?merchant_order_id=$ordersId"},
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      final responseData = jsonDecode(response.body);
      return responseData['payment_url'];
    } else {
      ShowToastDialog.showToast("something went wrong, please contact admin.");
      return '';
    }
  }

  String generateBasicAuthHeader(String apiKey) {
    String credentials = '$apiKey:';
    String base64Encoded = base64Encode(utf8.encode(credentials));
    return 'Basic $base64Encoded';
  }

  //Orangepay payment
  static String accessToken = '';
  static String payToken = '';
  static String orderId = '';
  static String amount = '';

  Future<void> orangeMakePayment({required String amount, required BuildContext context}) async {
    reset();
    var id = const Uuid().v4();
    ShowToastDialog.showLoader("Please wait");
    var paymentURL = await fetchToken(context: context, orderId: id, amount: amount, currency: 'USD');
    if (paymentURL.toString() != '') {
      Get.to(() => OrangeMoneyScreen(
                initialURl: paymentURL,
                accessToken: accessToken,
                amount: amount,
                orangePay: orangeMoneyModel.value,
                orderId: orderId,
                payToken: payToken,
              ))!
          .then((value) {
        if (value == true) {
          ShowToastDialog.showToast("Payment Successful!!");
          placeOrder();
          ();
        }
      });
    } else {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Payment Unsuccessful!!");
    }
  }

  Future fetchToken({required String orderId, required String currency, required BuildContext context, required String amount}) async {
    String apiUrl = 'https://api.orange.com/oauth/v3/token';
    Map<String, String> requestBody = {
      'grant_type': 'client_credentials',
    };

    var response = await http.post(Uri.parse(apiUrl),
        headers: <String, String>{
          'Authorization': "Basic ${orangeMoneyModel.value.auth!}",
          'Content-Type': 'application/x-www-form-urlencoded',
          'Accept': 'application/json',
        },
        body: requestBody);

    // Handle the response

    if (response.statusCode == 200) {
      Map<String, dynamic> responseData = jsonDecode(response.body);

      accessToken = responseData['access_token'];
      // ignore: use_build_context_synchronously
      return await webpayment(context: context, amountData: amount, currency: currency, orderIdData: orderId);
    } else {
      ShowToastDialog.showToast("Something went wrong, please contact admin.");
      return '';
    }
  }

  Future webpayment({required String orderIdData, required BuildContext context, required String currency, required String amountData}) async {
    orderId = orderIdData;
    amount = amountData;
    String apiUrl = orangeMoneyModel.value.isSandbox! == true ? 'https://api.orange.com/orange-money-webpay/dev/v1/webpayment' : 'https://api.orange.com/orange-money-webpay/cm/v1/webpayment';
    Map<String, String> requestBody = {
      "merchant_key": orangeMoneyModel.value.merchantKey ?? '',
      "currency": orangeMoneyModel.value.isSandbox == true ? "OUV" : currency,
      "order_id": orderId,
      "amount": amount,
      "reference": 'Y-Note Test',
      "lang": "en",
      "return_url": orangeMoneyModel.value.returnUrl!.toString(),
      "cancel_url": orangeMoneyModel.value.cancelUrl!.toString(),
      "notif_url": orangeMoneyModel.value.notifUrl!.toString(),
    };

    var response = await http.post(
      Uri.parse(apiUrl),
      headers: <String, String>{'Authorization': 'Bearer $accessToken', 'Content-Type': 'application/json', 'Accept': 'application/json'},
      body: json.encode(requestBody),
    );

    // Handle the response
    if (response.statusCode == 201) {
      Map<String, dynamic> responseData = jsonDecode(response.body);
      if (responseData['message'] == 'OK') {
        payToken = responseData['pay_token'];
        return responseData['payment_url'];
      } else {
        return '';
      }
    } else {
      ShowToastDialog.showToast("Something went wrong, please contact admin.");
      return '';
    }
  }

  static reset() {
    accessToken = '';
    payToken = '';
    orderId = '';
    amount = '';
  }

  //XenditPayment
  Future<void> xenditPayment(context, amount) async {
    ShowToastDialog.showLoader("Please wait");
    await createXenditInvoice(amount: amount).then((model) async {
      if (model.id != null) {
        final result = await Get.to(() => XenditScreen(
              initialUrl: model.invoiceUrl ?? '',
              transId: model.id ?? '',
              apiKey: xenditModel.value.apiKey!.toString(),
            ));

        if (result == true) {
          ShowToastDialog.closeLoader();
          ShowToastDialog.showToast("Payment Successful!!");
          placeOrder();
        } else {
          ShowToastDialog.closeLoader();
          ShowToastDialog.showToast("Payment Failed or Cancelled!");
        }
      }
      ShowToastDialog.closeLoader();
    });
  }

  Future<XenditModel> createXenditInvoice({required var amount}) async {
    const url = 'https://api.xendit.co/v2/invoices';
    var headers = {
      'Content-Type': 'application/json',
      'Authorization': generateBasicAuthHeader(xenditModel.value.apiKey!.toString()),
      // 'Cookie': '__cf_bm=yERkrx3xDITyFGiou0bbKY1bi7xEwovHNwxV1vCNbVc-1724155511-1.0.1.1-jekyYQmPCwY6vIJ524K0V6_CEw6O.dAwOmQnHtwmaXO_MfTrdnmZMka0KZvjukQgXu5B.K_6FJm47SGOPeWviQ',
    };

    final body = jsonEncode({
      'external_id': const Uuid().v1(),
      'amount': amount,
      'payer_email': 'customer@domain.com',
      'description': 'Test - VA Successful invoice payment',
      'currency': 'IDR', //IDR, PHP, THB, VND, MYR
    });

    try {
      final response = await http.post(Uri.parse(url), headers: headers, body: body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        XenditModel model = XenditModel.fromJson(jsonDecode(response.body));
        return model;
      } else {
        return XenditModel();
      }
    } catch (e) {
      return XenditModel();
    }
  }

  bool isSelectedDateRestaurantOpen({required DateTime selectedDateTime}) {
    bool isOpen = false;
    final now = selectedDateTime;
    var day = DateFormat('EEEE', 'en_US').format(now);
    var date = DateFormat('dd-MM-yyyy').format(now);
    for (var element in vendorModel.value.workingHours!) {
      if (day == element.day.toString()) {
        if (element.timeslot!.isNotEmpty) {
          for (var element in element.timeslot!) {
            var start = DateFormat("dd-MM-yyyy HH:mm").parse("$date ${element.from}");
            var end = DateFormat("dd-MM-yyyy HH:mm").parse("$date ${element.to}");
            if (isCurrentDateInRange(start, end)) {
              isOpen = true;
            }
          }
        }
      }
    }
    return isOpen;
  }

  Future<void> mtnMomoMakePayment({required String amount}) async {
    ShowToastDialog.showLoader("Please wait..");
    try {
      var paymentURL = await MtnMomoController.apiuserAPI(mtnMomo: mtnMomoModel.value);
      if (paymentURL != '') {
        ShowToastDialog.closeLoader();
        Get.to(MtnPaymentScreen(
          mtnMomoSettingData: mtnMomoModel.value,
          amount: double.parse(amount),
          currency: 'EUR',
        ))?.then((value) {
          if (value) {
            ShowToastDialog.showToast("Payment Successful!!");
            placeOrder();
          } else {
            ShowToastDialog.showToast("Payment UnSuccessful!!");
          }
        });
      } else {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("Payment UnSuccessful!!");
      }
    } catch (e, s) {
      ShowToastDialog.closeLoader();
      log("$e \n$s");
      ShowToastDialog.showToast("exception:$e \n$s");
    }
  }

  Future<void> cashFreeMakePayment({required BuildContext context, required String amount, required String paymentDesc}) async {
    ShowToastDialog.showLoader("Please wait");
    await CashfreeService()
        .createPaymentLink(cashfree: cashfreeModel.value, userModel: userModel.value, amount: double.parse(double.parse(amount).toStringAsFixed(2)), paymentDesc: paymentDesc)
        .then((result) {
      if (result != null) {
        Get.to(WebUrlServiceScreen(initialURl: result))?.then((value) {
          ShowToastDialog.closeLoader();
          if (value) {
            ShowToastDialog.showToast("Payment Successful!!");
            placeOrder();
          } else {
            ShowToastDialog.showToast("Payment UnSuccessful!!");
          }
        });
        // final bool isDone = await Navigator.push(context, MaterialPageRoute(builder: (context) => MercadoPagoScreen(initialURl: result['response']['init_point'])));
      } else {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("Error while transaction!");
      }
    });
  }

  Future<void> makeInstamojoPayment({required String amount, required String paymentDesc}) async {
    try {
      ShowToastDialog.showLoader("Please wait");
      final token = await InstamojoService.getAccessToken(instamojoModel: instamojoModel.value);
      log("token :: $token");
      if (token == null) {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("Unable to initialize payment, credentials are invalid or not authorized. Please check credentials, environment (sandbox/live), and account region.");
        throw Exception("Token is null");
      }

      final paymentUrl = await InstamojoService.createPaymentRequest(
        accessToken: token,
        amount: double.parse(amount).toStringAsFixed(2),
        purpose: paymentDesc,
      );

      if (paymentUrl != null && paymentUrl != 'null') {
        Get.to(WebUrlServiceScreen(initialURl: paymentUrl))?.then((value) {
          ShowToastDialog.closeLoader();
          if (value) {
            ShowToastDialog.showToast("Payment Successful!!");
            placeOrder();
          } else {
            ShowToastDialog.showToast("Payment UnSuccessful!!");
          }
        });
      } else {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("Unable to initialize payment, credentials are invalid or not authorized. Please check credentials, environment (sandbox/live), and account region.");
      }
    } catch (e) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Unable to initialize payment, credentials are invalid or not authorized. Please check credentials, environment (sandbox/live), and account region.");
      print("Payment Error: $e");
    }
  }

  /// Foloosi — Pawanveg par band hai (25 Aug 2026)
  ///
  /// Foloosi Sanyukt Arab Amirat (UAE) ka payment gateway hai. Purana code
  /// yahan seedha `"country": "ARE", "currencyCode": "AED"` bhejta tha — yaani
  /// Bharat mein iska koi kaam tha hi nahi. Live Firestore par
  /// `settings/foloosiSettings` document **hai hi nahi**, isliye grahak ko ye
  /// vikalp kabhi dikha bhi nahi.
  ///
  /// **Hataane ki asli wajah:** Play Store ne 24 Aug 2026 ko chetavni di —
  /// *"Your app could crash on 16 KB devices"*. Foloosi ka SDK apne saath teen
  /// aur libraries kheench laata tha — SEON (`libnatdet`, `libpgs`, `libseon`,
  /// `libseon2`), RootBeer (`libtoolChecker`) aur Facebook Fresco
  /// (`libimagepipeline` waghairah) — jo naye 16 KB page wale Android phone ke
  /// hisaab se bani hi nahi hain.
  ///
  /// Pawanveg par paisa sirf Razorpay se aata hai.
  ///
  /// Screen ka code jaisa tha waisa hi hai; usme Foloosi ka button `enable`
  /// flag par chhupa rehta hai. Ye method sirf isliye zinda hai taaki wo code
  /// bina toote chalta rahe.
  Future<void> makeFoloosiPayment({required String amount, required String paymentDesc}) async {
    ShowToastDialog.showToast("Foloosi is not available right now");
  }

  Future<void> makePayMongoPayment({required String amount, required String paymentDesc}) async {
    try {
      ShowToastDialog.showLoader("Please wait");
      if (payMongoModel.value.secretKey == '') {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("PayMongo secret key is missing or invaild.");
        return;
      }
      PayMongoService service = PayMongoService();
      service.secretKey = payMongoModel.value.secretKey ?? '';

      final intentRes = await service.createPaymentIntent(amount: amount);

      String intentId = intentRes["data"]["id"];
      String clientKey = intentRes["data"]["attributes"]["client_key"];

      final methodRes = await service.createPaymentMethodGCash(userModel: userModel.value);
      String paymentMethodId = methodRes["data"]["id"];

      final attachRes = await service.attachPaymentMethod(
        intentId: intentId,
        paymentMethodId: paymentMethodId,
        clientKey: clientKey,
      );

      String redirectUrl = attachRes["data"]["attributes"]["next_action"]["redirect"]["url"];

      Get.to(WebUrlServiceScreen(initialURl: redirectUrl))!.then((value) {
        ShowToastDialog.closeLoader();
        if (value) {
          ShowToastDialog.closeLoader();
          ShowToastDialog.showToast("Payment Successful!!");
          placeOrder();
        } else {
          ShowToastDialog.closeLoader();
          ShowToastDialog.showToast("Payment UnSuccessful!!");
        }
      });
    } catch (e) {
      ShowToastDialog.closeLoader();
      print("Payment Error: $e");
    }
  }
}
