import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:customer/utils/preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

// ============================================================================
//  KHELO & JEETO — coins ka hisaab (16 Oct 2026)
// ----------------------------------------------------------------------------
//  Login wala grahak: coins SERVER par (functions/products/khelo.js) —
//    khelo_wallet/{uid} sunte hain, game/streak/inaam Cloud Function se.
//    App khud coins nahi likh sakta (Firestore niyam).
//  Bina login: sirf phone mein (dikhane ke liye), aur "Log in to save coins".
//  Number panel ki Khelo Settings (khelo_settings/main) se aate hain.
//  Poora dhaancha: firebase/KHELO-DATA.md
// ============================================================================

class Inaam {
  const Inaam(this.id, this.naam, this.emoji, this.coins, this.rupaye);
  final String id;
  final String naam;
  final String emoji;
  final int coins;
  final int rupaye;

  String get shart => 'Get ₹$rupaye in your PawanVeg wallet for your next order';
}

const _defaultInaam = <Inaam>[
  Inaam('delivery', 'Free Delivery', '🛵', 200, 35),
  Inaam('burger', 'Free Burger', '🍔', 500, 60),
  Inaam('pizza', 'Free Pizza', '🍕', 1000, 120),
];

class KheloCoins {
  KheloCoins._();

  static const _kBalance = 'khelo_balance';
  static const _kAaj = 'khelo_aaj';
  static const _kStreak = 'khelo_streak';
  static const _kHisaab = 'khelo_hisaab';

  static final ValueNotifier<int> balance = ValueNotifier<int>(0);
  static final ValueNotifier<List<Inaam>> inaam = ValueNotifier<List<Inaam>>(_defaultInaam);
  static int gameRozHadd = 30;
  static Map<String, dynamic> _server = {}; // khelo_wallet ka taaza roop
  static StreamSubscription? _sun;

  static final _fn = FirebaseFunctions.instanceFor(region: 'asia-south1');
  static final _db = FirebaseFirestore.instance;
  static String? get _uid => FirebaseAuth.instance.currentUser?.uid;
  static bool get loginHai => _uid != null;

  static String _din([DateTime? d]) {
    final x = d ?? DateTime.now();
    return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
  }

  /// Khelo screen khulte hi — settings + apna wallet sunna shuru
  static void load() {
    _db.collection('khelo_settings').doc('main').get().then((d) {
      final s = d.data();
      if (s == null) return;
      gameRozHadd = (s['gameRozHadd'] as num?)?.toInt() ?? 30;
      final l = (s['inaam'] as List?)
          ?.map((e) => Inaam('${e['id']}', '${e['naam']}', '${e['emoji'] ?? '🎁'}', (e['coins'] as num).toInt(), (e['rupaye'] as num).toInt()))
          .toList();
      if (l != null && l.isNotEmpty) inaam.value = l;
    }).catchError((_) {});

    final uid = _uid;
    if (uid == null) {
      balance.value = Preferences.getInt(_kBalance);
      return;
    }
    _sun?.cancel();
    _sun = _db.collection('khelo_wallet').doc(uid).snapshots().listen((d) {
      _server = d.data() ?? {};
      balance.value = (_server['coins'] as num?)?.toInt() ?? 0;
    }, onError: (_) {});
  }

  // ---------------- aaj ka hisaab ----------------
  static Map<String, dynamic> _aajLocal() {
    final j = Preferences.getJson(_kAaj);
    if (j['din'] != _din()) return {'din': _din(), 'game': 0, 'khela': <String, dynamic>{}};
    return j;
  }

  static int aajGameSe() {
    if (loginHai) return _server['aajDin'] == _din() ? (_server['aajGame'] as num?)?.toInt() ?? 0 : 0;
    return (_aajLocal()['game'] as num?)?.toInt() ?? 0;
  }

  static int aajKhela(String game) {
    if (loginHai) {
      if (_server['aajDin'] != _din()) return 0;
      return ((_server['aajKhela'] as Map?)?[game] as num?)?.toInt() ?? 0;
    }
    return ((_aajLocal()['khela'] as Map?)?[game] as num?)?.toInt() ?? 0;
  }

