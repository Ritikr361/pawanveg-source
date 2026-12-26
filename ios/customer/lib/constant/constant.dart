import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geocoding/geocoding.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/models/admin_commission.dart';
import 'package:customer/models/cart_product_model.dart';
import 'package:customer/models/coupon_model.dart';
import 'package:customer/models/currency_model.dart';
import 'package:customer/models/email_template_model.dart';
import 'package:customer/models/free_delivery_model.dart';
import 'package:customer/models/language_model.dart';
import 'package:customer/models/mail_setting.dart';
import 'package:customer/models/order_model.dart';
import 'package:customer/models/platform_fee_model.dart';
import 'package:customer/models/tax_model.dart';
import 'package:customer/models/user_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/models/zone_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/widget/khana_loader.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/preferences.dart';
import 'package:customer/widget/permission_dialog.dart';
import 'package:customer/widget/place_picker/selected_location_model.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

RxList<CartProductModel> cartItem = <CartProductModel>[].obs;

class Constant {
  static String userRoleDriver = 'driver';
  static String userRoleCustomer = 'customer';
  static String userRoleVendor = 'vendor';

  static ShippingAddress selectedLocation = ShippingAddress();
  static UserModel? userModel;
  // ---------------------------------------------------------------------
  //  Panel ka pata (yahin se online payment ka order banta hai)
  //
  //  Pehle yahan "https://foodie.siswebapp.com/" tha - CodeCanyon ka DEMO
  //  server, hamara nahi. Isi wajah se online payment kaam nahi karta tha,
  //  aur hamari Razorpay key + SECRET ek anjaan server tak ja rahe the.
  //
  //  Ab ye SOURCE MEIN LIKHA HUA NAHI hai - build ke waqt diya jaata hai:
  //
  //    flutter build apk --dart-define=PANEL_URL=https://admin.pawanveg.in/
  //
  //  Kuch na do to is computer ka local panel chalta hai (LAN par), jo
  //  test ke liye theek hai.
  //
  //  AISA KYUN: pehle ye seedha yahan likha hota tha. Nateeja - jab bhi
  //  kisi ko APK banani hoti, use YAAD rakhna padta ki teeno app mein ye
  //  line badalni hai. Ek baar bhool jaao aur dukaan/driver ke phone par
  //  payment chup-chaap band ho jaata hai, kyunki wo is PC ke LAN pate par
  //  jaate rehte hain. Ab ye galti mumkin hi nahi - build ke waqt jo diya
  //  wahi lagta hai, aur na dene par app khud chetavni deta hai (neeche).
  // ---------------------------------------------------------------------
  static const globalUrl = String.fromEnvironment(
    'PANEL_URL',
    defaultValue: 'http://192.168.1.10:8010/',
  );

  /// Panel ka pata abhi bhi is computer/LAN par hai?
  ///
  /// Aisa APK kisi dukaan ya driver ko de diya to unke phone par online
  /// payment kaam KAREGA HI NAHI - unka phone hamare ghar ke WiFi par nahi
  /// hota. App shuru hote hi iski chetavni log mein aati hai (main.dart).
  static bool get panelKaPataLocalHai =>
      globalUrl.contains('192.168.') ||
      globalUrl.contains('10.0.2.2') ||
      globalUrl.contains('localhost') ||
      globalUrl.contains('127.0.0.1');

  static bool isZoneAvailable = false;
  static ZoneModel? selectedZone;

  static String theme = "theme_1";
  static String mapAPIKey = "";
  static String placeHolderImage = "";

  static String senderId = '347811382179';
  static String jsonNotificationFileURL = '';

  static bool isCashbackActive = false;
  static String defaultCountryCode = '';

  static String radius = "50";
  static String driverRadios = "50";
  static String distanceType = "km";

  static String placeholderImage = "";
  static String googlePlayLink = "";
  static String appStoreLink = "";
  static String appVersion = "";
  static String websiteUrl = "";
  static String termsAndConditions = "";
  static String privacyPolicy = "";
  static String supportURL = "";
  static String minimumAmountToDeposit = "0.0";
  static String minimumAmountToWithdrawal = "0.0";
  static String? referralAmount = "0.0";
  static bool? walletSetting = true;
  static bool? storyEnable = true;
  static bool? specialDiscountOffer = true;
  static String? taxScope = '';

  static const String orderPlaced = "Order Placed";
  static const String orderAccepted = "Order Accepted";
  static const String orderRejected = "Order Rejected";
  static const String orderCancelled = "Order Cancelled";
  static const String customerCancelled = "customer_cancelled";
  static const String driverPending = "Driver Pending";
  static const String driverAccepted = "Driver Accepted";
  static const String driverRejected = "Driver Rejected";
  static const String orderShipped = "Order Shipped";
  static const String orderInTransit = "In Transit";
  static const String orderCompleted = "Order Completed";

  static String currentLangCode = 'en';
  static String localisationType = "Deepl"; // AI/ML or Deepl
  static String apiKeyOfDeepl = ""; // AI/ML or Deepl

  static CurrencyModel? currencyModel;
  static PlatformFeeModel? platformFeeModel;
  static AdminCommission? adminCommission;
  static List<VendorModel>? restaurantList = [];

  // Tax kis desh ka lagega — ye ab settings se aata hai (globalSettings.taxCountry).
  // Pehle ye customer ke GPS se, reverse-geocoding karke nikala jaata tha. Us
  // tareeke mein net slow ho, GPS band ho ya Google ki service jawab na de to
  // desh pata hi nahi chalta tha, tax ki list khaali reh jaati thi, aur order
  // BINA KISI TAX ke chala jaata tha — bina kisi ko bataye.
  static String taxCountry = "";

