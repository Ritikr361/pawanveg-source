import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:driver/app/auth_screen/login_screen.dart';
import 'package:driver/app/auth_screen/phone_number_screen.dart';
import 'package:driver/app/auth_screen/signup_screen.dart';
import 'package:driver/app/mission_screen/mission_art.dart';
import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/app/naya_partner/naya_partner.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/themes/app_them_data.dart';

// ============================================================================
//  PEHLI SCREEN — purana rider ya naya? (8 Oct 2026, naya_partner.dart)
// ----------------------------------------------------------------------------
//  Pehle app khulte hi intro slide phir seedha Login aata tha; naya driver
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

  static Widget _kamaiKaNiyam() {
    Widget line(String bada, String chhota) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Padding(padding: EdgeInsets.only(top: 2), child: Icon(Icons.check_circle_rounded, color: Color(0xFF10B271), size: 18)),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: bada, style: const TextStyle(fontWeight: FontWeight.w900, color: Colors.white)),
                TextSpan(text: chhota, style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
              ]), style: const TextStyle(fontSize: 14, height: 1.3)),
            ),
          ]),
        );
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFC21A).withValues(alpha: 0.5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('How you earn', style: TextStyle(color: Color(0xFFFFC21A), fontSize: 16, fontWeight: FontWeight.w900)),
        const SizedBox(height: 10),
        line('90% of the delivery charge', ' is yours on every order'),
        line('100% of the tip', ' is yours'),
        // 25 Oct 2026: office nahi — app ke Wallet se online (Sachin)
        line('Cash orders: ', 'keep your earning, pay the rest online from the app (Wallet → Pay)'),
        Container(
          margin: const EdgeInsets.only(top: 2, bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(10)),
          child: Text('Example: ₹30 delivery + ₹10 tip = ₹37 for you',
              style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }

  // 16 Oct 2026: naya roop — Sachin: "reward system is liye taki naye driver
  // attract ho dekh kar". Upar fayde + asli gift ki photo, neeche wahi do button.
  // Gift ke order-number nahi likhe — wo panel se badalte hain, aur login se
  // pehle settings padh nahi sakte (rules), galat number dikhta.
  @override
  Widget build(BuildContext context) {
    const gifts = [
      {'id': 'holder', 'naam': 'Bike holder'},
      {'id': 'earphone', 'naam': 'Earphones'},
      {'id': 'helmet', 'naam': 'Helmet'},
      {'id': 'phone', 'naam': 'Smartphone'},
    ];
    Widget fayda(IconData ic, String s) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(16)),
            child: Column(children: [
              Icon(ic, color: const Color(0xFFFFC21A), size: 24),
              const SizedBox(height: 4),
              Text(s, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w800)),
            ]),
          ),
        );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1830),
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0E1830), Color(0xFF1C2E57), Color(0xFF2B2160)]),
          ),
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                const SizedBox(width: 16),
                Container(
                  padding: const EdgeInsets.all(6),
                  // 25 Oct 2026: logo safed hai — safed dabbe mein gayab tha, ab driver ka kesari
                  decoration: BoxDecoration(color: const Color(0xFFE8620C), borderRadius: BorderRadius.circular(12)),
                  child: Image.asset('assets/images/ic_logo.png', height: 28),
                ),
                const Spacer(),
                GuideHelpButton(guide: Guides.welcome, color: Colors.white),
              ]),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Become a\nPawanVeg Rider', style: TextStyle(color: Colors.white, fontSize: 32, height: 1.1, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 8),
                    Text('Deliver food in your city. Earn every day.',
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 18),
                    Row(children: [
                      fayda(Icons.currency_rupee_rounded, 'Earn on\nevery order'),
                      const SizedBox(width: 8),
                      fayda(Icons.bolt_rounded, 'Daily &\nweekly bonus'),
                      const SizedBox(width: 8),
                      fayda(Icons.card_giftcard_rounded, 'Win real\ngifts'),
                    ]),
                    const SizedBox(height: 16),
                    // 25 Oct 2026: ad dekh kar aaya rider sabse pehle yahi poochta
                    // hai — "kitna milega?". 90% server ke earnings.js AFFILIATE_HISSA se.
                    GuideTarget(id: 'welcome.kamai', child: _kamaiKaNiyam()),
                    const SizedBox(height: 22),
                    const Text('Gifts you can win', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 112,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: gifts.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => Container(
                          width: 92,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                          child: Column(children: [
                            Bob(dy: 3, period: Duration(milliseconds: 1800 + i * 250), child: GiftArt(gifts[i], size: 62)),
                            const Spacer(),
                            Text(gifts[i]['naam']!, maxLines: 1, overflow: TextOverflow.ellipsis,
                                style: const TextStyle(color: Color(0xFF14213A), fontSize: 12, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  GuideTarget(
                    id: 'welcome.naya',
                    child: _bada(Icons.delivery_dining_rounded, 'Become a rider', 'New to PawanVeg? Start here', AppThemeData.success400, _registerKaise),
                  ),
                  const SizedBox(height: 12),
                  GuideTarget(
                    id: 'welcome.purana',
                    child: _bada(Icons.login_rounded, 'I am already a rider', 'Log in to my account', const Color(0xFF1C2E57), () => Get.to(() => const LoginScreen())),
                  ),
                  TextButton.icon(
                    onPressed: () => Constant.makePhoneCall(NayaPartner.helpline),
                    icon: const Icon(Icons.call_rounded, size: 18),
                    label: const Text('Need help? Call +91 89891 61188'),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
