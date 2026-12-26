import 'package:customer/guide/guides.dart';
import 'package:customer/guide/guide_core.dart';
import 'package:customer/utils/auto_location.dart';
import 'dart:io';

import 'package:customer/app/auth_screen/phone_number_screen.dart';
import 'package:customer/app/dash_board_screens/dash_board_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/login_controller.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/themes/round_button_fill.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

// ============================================================================
//  LOGIN — 15 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: "sirf do hi option dikhe — mobile number priority par, aur Google
//  sign in, kyunki kisi ko bhi password yaad nahi hota." Aur screen attractive.
//
//  Isliye email/password, Forgot Password aur "Sign up" ka link hataya.
//  Naya grahak bhi inhi do se aata hai — OTP ke baad naya number ho to
//  otp_screen khud SignupScreen kholta hai, Google wala login_controller.
//  (LoginController ka email wala code chhoda hai, bas screen par nahi.)
//
//  Upar Jhabua ki photo — wahi jo kahani (on_boarding_screen) mein hai.
//  ⚠️ Wikimedia, CC BY-SA 4.0 — neeche ki credit line mat hatana.
// ============================================================================

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final parda = dark ? AppThemeData.surfaceDark : AppThemeData.surface;
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final body = dark ? AppThemeData.grey400 : AppThemeData.grey500;

    // GetX nahi — ab koi .obs nahi padhte (password wala dabba gaya), GetX us par grey screen deta hai
    return GetBuilder<LoginController>(
        init: LoginController(),
        builder: (controller) {
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle.light,
            child: Scaffold(
              backgroundColor: parda,
              body: Column(
                children: [
                  // ---------------- upar: photo + logo + Skip ----------------
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Image.asset('assets/images/kahani_jhabua_1.jpg', fit: BoxFit.cover),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: const [0.0, 0.35, 0.75, 1.0],
                              colors: [const Color(0x8C000000), const Color(0x1A000000), const Color(0x99000000), parda],
                            ),
                          ),
                        ),
                        SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 8, 12, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    _logo(40),
                                    const SizedBox(width: 10),
                                    const Text("PawanVeg", style: TextStyle(color: Colors.white, fontSize: 20, fontFamily: AppThemeData.bold)),
                                    const Spacer(),
                                    GuideHelpButton(guide: Guides.login, color: Colors.white),
                                    TextButton(
                                      onPressed: () async {
                                        // Splash par GPS mil chuka ho to seedha home, warna ek
                                        // baar aur koshish — dekho AutoLocation.aageBadho.
                                        if (Constant.selectedLocation.location != null) {
                                          Get.offAll(const DashBoardScreen());
                                        } else {
                                          await AutoLocation.aageBadho(null);
                                        }
                                      },
                                      style: TextButton.styleFrom(backgroundColor: const Color(0x33FFFFFF), shape: const StadiumBorder()),
                                      child: const Text("Skip", style: TextStyle(color: Colors.white, fontSize: 15, fontFamily: AppThemeData.semiBold)),
                                    ),
                                  ],
                                ),
                                const Spacer(),
                                const Text(
                                  "Jhabua's favourite\nfood, at your door",
                                  style: TextStyle(color: Colors.white, fontSize: 30, height: 1.15, fontFamily: AppThemeData.bold),
                                ),
                                const SizedBox(height: 28),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ---------------- neeche: sirf do raaste ----------------
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text("Log in or sign up", style: TextStyle(color: heading, fontSize: 22, fontFamily: AppThemeData.bold)),
                          const SizedBox(height: 4),
                          Text("No password needed. Just your mobile number.",
                              style: TextStyle(color: body, fontSize: 15, fontFamily: AppThemeData.regular)),
                          const SizedBox(height: 22),
                          GuideTarget(
                            id: 'login.mobile',
                            child: RoundedButtonFill(
                              title: "Continue with Mobile Number",
                              fontSizes: 16,
                              textColor: AppThemeData.grey50,
                              color: AppThemeData.primary300,
                              icon: SvgPicture.asset(
                                "assets/icons/ic_phone.svg",
                                colorFilter: const ColorFilter.mode(AppThemeData.grey50, BlendMode.srcIn),
                              ),
                              isRight: false,
                              onPress: () async {
                                Get.to(const PhoneNumberScreen());
                              },
                            ),
                          ),
                          const SizedBox(height: 12),
                          GuideTarget(
                            id: 'login.google',
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(200),
                                border: Border.all(color: dark ? AppThemeData.grey700 : AppThemeData.grey300),
                              ),
                              child: RoundedButtonFill(
                                title: "Continue with Google",
                                fontSizes: 16,
                                textColor: heading,
                                color: dark ? AppThemeData.grey900 : AppThemeData.grey50,
                                icon: SvgPicture.asset("assets/icons/ic_google.svg"),
                                isRight: false,
                                onPress: () async {
                                  controller.loginWithGoogle();
                                },
                              ),
                            ),
                          ),
                          // iPhone par Apple wala raasta Apple ki shart hai (Google ho to)
                          if (Platform.isIOS) ...[
                            const SizedBox(height: 12),
                            RoundedButtonFill(
                              title: "Continue with Apple",
                              fontSizes: 16,
                              textColor: heading,
                              color: dark ? AppThemeData.grey900 : AppThemeData.grey100,
                              icon: SvgPicture.asset("assets/icons/ic_apple.svg"),
                              isRight: false,
                              onPress: () async {
                                controller.loginWithApple();
                              },
                            ),
                          ],
                          const SizedBox(height: 16),
                          Center(
                            child: Text(
                              "Photo: Suyash Dwivedi, CC BY-SA 4.0, via Wikimedia Commons",
                              style: TextStyle(color: body, fontSize: 10, fontFamily: AppThemeData.regular),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        });
  }

  // ic_logo_mark safed hai — laal chaukor ke bina dikhta hi nahi
  Widget _logo(double size) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.14),
        decoration: BoxDecoration(color: AppThemeData.primary300, borderRadius: BorderRadius.circular(size * 0.24)),
        child: Image.asset("assets/images/ic_logo_mark.png"),
      );
}