  // Agar tax load hi na ho paye to ye true ho jata hai. Aise mein order rok
  // dete hain, taaki galti se bina tax ka order na chala jaye.
  static bool taxLoadFailed = false;

  static List<TaxModel>? taxProductList = [];
  static List<TaxModel>? orderProductTaxList = [];
  static List<TaxModel>? driverDeliveryTaxList = [];
  static List<TaxModel>? packagingTaxList = [];
  static List<TaxModel>? platformTaxList = [];

  static bool isSubscriptionModelApplied = false;
  static bool packagingChargeEnable = false;

  static bool isDineInEnable = false;

  static String getTaxDisplayText(List<TaxModel>? taxes) {
    if (taxes == null || taxes.isEmpty) return '';

    return taxes.map((tax) {
      if (tax.type == "fix") {
        return "${tax.title} (${Constant.amountShow(amount: tax.tax)})";
      } else {
        return "${tax.title} (${tax.tax}%)";
      }
    }).join(', ');
  }

  /// Android ka `placemark.name` aksar Google ka **Plus Code** deta hai
  /// (jaise "QH6W+XMQ"). Grahak ko usse kuch pata nahi chalta, isliye pate
  /// mein use nahi dikhate.
  static bool isPlusCode(String? value) {
    if (value == null) return false;
    return RegExp(r'^[A-Za-z0-9]{4,8}\+[A-Za-z0-9]{2,3}$').hasMatch(value.trim());
  }

  /// Ek hi jagah se pata banta hai — pehle ye saat jagah alag-alag likha tha
  /// aur har jagah Plus Code ghus jaata tha.
  static String addressFromPlacemark(Placemark placeMark) {
    final List<String> parts = [];
    void add(String? v) {
      final String t = (v ?? '').trim();
      if (t.isEmpty || isPlusCode(t) || parts.contains(t)) return;
      parts.add(t);
    }

    add(placeMark.name);
    add(placeMark.thoroughfare);
    add(placeMark.subLocality);
    add(placeMark.locality);
    add(placeMark.administrativeArea);
    add(placeMark.postalCode);
    add(placeMark.country);
    return parts.join(', ');
  }

  static String formatAddress({required SelectedLocationModel selectedLocation}) {
    List<String> parts = [];

    if (selectedLocation.address!.name != null && selectedLocation.address!.name!.isNotEmpty && !isPlusCode(selectedLocation.address!.name)) {
      parts.add(selectedLocation.address!.name!);
    }
    if (selectedLocation.address!.subThoroughfare != null && selectedLocation.address!.subThoroughfare!.isNotEmpty) parts.add(selectedLocation.address!.subThoroughfare!);
    if (selectedLocation.address!.thoroughfare != null && selectedLocation.address!.thoroughfare!.isNotEmpty) parts.add(selectedLocation.address!.thoroughfare!);
    if (selectedLocation.address!.subLocality != null && selectedLocation.address!.subLocality!.isNotEmpty) parts.add(selectedLocation.address!.subLocality!);
    if (selectedLocation.address!.locality != null && selectedLocation.address!.locality!.isNotEmpty) parts.add(selectedLocation.address!.locality!);
    if (selectedLocation.address!.subAdministrativeArea != null && selectedLocation.address!.subAdministrativeArea!.isNotEmpty) {
      parts.add(selectedLocation.address!.subAdministrativeArea!);
    }
    if (selectedLocation.address!.administrativeArea != null && selectedLocation.address!.administrativeArea!.isNotEmpty) parts.add(selectedLocation.address!.administrativeArea!);
    if (selectedLocation.address!.postalCode != null && selectedLocation.address!.postalCode!.isNotEmpty) parts.add(selectedLocation.address!.postalCode!);
    if (selectedLocation.address!.country != null && selectedLocation.address!.country!.isNotEmpty) parts.add(selectedLocation.address!.country!);

    return parts.join(', ');
  }

  static MailSettings? mailSettings;
  static String walletTopup = "wallet_topup";
  static String newVendorSignup = "new_vendor_signup";
  static String payoutRequestStatus = "payout_request_status";
  static String payoutRequest = "payout_request";

  static String newOrderPlacedd = "new_order_placed";
  static String newOrderPlaced = "order_placed";
  static String scheduleOrder = "schedule_order";
  static String dineInPlaced = "dinein_placed";
  static String dineInCanceled = "dinein_canceled";
  static String dineinAccepted = "dinein_accepted";
  static String restaurantRejected = "restaurant_rejected";
  static String driverCompleted = "driver_completed";
  static String restaurantAccepted = "restaurant_accepted";
  static String takeawayCompleted = "takeaway_completed";

  static String selectedMapType = 'google';
  static String? mapType = "inappmap";

  static String? we = "google";

  static bool? isEnabledForCustomer = true;
  static bool isEnableAdsFeature = true;
  static bool isSelfDeliveryFeature = false;

  static FreeDeliveryByAdminModel? freeDeliveryByAdminModel;

  static String? adminType = "admin";

  static String amountShow({required String? amount}) {
    final value = (amount == null || amount == "null" || amount.isEmpty) ? 0.0 : double.parse(amount);
    final formatted = value.toStringAsFixed(currencyModel?.decimalDigits ?? 0);
    final symbol = currencyModel?.symbol ?? '';

    return currencyModel?.symbolAtRight == true ? '$formatted $symbol' : '$symbol $formatted';
  }

