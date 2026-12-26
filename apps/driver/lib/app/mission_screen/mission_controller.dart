import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:driver/app/mission_screen/mission_screen.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:driver/utils/preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

// ============================================================================
//  MISSION KA DATA — home ki patti, map aur Missions screen teeno yahin se
//  (16 Oct 2026). App sirf PADHTA hai; ginti server (driverMission.js) karta hai.
//
//    driver_mission_settings/main  → target aur inaam (panel se)
//    driver_mission/{uid}          → meri ginti (aaj / hafta / kul)
//    driver_mission (sab)          → hafte ke top 3
//    driver_inaam (mere)           → mile hue inaam
//    zone (publish)                → map par zone ki seema
// ============================================================================

// Server/panel ka DEFAULT — settings doc na ho tab ke liye. Teeno saath badlo.
const Map<String, dynamic> missionDefault = {
  'chalu': true,
  'roz': [
    {'id': 'roz5', 'orders': 5, 'rupaye': 20},
    {'id': 'roz8', 'orders': 8, 'rupaye': 30},
  ],
  'rush': [
    {'id': 'dinner', 'naam': 'Dinner rush', 'shuru': 19, 'khatam': 22, 'orders': 4, 'rupaye': 20},
  ],
  'hafta': [
    {'id': 'hafta35', 'orders': 35, 'rupaye': 100},
  ],
  'gift': [
    {'id': 'holder', 'naam': 'Bike mobile holder', 'orders': 150},
    {'id': 'earphone', 'naam': 'Earphones', 'orders': 300},
    {'id': 'helmet', 'naam': 'Helmet', 'orders': 600},
    {'id': 'phone', 'naam': 'Smartphone', 'orders': 1500},
  ],
  'ekGrahakRozHadd': 3,
};

int mInt(dynamic v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
List<Map<String, dynamic>> mList(dynamic v) =>
    v is List ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).where((m) => mInt(m['orders']) > 0).toList() : [];

// IST ka din / hafta — server (istDin / istHafta) jaisa hi
DateTime istAbhi() => DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
String istDin() => istAbhi().toIso8601String().substring(0, 10);
String istHafta() {
  final d = istAbhi();
  var t = DateTime.utc(d.year, d.month, d.day);
  t = t.add(Duration(days: 4 - t.weekday));
  final saal = DateTime.utc(t.year, 1, 1);
  return '${t.year}-W${((t.difference(saal).inDays + 1) / 7).ceil()}';
}

String ghantaText(int h) {
  final x = h % 12 == 0 ? 12 : h % 12;
  return '$x ${h < 12 || h == 24 ? 'AM' : 'PM'}';
}

/// Level — kul order se. Sirf dikhane ke liye (paisa nahi).
class Level {
  final int n, from;
  final String naam;
  final Color a, b;

  const Level(this.n, this.from, this.naam, this.a, this.b);
}

const levels = [
  Level(1, 0, 'Rookie', Color(0xFF9AD0FF), Color(0xFF2F6BFF)),
  Level(2, 25, 'Rider', Color(0xFF7CF5C4), Color(0xFF0E9F6E)),
  Level(3, 100, 'Pro', Color(0xFFFFC66B), Color(0xFFE8620C)),
  Level(4, 300, 'Star', Color(0xFFFF9BD2), Color(0xFFC3184A)),
  Level(5, 600, 'Legend', Color(0xFFC9A6FF), Color(0xFF6A2BD9)),
  Level(6, 1500, 'Champion', Color(0xFFFFF0A0), Color(0xFFD98200)),
];

class MissionController extends GetxController {
  final _db = FirebaseFirestore.instance;

  /// jis driver ke liye bana — login badle to naya controller (missionC)
  final String forUid = FireStoreUtils.getCurrentUid();
  String get uid => forUid;

  final settings = Rx<Map<String, dynamic>>(Map<String, dynamic>.from(missionDefault));
  final mine = Rx<Map<String, dynamic>>({});
  final sab = <Map<String, dynamic>>[].obs;
  final inaam = <Map<String, dynamic>>[].obs;
  final zones = <Map<String, dynamic>>[].obs;

  // map ke liye taiyar cheezein
  final zonePolygons = <Polygon>{}.obs;

  /// har minute badalta hai — rush ka countdown aur din badalna
  final abhi = DateTime.now().obs;

  final _subs = <StreamSubscription>[];
  Timer? _ghadi;

