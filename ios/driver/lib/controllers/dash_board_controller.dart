import 'package:driver/services/meta_events.dart';
import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:driver/constant/collection_name.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/models/user_model.dart';
import 'package:driver/utils/battery_setting.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:driver/utils/preferences.dart';
import 'package:driver/utils/location_seva.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/material.dart' show AlertDialog, TextButton;
import 'package:get/get.dart';
import 'package:geolocator/geolocator.dart';
import 'package:location/location.dart' show LocationData;

class DashBoardController extends GetxController {
  RxInt drawerIndex = 0.obs;

  @override
  void onInit() {
    // TODO: implement onInit

    getUser();
    // updateDriverOrder() hata diya gaya — neeche wajah likhi hai
    getThem();
    super.onInit();
  }

  @override
  void onReady() {
    super.onReady();
    // Android 14+: poori screen wale order alert ki ijaazat EK BAAR poochho.
    // Rok nahi — "Not now" dabao to app waise hi chalta hai.
    // Full-screen ki ijaazat 8 Oct 2026 ko hatayi — ab poochna nahi (manifest dekho)
    // Future.delayed(const Duration(seconds: 2), NotificationService.fullScreenEkBaarPoocho);

    // 25 Oct 2026: rider pehle se Online ho to switch dabata hi nahi, isliye
    // "Never miss an order" (overlay) ka sawaal app khulne par bhi — din mein ek baar
    Future.delayed(const Duration(seconds: 3), () {
      if (userModel.value.isActive == true && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        OrderUpar.poocho();
      }
    });
  }

  Rx<UserModel> userModel = UserModel().obs;

  DateTime? currentBackPressTime;
  RxBool canPopNow = false.obs;

  Future<void> getUser() async {
    FireStoreUtils.fireStore.collection(CollectionName.users).doc(FireStoreUtils.getCurrentUid()).snapshots().listen(
      (event) {
        if (event.exists) {
          userModel.value = UserModel.fromJson(event.data()!);
          Constant.userModel = UserModel.fromJson(event.data()!);
          // Online -> location chalu, offline -> band (notification bhi hat jata hai)
          if (userModel.value.isActive == true) {
            updateCurrentLocation();
          } else if (locationChaluHai) {
            locationBandKaro();
          }
          // Server ne likha ki is driver ki location chalu order ke dauraan ruk
          // gayi thi (`locationPehredaar`) — battery wala parda dobara dikhao.
          final ruki = event.data()!['locationRukiAt'];
          if (ruki is Timestamp) {
            final ms = ruki.millisecondsSinceEpoch;
            if (ms > Preferences.getInt('locationRukiDekha')) {
              Preferences.setInt('locationRukiDekha', ms);
              BatterySetting.dobaraPoochho().then((_) => BatterySetting.zaroorHoToDikhao());
            }
          }
        }
      },
    );
  }

  RxString isDarkMode = "Light".obs;
  RxBool isDarkModeSwitch = false.obs;

  void getThem() {
    isDarkMode.value = Preferences.getString(Preferences.themKey);
    if (isDarkMode.value == "Dark") {
      isDarkModeSwitch.value = true;
    } else if (isDarkMode.value == "Light") {
      isDarkModeSwitch.value = false;
    } else {
      isDarkModeSwitch.value = false;
    }
  }

