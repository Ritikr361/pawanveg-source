import 'package:driver/app/naya_partner/naya_partner.dart';
import 'package:driver/app/naya_partner/welcome_screen.dart';
import 'dart:async';
import 'dart:developer';
import 'package:driver/app/auth_screen/login_screen.dart';
import 'package:driver/app/dash_board_screen/dash_board_screen.dart';
import 'package:driver/app/maintenance_mode_screen/maintenance_mode_screen.dart';
import 'package:driver/constant/collection_name.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/models/user_model.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:driver/utils/naram_update.dart';
import 'package:driver/utils/notification_service.dart';
import 'package:driver/utils/preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

class SplashController extends GetxController {
  @override
  void onInit() {
    // 3 second ka pakka intezaar hataya (4 Oct 2026) — app 1 sec mein khule
    Timer(const Duration(milliseconds: 300), () => redirectScreen());
    super.onInit();
  }

  // ==========================================================================
  //  SPLASH PAR ATAKNA — 4 Oct 2026
  // --------------------------------------------------------------------------
  //  Light jaane ke baad (Wi-Fi kamzor) driver app pehli screen par hi atki
  //  rahi. Teen raaste the jahan app hamesha ke liye ruk jaati thi:
  //   1. net na ho to isMaintenanceMode() exception phenkta — koi pakadta nahi
  //   2. profile na mile (null) to koi screen khulti hi nahi
  //   3. notification se app khule to us raaste ki line comment thi
  //  Saath mein: offline mein Firestore ka update() tab tak await par ruka
  //  rehta hai jab tak server haan na bole — token wala save ab await nahi.
  //  Ab galti par 5 second baad dobara koshish, aur driver ko saaf sandesh.
  // ==========================================================================
  Future<void> redirectScreen() async {
    try {
      final pahuncha = await _redirect().timeout(const Duration(seconds: 25));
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
    // jaata — maintenance hatne ke baad bhi phone hamesha atka rehta tha.
    final mCache = await _cacheSe(mRef);
    if (mCache?.data()?['driverApp'] == true) {
      bool bandHai = true; // net na ho to phone ki copy hi maano
      try {
        final d = await mRef.get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 8));
        bandHai = d.data()?['driverApp'] == true;
      } catch (e) {
        debugPrint('[splash] maintenance server se nahi pooch paye: $e');
      }
      if (bandHai) {
        Get.offAll(() => MaintenanceModeScreen());
        return true;
      }
    } else {
      unawaited(mRef.get().then((d) {
        if (d.data()?['driverApp'] == true) Get.offAll(() => MaintenanceModeScreen());
      }).catchError((_) {}));
    }
    {
      // ------------------------------------------------------------------
      //  Naram update ka banner — Play ka wo parda jo neeche se aata hai
      //  ("Update available ... You can keep using this app").
      //
      //  ⚠️ `await` JAAN-BOOJH KAR nahi lagaya. `startFlexibleUpdate()` tab
      //     tak poora nahi hota jab tak download khatam na ho jaye — wo kai
      //     minute le sakta hai. Await karte to app splash par hi atki
      //     rehti. Wo function apni har galti khud sambhalta hai.
      //
      //  ⚠️ adb se lagayi app par ye kabhi nahi dikhega — Play sirf apni lagayi
      //     hui app ka jawab deta hai. Ye bug nahi hai (naram_update.dart dekho).
      // ------------------------------------------------------------------
      if (!_updateDekha) {
        _updateDekha = true;
        unawaited(NaramUpdate.dekho());
      }

      if (Preferences.getBoolean(Preferences.isClickOnNotification) != true) {
        // 8 Oct 2026: intro slide ki jagah Welcome — purana rider ya naya.
        // 15 Oct 2026: pehle yahan isFinishOnBoardingKey dekhte the, par wo sirf
        // purani intro slide set karti thi jo ab kabhi khulti hi nahi. Naya
        // install wala driver login ke baad bhi har baar app khulne par Welcome
        // par pahunch jaata tha — lagta tha "logout ho gaya". Ab sirf login dekho.
        // isLogin()/getUserProfile() net ki galti par bhi "user nahi" lautate
        // the — aur yahan uska matlab tha driver ka LOGOUT. Isliye doc seedha
        // padhte hain: galti = dobara koshish, doc sach mein na ho = login.
        if (FirebaseAuth.instance.currentUser == null) {
          Get.offAll(const WelcomeScreen());
          return true;
        }
        // Profile pehle phone ki copy se (turant) — na ho tab server se
        final uRef = FireStoreUtils.fireStore.collection(CollectionName.users).doc(FireStoreUtils.getCurrentUid());
        final doc = await _cacheSe(uRef) ?? await uRef.get();
        if (!doc.exists || doc.data() == null) {
          await FirebaseAuth.instance.signOut();
          Get.offAll(const LoginScreen());
          return true;
        }
        final UserModel userModel = UserModel.fromJson(doc.data()!);
        Constant.userModel = userModel;
        log(userModel.toJson().toString());
        // Naya rider ka avedan — sign out nahi, checklist / jaanch ka panna
        if (userModel.role == Constant.userRoleDriver && NayaPartner.kholo(userModel)) return true;
        if (userModel.role != Constant.userRoleDriver || userModel.active != true) {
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
        // Notification se khuli app bhi dashboard par (pehle yahan atak jaati thi)
        Get.offAll(const DashBoardScreen());
        return true;
      } else {
        DashBoardController controller = Get.put(DashBoardController());
        controller.drawerIndex.value = 9;
        Get.offAll(DashBoardScreen());
        return true;
      }
    }
  }
}
