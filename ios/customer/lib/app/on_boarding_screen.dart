import 'package:customer/app/auth_screen/login_screen.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/themes/round_button_fill.dart';
import 'package:customer/utils/preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// ============================================================================
//  PAWANVEG KI KAHANI — 15 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: app khulte hi PawanVeg ki kahani, hamare brand, aur kaam kaise hota
//  hai — ye grahak ko batana hai. Splash par nahi rakha (wo 1 sec ka hai, aur
//  har baar rukwana purane grahak ko chidhata), isliye ye sirf PEHLI BAAR
//  install par dikhta hai, "Skip" ke saath.
//
//  Pehle yahan Firestore (`on_boarding`) se 3 photo wali slide aati thi —
//  ab sab yahin code mein hai, net ka intezaar nahi.
//
//  Peeche Jhabua ki photo (Sachin: "Jhabua ki acchi location ki photo").
//  ⚠️ Photo Wikimedia Commons se hain — Suyash Dwivedi, CC BY-SA 4.0. Is
//     license mein naam dikhana ZAROORI hai, isliye neeche chhoti si credit
//     line hai — usko mat hatana. Apni khinchi photo lagao to credit hata sakte ho.
//  ⚠️ Ginti (orders/dukaan/grahak) 15 Oct 2026 ki hai, haath se likhi hai.
//     Kabhi badalni ho to neeche `_ginti` mein badal do.
//  ⚠️ Drink It jaan-boojh kar nahi daala — abhi live nahi hai, aur Play ke
//     sharab wale niyam ka sawaal khula hai.
// ============================================================================

const _ginti = [
  ('5,700+', 'Orders delivered'),
  ('50+', 'Local shops'),
  ('2,600+', 'Happy customers'),
];

const _photo = [
  'assets/images/kahani_jhabua_1.jpg', // Bhagoria haat ke jhoole
  'assets/images/kahani_jhabua_2.jpg', // Palash ka ped
  'assets/images/kahani_jhabua_3.jpg', // haat ka bazaar
];

const _safed = Colors.white;
const _halkaSafed = Color(0xE6FFFFFF);

class OnBoardingScreen extends StatefulWidget {
  const OnBoardingScreen({super.key});

  @override
  State<OnBoardingScreen> createState() => _OnBoardingScreenState();
}

class _OnBoardingScreenState extends State<OnBoardingScreen> {
  final _pageController = PageController();
  int _panna = 0;

