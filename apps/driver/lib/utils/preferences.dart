import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class Preferences {
  static const languageCodeKey = "languageCodeKey";
  static const isFinishOnBoardingKey = "isFinishOnBoardingKey";
  static const foodDeliveryType = "foodDeliveryType";

  static const themKey = "themKey";

  static const payFastSettings = "payFastSettings";
  static const mercadoPago = "MercadoPago";
  static const paypalSettings = "paypalSettings";
  static const stripeSettings = "stripeSettings";
  static const flutterWave = "flutterWave";
  static const payStack = "payStack";
  static const paytmSettings = "PaytmSettings";
  static const walletSettings = "walletSettings";
  static const razorpaySettings = "razorpaySettings";
  static const codSettings = "CODSettings";

  static const midTransSettings = "midTransSettings";
  static const orangeMoneySettings = "orangeMoneySettings";
  static const xenditSettings = "xenditSettings";
  static const mtnMomoSettings = "mtnMomotSettings";
  static const phonePaySettings = "phonepaySettings";
  static const foloosiSettings = "foloosiSettings";
  static const cashFreeSettings = "cashFreeSettings";
  static const payMongoSettings = "payMongoSettings";
  static const instamojoSettings = "instamojoSettings";
  static const orderRingtone = "audioSound";

  static const isClickOnNotification = "isClickOnNotification";

  static late SharedPreferences pref;

  static Future<void> initPref() async {
    pref = await SharedPreferences.getInstance();
  }

  static bool getBoolean(String key) {
    return pref.getBool(key) ?? false;
  }

  static Future<void> setBoolean(String key, bool value) async {
    await pref.setBool(key, value);
  }

  static String getString(String key, {String? defaultValue}) {
    return pref.getString(key) ?? defaultValue ?? "";
  }

  static Future<void> setString(String key, String value) async {
    await pref.setString(key, value);
  }

  // ==========================================================================
  //  21 Aug 2026 — khali setting par app crash kar jaata tha
  //
  //  Jo setting Firestore mein HAI HI NAHI, uske liye yahan KHALI text ("")
  //  rehta hai — aur `jsonDecode("")` seedha crash karta hai:
  //      FormatException: Unexpected end of input (at character 1)
  //
  //  Asli Firebase (pawanveg-official) mein 6 payment settings hain hi nahi
  //  (cashfree, phonepe, instamojo, mtnMomo, paymongo, foloosi). Test project
  //  mein wo sab thi, isliye ye dikkat wahan kabhi aayi hi nahi.
  //
  //  Us ek crash se poora settings padhne ka kaam BEECH MEIN RUK JAATA tha.
  //  Ab khali/kharab text par khali map milta hai — crash nahi hota.
  // ==========================================================================
  static Map<String, dynamic> getJson(String key) {
    final String kachcha = getString(key);
    if (kachcha.trim().isEmpty) return <String, dynamic>{};
    try {
      final dynamic j = jsonDecode(kachcha);
      if (j is Map<String, dynamic>) return j;
      return <String, dynamic>{};
    } catch (e) {
      return <String, dynamic>{};
    }
  }

  static int getInt(String key) {
    return pref.getInt(key) ?? 0;
  }

  static Future<void> setInt(String key, int value) async {
    await pref.setInt(key, value);
  }

  static Future<void> clearSharPreference() async {
    await pref.clear();
  }

  static Future<void> clearKeyData(String key) async {
    await pref.remove(key);
  }
}
