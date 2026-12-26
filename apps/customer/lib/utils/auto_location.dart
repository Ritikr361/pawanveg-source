// ============================================================================
//  APNE AAP LOCATION — app khulte hi, Zomato/Swiggy jaisa
// ----------------------------------------------------------------------------
//  Sachin (7 Sep 2026): *"jese zomato swiggy main hota hai — app open hote hi
//  location le leta hai, current location auto mode par."*
//
//  Pehle app **kabhi bhi apne aap GPS nahi leti thi**:
//    - jiska saved address tha, use wahi milta tha (chahe wo shehar chhod chuka ho)
//    - jiska nahi tha, use "Enable Location Services" wali screen par button
//      dabana padta tha
//
//  Ab splash ke saath-saath ye chalta hai aur `Constant.selectedLocation` bhar
//  deta hai.
//
//  🔴 DHYAN: `Constant.selectedLocation` sirf dekhne ke liye nahi hai —
//     **order ka delivery address bhi wahi banta hai**
//     (`cart_controller.dart` -> `selectedAddress` -> `orderModel.address`).
//     Isliye yahan ka har faisla paise aur delivery dono par lagta hai.
//
//  Sachin ka faisla (7 Sep 2026): **GPS hamesha jeetega** — saved address se
//  bhi upar.
//  13 Oct 2026: ab grahak pata **chun hi nahi sakta** — na header se, na cart
//  se, na map se. Har baar app khulne/wapas aane par GPS. GPS na mile to
//  "Turn on location" screen se aage nahi jaane dete.
//
//  ⚠️ Ye function kabhi phenkta (throw) nahi. Kuch bhi na mile to `null`
//     lautata hai aur bulane wala purane raste par chala jaata hai. Splash ko
//     kabhi rokna nahi hai.
// ============================================================================

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:customer/app/dash_board_screens/dash_board_screen.dart';
import 'package:customer/app/location_permission_screen/location_permission_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/controllers/home_controller.dart';
import 'package:customer/models/user_model.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:location/location.dart' as loc;

class AutoLocation {
  AutoLocation._();

  /// GPS ka intezaar itni der. Isse zyada mein grahak splash par baitha rehta.
  static const Duration _gpsKaSamay = Duration(seconds: 7);

  /// Pate ka naam (reverse geocoding) — ye internet se aata hai, isliye alag hadd.
  static const Duration _naamKaSamay = Duration(seconds: 4);

  /// Naam na mile to header par kya likha jaye.
  static const String _naamNaMile = 'Current Location';

  /// Is baar app khulne par GPS se jo pata mila (splash par ya baad mein).
  ///
  /// Login/OTP/signup ke baad isi ko dekha jaata hai — warna naye grahak ka
  /// GPS wala pata saved address (ya "Enable Location" screen) se dab jaata tha.
  static ShippingAddress? gpsWalaPata;

  /// "GPS nahi mila" wala ek hi sandesh — har jagah yahi dikhe.
  static const String gpsNahiMilaSandesh = 'Could not get your location. Please turn on GPS and allow PawanVeg to use your location.';

  /// Login / OTP / signup / splash ke baad grahak ko kahan bhejna hai —
  /// **ek hi jagah** se tay hota hai (26 Sep 2026).
  ///
  /// 🔴 13 Oct 2026 — Sachin: *"har app opening par live location apne aap le
  /// le, select karne ka option nahi aana chahiye."* Isliye ab sirf GPS:
  ///   1. GPS se pata (pehle se mila ho, ya abhi le lo)
  ///   2. na mile to "Turn on location" screen — wahan se aage tabhi jab GPS mile
  /// Saved address ab yahan kabhi nahi chunte (`savedPate` sirf purane bulane
  /// walon ke liye bacha hai).
  static Future<void> aageBadho(List<ShippingAddress>? savedPate) async {
    ShippingAddress? gps = gpsWalaPata;
    if (gps == null) {
      // GPS mein 7 second tak lag sakte hain — khaali screen mat dikhao.
      ShowToastDialog.showLoader('Finding your location...');
      gps = await abhiKaPata();
      ShowToastDialog.closeLoader();
    }
    if (gps != null) {
      Constant.selectedLocation = gps;
      Get.offAll(const DashBoardScreen());
      return;
    }
    Get.offAll(const LocationPermissionScreen());
  }