  // ==========================================================================
  //  updateDriverOrder() — HATA DIYA GAYA
  // --------------------------------------------------------------------------
  //  YE KYA KARTA THA:
  //  Driver app khulte hi ye pichhle 3 ghante ke SAARE order padhta tha —
  //  kisi bhi dukaan ke, chahe un se is driver ka koi lena-dena na ho — aur
  //  phir un sab par `triggerDelivery = abhi ka waqt` likh kar poora document
  //  dobara SET kar deta tha.
  //
  //  YE JUGAAD KYUN THA:
  //  delivery.js ka setTimeout Cloud Function mein chalta hi nahi tha, isliye
  //  "driver ne jawab nahi diya to agla dhoondho" wala kaam kabhi hota hi
  //  nahi tha. Order "Order Accepted" par atak jaate the. To har driver ka
  //  app unhe "chhoo" kar dispatch dobara chala deta tha.
  //
  //  AB ZAROORAT NAHI:
  //  Wahi kaam ab server par theek se hota hai — driverRequestSweeper
  //  (firebase/functions/products/delivery.js) har minute chalta hai aur
  //  deadline nikal chuke order agle driver ko bhej deta hai.
  //
  //  AUR YE KHATARNAK BHI THA:
  //    - har driver ka app har dukaan ke order PADH leta tha
  //    - aur un par LIKH bhi deta tha — poora document set() se, yaani ek
  //      driver kisi bhi order ko bigaad sakta tha
  //    - isi wajah se Firestore ke niyam kase nahi ja sakte the: order ka
  //      read/write sirf uske grahak, dukaan aur driver tak seemit karte hi
  //      ye query fail ho jaati
  //    - har baar bahut saare bekaar ke write aur Cloud Function chalte the
  //
  //  Isliye ise hata diya. Ab firestore.rules mein order ke sakht niyam lag
  //  sake hain.
  // ==========================================================================


  // ==========================================================================
  //  DRIVER KI LIVE LOCATION — 4 Oct 2026
  // --------------------------------------------------------------------------
  //  SHIKAYAT (Sachin): "Vinod ki location galat bata raha hai" — admin ke live
  //  map par Vinod 28 minute purani jagah par dikh rahe the, jabki order
  //  "Order Shipped" tha. Firestore mein unki location 28 min se badli hi nahi.
  //
  //  JAD: `location` plugin ka `enableBackgroundMode(true)` Android 10+ par
  //  pehle ACCESS_BACKGROUND_LOCATION maangta hai. Wo permission 27 Aug ko
  //  Play ki shart ki wajah se manifest se hataayi gayi thi — isliye plugin
  //  chupchaap PERMISSION_DENIED lauta deta tha aur foreground service kabhi
  //  shuru hi nahi hoti thi. Phone lock hua, ya driver ne Google Maps khola —
  //  location aana band.
  //
  //  AB: `geolocator` ka apna foreground service (notification bar mein
  //  "PawanVeg Rider" ka chalu notification). Android ka niyam: foreground
  //  service app ke KHULE hote shuru ho to baad mein screen band hone par bhi
  //  location milti hai — ACCESS_BACKGROUND_LOCATION ke bina. Manifest mein
  //  FOREGROUND_SERVICE_LOCATION pehle se hai.
  //
  //  Saath mein teen sudhaar:
  //   1. Sirf EK stream — pehle har "Available" switch par naya listener judta
  //      tha aur sab ek saath likhte the.
  //   2. Sirf location wale field `update()` se — pehle poora user document
  //      dobara likha jaata tha (aur har baar pehle padha bhi jaata tha), jisse
  //      beech mein aaya naya order ka offer (`orderRequestData`) mit sakta tha.
  //   3. `locationUpdatedAt` (server ka waqt) — taaki grahak/admin ko pata
  //      chale location kitni purani hai.
  //  Offline hote hi stream (aur notification) band.
  // ==========================================================================
  StreamSubscription<Position>? _locationStream;
  DateTime _aakhriLocation = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _pehredaar;

  bool get locationChaluHai => _locationStream != null;

  // 25 Oct 2026: Android par Firestore mein location ab native LocationSeva.kt
  // likhti hai (app band ho tab bhi, sirf online rehne tak). Ye stream tab sirf
  // app ke andar ke kaam (Constant.locationDataFinal) ke liye hai.
  bool _sevaChalu = false;

  Future<void> updateCurrentLocation() async {
    if (_locationStream != null) return; // pehle se chal raha hai
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        ShowToastDialog.showToast("Please turn on location (GPS) so customers can see you.");
        return;
      }
      LocationPermission ijaazat = await Geolocator.checkPermission();
      if (ijaazat == LocationPermission.denied) {
        ijaazat = await Geolocator.requestPermission();
      }
      if (ijaazat == LocationPermission.denied || ijaazat == LocationPermission.deniedForever) {
        ShowToastDialog.showToast("Location permission is needed to receive and deliver orders.");
        return;
      }

