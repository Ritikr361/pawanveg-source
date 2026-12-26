import 'package:customer/constant/show_toast_dialog.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:pin_code_fields/pin_code_fields.dart';

class OtpController extends GetxController {
  Rx<PinInputController> otpController = PinInputController().obs;

  RxString countryCode = "".obs;
  RxString countryISOCode = "".obs;
  RxString phoneNumber = "".obs;
  RxString verificationId = "".obs;
  RxInt resendToken = 0.obs;
  RxBool isLoading = true.obs;

  @override
  void onInit() {
    getArgument();
    super.onInit();
  }

  getArgument() async {
    dynamic argumentData = Get.arguments;
    if (argumentData != null) {
      countryCode.value = argumentData['countryCode'];
      countryISOCode.value = argumentData['countryISOCode'];
      phoneNumber.value = argumentData['phoneNumber'];
      verificationId.value = argumentData['verificationId'];
    }
    isLoading.value = false;
    update();
  }

  // 12 Dec 2026 (jaanch): resend fail hone par pehle kuch dikhta hi nahi tha
  // (`verificationFailed` khaali tha) — grahak bas intezaar karta rehta.
  // Ab wajah toast mein aati hai aur logcat mein bhi (debugPrint).
  Future<bool> sendOTP() async {
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: countryCode.value + phoneNumber.value,
        verificationCompleted: (PhoneAuthCredential credential) {},
        verificationFailed: (FirebaseAuthException e) {
          debugPrint("[otp] resend fail: ${e.code} ${e.message}");
          ShowToastDialog.closeLoader();
          if (e.code == 'invalid-phone-number') {
            ShowToastDialog.showToast("Phone number galat hai.");
          } else if (e.code == 'too-many-requests') {
            ShowToastDialog.showToast("Bahut baar koshish ho gayi. Thodi der baad dobara OTP mangayein.");
          } else {
            ShowToastDialog.showToast(e.message ?? "OTP nahi bhej paye. Dobara koshish karein.");
          }
        },
        codeSent: (String verificationId0, int? resendToken0) async {
          verificationId.value = verificationId0;
          if (resendToken0 != null) resendToken.value = resendToken0;
          ShowToastDialog.showToast("OTP sent");
        },
        timeout: const Duration(seconds: 25),
        forceResendingToken: resendToken.value == 0 ? null : resendToken.value,
        codeAutoRetrievalTimeout: (String verificationId0) {},
      );
    } catch (e) {
      debugPrint("[otp] resend fail: $e");
      ShowToastDialog.showToast("OTP nahi bhej paye. Internet check karke dobara koshish karein.");
      return false;
    }
    return true;
  }
}
