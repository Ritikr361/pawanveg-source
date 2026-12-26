import 'package:driver/utils/preferences.dart';
import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:flutter/foundation.dart';

/// Meta (Facebook) App Events — rider bharti ka funnel (26 Oct 2026).
///
/// "PawanVeg Driver - Rider Bharti - Installs" campaign ke liye. Iske bina
/// Ads Manager mein install ka "Results" khaali rehta hai (grahak app mein
/// 10 Sep ko yahi hua tha) — Meta ko app se khud batana padta hai.
///
/// Funnel — Events Manager mein isi kram mein dikhega:
///   install (SDK khud)  ->  fb_mobile_complete_registration (signup)
///   ->  SubmitApplication (registration poora, jaanch ke liye bheja)
///   ->  rider_first_online  ->  rider_order_accepted  ->  rider_first_delivery
///
/// Har call try/catch mein — analytics kabhi order ke raste mein nahi aani
/// chahiye (grahak app wala hi niyam).
class MetaEvents {
  static final FacebookAppEvents _fb = FacebookAppEvents();

  static Future<void> init() async {
    await _guard(() async {
      await _fb.setAutoLogAppEventsEnabled(true);
      await _fb.setAdvertiserIdCollectionEnabled(true);
    });
  }

  /// Naya rider ka account bana (signup ke turant baad).
  static Future<void> signup({String method = 'phone'}) =>
      _guard(() => _fb.logCompletedRegistration(registrationMethod: method));

  /// Registration ki checklist poori, avedan jaanch ke liye gaya.
  static Future<void> avedanBheja() => _guard(() => _fb.logEvent(name: 'SubmitApplication'));

  /// Pehli baar Online hua — is phone par ek hi baar.
  static Future<void> pehliBaarOnline() => _ekBaar('meta_pehli_online', 'rider_first_online');

  /// Order accept kiya (har baar).
  static Future<void> orderLiya() => _guard(() => _fb.logEvent(name: 'rider_order_accepted'));

  /// Order deliver kiya — har baar ginti, aur pehli delivery alag event.
  static Future<void> orderPahunchaya() async {
    await _guard(() => _fb.logEvent(name: 'rider_order_delivered'));
    await _ekBaar('meta_pehli_delivery', 'rider_first_delivery');
  }

  static Future<void> _ekBaar(String key, String event) async {
    try {
      if (Preferences.getBoolean(key)) return;
      await _fb.logEvent(name: event);
      await Preferences.setBoolean(key, true);
    } catch (e) {
      debugPrint('MetaEvents skipped: $e');
    }
  }

  static Future<void> _guard(Future<void> Function() body) async {
    try {
      await body();
    } catch (e) {
      debugPrint('MetaEvents skipped: $e');
    }
  }
}