  static Color statusColor({required String? status}) {
    if (status == orderPlaced) {
      return AppThemeData.secondary300;
    } else if (status == orderAccepted || status == orderCompleted) {
      return AppThemeData.success400;
    } else if (status == orderRejected || status == orderCancelled) {
      return AppThemeData.danger300;
    } else {
      return AppThemeData.warning300;
    }
  }

  static Color statusText({required String? status}) {
    if (status == orderPlaced) {
      return AppThemeData.grey50;
    } else if (status == orderAccepted || status == orderCompleted) {
      return AppThemeData.grey50;
    } else if (status == orderRejected) {
      return AppThemeData.grey50;
    } else {
      return AppThemeData.grey900;
    }
  }

  static String productCommissionPrice(VendorModel vendorModel, String price) {
    String commission = "0";
    if (adminCommission!.isEnabled == true) {
      if (vendorModel.adminCommission == null) {
        if (adminCommission!.commissionType!.toLowerCase() == "Percent".toLowerCase() || adminCommission!.commissionType?.toLowerCase() == "Percentage".toLowerCase()) {
          commission = (double.parse(price) + (double.parse(price) * double.parse(adminCommission!.amount.toString()) / 100)).toString();
        } else {
          commission = (double.parse(price) + double.parse(adminCommission!.amount.toString())).toString();
        }
      } else {
        if (vendorModel.adminCommission!.commissionType!.toLowerCase() == "Percent".toLowerCase() || vendorModel.adminCommission!.commissionType?.toLowerCase() == "Percentage".toLowerCase()) {
          commission = (double.parse(price) + (double.parse(price) * double.parse(vendorModel.adminCommission!.amount.toString()) / 100)).toString();
        } else {
          commission = (double.parse(price) + double.parse(vendorModel.adminCommission!.amount.toString())).toString();
        }
      }
    } else {
      commission = price;
    }

    return commission;
  }

  static double calculateTax({String? amount, TaxModel? taxModel}) {
    double taxAmount = 0.0;
    if (taxModel != null && taxModel.enable == true) {
      if (taxModel.type == "fix") {
        taxAmount = double.parse(taxModel.tax.toString());
      } else {
        taxAmount = (double.parse(amount.toString()) * double.parse(taxModel.tax!.toString())) / 100;
      }
    }
    return taxAmount;
  }

  static double calculatePlatFormMeModel({PlatformFeeModel? platFromFeeModel}) {
    double taxAmount = 0.0;
    if (platFromFeeModel != null && platFromFeeModel.enable == true) {
      taxAmount = double.parse(platFromFeeModel.amount.toString());
    }
    return taxAmount;
  }

  static double calculateDiscount({String? amount, CouponModel? offerModel}) {
    double taxAmount = 0.0;
    if (offerModel != null) {
      if (offerModel.discountType == "Percentage" || offerModel.discountType == "percentage") {
        taxAmount = (double.parse(amount.toString()) * double.parse(offerModel.discount.toString())) / 100;
      } else {
        taxAmount = double.parse(offerModel.discount.toString());
      }
    }
    return taxAmount;
  }

  static String calculateReview({required String? reviewCount, required String? reviewSum}) {
    // TYPO THA (20 Aug 2026 mein pakda): doosri jaanch bhi `reviewSum` ki hi thi,
    // `reviewCount` ki honi chahiye thi. Jis dukaan/product par reviewSum > 0 par
    // reviewCount 0 ho jaata, wahan shunya se bhaag lagta aur rating "Infinity"
    // dikhti. `tryParse` isliye ki data mein kuch bhi ho, app girni nahi chahiye.
    final double sum = double.tryParse(reviewSum.toString()) ?? 0;
    final double count = double.tryParse(reviewCount.toString()) ?? 0;

    if (sum == 0 || count == 0) {
      return "0";
    }
    return (sum / count).toStringAsFixed(1);
  }

  static const userPlaceHolder = 'assets/images/user_placeholder.png';

  static String getUuid() {
    return const Uuid().v4();
  }

  // 15 Oct 2026: ghoomte gol ki jagah khane wala loader — widget/khana_loader.dart
  static Widget loader() {
    return const KhanaLoader();
  }

  static Widget showEmptyView({required String message}) {
    return Center(
      child: TranslatedText(message, style: const TextStyle(fontFamily: AppThemeData.medium, fontSize: 18)),
    );
  }

  static String getReferralCode() {
    var rng = math.Random();
    return (rng.nextInt(900000) + 100000).toString();
  }

  static String maskingString(String documentId, int maskingDigit) {
    String maskedDigits = documentId;
    for (int i = 0; i < documentId.length - maskingDigit; i++) {
      maskedDigits = maskedDigits.replaceFirst(documentId[i], "*");
    }
    return maskedDigits;
  }

  String? validateRequired(String? value, String type) {
    if (value!.isEmpty) {
      return '$type required';
    }
    return null;
  }

  String? validateEmail(String? value) {
    String pattern = r'^(([^<>()[\]\\.,;:\s@\"]+(\.[^<>()[\]\\.,;:\s@\"]+)*)|(\".+\"))@((\[[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\])|(([a-zA-Z\-0-9]+\.)+[a-zA-Z]{2,}))$';
    RegExp regExp = RegExp(pattern);
    if (value == null || value.isEmpty) {
      return "Email is Required";
    } else if (!regExp.hasMatch(value)) {
      return "Invalid Email";
    } else {
      return null;
    }
  }

  static String getDistance({required String lat1, required String lng1, required String lat2, required String lng2}) {
    double distance;
    double distanceInMeters = Geolocator.distanceBetween(
      double.parse(lat1),
      double.parse(lng1),
      double.parse(lat2),
      double.parse(lng2),
    );
    if (distanceType == "miles") {
      distance = distanceInMeters / 1609;
    } else {
      distance = distanceInMeters / 1000;
    }
    return distance.toStringAsFixed(2);
  }

