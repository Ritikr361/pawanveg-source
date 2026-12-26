import 'dart:developer';
import 'dart:io';

import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

// ============================================================================
//  PAWANVEG PARIVAAR KE DOOSRE APP — home ke neeche ek patti
// ----------------------------------------------------------------------------
//  1 Sep 2026. Sachin: "Kukdukoo wale app mein jo yahan TakeAway, home, QR
//  code scan wale option aate the — ye sab hata diye, kyunki wo hamare
//  consumer ke kisi bhi kaam ke nahi the. Wahan 'Order pure Veg' karke ek
//  button lagaya tha... wahi Pawanveg app mein bhi chahiye." Aur turant baad:
//  "ab Papto ka bhi switch daalna hai, yahin par."
//
//  Teeno app ek doosre ka darwaza hain:
//      PawanVeg  — shakahari khana   (yahi app)
//      Kukdukoo  — non-veg khana
//      Papto     — gaadi / parcel
//
// ----------------------------------------------------------------------------
//  🎨 2 Sep 2026 — DOBARA DESIGN KIYA
//
//  Sachin: "look wise achhe nahi lag rahe hain."
//
//  Pehle do alag pill the — ek poora LAAL, doosra poora PEELA, dono saath
//  mein. Phone par dekhne par teen dikkatein saaf thi:
//
//    1. Do gehre rang saath mein lad rahe the. Aankh ko pata hi nahi chalta
//       tha ki pehle kya dekhe — aur ye app ka apna hissa kam, do vigyapan
//       zyada lag rahe the.
//    2. Chhoti screen par dono pill kinare se kinare tak khinch jaate the.
//       `FittedBox` unhe chhota kar deta tha, par wo bachaav lagta tha,
//       design nahi.
//    3. Icon GOL kaat diye gaye the. App icon chaukor hote hain — gol katne
//       par Papto ka "PAPTO" likha hua padha hi nahi jaata tha.
//
//  Ab EK patti hai, do hisso mein bati hui:
//    - Patti ka rang app ka apna surface hai (safed / gehra), gehra rang nahi.
//      Rang sirf chhote app icon mein bacha hai — utna hi kaafi hai pehchanne
//      ke liye, aur poori screen shaant rehti hai.
//    - Icon CHAUKOR hain (thode gol kone ke saath) — jaise app icon hote hi
//      hain. Papto ka naam ab saaf padhta hai.
//    - Har hisse mein do line: kya milega (mota) aur kis app par (halka).
//      "Kukdukoo" / "Papto" likha hona hi bata deta hai ki doosri app khulegi —
//      isliye ↗ wala teer hata diya, wo bas shor tha.
//    - Dono hisse `Expanded` hain, isliye barabar chaude rehte hain — na
//      khinchte hain na sikudte hain.
// ============================================================================

/// Kukdukoo (non-veg khana) grahak app ka package.
const String kKukdukooPackage = 'com.kukdukoo.customer';

/// Kukdukoo ki APK ka seedha link (Firebase Hosting par padi hai).
///
/// 5 Sep 2026, Sachin: "ye link add kar do, click karte hi ye chale."
///
/// Wajah: Kukdukoo abhi Play par **closed testing** mein hai (12 tester x 14 din
/// wali shart poori nahi hui). Uska Play page aam grahak ko khulta hi nahi —
/// isliye Play bhejne ka koi matlab nahi. Tab tak seedhe APK par bhej rahe hain.
///
/// ✅ 13 Oct 2026 — Kukdukoo Play par LIVE hai, isliye ab `null`: button
/// seedha Play Store ka page kholta hai (Sachin). Kabhi phir APK par bhejna ho
/// to yahan link likh do.
const String? kKukdukooApkUrl = null;

/// Papto (ride) grahak app ka package.
const String kPaptoPackage = 'com.pawanvegride.rider';

/// Seedha Play Store kholne wala apna raasta (`MainActivity.kt` mein).
const MethodChannel _playChannel = MethodChannel('pawanveg/play_store');

/// Play Store par us app ka page kholta hai.
///
/// ⚠️ SEEDHA `url_launcher` SE `market://` MAT BHEJNA. 1 Sep 2026 ko phone par
/// yahi pakda gaya: Android us par **"Open with" ka chooser** khol deta hai,
/// kyunki `market:` ko ek se zyada store handle karte hain. Test wale Samsung
/// (Korean model) par teen aa gaye — One Store, Galaxy Store aur Google Play.
/// Grahak ko chunna padta, aur galat store chun le to kuch milta hi nahi.
///
/// Isliye pehla raasta apna channel hai, jo Intent par
/// `setPackage("com.android.vending")` lagata hai — koi chooser nahi.
/// Wo kisi wajah se na chale to browser wala link.
/// iPhone par Kukdukoo/Papto ke App Store link. Jab tak khaali hain, patti
/// iPhone par dikhti hi nahi — Play Store ka link wahan kisi kaam ka nahi.
const Map<String, String> kAppStoreLinks = {
  // kKukdukooPackage: 'https://apps.apple.com/app/id...',
  // kPaptoPackage: 'https://apps.apple.com/app/id...',
};

