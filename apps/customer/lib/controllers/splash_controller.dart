import 'dart:async';
import 'dart:developer';
import 'package:customer/models/BannerModel.dart';
import 'package:customer/widget/hero_banner.dart';
import 'package:customer/app/auth_screen/login_screen.dart';
import 'package:customer/app/dash_board_screens/dash_board_screen.dart';
import 'package:customer/app/help_support_screen/help_support_screen.dart';
import 'package:customer/app/location_permission_screen/location_permission_screen.dart';
import 'package:customer/app/maintenance_mode_screen/maintenance_mode_screen.dart';
import 'package:customer/app/on_boarding_screen.dart';
import 'package:customer/app/update_screen/force_update_screen.dart';
import 'package:customer/constant/collection_name.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/models/user_model.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/auto_location.dart';
import 'package:customer/utils/naram_update.dart';
import 'package:customer/utils/notification_service.dart';
import 'package:customer/utils/preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

class SplashController extends GetxController {
  /// Apne aap location ka kaam (7 Sep 2026).
  ///
  /// Splash ke 3 second aur GPS ka intezaar **saath-saath** chalte hain, ek ke
  /// baad ek nahi. Isiliye ye yahan shuru hota hai aur nateeja `redirectScreen`
  /// mein liya jaata hai — warna grahak ko 3 + 7 second baithna padta.
  Future<ShippingAddress?>? _pataKhoj;

  @override
  void onInit() {
    _pataKhoj = AutoLocation.abhiKaPata();
    // 15 Oct 2026: splash ke 3 sec mein home ke bade banner ka video download +
    // taiyar — home khulte hi bina der chale (widget/hero_banner.dart)
    unawaited(FireStoreUtils.getHomeTopBanner().then(BannerVideoTaiyar.pehleSeLao).catchError((_) {}));
    // (jaanch ki build: HERO_TEST wale nakli banner bhi — home_screen_two.dart dekho)
    const jaanch = String.fromEnvironment('HERO_TEST');
    if (jaanch.isNotEmpty) BannerVideoTaiyar.pehleSeLao(jaanch.split('|').map((u) => BannerModel(photo: u.split('~')[0])).toList());
    Timer(const Duration(seconds: 3), () => redirectScreen());
    super.onInit();
  }

  // ==========================================================================
  //  SPLASH PAR ATAKNA — 10 Oct 2026 (driver app mein 4 Oct ko yahi theek hua)
  // --------------------------------------------------------------------------
  //  Sachin ke OnePlus par pakda: net kamzor ho to Firestore "unavailable"
  //  deta hai, isMaintenanceMode() exception phenkta, koi pakadta nahi — aur
  //  app logo par hamesha ke liye ruki rehti. Teen aur raaste the:
  //   1. isLogin()/getUserProfile() net ki galti par bhi "user nahi" lautate
  //      the — matlab grahak ka LOGOUT
  //   2. profile null aaye to koi screen khulti hi nahi
  //   3. notification se khuli app (initialMessage) kahin nahi jaati thi
  //  Saath mein: offline mein updateUser() ka await server ka intezaar karta
  //  hai — token wala save ab peeche chalta hai.
  //  Ab galti par 5 second baad dobara koshish, aur grahak ko saaf sandesh.
  // ==========================================================================
  Future<void> redirectScreen() async {
    try {
      final pahuncha = await _redirect().timeout(const Duration(seconds: 30));
      if (pahuncha) return;
    } catch (e) {
      debugPrint('[splash] aage nahi badh paye: $e');
    }
    ShowToastDialog.showToast("No internet connection. Retrying...");
    Timer(const Duration(seconds: 5), () => redirectScreen());
  }

  bool _updateDekha = false;

  /// Firestore ki phone par padi copy — na ho to null (server ka intezaar nahi)
  Future<DocumentSnapshot<Map<String, dynamic>>?> _cacheSe(DocumentReference<Map<String, dynamic>> ref) async {
    try {
      final d = await ref.get(const GetOptions(source: Source.cache));
      return d.exists ? d : null;
    } catch (_) {
      return null;
    }
  }

