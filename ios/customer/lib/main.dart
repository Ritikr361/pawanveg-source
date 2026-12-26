import 'package:customer/utils/product_link.dart';
import 'dart:async';
import 'package:customer/utils/live_track.dart';
import 'package:customer/utils/auto_location.dart';
import 'dart:convert';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:customer/app/splash_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/global_setting_controller.dart';
import 'package:customer/firebase_options.dart';
import 'package:customer/models/language_model.dart';
import 'package:customer/services/database_helper.dart';
import 'package:customer/services/localization_service.dart';
import 'package:customer/services/meta_events.dart';
import 'package:customer/themes/styles.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/utils/dynamic_traslator.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/preferences.dart';
import 'package:customer/utils/translation_notifier.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:customer/utils/notification_service.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_easyloading/flutter_easyloading.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ---------------------------------------------------------------------
  //  Chetavni: panel ka pata abhi bhi is computer/LAN par to nahi?
  //
  //  Aisa APK dukaan/driver/grahak ko de diya to unke phone par online
  //  payment kaam KAREGA HI NAHI - wo hamare ghar ke WiFi par nahi hote.
  //  Pehle ye galti chup-chaap nikal jaati thi aur dhoondhne mein kaafi
  //  waqt lagta tha. Ab app shuru hote hi log mein saaf dikh jaayega.
  // ---------------------------------------------------------------------
  if (Constant.panelKaPataLocalHai) {
    debugPrint("=========================================================");
    debugPrint(" DHYAN: panel ka pata abhi bhi local hai -> ${Constant.globalUrl}");
    debugPrint(" Aisi APK kisi ko mat dena - uske phone par payment nahi chalega.");
    debugPrint(" Sahi tarika:");
    debugPrint("   flutter build apk --dart-define=PANEL_URL=https://<apna-panel>/");
    debugPrint("=========================================================");
  }

  // Initialize Firebase app depending on environment
  // Initialize the correct Firebase app
  FirebaseApp firebaseApp = await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  // App band ya background mein ho tab bhi order ki jaankari pahunche.
  //
  // Ye line pehle thi hi nahi - uska code notification_service.dart mein
  // COMMENT kiya hua pada tha. Us par dhyan isliye nahi gaya kyunki server
  // tab `notification` bhejta tha aur Android khud notification bana deta
  // tha. Ab server data-only bhejta hai (taaki dukaan ka tez alert chal
  // sake), aur us par Android khud kuch nahi banata - matlab is line ke
  // bina grahak ko app band hone par KOI notification jaata hi nahi tha.
  //
  // Dhyan: ye runApp() se PEHLE hona zaroori hai.
  FirebaseMessaging.onBackgroundMessage(firebaseMessageBackgroundHandle);

  if (currentEnv == FirebaseEnv.defaultDb) {
    // Initialize FirestoreUtils with default DB
    FireStoreUtils.instance.init(firebaseApp);
  } else {
    FireStoreUtils.instance.init(firebaseApp, databaseId: 'staging'); // pass databaseId if named DB
  }

  await FirebaseAppCheck.instance.activate(
    webProvider: ReCaptchaV3Provider('recaptcha-v3-site-key'),
    androidProvider: AndroidProvider.playIntegrity,
    appleProvider: AppleProvider.debug,
  );

  DatabaseHelper.instance;
  await Preferences.initPref();

  // Meta ko app launch/install ki khabar. runApp() se pehle isliye ki SDK ka
  // auto-log pehle hi session shuru kar chuka hota hai — yahan sirf uski
  // setting on kar rahe hain. Fail ho to andar hi chup-chaap ruk jayega.
  // TEST copy: Meta band, warna asli ad ki ginti bigadti hai
  // await MetaEvents.init();
  // Live support — grahak abhi kahan hai (utils/live_track.dart). Await nahi:
  // tracking ki wajah se app ek pal bhi na ruke.
  unawaited(LiveTrack.init());
  // Share kiye product ka link (utils/product_link.dart)
  unawaited(ProductLink.shuru());
  // _initLanguage();
  runApp(
    const MyApp(),
  );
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
//   final language = Constant.getLanguage(); // from SharedPreferences
//   DynamicTranslator.setLanguage(language.slug ?? 'en');

//   /// ✅ Notify ML translator
//   DynamicTranslator.clearCache();
//   TranslationNotifier.notify();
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
    getCurrentAppTheme();
    // App wapas khule to location taaza — dekho AutoLocation.appWapasAayi
    if (state == AppLifecycleState.paused) {
      AutoLocation.appPeecheGayi();
      LiveTrack.online(false);
    } else if (state == AppLifecycleState.resumed) {
      AutoLocation.appWapasAayi();
      LiveTrack.online(true);
    }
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
            title: 'Pawanveg',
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
            // 16 Oct 2026: phone ka font bahut bada ho (Redmi par 1.4 tha) to naam
            // kat jaate the ("Plan a Celebrati…", "Anniversar"). Font bada hi rahega,
            // par 1.15 guna se upar nahi — design na toote.
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              // iPhone: halke parde par ghadi/battery kaale dikhen (pehle safed par safed the)
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
                child: EasyLoading.init()(context, child),
              ),
            ),
            routingCallback: (routing) => LiveTrack.screen(routing?.current),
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