  /// Game khatam — kitne coins sach mein mile (server hadd lagata hai)
  static Future<int> gameSeKamao(String game, String naam, int chahiye) async {
    if (loginHai) {
      try {
        final r = await _fn.httpsCallable('kheloGameKhatam').call({'game': game, 'naam': naam, 'coins': chahiye});
        return ((r.data as Map)['milenge'] as num?)?.toInt() ?? 0;
      } catch (e) {
        debugPrint('[khelo] game coins nahi mile: $e');
        return 0;
      }
    }
    // bina login — phone mein
    final aaj = _aajLocal();
    final pehle = (aaj['game'] as num?)?.toInt() ?? 0;
    final milenge = chahiye.clamp(0, (gameRozHadd - pehle).clamp(0, gameRozHadd));
    final khela = Map<String, dynamic>.from(aaj['khela'] as Map? ?? {});
    khela[game] = ((khela[game] as num?)?.toInt() ?? 0) + 1;
    aaj['khela'] = khela;
    aaj['game'] = pehle + milenge;
    await Preferences.setString(_kAaj, jsonEncode(aaj));
    if (milenge > 0) await _jodoLocal(milenge, naam);
    return milenge;
  }

  static Future<void> _jodoLocal(int c, String kya) async {
    final naya = Preferences.getInt(_kBalance) + c;
    await Preferences.setInt(_kBalance, naya);
    balance.value = naya;
    List<dynamic> h;
    try {
      h = jsonDecode(Preferences.getString(_kHisaab, defaultValue: '[]')) as List<dynamic>;
    } catch (_) {
      h = [];
    }
    h.insert(0, {'t': DateTime.now().millisecondsSinceEpoch, 'kya': kya, 'c': c});
    if (h.length > 50) h = h.sublist(0, 50);
    await Preferences.setString(_kHisaab, jsonEncode(h));
  }

  /// Inaam — server coins kaat kar ₹ wallet mein daalta hai. Lautata hai sandesh ya galti.
  static Future<({bool ok, String sandesh})> redeem(Inaam r) async {
    if (!loginHai) return (ok: false, sandesh: 'Please log in to redeem rewards.');
    try {
      final res = await _fn.httpsCallable('kheloRedeem').call({'inaamId': r.id});
      final m = res.data as Map;
      return (ok: true, sandesh: '₹${m['rupaye']} added to your PawanVeg wallet. Use it on your next order!');
    } on FirebaseFunctionsException catch (e) {
      return (ok: false, sandesh: e.message ?? 'Could not redeem. Please try again.');
    } catch (_) {
      return (ok: false, sandesh: 'Could not redeem. Please check your internet.');
    }
  }

  /// App khulne par streak. Lautata hai abhi ki ginti.
  static Future<int> streakDekho() async {
    if (loginHai) {
      try {
        final r = await _fn.httpsCallable('kheloStreak').call();
        return ((r.data as Map)['streak'] as num?)?.toInt() ?? 1;
      } catch (_) {
        return (_server['streak'] as num?)?.toInt() ?? 0;
      }
    }
    final j = Preferences.getJson(_kStreak);
    final aaj = _din();
    if (j['din'] == aaj) return (j['ginti'] as num?)?.toInt() ?? 1;
    final kal = _din(DateTime.now().subtract(const Duration(days: 1)));
    var ginti = j['din'] == kal ? ((j['ginti'] as num?)?.toInt() ?? 0) + 1 : 1;
    if (ginti > 7) ginti = 1;
    await Preferences.setString(_kStreak, jsonEncode({'din': aaj, 'ginti': ginti}));
    if (ginti == 7) await _jodoLocal(50, '7-day streak bonus');
    return ginti;
  }

  /// Coins ki history — server se (login) ya phone se
  static Future<List<Map<String, dynamic>>> hisaab() async {
    final uid = _uid;
    if (uid != null) {
      try {
        final q = await _db.collection('khelo_ledger').where('uid', isEqualTo: uid).orderBy('createdAt', descending: true).limit(25).get();
        return q.docs.map((d) {
          final x = d.data();
          final t = x['createdAt'];
          return {'kya': x['kya'], 'c': x['c'], 't': t is Timestamp ? t.millisecondsSinceEpoch : DateTime.now().millisecondsSinceEpoch};
        }).toList();
      } catch (e) {
        debugPrint('[khelo] hisaab nahi aaya: $e');
        return [];
      }
    }
    try {
      return (jsonDecode(Preferences.getString(_kHisaab, defaultValue: '[]')) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }
}
