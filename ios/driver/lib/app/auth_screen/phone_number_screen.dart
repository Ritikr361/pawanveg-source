import 'package:driver/app/auth_screen/login_screen.dart';
import 'package:driver/app/auth_screen/signup_screen.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/phone_number_controller.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/themes/round_button_fill.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// ============================================================================
//  MOBILE NUMBER SE LOGIN / SIGNUP — 16 Oct 2026 naya roop
// ----------------------------------------------------------------------------
//  Pehle: chhota "+91 ▾" picker (band tha phir bhi dikhta tha), lambi English,
//  neeche peeli patti. Ab: bada "+91" + bada number ka khana, ek line samjhaana,
//  bada "Send OTP". Logic wahi — PhoneNumberController.sendCode (+91 khud,
//  0/91 hata kar 10 ank). Guide ke id wahi: phone.number, phone.send.
// ============================================================================

const _gehra = Color(0xFF14213A);
const _halka = Color(0xFF5A6578);

class PhoneNumberScreen extends StatelessWidget {
  const PhoneNumberScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GetX(
        init: PhoneNumberController(),
        builder: (controller) {
          void bhejo() {
            if (controller.phoneNUmberEditingController.value.text.trim().isEmpty) {
              ShowToastDialog.showToast("Please enter mobile number");
            } else {
              controller.sendCode();
            }
          }

          return MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: Scaffold(
              backgroundColor: const Color(0xFFF3F5FA),
              appBar: AppBar(
                backgroundColor: const Color(0xFFF3F5FA),
                surfaceTintColor: const Color(0xFFF3F5FA),
                foregroundColor: _gehra,
                actions: [GuideHelpButton(guide: Guides.phone, color: const Color(0xFF123A6B))],
              ),
              body: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: const BoxDecoration(color: Color(0xFFFFF1E6), shape: BoxShape.circle),
                    child: const Icon(Icons.phone_android_rounded, color: Color(0xFFE8620C), size: 36),
                  ),
                  const SizedBox(height: 18),
                  const Text('Enter your\nmobile number', style: TextStyle(fontSize: 30, height: 1.15, fontFamily: AppThemeData.black, color: _gehra)),
                  const SizedBox(height: 8),
                  const Text('We will send a 6-digit code (OTP) to this number.',
                      style: TextStyle(fontSize: 15, fontFamily: AppThemeData.semiBold, color: _halka)),
                  const SizedBox(height: 28),
                  GuideTarget(
                    id: 'phone.number',
                    child: Container(
                      height: 68,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: const Color(0xFFE2E6EE), width: 1.5),
                      ),
                      child: Row(children: [
                        Container(
                          height: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(border: Border(right: BorderSide(color: Color(0xFFE2E6EE), width: 1.5))),
                          child: const Text('+91', style: TextStyle(fontSize: 19, fontFamily: AppThemeData.black, color: _gehra)),
                        ),
                        Expanded(
                          child: TextField(
                            controller: controller.phoneNUmberEditingController.value,
                            autofocus: true,
                            keyboardType: TextInputType.phone,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => bhejo(),
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                            style: const TextStyle(fontSize: 24, fontFamily: AppThemeData.black, color: _gehra, letterSpacing: 2),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              hintText: '98765 43210',
                              hintStyle: TextStyle(fontSize: 22, color: Color(0xFFC5CBD8), letterSpacing: 1.5),
                              contentPadding: EdgeInsets.symmetric(horizontal: 16),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(children: [
                    const Icon(Icons.lock_rounded, size: 16, color: Color(0xFF10B271)),
                    const SizedBox(width: 6),
                    const Expanded(
                      child: Text('Your number is safe. We never share it.', style: TextStyle(fontSize: 13, fontFamily: AppThemeData.semiBold, color: _halka)),
                    ),
                  ]),
                ],
              ),
              bottomNavigationBar: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    GuideTarget(id: 'phone.send', child: RoundedButtonFill(title: 'Send OTP', height: 6.5, color: AppThemeData.driverApp300, onPress: bhejo)),
                    const SizedBox(height: 6),
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      TextButton(
                        onPressed: () => Get.to(const SignupScreen()),
                        child: const Text('New rider? Sign up', style: TextStyle(fontFamily: AppThemeData.extraBold, color: Color(0xFFE8620C))),
                      ),
                      const Text('·', style: TextStyle(color: _halka)),
                      TextButton(
                        onPressed: () => Get.offAll(const LoginScreen()),
                        child: const Text('Use email', style: TextStyle(fontFamily: AppThemeData.bold, color: _halka)),
                      ),
                    ]),
                  ]),
                ),
              ),
            ),
          );
        });
  }
}
