import 'dart:async';
import 'dart:developer';

import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:customer/utils/live_track.dart';
import 'package:customer/widget/khana_loader.dart';
import 'package:get/get.dart';

/// ===========================================================================
///  Loader aur toast
/// ---------------------------------------------------------------------------
///  YAHAN EK BAHUT BADI DIKKAT THI - ab theek hai:
///
///  Loader `dismissOnTap: false` aur `userInteractions = false` ke saath khulta
///  hai. Matlab jab tak koi `closeLoader()` na bulaye, poori screen kaale parde
///  ke peeche jam jaati hai - na tap chalta hai, na back button.
///
///  Ab poore app mein 227 jagah `showLoader()` bulaya jaata hai. Inme se
///  zyadatar ka dhaancha aisa hai:
///
///      ShowToastDialog.showLoader("Please wait");
///      await koiKaam();               // <-- yahan exception aa gaya to?
///      ShowToastDialog.closeLoader(); // <-- ye kabhi chalta hi nahi
///
///  Beech mein kuch bhi galat ho - internet chala gaya, Firestore ne mana kar
///  diya, data tedha nikla - to `closeLoader()` tak baat pahunchti hi nahi aur
///  APP HAMESHA KE LIYE JAM JAATA HAI. Dukaan wale ke paas force-close ke
///  alawa koi rasta nahi bachta, aur us beech order chhoot sakta hai.
///
///  Ye sach mein ho chuka hai: working hours save karne par (jab Firestore ke
///  niyam use rok rahe the) app bilkul aisa hi atak jaata tha.
///
///  HAL: har loader ke saath ek pehredaar (watchdog) lagta hai. Tay waqt tak
///  loader band na ho to wo khud band kar deta hai aur user ko saaf batata hai.
///
///  Ye 227 jagah alag-alag theek karne se behtar hai - wo band-aid hota, aur
///  kal koi 228vi jagah likhne par dikkat wapas aa jaati.
/// ===========================================================================
class ShowToastDialog {
  /// Loader isse zyada der khula rahe to use zabardasti band kar do.
  ///
  /// 45 second jaan-boojh kar rakha hai: Jhabua mein net dheema hota hai aur
  /// photo upload ko waqt lagta hai, isliye itna time to dena hi padega.
  /// Par isse aage rukna matlab kuch sach mein toota hai - aur us haalat mein
  /// jama hua app force-close karne se behtar hai ki wo khul jaye.
  static const Duration _sabseZyadaDer = Duration(seconds: 45);

  static Timer? _pehredaar;

  static Future<void> showToast(String? message, {EasyLoadingToastPosition position = EasyLoadingToastPosition.top}) async {
    // Grahak ko dikhne wala har sandesh (error bhi) live support tak — utils/live_track.dart
    LiveTrack.event('toast', (message ?? '').tr);
    EasyLoading.showToast((message ?? '').tr, toastPosition: position);
  }

  static Future<void> showToastDuration(String? message, {EasyLoadingToastPosition position = EasyLoadingToastPosition.top, required Duration duration}) async {
    EasyLoading.showToast((message ?? '').tr, toastPosition: position, duration: duration);
  }

  /// Loader dikhao.
  ///
  /// [sabseZyadaDer] se pehredaar ka waqt badla ja sakta hai - jaise kisi
  /// bahut lambe kaam (badi file upload) ke liye. Na do to 45 second.
  static Future<void> showLoader(String message, {Duration? sabseZyadaDer}) async {
    _pehredaar?.cancel();

    EasyLoading.instance
      ..userInteractions = false
      ..dismissOnTap = false
      // 15 Oct 2026: popup mein bhi khane wala ghera (widget/khana_loader.dart)
      ..indicatorWidget = const SizedBox(width: 84, height: 84, child: KhanaLoader(text: false));

    EasyLoading.show(
      status: message.tr,
      maskType: EasyLoadingMaskType.black,
    );

    _pehredaar = Timer(sabseZyadaDer ?? _sabseZyadaDer, () async {
      _pehredaar = null;

      // Yahan pahunchna matlab kisi ne closeLoader() bulaya hi nahi.
      // App ko jama chhodne se behtar hai use khol dena.
      log("Loader $_sabseZyadaDer se zyada khula raha (\"$message\") - "
          "zabardasti band kar rahe hain. Iska matlab kahin koi error "
          "chup-chaap daba diya gaya hai.");

      await EasyLoading.dismiss();
      EasyLoading.showToast(
        "Kuch der ho gayi. Internet dekh kar dobara try karo.".tr,
        toastPosition: EasyLoadingToastPosition.top,
        duration: const Duration(seconds: 4),
      );
    });
  }

  static void closeLoader() {
    _pehredaar?.cancel();
    _pehredaar = null;
    EasyLoading.dismiss();
  }
}
