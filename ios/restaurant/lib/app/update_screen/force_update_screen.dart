import 'dart:developer';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:provider/provider.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/utils/dark_theme_provider.dart';
import 'package:restaurant/widget/translated_text.dart';
import 'package:url_launcher/url_launcher.dart';

/// Zaroori update ka parda
///
/// Splash ise tabhi kholta hai jab Firestore ke `settings/Version` mein
/// `min_version_code_partner` phone par lagi app se bada ho
/// (dekho `FireStoreUtils.zarooriUpdateChahiye()`).
///
/// Yahan se dukaandar aage nahi ja sakta — na back button se, na kisi aur
/// raste se. Isi liye ye screen `PopScope(canPop: false)` mein lipti hai.
///
/// Update do tareeke se hota hai:
///
/// 1. **Play ka apna parda** (`InAppUpdate.performImmediateUpdate`) — app
///    chhode bina wahin update ho jaata hai. Ye tabhi chalta hai jab app Play
///    Store se hi lagi ho.
/// 2. **Play Store ka page** — pehla tareeka na chale (side-loaded APK, ya Play
///    Services na ho) to seedha Store khul jaata hai.
///
/// > ⚠️ Link yahan HAATH SE likha hai, `Constant.googlePlayLink` se nahi. Wo
/// > field `settings/Version` mein ek hi hai aur GRAHAK wali app ki taraf le
/// > jaata hai — dukaandar ko wahan bhejna galat hota.
class ForceUpdateScreen extends StatefulWidget {
  const ForceUpdateScreen({super.key});

  @override
  State<ForceUpdateScreen> createState() => _ForceUpdateScreenState();
}

class _ForceUpdateScreenState extends State<ForceUpdateScreen> {
  static const String playLink =
      "https://play.google.com/store/apps/details?id=com.pawanveg.partner";

  /// iPhone wali dukaan app ka App Store link. App Store par aate hi yahan
  /// `https://apps.apple.com/app/id<APP_ID>` likhna hai. Khaali ho to iPhone
  /// par App Store app ki "Updates" wali jagah khulti hai.
  static const String appStoreLink = "";

  bool chalRahaHai = false;

  Future<void> updateKaro() async {
    if (chalRahaHai) return;
    setState(() => chalRahaHai = true);

    if (Platform.isIOS) {
      // iPhone par Play ka parda nahi hota — seedha App Store
      final link = appStoreLink.isNotEmpty ? appStoreLink : "itms-apps://apps.apple.com/account/updates";
      try {
        await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication);
      } catch (e) {
        log("App Store nahi khula :: $e");
      }
      if (mounted) setState(() => chalRahaHai = false);
      return;
    }

    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        await InAppUpdate.performImmediateUpdate();
        return;
      }
      log("in_app_update ne update nahi dikhaya :: ${info.updateAvailability}");
    } catch (e) {
      log("in_app_update fail :: $e");
    }

    try {
      await launchUrl(Uri.parse(playLink), mode: LaunchMode.externalApplication);
    } catch (e) {
      log("Play Store nahi khula :: $e");
    }
    if (mounted) setState(() => chalRahaHai = false);
  }

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    final bool dark = themeChange.getThem();

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  height: 96,
                  width: 96,
                  decoration: BoxDecoration(
                    color: AppThemeData.secondary300.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.system_update_rounded,
                    size: 48,
                    color: AppThemeData.secondary300,
                  ),
                ),
                const SizedBox(height: 24),
                TranslatedText(
                  "A new version is available",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 22,
                    fontFamily: AppThemeData.semiBold,
                    color: dark ? AppThemeData.grey50 : AppThemeData.grey900,
                  ),
                ),
                const SizedBox(height: 12),
                TranslatedText(
                  "Please update the app to keep receiving orders. This update fixes important issues.",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    fontFamily: AppThemeData.regular,
                    color: dark ? AppThemeData.grey300 : AppThemeData.grey600,
                  ),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: chalRahaHai ? null : updateKaro,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppThemeData.secondary300,
                      disabledBackgroundColor: AppThemeData.secondary300.withValues(alpha: 0.6),
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: chalRahaHai
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const TranslatedText(
                            "Update now",
                            style: TextStyle(fontSize: 16, color: Colors.white),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
