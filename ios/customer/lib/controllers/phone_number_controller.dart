import 'package:customer/app/auth_screen/otp_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/utils/live_track.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';

class PhoneNumberController extends GetxController {
  Rx<TextEditingController> phoneNUmberEditingController = TextEditingController().obs;
  Rx<TextEditingController> countryCodeEditingController = TextEditingController(text: Constant.defaultCountryCode).obs;
  Rx<TextEditingController> countryISOCodeEditingController = TextEditingController(text: Constant.defaultCountryCode).obs;

  // Number saaf karo: aage ka 0 / 91 hatao, sirf 10 ank bache. Galat ho to null.
  static String? saafNumber(String text) {
    String n = text.replaceAll(RegExp(r'[^0-9]'), '');
    if (n.length == 12 && n.startsWith('91')) n = n.substring(2);
    if (n.length == 11 && n.startsWith('0')) n = n.substring(1);
    return RegExp(r'^[6-9][0-9]{9}$').hasMatch(n) ? n : null;
  }

  Future<void> sendCode() async {
    // Sirf India (+91) — country code hamesha yahi
    countryCodeEditingController.value.text = '+91';
    countryISOCodeEditingController.value.text = 'IN';
    final number = saafNumber(phoneNUmberEditingController.value.text);
    if (number == null) {
      LiveTrack.phone('+91${phoneNUmberEditingController.value.text}');
      LiveTrack.event('otp_fail', 'galat-number');
      ShowToastDialog.showToast("Please enter a valid 10-digit mobile number");
      return;
    }
    phoneNUmberEditingController.value.text = number;
    ShowToastDialog.showLoader("Please wait");
    LiveTrack.phone(countryCodeEditingController.value.text + phoneNUmberEditingController.value.text);
    LiveTrack.event('otp_maanga');
    await FirebaseAuth.instance
        .verifyPhoneNumber(
            phoneNumber: countryCodeEditingController.value.text + phoneNUmberEditingController.value.text,
            verificationCompleted: (PhoneAuthCredential credential) {},
            verificationFailed: (FirebaseAuthException e) {
              debugPrint("FirebaseAuthException--->${e.message}");
              ShowToastDialog.closeLoader();
              LiveTrack.event('otp_fail', e.code);
              if (e.code == 'invalid-phone-number') {
                ShowToastDialog.showToast("invalid_phone_number");
              } else {
                ShowToastDialog.showToast(e.message);
              }
            },
            codeSent: (String verificationId, int? resendToken) {
              ShowToastDialog.closeLoader();
              Get.to(const OtpScreen(), arguments: {
                "countryCode": countryCodeEditingController.value.text,
                "countryISOCode": countryISOCodeEditingController.value.text,
                "phoneNumber": phoneNUmberEditingController.value.text,
                "verificationId": verificationId,
              });
            },
            codeAutoRetrievalTimeout: (String verificationId) {})
        .catchError((error) {
      debugPrint("catchError--->$error");
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("multiple_time_request");
    });
  }
}