  /// true = kisi screen par bhej diya; false = dobara koshish karni hai
  Future<bool> _redirect() async {
    // Maintenance: phone ki copy turant; server wali jaanch peeche, aur chalu
    // nikle to tab bhi maintenance screen par bhej do
    final mRef = FireStoreUtils.fireStore.collection(CollectionName.settings).doc('maintenance_mode_settings');
    // 23 Nov 2026: phone ki copy "band" kahe to bhi server se pakka karo.
    // Pehle yahin return ho jaata tha aur server se kabhi poochha hi nahi
    // jaata — copy kabhi taazi nahi hoti thi, aur maintenance hatne ke baad
    // bhi jis phone ne band ke waqt app khola tha wo hamesha atka rehta tha.
    final mCache = await _cacheSe(mRef);
    if (mCache?.data()?['customerApp'] == true) {
      bool bandHai = true; // net na ho to phone ki copy hi maano
      try {
        final d = await mRef.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
        bandHai = d.data()?['customerApp'] == true;
      } catch (e) {
        debugPrint('[splash] maintenance server se nahi pooch paye: $e');
      }
      if (bandHai) {
        Get.offAll(() => MaintenanceModeScreen());
        return true;
      }
    } else {
      unawaited(mRef.get().then((d) {
        if (d.data()?['customerApp'] == true) Get.offAll(() => MaintenanceModeScreen());
      }).catchError((_) {}));
    }

    // Zaroori update ka pehra — maintenance ke turant baad, baaki har cheez se
    // pehle. Yahi ek jagah hai jahan se app ka har raasta guzarta hai.
    //
    // Ye jaanch chup-chaap fail hoti hai (dekho zarooriUpdateChahiye) —
    // internet na ho to grahak ka app rukega nahi.
    if (await FireStoreUtils.zarooriUpdateChahiye() == true) {
      Get.offAll(() => const ForceUpdateScreen());
      return true;
    }

    // ------------------------------------------------------------------
    //  Naram update ka banner — Play ka wo parda jo neeche se aata hai
    //  ("Update available ... You can keep using this app").
    //
    //  ⚠️ `await` JAAN-BOOJH KAR nahi lagaya. `startFlexibleUpdate()` tab
    //     tak poora nahi hota jab tak download khatam na ho jaye — wo kai
    //     minute le sakta hai. Await karte to app splash par hi atki
    //     rehti. Wo function apni har galti khud sambhalta hai.
    //  Dobara koshish par banner dobara na bulaya jaye — isliye _updateDekha.
    // ------------------------------------------------------------------
    if (!_updateDekha) {
      _updateDekha = true;
      unawaited(NaramUpdate.dekho());
    }

    // ------------------------------------------------------------------
    //  Apne aap location (7 Sep 2026) — Zomato/Swiggy jaisa.
    //
    //  Kaam `onInit` mein hi shuru ho chuka hai; yahan sirf uska nateeja lete
    //  hain. Poora hisaab `utils/auto_location.dart` mein likha hai.
    //
    //  ⚠️ Hadd zaroori hai (26 Sep 2026, Redmi par pakda): ijaazat ka parda
    //  grahak ke jawab ke bina band ho jaye to `requestPermission()` kabhi
    //  lautta hi nahi aur app logo par hi atki rehti thi.
    // ------------------------------------------------------------------
    final ShippingAddress? gpsPata = await (_pataKhoj ?? Future<ShippingAddress?>.value())
        .timeout(const Duration(seconds: 20), onTimeout: () => null);
    if (gpsPata != null) {
      Constant.selectedLocation = gpsPata;
    }

    if (Preferences.getBoolean(Preferences.isClickOnNotification) == true) {
      Get.to(HelpSupportScreen(isNavigateViaNotification: true));
      return true;
    }
    if (Preferences.getBoolean(Preferences.isFinishOnBoardingKey) == false) {
      Get.offAll(const OnBoardingScreen());
      return true;
    }
    if (FirebaseAuth.instance.currentUser == null) {
      await FirebaseAuth.instance.signOut();
      Get.offAll(const LoginScreen());
      return true;
    }

    // isLogin()/getUserProfile() net ki galti par bhi "user nahi" lautate
    // the — aur yahan uska matlab tha grahak ka LOGOUT. Isliye doc seedha
    // padhte hain: galti = dobara koshish, doc sach mein na ho = login.
    // Profile pehle phone ki copy se (turant) — na ho tab server se.
    final uRef = FireStoreUtils.fireStore.collection(CollectionName.users).doc(FireStoreUtils.getCurrentUid());
    final doc = await _cacheSe(uRef) ?? await uRef.get();
    if (!doc.exists || doc.data() == null) {
      await FirebaseAuth.instance.signOut();
      Get.offAll(const LoginScreen());
      return true;
    }
    final UserModel userModel = UserModel.fromJson(doc.data()!);
    log(userModel.toJson().toString());
    if (userModel.role != Constant.userRoleCustomer || userModel.active != true) {
      await FirebaseAuth.instance.signOut();
      Get.offAll(const LoginScreen());
      return true;
    }

    // Token ka save peeche chalta hai — offline mein ye await par atak jaata
    unawaited(() async {
      try {
        userModel.fcmToken = await NotificationService.getToken();
        await FireStoreUtils.updateUser(userModel);
      } catch (e) {
        debugPrint('[splash] token save nahi hua: $e');
      }
    }());

    // Notification se khuli app bhi ab yahin se dashboard par jaati hai —
    // pehle wo kahin nahi jaati thi. Notification ka apna kaam
    // notification_service ka getInitialMessage() karta hai.
    if (gpsPata != null) {
      // `Constant.selectedLocation` upar bhar chuka hai.
      Get.offAll(const DashBoardScreen());
    } else {
      // 🔴 13 Oct 2026: saved address par ab nahi jaate — sirf GPS (Sachin).
      // GPS na mile to "Turn on location" screen, wahan se aage tabhi jab mile.
      Get.offAll(const LocationPermissionScreen());
    }
    return true;
  }

  // Future<void> handleMessageClick({required String type, required String role, required bool isBgApp}) async {
  //   final String uid = FireStoreUtils.getCurrentUid();
  //   if (type == 'admin_chat' && uid.isNotEmpty) {
  //     await Preferences.setBoolean(Preferences.isClickOnNotification, true);
  //     if (isBgApp == false) {
  //       Get.offAll(HelpSupportScreen(isNavigateViaNotification: true));
  //     }
  //   } else if (type == 'orderChat') {
  //     DashBoardController dashBoardScreen = Get.put(DashBoardController());
  //     dashBoardScreen.selectedIndex.value = 4;
  //     Get.offAll(DashBoardScreen());
  //     if (role == Constant.userRoleVendor) {
  //       Get.to(RestaurantInboxScreen());
  //     } else {
  //       Get.to(DriverInboxScreen());
  //     }
  //   }
  // }
}
