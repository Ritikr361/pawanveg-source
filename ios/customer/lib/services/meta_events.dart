import 'package:facebook_app_events/facebook_app_events.dart';
import 'package:flutter/foundation.dart';

/// Meta (Facebook) App Events — Facebook Ads ko batata hai ki install ke baad
/// grahak ne kya kiya. Iske bina Ads Manager sirf click dikhata hai; install
/// aur order uske paas pahunchte hi nahi, aur "App Installs" campaign kabhi
/// optimize hi nahi ho pata.
///
/// 10 Sep 2026 tak Ads Manager mein dono campaign ka "Results" khaali aa raha
/// tha — wajah yahi thi ki app mein ye SDK tha hi nahi. Google ginta hai kyunki
/// wo Play Store se seedha judta hai; Meta ko app se khud batana padta hai.
///
/// Har call try/catch mein hai: Android manifest mein App ID / Client Token
/// set na ho to SDK throw karta hai, aur woh crash grahak ko nahi dikhna
/// chahiye — analytics kabhi bhi order ke raste mein nahi aani chahiye.
class MetaEvents {
  static final FacebookAppEvents _fb = FacebookAppEvents();

  /// main() se ek baar. Auto-logging on karta hai (app install, app launch,
  /// session) — yehi events Ads Manager ka install count bharte hain.
  static Future<void> init() async {
    await _guard(() async {
      await _fb.setAutoLogAppEventsEnabled(true);
      // Advertising ID ke bina Meta install ko ad se match nahi kar sakta.
      // Android 13+ par AD_ID permission manifest mein bhi chahiye.
      // iPhone par iske liye Apple ki alag ijaazat (ATT) chahiye, isliye wahan band
      await _fb.setAdvertiserIdCollectionEnabled(defaultTargetPlatform != TargetPlatform.iOS);
    });
  }

  /// Naya grahak bana (Firestore mein user likhne ke baad).
  static Future<void> logRegistration({String method = 'phone'}) =>
      _guard(() => _fb.logCompletedRegistration(registrationMethod: method));

  /// Order lag gaya aur paisa settle ho gaya. Yeh wo event hai jispar 2-3
  /// hafte baad campaign optimize karna hai — install se zyada iski value hai.
  static Future<void> logOrderPlaced({
    required String orderId,
    required num? amount,
  }) {
    return _guard(() => _fb.logPurchase(
          // Rakam wahi jo grahak se li gayi (orderModel.totalAmount).
          // Null aaye to event bhejo 0 ke saath, drop mat karo — install ka
          // hisaab phir bhi Meta tak pahunchna chahiye.
          amount: (amount ?? 0).toDouble(),
          currency: 'INR',
          parameters: {'order_id': orderId},
        ));
  }

  static Future<void> _guard(Future<void> Function() body) async {
    try {
      await body();
    } catch (e) {
      debugPrint('MetaEvents skipped: $e');
    }
  }
}