  void _khatam() {
    Preferences.setBoolean(Preferences.isFinishOnBoardingKey, true);
    Get.offAll(const LoginScreen());
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final aakhri = _panna == _photo.length - 1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Photo + upar ka text — dono saath mein swipe hote hain
            PageView(
              controller: _pageController,
              onPageChanged: (i) => setState(() => _panna = i),
              children: [
                _panna_(_photo[0], _kahani()),
                _panna_(_photo[1], _brand()),
                _panna_(_photo[2], _kaamKaise()),
              ],
            ),
            // Skip, dots, button — ye apni jagah tike rehte hain
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _logo(40),
                        const SizedBox(width: 10),
                        const Text("PawanVeg", style: TextStyle(color: _safed, fontSize: 20, fontFamily: AppThemeData.bold)),
                        const Spacer(),
                        TextButton(
                          onPressed: _khatam,
                          style: TextButton.styleFrom(backgroundColor: const Color(0x33FFFFFF), shape: const StadiumBorder()),
                          child: const Text("Skip", style: TextStyle(color: _safed, fontSize: 15, fontFamily: AppThemeData.semiBold)),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        _photo.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _panna ? 24 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: i == _panna ? AppThemeData.primary300 : const Color(0x80FFFFFF),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    RoundedButtonFill(
                      title: aakhri ? "Get Started" : "Next",
                      color: AppThemeData.primary300,
                      textColor: AppThemeData.grey50,
                      onPress: () {
                        if (aakhri) {
                          _khatam();
                        } else {
                          _pageController.nextPage(duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      "Photos of Jhabua: Suyash Dwivedi, CC BY-SA 4.0, via Wikimedia Commons",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0x99FFFFFF), fontSize: 10, fontFamily: AppThemeData.regular),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Ek panna: poori screen photo, neeche gehra parda, us par text.
  /// Neeche 170 ki jagah dots/button/credit ke liye khaali chhodi hai.
  Widget _panna_(String photo, Widget andar) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(photo, fit: BoxFit.cover),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0.0, 0.18, 0.42, 1.0],
              colors: [Color(0x99000000), Color(0x26000000), Color(0xC7000000), Color(0xF5000000)],
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 70, 20, 170),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [andar],
            ),
          ),
        ),
      ],
    );
  }

  // Panna 1 — kahani
  Widget _kahani() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chhotaSirlekh("OUR STORY · SINCE 14 DEC 2023"),
        _sirlekh("Jhabua's own food app"),
        const SizedBox(height: 10),
        const Text(
          "We started with one simple idea: bring the food of your favourite local shops to your door, "
          "fresh and on time. Every order supports a shop and a rider from our own town.",
          style: TextStyle(color: _halkaSafed, fontSize: 15, height: 1.45, fontFamily: AppThemeData.regular),
        ),
        const SizedBox(height: 18),
        Row(
          children: _ginti
              .map((g) => Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                      decoration: _sheesha(),
                      child: Column(
                        children: [
                          Text(g.$1, style: const TextStyle(color: _safed, fontSize: 20, fontFamily: AppThemeData.bold)),
                          const SizedBox(height: 2),
                          Text(g.$2,
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: _halkaSafed, fontSize: 12, fontFamily: AppThemeData.medium)),
                        ],
                      ),
                    ),
                  ))
              .toList(),
        ),
      ],
    );
  }

  // Panna 2 — hamare brand
  Widget _brand() {
    Widget kartha(String photo, String naam, String kaam) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: _sheesha(),
          child: Row(
            children: [
              photo == "logo"
                  ? _logo(48)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(photo, width: 48, height: 48, fit: BoxFit.cover),
                    ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(naam, style: const TextStyle(color: _safed, fontSize: 17, fontFamily: AppThemeData.bold)),
                    Text(kaam, style: const TextStyle(color: _halkaSafed, fontSize: 13, height: 1.35, fontFamily: AppThemeData.regular)),
                  ],
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chhotaSirlekh("OUR FAMILY"),
        _sirlekh("One family, many services"),
        const SizedBox(height: 16),
        kartha("logo", "PawanVeg", "Pure veg food from the best local restaurants and shops."),
        kartha("assets/images/kukdukoo_app_icon.png", "Kukdukoo", "Dhaba-style non-veg food, cooked fresh and delivered hot."),
        kartha("assets/images/papto_app_icon.png", "PAPTO", "Quick rides and parcel delivery across town."),
      ],
    );
  }

  // Panna 3 — kaam kaise hota hai
  Widget _kaamKaise() {
    Widget kadam(int n, String sirlekh, String baat) => Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppThemeData.primary300, shape: BoxShape.circle),
                child: Text("$n", style: const TextStyle(color: _safed, fontSize: 15, fontFamily: AppThemeData.bold)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sirlekh, style: const TextStyle(color: _safed, fontSize: 16, fontFamily: AppThemeData.semiBold)),
                    Text(baat, style: const TextStyle(color: _halkaSafed, fontSize: 13, height: 1.35, fontFamily: AppThemeData.regular)),
                  ],
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _chhotaSirlekh("HOW IT WORKS"),
        _sirlekh("From the shop to your door"),
        const SizedBox(height: 18),
        kadam(1, "You place the order", "Pick your food, pay online or with cash on delivery."),
        kadam(2, "The shop starts cooking", "Your order reaches the shop instantly and they confirm it."),
        kadam(3, "Our rider brings it", "A local rider delivers it to your door. Track it live."),
        kadam(4, "We are here to help", "Stuck anywhere? Our support team sees your order and helps right away."),
      ],
    );
  }

  BoxDecoration _sheesha() => BoxDecoration(
        color: const Color(0x26FFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x40FFFFFF)),
      );

  // ic_logo_mark safed hai — laal chaukor ke bina dikhta hi nahi
  Widget _logo(double size) => Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.14),
        decoration: BoxDecoration(color: AppThemeData.primary300, borderRadius: BorderRadius.circular(size * 0.24)),
        child: Image.asset("assets/images/ic_logo_mark.png"),
      );

  // Laal patti par safed — photo kitni bhi bhari ho, padhne mein aaye
  Widget _chhotaSirlekh(String t) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: AppThemeData.primary300, borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: const TextStyle(color: _safed, fontSize: 11, letterSpacing: 1.2, fontFamily: AppThemeData.bold)),
      );

  Widget _sirlekh(String t) => Text(t, style: const TextStyle(color: _safed, fontSize: 30, height: 1.15, fontFamily: AppThemeData.bold));
}