  bool hasValidUrl(String? value) {
    String pattern = r'(http|https)://[\w-]+(\.[\w-]+)+([\w.,@?^=%&amp;:/~+#-]*[\w@?^=%&amp;/~+#-])?';
    RegExp regExp = RegExp(pattern);
    if (value == null || value.isEmpty) {
      return false;
    } else if (!regExp.hasMatch(value)) {
      return false;
    }
    return true;
  }

  static Future<String> uploadUserImageToFireStorage(File image, String filePath, String fileName) async {
    Reference upload = FirebaseStorage.instance.ref().child('$filePath/$fileName');
    UploadTask uploadTask = upload.putFile(image);
    var downloadUrl = await (await uploadTask.whenComplete(() {})).ref.getDownloadURL();
    return downloadUrl.toString();
  }

  // Grahak kabhi dukaan ko seedha call na kare — har dikkat PawanVeg ki
  // helpline par aaye, taaki madad hamari taraf se ho (Sachin, 8 Oct 2026).
  static const String helplineNumber = '+918989161188';

  static Future<void> makePhoneCall(String phoneNumber) async {
    final Uri launchUri = Uri(
      scheme: 'tel',
      path: phoneNumber,
    );
    await launchUrl(launchUri);
  }

  launchURL(Uri url) async {
    if (!await launchUrl(
      url,
      mode: LaunchMode.externalApplication,
    )) {
      throw Exception('Could not launch $url');
    }
  }

  Future<Uint8List> getBytesFromAsset(String path, int width) async {
    ByteData data = await rootBundle.load(path);
    ui.Codec codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: width);
    ui.FrameInfo fi = await codec.getNextFrame();
    return (await fi.image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  }

  static Future<TimeOfDay?> selectTime(context) async {
    FocusScope.of(context).requestFocus(FocusNode()); //remove focus
    TimeOfDay? newTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (newTime != null) {
      return newTime;
    }
    return null;
  }