      // iPhone: "While Using" se bhi online rehte location peeche chalti hai
      // (neela indicator), par iOS kabhi app ko suspend kar de to ruk sakti
      // hai. Isliye "Always" maango — rok NAHI, bina iske bhi aage badho.
      if (Platform.isIOS &&
          ijaazat == LocationPermission.whileInUse &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_iosAlwaysMaango());
      }

      final doori = int.tryParse(Constant.driverLocationUpdate.toString()) ?? 20;
      if (Platform.isAndroid) {
        // Disclosure ka parda sirf app saamne ho tab — background mein dialog nahi
        if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
          await OrderUpar.poocho();
        }
        _sevaChalu = await LocationSeva.chalu(doori < 5 ? 5 : doori);
        debugPrint('[location] native seva: $_sevaChalu');
      }
      final LocationSettings settings = Platform.isAndroid && _sevaChalu
          ? AndroidSettings(accuracy: LocationAccuracy.high, distanceFilter: doori < 5 ? 5 : doori, intervalDuration: const Duration(seconds: 10))
          : Platform.isAndroid
          ? AndroidSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: doori < 5 ? 5 : doori,
              intervalDuration: const Duration(seconds: 10),
              foregroundNotificationConfig: const ForegroundNotificationConfig(
                notificationTitle: "PawanVeg Rider",
                notificationText: "Your location is shared while you are available for deliveries.",
                enableWakeLock: true,
                setOngoing: true,
              ),
            )
          : Platform.isIOS
          // iPhone (21 Dec 2026): bina AppleSettings ke app peeche jaate hi
          // location band ho jaati. Info.plist mein UIBackgroundModes=location
          // bhi joda hai — dono saath zaroori hain, warna iOS app tod deta hai.
          ? AppleSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: doori,
              activityType: ActivityType.automotiveNavigation,
              pauseLocationUpdatesAutomatically: false,
              allowBackgroundLocationUpdates: true,
              showBackgroundLocationIndicator: true,
            )
          : LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: doori);

      _aakhriLocation = DateTime.now();
      _pehredaarChalu();
      _locationStream = Geolocator.getPositionStream(locationSettings: settings).listen(
        (Position p) => _locationLikho(p),
        onError: (e) {
          debugPrint('[location] stream band hua: $e — 20 sec mein dobara');
          _locationStream = null;
          Future.delayed(const Duration(seconds: 20), () {
            if (userModel.value.isActive == true) updateCurrentLocation();
          });
        },
        cancelOnError: true,
      );
      debugPrint('[location] chalu (har $doori m / 10 sec)');
      // Oppo/Vivo/Xiaomi jaise phone par ek baar battery/auto-start ki setting
      BatterySetting.zaroorHoToDikhao();
    } catch (e) {
      debugPrint('[location] shuru nahi ho paya: $e');
      _locationStream = null;
    }
  }

  // ==========================================================================
  //  iPhone "Always" location (21 Dec 2026) — sirf Platform.isIOS
  //
  //  Dhyan: Geolocator.requestPermission() (geolocator_apple 2.3.x) aur
  //  `location` plugin dono "While Using" mil jaane ke baad
  //  requestAlwaysAuthorization() NAHI bulaate — turant whileInUse lauta dete
  //  hain. Isliye iOS ka apna "Always" popup yahan se nahi aata. Bina native
  //  code ke ek hi raasta: din mein ek baar chhota dialog "Open Settings".
  // ==========================================================================
  static bool _iosAlwaysIsBaar = false;

  Future<void> _iosAlwaysMaango() async {
    if (_iosAlwaysIsBaar) return;
    _iosAlwaysIsBaar = true;
    try {
      const dinKey = 'iosAlwaysLocationDialogDin';
      final aaj = DateTime.now().toIso8601String().substring(0, 10);
      if (Preferences.getString(dinKey) == aaj) return;
      await Preferences.setString(dinKey, aaj);
      await Get.dialog(
        AlertDialog(
          title: const Text('Allow location "Always"'),
          content: const Text(
            'While you are online, PawanVeg Driver shares your location so nearby orders reach you and customers can track delivery, even when the app is in the background.\n\n'
            'Open Settings > Location and choose "Always". You can keep using the app without it.',
          ),
          actions: [
            TextButton(onPressed: () => Get.back(), child: const Text('Not now')),
            TextButton(
              onPressed: () async {
                Get.back();
                await Geolocator.openAppSettings();
              },
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
    } catch (e) {
      debugPrint('[location] iOS Always nahi maang paye: $e');
    }
  }

  // Oppo/Vivo ka battery system app ko "freeze" karta hai; wapas aane par GPS
  // ki request kabhi-kabhi judti hi nahi thi. Har minute dekho: online ho aur
  // 2 min se location na aayi ho to ek baar seedhe GPS se maango.
  //
  // 🔴 4 Oct 2026 (raat): pehle yahan stream CANCEL karke dobara shuru hoti
  // thi. Background mein Android location ki foreground service DOBARA shuru
  // karne hi nahi deta (sirf "app chalate waqt" ki ijaazat hai) — yaani
  // pehredaar service band kar deta tha aur wo kabhi wapas nahi aati thi.
  // Test phone par service theek 2.5 min chal kar band hui thi. Ab background
  // mein stream ko haath nahi lagate; dobara shuru sirf app saamne ho tab.
  void _pehredaarChalu() {
    _pehredaar ??= Timer.periodic(const Duration(minutes: 1), (_) async {
      if (userModel.value.isActive != true) return;
      if (_sevaChalu) return; // native seva khud sambhalti hai
      if (DateTime.now().difference(_aakhriLocation) < const Duration(minutes: 2)) return;
      final saamne = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (saamne) {
        debugPrint('[location] 2 min se location nahi aayi — stream dobara chalu');
        await _locationStream?.cancel();
        _locationStream = null;
        await updateCurrentLocation();
        return;
      }
      try {
        final p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 20)),
        );
        debugPrint('[location] pehredaar ne seedhe GPS se li');
        await _locationLikho(p);
      } catch (e) {
        debugPrint('[location] pehredaar ko bhi location nahi mili: $e');
      }
    });
  }

  Future<void> _locationLikho(Position p) async {
    _aakhriLocation = DateTime.now();
    Constant.locationDataFinal = LocationData.fromMap({'latitude': p.latitude, 'longitude': p.longitude, 'heading': p.heading});
    if (userModel.value.isActive != true) return;
    if (_sevaChalu) return; // Firestore mein native seva likhti hai — dohra write nahi
    try {
      await FireStoreUtils.fireStore.collection(CollectionName.users).doc(FireStoreUtils.getCurrentUid()).update({
        'location': {'latitude': p.latitude, 'longitude': p.longitude},
        'rotation': p.heading,
        'locationUpdatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('[location] Firestore mein nahi likh paye: $e');
    }
  }

  /// App wapas saamne aaya — location turant taaza karo
  Future<void> appWapasAaya() async {
    if (userModel.value.isActive != true) return;
    if (_locationStream == null || DateTime.now().difference(_aakhriLocation) > const Duration(minutes: 1)) {
      await _locationStream?.cancel();
      _locationStream = null;
      await updateCurrentLocation();
    }
  }

  /// Online/Offline — drawer ka switch aur home ka bada switch dono yahi bulate hain
  /// (16 Oct 2026: Sachin — "switch home screen par hi dikhna chahiye").
  final RxBool onlineBadalRaha = false.obs;

  Future<void> onlineBadlo(bool value) async {
    if (onlineBadalRaha.value) return;
    final u = userModel.value;
    if (u.isAutoVerify == false && Constant.isDriverVerification == true && u.isDocumentVerify != true) {
      ShowToastDialog.showToast("Document verification is pending. Please proceed to set up your document verification.");
      return;
    }
    onlineBadalRaha.value = true;
    try {
      u.isActive = value;
      u.inProgressOrderID = Constant.userModel!.inProgressOrderID;
      u.orderRequestData = Constant.userModel!.orderRequestData;
      userModel.refresh();
      if (value) updateCurrentLocation();
      await FireStoreUtils.updateUser(u);
      if (value) unawaited(MetaEvents.pehliBaarOnline());
    } finally {
      onlineBadalRaha.value = false;
    }
  }

  Future<void> locationBandKaro() async {
    await LocationSeva.band();
    _sevaChalu = false;
    _pehredaar?.cancel();
    _pehredaar = null;
    await _locationStream?.cancel();
    _locationStream = null;
    debugPrint('[location] band');
  }
}
