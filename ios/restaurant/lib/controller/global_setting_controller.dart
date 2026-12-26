import 'dart:async';
import 'dart:developer';

import 'package:restaurant/constant/collection_name.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/models/currency_model.dart';
import 'package:restaurant/utils/fire_store_utils.dart';
import 'package:restaurant/utils/notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get/get.dart';

class GlobalSettingController extends GetxController {
  @override
  void onInit() {
    notificationInit();
    getCurrentCurrency();
    super.onInit();
  }

  // ⚠️ 21 Aug 2026 ke notification sudhaar (0bf9447) mein ye currency wala hissa
  // galti se hat gaya tha — `Constant.currencyModel` kabhi bharta hi nahi tha, aur
  // jo bhi screen "${Constant.currencyModel!.symbol}" dikhati (product jodna, 18
  // jagah) wo grey ho jaati thi. Wapas 7 Oct 2026. Load hone tak ₹ (pehle $ tha).
  Future<void> getCurrentCurrency() async {
    Constant.currencyModel ??= CurrencyModel(id: "", code: "INR", decimalDigits: 2, enable: true, name: "Indian Rupee", symbol: "₹", symbolAtRight: false);
    FireStoreUtils.fireStore.collection(CollectionName.currencies).where("isActive", isEqualTo: true).snapshots().listen((event) {
      if (event.docs.isNotEmpty) {
        Constant.currencyModel = CurrencyModel.fromJson(event.docs.first.data());
      }
    }, onError: (e) => log('Currency nahi aayi: $e'));
    await FireStoreUtils.getSettings();
  }

  NotificationService notificationService = NotificationService();

  StreamSubscription<User?>? _loginKaDhyan;
  StreamSubscription<String>? _tokenKaDhyan;

  // ==========================================================================
  //  21 Aug 2026 — NOTIFICATION KYUN NAHI AA RAHE THE
  //
  //  Cloud Function ne saaf bataya:  messaging/mismatched-credential
  //  Matlab: jo pata (fcmToken) Firestore me pada hai wo KISI AUR Firebase
  //  project ka hai — yaani app naya pata bana kar save hi nahi kar raha tha.
  //
  //  PEHLI WAJAH: purana code sirf app KHULTE HI save karta tha. Us waqt
  //  Firebase Auth apna purana login abhi bahal kar hi raha hota hai, isliye
  //  `currentUser` khali hota hai aur poora hissa chhoot jaata hai.
  //
  //  DOOSRI WAJAH (isi se pehla sudhar bhi bekaar gaya): saara kaam
  //  `initInfo().then(...)` ke ANDAR tha. `initInfo()` permission maangta hai
  //  aur local-notification ka poora dhaancha khada karta hai — wo kabhi
  //  atak jaye to `.then()` chalta hi nahi, aur pata kabhi save nahi hota.
  //
  //  AB:
  //    - Pata save karne ka kaam `initInfo()` se BILKUL ALAG hai
  //    - `authStateChanges()` — login bahal/naya hote hi save
  //    - `onTokenRefresh` — Android naya pata de to turant save
  //    - `fcmTokenUpdatedAt` bhi likhte hain, taaki pakka pata chale ki
  //      likhai asli me hui ya nahi (bina iske andaza hi lagana padta tha)
  //    - Sirf ye do field likhte hain, poora user document nahi
  // ==========================================================================
  void notificationInit() {
    // 1. Alag se — kisi cheez ka intezaar kiye bina
    _pataSaveKaro();

    _loginKaDhyan?.cancel();
    _loginKaDhyan = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) _pataSaveKaro();
    });

    _tokenKaDhyan?.cancel();
    _tokenKaDhyan = FirebaseMessaging.instance.onTokenRefresh.listen((naya) {
      _pataSaveKaro(naya);
    });

    // 2. Notification ka baaki dhaancha — ye atke to bhi upar wala kaam ho chuka
    notificationService.initInfo().then((_) {
      _pataSaveKaro();
    }).catchError((e) {
      log('[fcm] initInfo me dikkat: $e');
    });
  }

  Future<void> _pataSaveKaro([String? diyaHuaToken]) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final String? token = diyaHuaToken ?? await NotificationService.getToken();
      if (token == null || token.trim().isEmpty) {
        log('[fcm] pata mila hi nahi');
        return;
      }

      await FireStoreUtils.fireStore.collection('users').doc(user.uid).set({
        'fcmToken': token,
        'fcmTokenUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      log('[fcm] pata save ho gaya');
    } catch (e) {
      log('[fcm] pata save nahi hua: $e');
    }
  }

  @override
  void onClose() {
    _loginKaDhyan?.cancel();
    _tokenKaDhyan?.cancel();
    super.onClose();
  }
}
