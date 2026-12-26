import 'package:driver/services/meta_events.dart';
import 'dart:async';
import 'dart:convert';
import 'package:driver/app/order_alert_screen/order_alert_screen.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:driver/app/splash_screen.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/controllers/global_setting_controller.dart';
import 'package:driver/firebase_options.dart';
import 'package:driver/models/language_model.dart';
import 'package:driver/services/audio_player_service.dart';
import 'package:driver/services/localization_service.dart';
import 'package:driver/themes/styles.dart';
import 'package:driver/utils/dark_theme_provider.dart';

import 'package:driver/utils/fire_store_utils.dart';
import 'package:driver/utils/preferences.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:driver/utils/notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

void main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized(); //<= the key is here

    // -------------------------------------------------------------------
    //  Chetavni: panel ka pata abhi bhi is computer/LAN par to nahi?
    //
    //  Aisa APK dukaan/driver/grahak ko de diya to unke phone par online
    //  payment kaam KAREGA HI NAHI - wo hamare ghar ke WiFi par nahi hote.
    //  Pehle ye galti chup-chaap nikal jaati thi aur dhoondhne mein kaafi
    //  waqt lagta tha. Ab app shuru hote hi log mein saaf dikh jaayega.
    // -------------------------------------------------------------------
    if (Constant.panelKaPataLocalHai) {
      debugPrint("=========================================================");
      debugPrint(" DHYAN: panel ka pata abhi bhi local hai -> ${Constant.globalUrl}");
      debugPrint(" Aisi APK kisi ko mat dena - uske phone par payment nahi chalega.");
      debugPrint(" Sahi tarika:");
      debugPrint("   flutter build apk --dart-define=PANEL_URL=https://<apna-panel>/");
      debugPrint("=========================================================");
    }

    FirebaseApp firebaseApp = await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // App band ya background mein ho tab bhi naye order ka alert aaye.
    // Ye line pehle thi hi nahi (uska code comment kiya hua tha aur handler
    // sirf ek line log karta tha), isliye app band hone par driver ko naye
    // order ka kuch pata hi nahi chalta tha.
    // Dhyan: ye runApp() se PEHLE hona zaroori hai.
    FirebaseMessaging.onBackgroundMessage(firebaseMessageBackgroundHandle);

    if (currentEnv == FirebaseEnv.defaultDb) {
      FireStoreUtils.instance.init(firebaseApp);
    } else {
      FireStoreUtils.instance.init(firebaseApp, databaseId: 'staging'); // pass databaseId if named DB
    }

    await FirebaseAppCheck.instance.activate(
      webProvider: ReCaptchaV3Provider('recaptcha-v3-site-key'),
      androidProvider: AndroidProvider.playIntegrity,
      appleProvider: AppleProvider.appAttest,
    );
    await Preferences.initPref();
    await MetaEvents.init();
    // _initLanguage();
    runApp(const MyApp());
  }, (error, stackTrace) {});
}

// Future<void> _initLanguage() async {
//   final storedLang = Preferences.getString(Preferences.languageCodeKey);

//   if (storedLang.isEmpty) {
//     final defaultLang = LanguageModel(
//       slug: "en",
//       isRtl: false,
//       title: "english",
//     );
//     await Preferences.setString(
//       Preferences.languageCodeKey,
//       jsonEncode(defaultLang.toJson()),
//     );
//   }

/// ✅ Set initial locale BEFORE runApp
//   final language = Constant.getLanguage(); // from SharedPreferences
//   Constant.currentLangCode = language.slug!;
//   DynamicTranslator.setLanguage(language.slug ?? 'en');

//   /// ✅ Notify ML translator
// }

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  DarkThemeProvider themeChangeProvider = DarkThemeProvider();

  @override
  void initState() {
    getCurrentAppTheme();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Preferences.getString(Preferences.languageCodeKey).toString().isNotEmpty) {
        LanguageModel languageModel = Constant.getLanguage();
        LocalizationService().changeLocale(languageModel.slug.toString());
      } else {
        LanguageModel languageModel = LanguageModel(slug: "en", isRtl: false, title: "English");
        Preferences.setString(Preferences.languageCodeKey, jsonEncode(languageModel.toJson()));
        LocalizationService().changeLocale(languageModel.slug.toString());
      }
    });
    super.initState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.paused) {
      AudioPlayerService.initAudio();
    }
    // App wapas saamne aaya — rider ki location turant taaza (freeze ke baad GPS
    // ki request kabhi-kabhi judti hi nahi thi; 4 Oct 2026)
    if (state == AppLifecycleState.resumed && Get.isRegistered<DashBoardController>()) {
      Get.find<DashBoardController>().appWapasAaya();
    }
    getCurrentAppTheme();
  }

  void getCurrentAppTheme() async {
    themeChangeProvider.darkTheme = await themeChangeProvider.darkThemePreference.getTheme();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) {
        return themeChangeProvider;
      },
      child: Consumer<DarkThemeProvider>(
        builder: (context, value, child) {
          return GetMaterialApp(
            title: 'Pawanveg Driver',
            debugShowCheckedModeBanner: false,
            theme: Styles.themeData(
                themeChangeProvider.darkTheme == 0
                    ? true
                    : themeChangeProvider.darkTheme == 1
                        ? false
                        : false,
                context),
            localizationsDelegates: const [
              CountryLocalizations.delegate,
            ],
            locale: LocalizationService.locale,
            fallbackLocale: LocalizationService.locale,
            translations: LocalizationService(),
            // -------------------------------------------------------------
            //  Order alert sabse UPAR (30 Sep 2026 — wapas aaya)
            //
            //  `builder` Navigator ke upar hota hai — app ki apni navigation
            //  (jagah-jagah Get.offAll) alert ko mita nahi sakti.
            // -------------------------------------------------------------
            builder: (context, child) => OrderAlertHost(child: EasyLoading.init()(context, child)),
            home: GetBuilder<GlobalSettingController>(
              init: GlobalSettingController(),
              builder: (context) {
                return const SplashScreen();
              },
            ),
          );
        },
      ),
    );
  }
}