  static Future<DateTime?> selectDate(context) async {
    DateTime? pickedDate = await showDatePicker(
        context: context,
        builder: (context, child) {
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: AppThemeData.primary300, // header background color
                onPrimary: AppThemeData.grey900, // header text color
                onSurface: AppThemeData.grey900, // body text color
              ),
              textButtonTheme: TextButtonThemeData(
                style: TextButton.styleFrom(
                  foregroundColor: AppThemeData.grey900, // button text color
                ),
              ),
            ),
            child: child!,
          );
        },
        initialDate: DateTime.now(),
        //get today's date
        firstDate: DateTime(2000),
        //DateTime.now() - not to allow to choose before today.
        lastDate: DateTime(2101));
    return pickedDate;
  }

  static int calculateDifference(DateTime date) {
    DateTime now = DateTime.now();
    return DateTime(date.year, date.month, date.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  static String timestampToDate(Timestamp timestamp) {
    DateTime dateTime = timestamp.toDate();
    return DateFormat('MMM dd,yyyy').format(dateTime);
  }

  static String dateAndTimeFormatTimestamp(Timestamp? timestamp) {
    var format = DateFormat('dd MMM yyyy hh:mm aa'); // <- use skeleton here
    return format.format(timestamp!.toDate());
  }

  static String timestampToDateTime(Timestamp timestamp) {
    DateTime dateTime = timestamp.toDate();
    return DateFormat('MMM dd,yyyy hh:mm aa').format(dateTime);
  }

  static String timestampToDateTime2(Timestamp timestamp) {
    DateTime dateTime = timestamp.toDate();
    return DateFormat('EEE MMM d yyyy').format(dateTime);
  }

  static String timestampToTime(Timestamp timestamp) {
    DateTime dateTime = timestamp.toDate();
    return DateFormat('hh:mm aa').format(dateTime);
  }

  static String timestampToDateChat(Timestamp timestamp) {
    DateTime dateTime = timestamp.toDate();
    return DateFormat('dd/MM/yyyy').format(dateTime);
  }

  static DateTime stringToDate(String openDineTime) {
    return DateFormat('HH:mm').parse(DateFormat('HH:mm').format(DateFormat("hh:mm a").parse((Intl.getCurrentLocale() == "en_US") ? openDineTime : openDineTime.toLowerCase())));
  }

  static LanguageModel getLanguage() {
    final String user = Preferences.getString(Preferences.languageCodeKey);
    Map<String, dynamic> userMap = jsonDecode(user);
    return LanguageModel.fromJson(userMap);
  }

  static String orderId({String orderId = ''}) {
    return "#${(orderId).substring(orderId.length - 10)}";
  }

  static checkPermission({required BuildContext context, required Function() onTap}) async {
    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      ShowToastDialog.showToast("You have to allow location permission to use your location");
    } else if (permission == LocationPermission.deniedForever) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return const PermissionDialog();
        },
      );
    } else {
      onTap();
    }
  }

  static bool isPointInPolygon(LatLng point, List<GeoPoint> polygon) {
    int crossings = 0;
    for (int i = 0; i < polygon.length; i++) {
      int next = (i + 1) % polygon.length;
      if (polygon[i].latitude <= point.latitude && polygon[next].latitude > point.latitude || polygon[i].latitude > point.latitude && polygon[next].latitude <= point.latitude) {
        double edgeLong = polygon[next].longitude - polygon[i].longitude;
        double edgeLat = polygon[next].latitude - polygon[i].latitude;
        double interpol = (point.latitude - polygon[i].latitude) / edgeLat;
        if (point.longitude < polygon[i].longitude + interpol * edgeLong) {
          crossings++;
        }
      }
    }
    return (crossings % 2 != 0);
  }

  static final smtpServer = SmtpServer(mailSettings!.host.toString(),
      username: mailSettings!.userName.toString(), password: mailSettings!.password.toString(), port: 465, ignoreBadCertificate: false, ssl: true, allowInsecure: true);

  static Future<void> sendMail({String? subject, String? body, bool? isAdmin = false, List<dynamic>? recipients}) async {
    // Create our message.
    if (mailSettings != null) {
      if (isAdmin == true) {
        recipients!.add(mailSettings!.userName.toString());
      }
      final message = Message()
        ..from = Address(mailSettings!.userName.toString(), mailSettings!.fromName.toString())
        ..recipients = recipients!
        ..subject = subject
        ..text = body
        ..html = body;

      try {
        final sendReport = await send(message, smtpServer);
        print('Message sent: $sendReport');
      } on MailerException catch (e) {
        print(e);
        print('Message not sent.');
        for (var p in e.problems) {
          print('Problem: ${p.code}: ${p.msg}');
        }
      }
    }

    // var connection = PersistentConnection(smtpServer);
    //
    // // Send the first message
    // await connection.send(message);
  }

  static Uri createCoordinatesUrl(double latitude, double longitude, [String? label]) {
    Uri uri;
    if (kIsWeb) {
      uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$latitude,$longitude'});
    } else if (Platform.isAndroid) {
      var query = '$latitude,$longitude';
      if (label != null) query += '($label)';
      uri = Uri(scheme: 'geo', host: '0,0', queryParameters: {'q': query});
    } else if (Platform.isIOS) {
      var params = {'ll': '$latitude,$longitude'};
      if (label != null) params['q'] = label;
      uri = Uri.https('maps.apple.com', '/', params);
    } else {
      uri = Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$latitude,$longitude'});
    }

    return uri;
  }

  static Future<void> sendOrderEmail({required OrderModel orderModel}) async {
    double deliveryCharges = 0.0;
    double deliveryTips = 0.0;
    double subTotal = 0.0;
    double packagingCharge = 0.0;
    double platformFee = 0.0;
    double couponAmount = 0.0;
    double specialDiscountAmount = 0.0;
    double productTaxAmount = 0.0;
    double orderTaxAmount = 0.0;
    double driverDeliveryTaxAmount = 0.0;
    double packagingTaxAmount = 0.0;
    double platformTaxAmount = 0.0;
    double totalTaxAmount = 0.0;
    double totalAmountData = 0.0;

    for (var element in orderModel.products!) {
      final double price = (double.parse(element.discountPrice.toString()) > 0) ? double.parse(element.discountPrice.toString()) : double.parse(element.price.toString());

      final double qty = double.parse(element.quantity.toString());
      final double extras = double.parse(element.extrasPrice.toString());

      subTotal += (price * qty) + (extras * qty);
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

    /// ---------------- OTHER CHARGES ----------------
    deliveryCharges = double.parse(orderModel.deliveryCharge.toString());

    deliveryTips = double.parse(orderModel.tipAmount.toString());

    packagingCharge = double.parse(orderModel.vendor!.packagingCharge.toString());

    platformFee = double.parse(orderModel.platformFee ?? '0.0');

    /// ---------------- DELIVERY TAX ----------------
    if (orderModel.takeAway != true && orderModel.vendor?.isSelfDelivery != true) {
      for (var taxElement in orderModel.driverDeliveryTax ?? []) {
        driverDeliveryTaxAmount += Constant.calculateTax(
          amount: deliveryCharges.toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- PACKAGING TAX ----------------
    if (packagingCharge > 0) {
      for (var taxElement in orderModel.packagingTax ?? []) {
        packagingTaxAmount += Constant.calculateTax(
          amount: packagingCharge.toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- PLATFORM TAX ----------------
    if (platformFee > 0) {
      for (var taxElement in orderModel.platformTax ?? []) {
        platformTaxAmount += Constant.calculateTax(
          amount: platformFee.toString(),
          taxModel: taxElement,
        );
      }
    }

    /// ---------------- TOTAL TAX ----------------
    totalTaxAmount = productTaxAmount + orderTaxAmount + driverDeliveryTaxAmount + packagingTaxAmount + platformTaxAmount;

    /// ---------------- FINAL TOTAL ----------------
    totalAmountData = (subTotal - totalDiscount) + totalTaxAmount + (orderModel.isFreeDelivery == false ? deliveryCharges + deliveryTips : 0) + packagingCharge + platformFee;

    EmailTemplateModel? emailTemplateModel = await FireStoreUtils.getEmailTemplates(newOrderPlacedd);

    if (emailTemplateModel != null) {
      String firstHTML = """
       <table style="width: 100%; border-collapse: collapse; border: 1px solid rgb(0, 0, 0);">
    <thead>
        <tr>
            <th style="text-align: left; border: 1px solid rgb(0, 0, 0);">Product Name<br></th>
            <th style="text-align: left; border: 1px solid rgb(0, 0, 0);">Quantity<br></th>
            <th style="text-align: left; border: 1px solid rgb(0, 0, 0);">Price<br></th>
            <th style="text-align: left; border: 1px solid rgb(0, 0, 0);">Extra Item Price<br></th>
            <th style="text-align: left; border: 1px solid rgb(0, 0, 0);">Total<br></th>
        </tr>
    </thead>
    <tbody>
    """;

      String newString = emailTemplateModel.message.toString();
      newString = newString.replaceAll("{username}", "${Constant.userModel!.firstName} ${Constant.userModel!.lastName}");
      newString = newString.replaceAll("{orderid}", orderModel.id.toString());
      newString = newString.replaceAll("{date}", DateFormat('yyyy-MM-dd').format(orderModel.createdAt!.toDate()));
      newString = newString.replaceAll(
        "{address}",
        orderModel.address?.getFullAddress() ?? '',
      );
      newString = newString.replaceAll(
        "{paymentmethod}",
        orderModel.paymentMethod.toString(),
      );

      double total = 0.0;
      double specialDiscount = 0.0;
      double discount = 0.0;

      String specialLabel = '(${orderModel.specialDiscount!['special_discount_label']}${orderModel.specialDiscount!['specialType'] == "amount" ? currencyModel!.symbol : "%"})';
      List<String> htmlList = [];

      for (var element in orderModel.products!) {
        if (element.extrasPrice != null && element.extrasPrice!.isNotEmpty && double.parse(element.extrasPrice!) != 0.0) {
          total += double.parse(element.quantity.toString()) * double.parse(element.extrasPrice!);
        }
        total += double.parse(element.quantity.toString()) * double.parse(element.price.toString());

        List<dynamic>? addon = element.extras;
        String extrasDisVal = '';
        for (int i = 0; i < addon!.length; i++) {
          extrasDisVal += '${addon[i].toString().replaceAll("\"", "")} ${(i == addon.length - 1) ? "" : ","}';
        }
        String product = """
        <tr>
            <td style="width: 20%; border-top: 1px solid rgb(0, 0, 0);">${element.name}</td>
            <td style="width: 20%; border: 1px solid rgb(0, 0, 0);" rowspan="2">${element.quantity}</td>
            <td style="width: 20%; border: 1px solid rgb(0, 0, 0);" rowspan="2">${amountShow(amount: (double.parse(element.discountPrice.toString()) > 0.0 ? element.discountPrice : element.price.toString()))}</td>
            <td style="width: 20%; border: 1px solid rgb(0, 0, 0);" rowspan="2">${amountShow(amount: element.extrasPrice.toString())}</td>
            <td style="width: 20%; border: 1px solid rgb(0, 0, 0);" rowspan="2">${amountShow(amount: ((double.parse(element.quantity.toString()) * double.parse(element.extrasPrice!) + (double.parse(element.quantity.toString()) * (double.parse((double.parse(element.discountPrice.toString()) > 0.0 ? element.discountPrice! : element.price!))))).toString()))}</td>
        </tr>
        <tr>
            <td style="width: 20%;">${extrasDisVal.isEmpty ? "" : "Extra Item : $extrasDisVal"}</td>
        </tr>
    """;
        htmlList.add(product);
      }

      if (orderModel.specialDiscount!.isNotEmpty) {
        specialDiscount = double.parse(orderModel.specialDiscount!['special_discount'].toString());
      }

      if (orderModel.couponId != null && orderModel.couponId!.isNotEmpty) {
        discount = double.parse(orderModel.discount.toString());
      }

      List<String> taxHtmlList = [];
      if (orderModel.taxScope == 'product') {
        for (var element in orderModel.taxSetting ?? []) {
          if (element.scope == 'product') {
            String taxHtml =
                """<span style="font-size: 1rem;">${element.title} ${'Tax on item total'}: ${amountShow(amount: calculateTax(amount: (total - discount - specialDiscount).toString(), taxModel: element).toString())}</span>""";
            taxHtmlList.add(taxHtml);
          }
        }
      }
      if (orderModel.taxScope == "product") {
        String taxHtml = """<br><span style="font-size: 1rem;">${'Tax on item total'}: ${amountShow(amount: productTaxAmount.toString())}</span>""";
        taxHtmlList.add(taxHtml);
      }

      if (orderModel.taxScope == "order") {
        String taxHtml = """<br><span style="font-size: 1rem;">${'Tax on Order Total'}: ${amountShow(amount: orderTaxAmount.toString())}</span>""";
        taxHtmlList.add(taxHtml);
      }

      if (deliveryCharges > 0.0) {
        for (var element in orderModel.driverDeliveryTax ?? []) {
          if (element.scope == 'delivery') {
            String taxHtml =
                """<br><span style="font-size: 1rem;">${element.title} ${'Tax on Delivery Fee'}: ${amountShow(amount: calculateTax(amount: (orderModel.deliveryCharge).toString(), taxModel: element).toString())}</span>""";
            taxHtmlList.add(taxHtml);
          }
        }
      }

      if (packagingCharge > 0.0) {
        for (var element in orderModel.packagingTax ?? []) {
          if (element.scope == 'packaging') {
            String taxHtml =
                """<br><span style="font-size: 1rem;">${element.title} ${'Tax on Packaging Fee'}: ${amountShow(amount: calculateTax(amount: (packagingCharge).toString(), taxModel: element).toString())}</span>""";
            taxHtmlList.add(taxHtml);
          }
        }
      }
      if (platformFee > 0.0) {
        for (var element in orderModel.platformTax ?? []) {
          if (element.scope == 'platform') {
            String taxHtml =
                """<br><span style="font-size: 1rem;">${element.title} ${'Tax on Platform Fee'}: ${amountShow(amount: calculateTax(amount: (platformFee).toString(), taxModel: element).toString())}</span>""";
            taxHtmlList.add(taxHtml);
          }
        }
      }
      taxHtmlList.add("""<br><span style="font-size: 1rem;"> Total Tax: ${amountShow(amount: totalTaxAmount.toString())}</span>""");

      newString = newString.replaceAll("{subtotal}", amountShow(amount: subTotal.toString()));
      newString = newString.replaceAll("{coupon}", orderModel.couponId ?? '');
      newString = newString.replaceAll("{discountamount}", amountShow(amount: orderModel.discount.toString()));
      newString = newString.replaceAll("{specialcoupon}", specialLabel);
      newString = newString.replaceAll("{specialdiscountamount}", amountShow(amount: specialDiscount.toString()));
      newString = newString.replaceAll("{shippingcharge}", amountShow(amount: deliveryCharges.toString()));
      newString = newString.replaceAll("{packagingcharge}", amountShow(amount: packagingCharge.toString()));
      newString = newString.replaceAll("{platformcharge}", amountShow(amount: platformFee.toString()));
      newString = newString.replaceAll("{tipamount}", amountShow(amount: deliveryTips.toString()));
      newString = newString.replaceAll("{totalAmount}", amountShow(amount: totalAmountData.toString()));

      String tableHTML = htmlList.join();
      String lastHTML = "</tbody></table>";
      newString = newString.replaceAll("{productdetails}", firstHTML + tableHTML + lastHTML);
      newString = newString.replaceAll("{taxdetails}", taxHtmlList.join());
      newString = newString.replaceAll("{newwalletbalance}.", amountShow(amount: Constant.userModel!.walletAmount.toString()));

      String subjectNewString = emailTemplateModel.subject.toString();
      subjectNewString = subjectNewString.replaceAll("{orderid}", orderModel.id.toString());

      await sendMail(subject: subjectNewString, isAdmin: emailTemplateModel.isSendToAdmin, body: newString, recipients: [Constant.userModel!.email]);
    }
  }

  double calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const R = 6371; // Earth's radius in km
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) + cos(_degToRad(lat1)) * cos(_degToRad(lat2)) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return R * c;
  }

  double _degToRad(double deg) => deg * (pi / 180);

  /// Delivery kitni der mein — grahak sabse pehle yahi dekhta hai.
  ///
  /// Do hisse jodte hain: dukaan ko khaana banane mein lagne wala waqt, aur
  /// raaste ka waqt. Raaste ki chaal **20 km/h** rakhi hai (sheher ke andar
  /// scooter ki asli chaal) — pehle yahan 40 tha, wo highway ki chaal hai aur
  /// usse andaza aadha aata tha.
  ///
  /// Aakhir mein 5 ke pahaade par gol karte hain aur ek daayra dete hain,
  /// warna "23.47 minutes" jaisa number aata hai jispar koi bharosa nahi karta.
  static String deliveryEta({required double distanceKm}) {
    const int prepMinutes = 15;
    const double citySpeedKmph = 20;

    if (!distanceKm.isFinite || distanceKm < 0) return "";

    final double total = prepMinutes + (distanceKm / citySpeedKmph) * 60;
    int low = (total / 5).round() * 5;
    if (low < 15) low = 15;
    return "$low-${low + 10} min";
  }

  /// Wahi cheez, par seedha do jagah ke akshanshon se.
  static String deliveryEtaBetween({required String lat1, required String lng1, required String lat2, required String lng2}) {
    try {
      final double km = Geolocator.distanceBetween(
            double.parse(lat1),
            double.parse(lng1),
            double.parse(lat2),
            double.parse(lng2),
          ) /
          1000;
      return deliveryEta(distanceKm: km);
    } catch (_) {
      return "";
    }
  }

  /// "Share app" mein jaane wala sandesh.
  ///
  /// Pehle yahan seedha `googlePlayLink` aur `appStoreLink` jod diye jaate the.
  /// Do dikkat thi: Firestore mein CodeCanyon ke demo value pade rehte the
  /// (`id=com.example.yourapp`) — yaani grahak apne dost ko **toota link**
  /// bhejta tha; aur Pawanveg ki iPhone wali app hai hi nahi, phir bhi
  /// "App Store:" ki khaali line har baar jaati thi.
  ///
  /// Ab jo link khaali ho uski line jaati hi nahi, aur Play ka link na mile to
  /// apne aap asli package se ban jaata hai.
  static String shareAppText() {
    final String play = googlePlayLink.trim().isNotEmpty
        ? googlePlayLink.trim()
        : "https://play.google.com/store/apps/details?id=com.pawanveg.user";
    final String ios = appStoreLink.trim();

    final buffer = StringBuffer("Check out Pawanveg, your ultimate food delivery application!");
    // Apple App Store ki app mein Play Store ka zikr mana hai
    if (!Platform.isIOS) buffer.write("\n\nGoogle Play: $play");
    if (ios.isNotEmpty) buffer.write("\n\nApp Store: $ios");
    return buffer.toString();
  }

  /// Dukaan abhi khuli hai ya nahi
  ///
  /// DO cheezein dekhi jaati hain:
  ///
  /// 1. **Dukaan ka apna switch** (`reststatus`) — dukaan wale ne app se khud
  ///    band kiya hai ya nahi. Ye sabse upar hai: band matlab band, chahe
  ///    working hours kuch bhi kehti hon.
  ///
  ///    Pehle ye field dekha hi nahi jaata tha — sirf working hours chalti
  ///    thi. Matlab dukaan achanak band nahi ki ja sakti thi. Asli dukaan mein
  ///    ye roz hota hai: bheed lag gayi, gas khatam ho gayi, aaj bandh hai.
  ///    Aise mein order aata rehta tha aur cancel karna padta tha.
  ///
  ///    DHYAN: purani dukaanon ke document mein ye field hai hi nahi. Aise
  ///    mein KHULI maana jaata hai — ulta karte to app update hote hi saari
  ///    dukaanein ek saath "band" dikhne lagtin.
  ///
  /// 2. **Working hours** — roz ka time table (pehle se aisa hi tha).
  // ==========================================================================
  //  SCROLL KI SUSTI — 21 Aug 2026
  //
  //  `statusCheckOpenORClose` dukaan ke HAR card par chalta hai (home par 46 baar),
  //  aur sort ke andar bhi. Pehle har call par ye hota tha:
  //    - do naye `DateFormat` object banana (ye khud mehnga hai)
  //    - dono se aaj ki tareekh/din ka text banana
  //    - phir har timeslot par do baar TEXT SE TAREEKH PARSE karna
  //
  //  Yaani ek screen par ~300 tareekh ke kaam. Scroll ke beech mein.
  //
  //  Ab teen cheezein:
  //    1. `DateFormat` object ek hi baar bante hain (neeche static)
  //    2. Aaj ka din/tareekh ka text ek hi baar, minute badalne par hi dobara
  //    3. Har dukaan ka jawab ek minute ke liye yaad rakh lete hain — 46 call
  //       mein se 45 seedha yaad se mil jaate hain
  //
  //  Jawab bilkul wahi rehta hai, bas dobara-dobara ginna band ho jaata hai.
  // ==========================================================================
  static final DateFormat _dinKaFormat = DateFormat('EEEE', 'en_US');
  static final DateFormat _tareekhKaFormat = DateFormat('dd-MM-yyyy');
  static final DateFormat _pooraFormat = DateFormat("dd-MM-yyyy HH:mm");

  static int _yaadKaMinute = -1;
  static String _yaadKaDin = '';
  static String _yaadKiTareekh = '';
  static final Map<String, bool> _khulaBandYaad = {};

  static void _aajKaHisaabTaazaKaro(DateTime now) {
    // minute ke hisaab se — isi ke andar khula/band badal sakta hai
    final int abKaMinute = now.millisecondsSinceEpoch ~/ 60000;
    if (abKaMinute != _yaadKaMinute) {
      _yaadKaMinute = abKaMinute;
      _yaadKaDin = _dinKaFormat.format(now);
      _yaadKiTareekh = _tareekhKaFormat.format(now);
      _khulaBandYaad.clear();
    }
  }

  static bool statusCheckOpenORClose({required VendorModel vendorModel}) {
    if (vendorModel.reststatus == false) {
      return false;
    }

    final now = DateTime.now();
    _aajKaHisaabTaazaKaro(now);

    final String? chaabi = vendorModel.id;
    if (chaabi != null) {
      final bool? yaad = _khulaBandYaad[chaabi];
      if (yaad != null) return yaad;
    }

    final String day = _yaadKaDin;
    final String date = _yaadKiTareekh;

    bool khula = false;
    for (var element in vendorModel.workingHours ?? []) {
      if (day == element.day.toString()) {
        final slots = element.timeslot;
        if (slots != null && slots.isNotEmpty) {
          for (var slot in slots) {
            try {
              final start = _pooraFormat.parse("$date ${slot.from}");
              final end = _pooraFormat.parse("$date ${slot.to}");
              if (isCurrentDateInRange(start, end)) {
                khula = true;
                break;
              }
            } catch (e) {
              // Kisi dukaan ka samay ulta-seedha likha ho to app girni nahi
              // chahiye — us slot ko chhod kar aage badh jao.
              continue;
            }
          }
        }
      }
      if (khula) break;
    }

    if (chaabi != null) {
      _khulaBandYaad[chaabi] = khula;
    }
    return khula;
  }

  static bool isCurrentDateInRange(DateTime startDate, DateTime endDate) {
    final currentDate = DateTime.now();
    return currentDate.isAfter(startDate) && currentDate.isBefore(endDate);
  }

  static String getNextOpeningTime(VendorModel vendor, DateTime now) {
    final daysOfWeek = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];

    String today = DateFormat('EEEE').format(now); // e.g. "Friday"
    int todayIndex = daysOfWeek.indexOf(today);

    // Loop through today + next 6 days
    for (int i = 0; i < 7; i++) {
      int dayIndex = (todayIndex + i) % 7;
      String dayName = daysOfWeek[dayIndex];

      // Find schedule for this day
      final daySchedule = vendor.workingHours?.firstWhere(
        (d) => d.day?.toLowerCase() == dayName.toLowerCase(),
        orElse: () => WorkingHours(day: "", timeslot: []),
      );

      if (daySchedule != null && daySchedule.day != null && daySchedule.day!.isNotEmpty && daySchedule.timeslot != null && daySchedule.timeslot!.isNotEmpty) {
        for (var slot in daySchedule.timeslot!) {
          if (slot.from == null || slot.to == null) continue;

          DateTime fromTime = DateFormat("HH:mm").parse(slot.from!);

          // Attach correct date (today + i days)
          fromTime = DateTime(now.year, now.month, now.day + i, fromTime.hour, fromTime.minute);

          // ✅ Only care about NEXT future opening
          if (fromTime.isAfter(now)) {
            if (i == 0) {
              return "Open again today at ${DateFormat.jm().format(fromTime)}";
            } else if (i == 1) {
              return "Open again tomorrow at ${DateFormat.jm().format(fromTime)}";
            } else {
              return "Open again $dayName at ${DateFormat.jm().format(fromTime)}";
            }
          }
        }
      }
    }

    return "Closed this week";
  }
}

extension StringExtension on String {
  String capitalizeString() {
    return "${this[0].toUpperCase()}${substring(1).toLowerCase()}";
  }
}