  // --------------------------------------------------------------------------
  //  App wapas kholne (resume) par location taaza
  //
  //  26 Sep: sirf 10 min baad aur 500 m hilne par, aur sirf tab jab grahak ne
  //  khud pata na chuna ho.
  //  13 Oct: ab grahak pata chun hi nahi sakta — isliye har baar app wapas
  //  aane par GPS dobara liya jaata hai.
  //
  //  ⚠️ Do rok bachi hain:
  //    - [_resumeKaGap] — UPI/Razorpay app se paisa dekar lautna bhi "resume"
  //      hai. Har chhote chakkar par GPS chalana bekaar hai.
  //    - chup-chaap: na ijaazat maangte, na GPS chalu karne ka parda, na kisi
  //      screen par bhejte. Beech mein payment chal raha ho sakta hai —
  //      `Get.offAll` us payment ka jawab hi mita deta. GPS band mila to
  //      purana pata hi rehta hai; agli baar app shuru hone par screen aayegi.
  //  Cart ka `selectedAddress` cart khulte waqt hi bharta hai, isliye khule
  //  cart ka pata beech mein nahi badalta (bill bhi wahi rehta hai).
  // --------------------------------------------------------------------------
  static const Duration _resumeKaGap = Duration(seconds: 30);
  static const double _kitnaHileToBadlo = 50; // meter — isse kam par home dobara load mat karo
  static DateTime? _peecheGayi;

  static void appPeecheGayi() => _peecheGayi = DateTime.now();