  @override
  void onInit() {
    super.onInit();
    void sun<T>(Stream<T> s, void Function(T) fn) => _subs.add(s.listen(fn, onError: (e) => debugPrint('[mission] $e')));
    sun(_db.collection('driver_mission_settings').doc('main').snapshots(), (DocumentSnapshot<Map<String, dynamic>> d) {
      settings.value = {...missionDefault, ...?d.data()};
    });
    if (!demo) {
      sun(_db.collection('driver_mission').doc(uid).snapshots(), (DocumentSnapshot<Map<String, dynamic>> d) => mine.value = d.data() ?? {});
      sun(_db.collection('driver_mission').limit(100).snapshots(),
          (QuerySnapshot<Map<String, dynamic>> q) => sab.value = q.docs.map((d) => {...d.data(), 'uid': d.id}).toList());
      sun(_db.collection('driver_inaam').where('driverId', isEqualTo: uid).limit(100).snapshots(), (QuerySnapshot<Map<String, dynamic>> q) {
        inaam.value = q.docs.map((d) => d.data()).toList()
          ..sort((a, b) =>
              ((b['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 1 << 62).compareTo((a['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 1 << 62));
        _jashn();
      });
    }
    _zoneLaao();
    if (demo) _demoBharo();
    _ghadi = Timer.periodic(const Duration(seconds: 30), (_) {
      abhi.value = DateTime.now();
    });
  }

  @override
  void onClose() {
    for (final s in _subs) {
      s.cancel();
    }
    _ghadi?.cancel();
    super.onClose();
  }

  // ---- DEMO — sirf Sachin ke test APK ke liye (--dart-define=MISSION_DEMO=true) ----
  // Server live hone se pehle design dekhne ko nakli ginti. Play build mein band.
  static const demo = bool.fromEnvironment('MISSION_DEMO');

  Future<void> _demoBharo() async {
    final din = istDin(), hafta = istHafta();
    mine.value = {
      'din': din,
      'dinCount': 4,
      'hafta': hafta,
      'haftaCount': 22,
      'kulCount': 128,
      'rushCount': {'dinner': 1}
    };
    sab.value = [
      {'uid': 'd1', 'naam': 'Sandeep Parmar', 'hafta': hafta, 'haftaCount': 41},
      {'uid': 'd2', 'naam': 'Kamlesh Damor', 'hafta': hafta, 'haftaCount': 27},
      {'uid': forUid, 'naam': 'You', 'hafta': hafta, 'haftaCount': 22},
      {'uid': 'd3', 'naam': 'Ramesh Chohan', 'hafta': hafta, 'haftaCount': 19},
    ];
    final now = Timestamp.now();
    inaam.value = [
      {'id': 'demo_roz5', 'type': 'bonus', 'title': 'Daily target: 5 orders', 'rupaye': 20, 'status': 'pending', 'createdAt': now},
      {'id': 'demo_hafta', 'type': 'bonus', 'title': 'Weekly target: 35 orders', 'rupaye': 100, 'status': 'paid', 'createdAt': now},
      {
        'id': 'demo_gift',
        'type': 'gift',
        'missionId': 'earphone',
        'giftNaam': 'Earphones',
        'title': '300 orders completed',
        'status': 'approved',
        'createdAt': now
      },
    ];
    // thodi der baad ek inaam "mila" — jashn dikhane ko
    Future.delayed(const Duration(seconds: 4), () {
      inaam.insert(0, {
        'id': 'demo_rush_${DateTime.now().millisecondsSinceEpoch}',
        'type': 'bonus',
        'title': 'Dinner rush: 4 orders',
        'rupaye': 20,
        'status': 'pending',
        'createdAt': Timestamp.now()
      });
      _jashn();
    });
  }

  // ---- naya inaam → jashn (har inaam ek hi baar, kahin bhi ho — home par bhi) ----
  static const _dekheKey = 'missionInaamDekhe';

  void _jashn() {
    final dekhe = Preferences.getString(_dekheKey).split(',').where((s) => s.isNotEmpty).toSet();
    final naye = inaam.where((d) => !dekhe.contains('${d['id']}') && d['status'] == 'pending').toList();
    final sab = {...dekhe, ...inaam.map((d) => '${d['id']}')}.toList();
    Preferences.setString(_dekheKey, sab.skip(sab.length > 300 ? sab.length - 300 : 0).join(','));
    if (naye.isEmpty || Get.isDialogOpen == true || Get.context == null) return;
    HapticFeedback.heavyImpact();
    Get.dialog(MissionKhushi(inaam: naye), barrierColor: const Color(0xCC060B18), transitionDuration: const Duration(milliseconds: 250));
  }

  // ---- ginti (din/hafta badle to 0) ----
  int get aaj => mine.value['din'] == istDin() ? mInt(mine.value['dinCount']) : 0;
  int get hafta => mine.value['hafta'] == istHafta() ? mInt(mine.value['haftaCount']) : 0;
  int get kul => mInt(mine.value['kulCount']);
  int rush(String id) {
    final r = mine.value['rushCount'];
    return mine.value['din'] == istDin() && r is Map ? mInt(r[id]) : 0;
  }

  bool get chalu => settings.value['chalu'] != false;
  List<Map<String, dynamic>> get roz => mList(settings.value['roz']);
  List<Map<String, dynamic>> get rushList => mList(settings.value['rush']);
  List<Map<String, dynamic>> get haftaList => mList(settings.value['hafta']);
  List<Map<String, dynamic>> get gifts => mList(settings.value['gift'])..sort((a, b) => mInt(a['orders']).compareTo(mInt(b['orders'])));
  int get grahakHadd => mInt(settings.value['ekGrahakRozHadd']) > 0 ? mInt(settings.value['ekGrahakRozHadd']) : 3;

  Level get level => levels.lastWhere((l) => kul >= l.from);
  Level? get aglaLevel => levels.firstWhereOrNull((l) => l.from > kul);

  /// aaj ka agla target (sab poore to aakhri)
  Map<String, dynamic>? get aajKaTarget {
    final r = roz..sort((a, b) => mInt(a['orders']).compareTo(mInt(b['orders'])));
    return r.firstWhereOrNull((m) => aaj < mInt(m['orders'])) ?? (r.isEmpty ? null : r.last);
  }

  Map<String, dynamic>? get aglaGift => gifts.firstWhereOrNull((g) => kul < mInt(g['orders']));

  /// abhi chal raha rush (warna null)
  Map<String, dynamic>? get rushAbhi {
    final h = istAbhi().hour;
    return rushList.firstWhereOrNull((r) => h >= mInt(r['shuru']) && h < mInt(r['khatam']));
  }

  /// rush khatam hone mein kitna waqt
  Duration rushBaaki(Map<String, dynamic> r) {
    final n = istAbhi();
    final end = DateTime.utc(n.year, n.month, n.day, mInt(r['khatam']));
    return end.difference(DateTime.utc(n.year, n.month, n.day, n.hour, n.minute, n.second));
  }

  List<Map<String, dynamic>> get top {
    final h = istHafta();
    return sab.where((d) => d['hafta'] == h && mInt(d['haftaCount']) > 0).toList()..sort((a, b) => mInt(b['haftaCount']).compareTo(mInt(a['haftaCount'])));
  }

  int get pendingInaam => inaam.where((d) => d['status'] == 'pending' || (d['type'] == 'gift' && d['status'] == 'approved')).length;

  // ---- map: sirf zone ki seema (dukaan/order kuch nahi — Sachin 16 Oct) ----
  Future<void> _zoneLaao() async {
    try {
      final q = await _db.collection('zone').where('publish', isEqualTo: true).get();
      zones.value = q.docs.map((d) => {...d.data(), 'id': d.id}).toList();
      zonePolygons.assignAll(zones.where((z) => z['area'] is List && (z['area'] as List).length > 2).map((z) {
        final pts = (z['area'] as List).whereType<GeoPoint>().map((g) => LatLng(g.latitude, g.longitude)).toList();
        return Polygon(
          polygonId: PolygonId('zone_${z['id']}'),
          points: pts,
          strokeWidth: 3,
          strokeColor: const Color(0xCCE8620C),
          fillColor: const Color(0x14E8620C),
          zIndex: 1,
        );
      }));
    } catch (e) {
      debugPrint('[mission] zone $e');
    }
  }

  /// driver ka zone (naam ke saath), warna pehla zone
  Map<String, dynamic>? zoneFor(String? zoneId) => zones.firstWhereOrNull((z) => z['id'] == zoneId) ?? (zones.isEmpty ? null : zones.first);

  LatLngBounds? zoneBounds(Map<String, dynamic>? z) {
    final a = z?['area'];
    if (a is! List || a.isEmpty) return null;
    final g = a.whereType<GeoPoint>().toList();
    if (g.isEmpty) return null;
    var s = g.first.latitude, n = s, w = g.first.longitude, e = w;
    for (final p in g) {
      s = math.min(s, p.latitude);
      n = math.max(n, p.latitude);
      w = math.min(w, p.longitude);
      e = math.max(e, p.longitude);
    }
    return LatLngBounds(southwest: LatLng(s, w), northeast: LatLng(n, e));
  }
}
