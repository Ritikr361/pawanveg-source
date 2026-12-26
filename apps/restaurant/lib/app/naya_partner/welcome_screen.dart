import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:restaurant/app/auth_screen/login_screen.dart';
import 'package:restaurant/app/auth_screen/phone_number_screen.dart';
import 'package:restaurant/app/auth_screen/signup_screen.dart';
import 'package:restaurant/app/naya_partner/naya_partner.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/guide/guide_core.dart';
import 'package:restaurant/guide/guides.dart';
import 'package:restaurant/themes/app_them_data.dart';

// ============================================================================
//  PEHLI SCREEN — purane partner ya naya? (8 Oct 2026, naya_partner.dart)
// ----------------------------------------------------------------------------
//  Pehle app khulte hi intro slide phir seedha Login aata tha; naya dukaanwala
//  "Sign up" ka chhota link dhoondhta reh jaata. Ab do bade button.
// ============================================================================

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _registerKaise() {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Create your account', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF14213A))),
          const SizedBox(height: 4),
          const Text('Choose how you want to sign up', style: TextStyle(fontSize: 14, color: Color(0xFF5A6578))),
          const SizedBox(height: 16),
          GuideTarget(
            id: 'welcome.mobile',
            child: _bada(Icons.phone_android_rounded, 'With mobile number', 'Get an OTP on your phone (easiest)', AppThemeData.success400, () {
              Get.back();
              Get.to(() => const PhoneNumberScreen());
            }),
          ),
          const SizedBox(height: 10),
          _bada(Icons.email_outlined, 'With email', 'Email and password', AppThemeData.primary300, () {
            Get.back();
            Get.to(() => const SignupScreen());
          }),
        ]),
      ),
      isScrollControlled: true,
    );
  }

  static Widget _bada(IconData icon, String title, String sub, Color c, VoidCallback onTap) {
    return Material(
      color: c,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(children: [
            CircleAvatar(radius: 24, backgroundColor: Colors.white24, child: Icon(icon, color: Colors.white, size: 26)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(sub, style: const TextStyle(color: Colors.white70, fontSize: 14)),
              ]),
            ),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppThemeData.secondary300,
      body: SafeArea(
        child: Column(children: [
          Align(alignment: Alignment.topRight, child: GuideHelpButton(guide: Guides.welcome)),
          Expanded(
            child: Center(
              child: Image.asset('assets/images/ic_logo.png', width: MediaQuery.of(context).size.width * 0.5),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
            decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('Welcome to PawanVeg Partner',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF14213A))),
              const SizedBox(height: 6),
              const Text('Get orders from customers near you',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Color(0xFF5A6578))),
              const SizedBox(height: 20),
              GuideTarget(
                id: 'welcome.naya',
                child: _bada(Icons.storefront_rounded, 'Register my store', 'New to PawanVeg? Start here', AppThemeData.success400, _registerKaise),
              ),
              const SizedBox(height: 12),
              GuideTarget(
                id: 'welcome.purana',
                child: _bada(Icons.login_rounded, 'I am already a partner', 'Log in to my store', AppThemeData.primary300,
                    () => Get.to(() => const LoginScreen())),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () => Constant.makePhoneCall(NayaPartner.helpline),
                icon: const Icon(Icons.call_rounded, size: 18),
                label: const Text('Need help? Call +91 89891 61188'),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