  static Future<void> appWapasAayi() async {
    final DateTime? kab = _peecheGayi;
    _peecheGayi = null;
    if (kab == null || DateTime.now().difference(kab) < _resumeKaGap) return;

    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      final LocationPermission ijaazat = await Geolocator.checkPermission();
      if (ijaazat != LocationPermission.always && ijaazat != LocationPermission.whileInUse) return;

      final Position? jagah = await _jagahNikalo();
      if (jagah == null) return;

      final ShippingAddress? purana = Constant.selectedLocation.location == null ? null : Constant.selectedLocation;
      if (purana != null) {
        final double doori = Geolocator.distanceBetween(
          purana.location?.latitude ?? 0,
          purana.location?.longitude ?? 0,
          jagah.latitude,
          jagah.longitude,
        );
        if (doori < _kitnaHileToBadlo) return;
      }

      final ShippingAddress naya = ShippingAddress()
        ..addressAs = _naamNaMile
        ..location = UserLocation(latitude: jagah.latitude, longitude: jagah.longitude)
        ..locality = await _pateKaNaam(jagah.latitude, jagah.longitude);

      gpsWalaPata = naya;
      Constant.selectedLocation = naya;
      debugPrint('[auto-location] resume par nayi jagah: ${naya.locality}');
      if (Get.isRegistered<HomeController>()) {
        await Get.find<HomeController>().getData();
      }
    } catch (e) {
      debugPrint('[auto-location] resume par gadbad: $e');
    }
  }

  /// Header par tap — GPS dobara lo (grahak pata chun nahi sakta, 13 Oct 2026).
  static Future<void> dobaraLo() async {
    ShowToastDialog.showLoader('Finding your location...');
    final ShippingAddress? pata = await abhiKaPata();
    ShowToastDialog.closeLoader();
    if (pata == null) {
      gpsNahiMila();
      return;
    }
    Constant.selectedLocation = pata;
    if (Get.isRegistered<HomeController>()) {
      await Get.find<HomeController>().getData();
    }
  }

  /// GPS na mile to grahak ko batao. Pehle yahan chup-chaap **Mumbai**
  /// (19.228825, 72.854118 — CodeCanyon ka purana code) daal diya jaata tha,
  /// aur Jhabua ke grahak ko khaali app dikhti thi.
  static void gpsNahiMila() {
    ShowToastDialog.closeLoader();
    ShowToastDialog.showToast(gpsNahiMilaSandesh);
  }

  /// Abhi grahak kahan hai — pata nikaal kar `ShippingAddress` bana deta hai.
  ///
  /// `null` lautne ki wajah koi bhi ho sakti hai: GPS band hai, ijaazat nahi
  /// mili, ya waqt par jagah nahi mili. Teeno mein bulane wale ko purana rasta
  /// hi lena hai.
  static Future<ShippingAddress?> abhiKaPata() async {
    try {
      // 1. Phone ka GPS chalu hai?
      //    Band ho to Android ka apna "Turn on location?" wala parda dikhao
      //    (Zomato/Swiggy yahi karte hain) — grahak ek tap mein chalu kar de.
      if (!await Geolocator.isLocationServiceEnabled()) {
        bool chaluKiya = false;
        try {
          chaluKiya = await loc.Location().requestService();
        } catch (e) {
          debugPrint('[auto-location] GPS chalu karne ka parda nahi khula: $e');
        }
        if (!chaluKiya) {
          debugPrint('[auto-location] phone ka GPS band hai');
          return null;
        }
      }

      // 2. Ijaazat — na ho to yahin maang lete hain (Sachin ka faisla: splash
      //    ke turant baad). Mana kar de to chup-chaap purana rasta.
      LocationPermission ijaazat = await Geolocator.checkPermission();
      if (ijaazat == LocationPermission.denied) {
        ijaazat = await Geolocator.requestPermission();
      }
      if (ijaazat == LocationPermission.denied || ijaazat == LocationPermission.deniedForever) {
        debugPrint('[auto-location] grahak ne ijaazat nahi di ($ijaazat)');
        return null;
      }

      // 3. Jagah. Taazi na mile to phone ke paas padi aakhri jagah bhi chalegi —
      //    grahak ko khaali app dikhane se behtar hai.
      final Position? jagah = await _jagahNikalo();
      if (jagah == null) {
        debugPrint('[auto-location] jagah nahi mili');
        return null;
      }

      final ShippingAddress pata = ShippingAddress()
        ..addressAs = _naamNaMile
        ..location = UserLocation(latitude: jagah.latitude, longitude: jagah.longitude)
        ..locality = await _pateKaNaam(jagah.latitude, jagah.longitude);

      gpsWalaPata = pata;
      debugPrint('[auto-location] mil gaya: ${jagah.latitude}, ${jagah.longitude} — ${pata.locality}');
      return pata;
    } catch (e) {
      debugPrint('[auto-location] gadbad: $e');
      return null;
    }
  }

  static Future<Position?> _jagahNikalo() async {
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: _gpsKaSamay,
        ),
      ).timeout(_gpsKaSamay);
    } catch (e) {
      // Ghar ke andar ya kharab mausam mein taaza fix aata hi nahi. Phone ke
      // paas jo aakhri jagah padi hai wo bhi kaafi hai — zone aur delivery
      // dono uske hisaab se sahi baith jaate hain.
      debugPrint('[auto-location] taaza fix nahi mila ($e), aakhri jagah dekhte hain');
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (e2) {
        debugPrint('[auto-location] aakhri jagah bhi nahi mili: $e2');
        return null;
      }
    }
  }

  /// Lat/lng se padhne layak pata.
  ///
  /// ⚠️ Naam na mile to bhi **lat/lng wapas jaate hi hain**. Zone ka hisaab,
  /// delivery ki doori aur bill — sab lat/lng se bante hain, naam se nahi.
  /// Naam sirf header par dikhane ke liye hai.
  static Future<String> _pateKaNaam(double lat, double lng) async {
    try {
      final List<Placemark> list = await placemarkFromCoordinates(lat, lng).timeout(_naamKaSamay);
      if (list.isNotEmpty) {
        final String naam = Constant.addressFromPlacemark(list.first);
        if (naam.trim().isNotEmpty) return naam;
      }
    } catch (e) {
      debugPrint('[auto-location] pate ka naam nahi mila: $e');
    }
    return _naamNaMile;
  }
}