Future<void> playStoreKholo(String packageName) async {
  if (Platform.isIOS) {
    final String? link = kAppStoreLinks[packageName];
    if (link != null) await linkKholo(link);
    return;
  }
  try {
    final bool khula = (await _playChannel.invokeMethod<bool>('kholo', {'package': packageName})) ?? false;
    if (khula) return;
  } catch (e) {
    log('[dusra-app] Play channel nahi chala ($packageName): $e');
  }
  try {
    await launchUrl(
      Uri.parse('https://play.google.com/store/apps/details?id=$packageName'),
      mode: LaunchMode.externalApplication,
    );
  } catch (e) {
    log('[dusra-app] Play ka link nahi khula ($packageName): $e');
  }
}

/// Browser mein koi link kholta hai (APK ka seedha link isi se jaata hai).
///
/// APK par phone pehle download karta hai, phir "unknown app" ki ijaazat maangta
/// hai — ye Android ka apna tarika hai, isme hum kuch nahi kar sakte.
Future<void> linkKholo(String url) async {
  try {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (e) {
    log('[dusra-app] Link nahi khula ($url): $e');
  }
}

/// Home ke neeche wali patti — do hisse, ek hi card mein.
class DusreAppKeButton extends StatelessWidget {
  const DusreAppKeButton({super.key});

  @override
  Widget build(BuildContext context) {
    if (Platform.isIOS && kAppStoreLinks.length < 2) return const SizedBox.shrink();
    final themeChange = Provider.of<DarkThemeProvider>(context);
    final bool gehra = themeChange.getThem();

    final Color patti = gehra ? AppThemeData.grey800 : AppThemeData.grey50;
    final Color kinara = gehra ? AppThemeData.grey700 : AppThemeData.grey200;

    return Container(
      // Kinare se thodi door — warna patti screen se chipki hui lagti hai.
      margin: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: patti,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: kinara, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: gehra ? 0.45 : 0.13),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: _AppKaHissa(
                icon: 'assets/images/kukdukoo_app_icon.png',
                kaam: 'Order Non-Veg',
                appKaNaam: 'Kukdukoo',
                packageName: kKukdukooPackage,
                apkUrl: kKukdukooApkUrl,
                gehra: gehra,
              ),
            ),
            // Do hisso ke beech baal jitni lakeer — do alag card banane se
            // behtar hai, ye ek hi cheez lagti hai.
            VerticalDivider(width: 1, thickness: 1, color: kinara),
            Expanded(
              child: _AppKaHissa(
                icon: 'assets/images/papto_app_icon.png',
                kaam: 'Book a Ride',
                appKaNaam: 'Papto',
                packageName: kPaptoPackage,
                gehra: gehra,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Patti ka ek hissa — app ka icon, kya milega, aur kis app par.
class _AppKaHissa extends StatelessWidget {
  final String icon;
  final String kaam;
  final String appKaNaam;
  final String packageName;
  final bool gehra;

  /// Diya hua ho to Play Store ki jagah seedha yahi link khulta hai.
  final String? apkUrl;

  const _AppKaHissa({
    required this.icon,
    required this.kaam,
    required this.appKaNaam,
    required this.packageName,
    required this.gehra,
    this.apkUrl,
  });

  @override
  Widget build(BuildContext context) {
    final Color motaRang = gehra ? AppThemeData.grey50 : AppThemeData.grey900;
    final Color halkaRang = gehra ? AppThemeData.grey400 : AppThemeData.grey500;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          final String? apk = apkUrl;
          if (apk != null && apk.isNotEmpty) {
            linkKholo(apk);
          } else {
            playStoreKholo(packageName);
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // App icon CHAUKOR rakha hai (halke gol kone ke saath) — gol
              // katne par Papto ka naam padha hi nahi jaata tha.
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(
                    color: gehra ? AppThemeData.grey700 : AppThemeData.grey200,
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  icon,
                  height: 26,
                  width: 26,
                  fit: BoxFit.cover,
                  // Asset kisi wajah se na mile to patti phir bhi kaam ki rahe.
                  errorBuilder: (_, __, ___) => const SizedBox(height: 26, width: 26),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      kaam,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: motaRang,
                        fontSize: 12.5,
                        height: 1.15,
                        fontFamily: AppThemeData.semiBold,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      appKaNaam,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: halkaRang,
                        fontSize: 10.5,
                        height: 1.2,
                        fontFamily: AppThemeData.regular,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
