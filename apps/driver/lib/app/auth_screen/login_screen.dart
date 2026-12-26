import 'package:driver/guide/guides.dart';
import 'package:driver/guide/guide_core.dart';
import 'dart:io';

import 'package:driver/app/auth_screen/phone_number_screen.dart';
import 'package:driver/app/auth_screen/signup_screen.dart';
import 'package:driver/app/forgot_password_screen/forgot_password_screen.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/login_controller.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/themes/round_button_fill.dart';
import 'package:driver/themes/text_field_widget.dart';
import 'package:driver/utils/dark_theme_provider.dart';

import 'package:driver/utils/translation_notifier.dart';
import 'package:driver/widget/translated_text.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
        init: LoginController(),
        builder: (controller) {
          return Scaffold(
            appBar: AppBar(
              actions: [GuideHelpButton(guide: Guides.login, color: const Color(0xFF123A6B))],
              backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
            ),
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TranslatedText(
                    "Log In to Your Account",
                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontSize: 30, height: 1.15, fontFamily: AppThemeData.black),
                  ),
                  TranslatedText(
                    "Sign in to access your Pawanveg account and manage your deliveries seamlessly.",
                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey500, fontFamily: AppThemeData.regular),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  ValueListenableBuilder(
                      valueListenable: TranslationNotifier.refresh,
                      builder: (_, __, ___) {
                        return GuideTarget(id: 'login.signup', child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                  text: "Didn’t Have an account?".tr,
                                  style: TextStyle(
                                    color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                    fontFamily: AppThemeData.medium,
                                    fontWeight: FontWeight.w500,
                                  )),
                              const WidgetSpan(
                                  child: SizedBox(
                                width: 10,
                              )),
                              TextSpan(
                                  recognizer: TapGestureRecognizer()
                                    ..onTap = () {
                                      Get.to(const SignupScreen());
                                    },
                                  text: 'Sign up'.tr,
                                  style: const TextStyle(
                                      color: AppThemeData.secondary300,
                                      fontFamily: AppThemeData.medium,
                                      fontWeight: FontWeight.w500,
                                      decoration: TextDecoration.underline,
                                      decorationColor: AppThemeData.secondary300)),
                            ],
                          ),
                        ));
                      }),
                  const SizedBox(
                    height: 32,
                  ),
                  GuideTarget(id: 'login.email', child: TextFieldWidget(
                    title: 'Email Address',
                    controller: controller.emailEditingController.value,
                    hintText: 'Enter email address',
                    prefix: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SvgPicture.asset(
                        "assets/icons/ic_mail.svg",
                        colorFilter: ColorFilter.mode(
                          themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                  )),
                  TextFieldWidget(
                    title: 'Password',
                    controller: controller.passwordEditingController.value,
                    hintText: 'Enter password',
                    obscureText: controller.passwordVisible.value,
                    prefix: Padding(
                      padding: const EdgeInsets.all(12),
                      child: SvgPicture.asset(
                        "assets/icons/ic_lock.svg",
                        colorFilter: ColorFilter.mode(
                          themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                          BlendMode.srcIn,
                        ),
                      ),
                    ),
                    suffix: Padding(
                      padding: const EdgeInsets.all(12),
                      child: InkWell(
                          onTap: () {
                            controller.passwordVisible.value = !controller.passwordVisible.value;
                          },
                          child: controller.passwordVisible.value
                              ? SvgPicture.asset(
                                  "assets/icons/ic_password_show.svg",
                                  colorFilter: ColorFilter.mode(
                                    themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                    BlendMode.srcIn,
                                  ),
                                )
                              : SvgPicture.asset(
                                  "assets/icons/ic_password_close.svg",
                                  colorFilter: ColorFilter.mode(
                                    themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                    BlendMode.srcIn,
                                  ),
                                )),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      Get.to(const ForgotPasswordScreen());
                    },
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TranslatedText(
                        "Forgot Password",
                        style: TextStyle(
                            decoration: TextDecoration.underline,
                            decorationColor: AppThemeData.secondary300,
                            color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                            fontSize: 14,
                            fontFamily: AppThemeData.medium),
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 30,
                  ),
                ],
              ),
            ),
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.symmetric(vertical: Platform.isAndroid ? 10 : 30, horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GuideTarget(id: 'login.mobile', child: RoundedButtonFill(
                        title: "Continue with Mobile Number",
                        textColor: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey900,
                        color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey100,
                        icon: SvgPicture.asset(
                          "assets/icons/ic_phone.svg",
                          colorFilter: ColorFilter.mode(themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey900, BlendMode.srcIn),
                        ),
                        isRight: false,
                        onPress: () async {
                          Get.to(const PhoneNumberScreen());
                        },
                      )),
                      const SizedBox(
                        height: 12,
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: RoundedButtonFill(
                              title: Platform.isIOS ? "with Google".tr : 'Continue with Google',
                              textColor: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey900,
                              color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey100,
                              icon: SvgPicture.asset("assets/icons/ic_google.svg"),
                              isRight: false,
                              onPress: () async {
                                controller.loginWithGoogle();
                              },
                            ),
                          ),
                          if (Platform.isIOS)
                            const SizedBox(
                              width: 10,
                            ),
                          Platform.isIOS
                              ? Expanded(
                                  child: RoundedButtonFill(
                                    title: "with Apple",
                                    textColor: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey900,
                                    color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey100,
                                    icon: SvgPicture.asset("assets/icons/ic_apple.svg"),
                                    isRight: false,
                                    onPress: () async {
                                      controller.loginWithApple();
                                    },
                                  ),
                                )
                              : const SizedBox(),
                        ],
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () {
                    if (controller.emailEditingController.value.text.trim().isEmpty) {
                      ShowToastDialog.showToast("Please enter valid email");
                    } else if (controller.passwordEditingController.value.text.trim().isEmpty) {
                      ShowToastDialog.showToast("Please enter valid password");
                    } else {
                      controller.loginWithEmailAndPassword();
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                    child: Container(
                      height: 58,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFE8460C)]),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text("Log in".tr, style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppThemeData.black)),
                    ),
                  ),
                ),
              ],
            ),
          );
        });
  }
}
