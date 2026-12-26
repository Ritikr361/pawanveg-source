import 'dart:async';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:uuid/uuid.dart';

/// # Live support — grahak abhi app mein kahan hai
///
/// Sachin ko chahiye tha (8 Oct 2026): jaise hi grahak app kholta hai, Master
/// Admin mein dikhe ki wo kis screen par hai, cart mein kya hai, kaunsa app
/// version hai — aur kahin atak jaaye (OTP, payment, cart) to seedha call
/// karke samjha sakein.
///
/// ## Kahan likhta hai
///
/// `live_sessions/{installId}` — ek phone ki ek line. `installId` app ke
/// pehli baar khulne par banta hai aur `SharedPreferences` mein rehta hai.
/// Login se PEHLE bhi likhta hai (isliye uid nahi, installId) — sabse zyada
/// grahak OTP par hi atakte hain, aur tab tak unka uid hota hi nahi. Phone
/// number wahan se aata hai jo grahak ne login screen par daala.
///
/// Rules (`firestore.rules` → `live_sessions`) sirf in field ko maante hain;
/// naya field jodo to wahan bhi jodna, warna poori likhai chup-chaap fail.
///
/// ## Kab likhta hai — kharcha kam rakhne ke liye
///
/// - screen badalne par (GetX ka `routingCallback`, main.dart)
/// - koi ghatna: toast (har error yahi se grahak tak jaata hai), OTP, cart
/// - app khula ho to har 60 second ek "main zinda hoon" (`lastSeen`)
/// - app peeche gayi → `online: false`
///
/// Ek grahak ek ghante app chalaye to ~70 likhai. Firestore ke daam par ye
/// kuch paise bhi nahi.
///
/// ## Jo kabhi nahi karna
///
/// Yahan se koi error grahak tak nahi jaana chahiye — har cheez `try` mein.
/// Tracking tooti to app chalti rahe.
class LiveTrack {
  LiveTrack._();

  static const String _keyInstall = 'liveTrackInstallId';
  static const String _collection = 'live_sessions';
  static const Duration _dhadkan = Duration(seconds: 60);
  static const int _maxEvents = 15;

  static String _installId = '';
  static String _version = '';
  static int _build = 0;
  static String _screen = '';
  static String _phone = '';
  static bool _chalu = false;
  static Timer? _timer;
  static final List<Map<String, dynamic>> _events = [];

  static DocumentReference<Map<String, dynamic>> get _doc =>
      FireStoreUtils.fireStore.collection(_collection).doc(_installId);

  /// main.dart mein `Preferences.initPref()` ke baad, ek baar.
  static Future<void> init() async {
    try {
      _installId = Preferences.getString(_keyInstall);
      if (_installId.isEmpty) {
        _installId = const Uuid().v4();
        await Preferences.setString(_keyInstall, _installId);
      }
      final info = await PackageInfo.fromPlatform();
      _version = info.version;
      _build = int.tryParse(info.buildNumber) ?? 0;
      _chalu = true;

      // Cart badle to Master Admin ko pata chale (cartItem global hai, constant.dart)
      ever(cartItem, (_) => _likho({}));
      FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) _likho({});
      });

      await _likho({'startedAt': FieldValue.serverTimestamp()});
      _dhadkanShuru();
    } catch (e) {
      log('[live] init: $e');
    }
  }

  /// Nayi screen khuli — main.dart ka `routingCallback`.
  static void screen(String? route) {
    if (route == null || route.isEmpty) return;
    final naam = route.startsWith('/') ? route.substring(1) : route;
    if (naam == _screen) return;
    _screen = naam;
    _jodo('screen', naam);
    _likho({'screen': naam, 'screenAt': FieldValue.serverTimestamp()});
  }

  /// Koi ghatna — jaise `otp_failed`, `toast`, `order_placed`.
  static void event(String type, [String text = '']) {
    _jodo(type, text);
    _likho({});
  }

  /// Login screen par grahak ne number daala (uid tab tak nahi hota).
  static void phone(String number) {
    _phone = number;
    _likho({});
  }

  /// App aage aayi / peeche gayi — main.dart ka `didChangeAppLifecycleState`.
  static void online(bool haan) {
    if (!_chalu) return;
    if (haan) {
      _jodo('app_open', '');
      _likho({});
      _dhadkanShuru();
    } else {
      _timer?.cancel();
      _jodo('app_band', '');
      _likho({'online': false}, online: false);
    }
  }

  static void _dhadkanShuru() {
    _timer?.cancel();
    _timer = Timer.periodic(_dhadkan, (_) => _likho({}));
  }

  static void _jodo(String type, String text) {
    _events.add({
      't': type,
      'x': text.length > 120 ? text.substring(0, 120) : text,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    if (_events.length > _maxEvents) _events.removeAt(0);
  }

  static Future<void> _likho(Map<String, dynamic> extra, {bool online = true}) async {
    if (!_chalu) return;
    try {
      final user = FirebaseAuth.instance.currentUser;
      double total = 0;
      int count = 0;
      String vendor = '';
      for (final c in cartItem) {
        final q = c.quantity ?? 0;
        final dp = double.tryParse(c.discountPrice ?? '') ?? 0;
        final p = dp > 0 ? dp : (double.tryParse(c.price ?? '') ?? 0);
        total += (p + (double.tryParse(c.extrasPrice ?? '') ?? 0)) * q;
        count += q;
        vendor = c.vendorID ?? vendor;
      }
      final data = <String, dynamic>{
        'installId': _installId,
        'uid': user?.uid ?? '',
        'phone': user?.phoneNumber ?? _phone,
        'appVersion': _version,
        'appBuild': _build,
        'platform': GetPlatform.isIOS ? 'ios' : 'android',
        'online': online,
        'lastSeen': FieldValue.serverTimestamp(),
        'cartCount': count,
        'cartTotal': (total * 100).round() / 100,
        'cartVendor': vendor,
        'events': List<Map<String, dynamic>>.from(_events),
        if (_screen.isNotEmpty) 'screen': _screen,
        ...extra,
      };
      await _doc.set(data, SetOptions(merge: true));
    } catch (e) {
      log('[live] likhai: $e');
    }
  }
}
