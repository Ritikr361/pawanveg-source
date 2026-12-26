import 'package:driver/app/mission_screen/mission_controller.dart';
import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/app/mission_screen/mission_hud.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/themes/app_them_data.dart';
import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

// ============================================================================
//  ZONE KA LIVE MAP — naya order na ho tab home par (16 Oct 2026)
//  Sachin: "homescreen per live map kahan hai, kitna zone hai" — phir:
//  "store ka naam/orders nahi chahiye, sirf driver ki live location dikhe".
//  Isliye: sirf driver ka neela bindu (camera saath chalta hai) + zone ki seema.
// ============================================================================

/// Saaf map — dukaan/bus ke nishaan band, rang halke, taaki driver aur zone ubhrein
const _mapStyle = '''[
{"featureType":"poi","stylers":[{"visibility":"off"}]},
{"featureType":"transit","stylers":[{"visibility":"off"}]},
{"featureType":"road","elementType":"labels.icon","stylers":[{"visibility":"off"}]},
{"featureType":"landscape","stylers":[{"color":"#F3F5FA"}]},
{"featureType":"road","elementType":"geometry","stylers":[{"color":"#FFFFFF"}]},
{"featureType":"road.arterial","elementType":"geometry","stylers":[{"color":"#FFF4EA"}]},
{"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#FFE2CC"}]},
{"featureType":"water","stylers":[{"color":"#CFE6FF"}]},
{"elementType":"labels.text.fill","stylers":[{"color":"#5A6578"}]}
]''';

class ZoneLiveMap extends StatefulWidget {
  /// false = upar order ka card hai — radar, zone chip, button chhupao
  final bool khaali;

  /// true = poore screen ka map (naya saaf home) — koi card/chip nahi, bas
  /// "meri jagah" ka button daayein upar (top bar ke neeche)
  final bool poora;

  const ZoneLiveMap({super.key, this.khaali = true, this.poora = false});

  @override
  State<ZoneLiveMap> createState() => _ZoneLiveMapState();
}

class _ZoneLiveMapState extends State<ZoneLiveMap> {
  GoogleMapController? _map;
  StreamSubscription<Position>? _gps;
  bool _peechha = true; // camera driver ke saath chale; haath se map hilaya to ruk jaye
  bool _ijazat = true; // location ki permission — band ho to button dikhao

  @override
  void initState() {
    super.initState();
    _shuru();
  }

  Future<void> _shuru() async {
    final p = await Geolocator.checkPermission();
    final ok = p == LocationPermission.always || p == LocationPermission.whileInUse;
    if (mounted) setState(() => _ijazat = ok);
    if (!ok) return;
    _gps?.cancel();
    _gps = Geolocator.getPositionStream(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 10)).listen((p) {
      if (_peechha) _map?.animateCamera(CameraUpdate.newLatLng(LatLng(p.latitude, p.longitude)));
    }, onError: (e) => debugPrint('[liveMap] $e'));
    _meriJagah();
  }

  Future<void> _ijazatMaango() async {
    final p = await Geolocator.requestPermission();
    if (p == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return;
    }
    await _shuru();
  }

  Future<void> _meriJagah() async {
    _peechha = true;
    if (!_ijazat) return;
    try {
      final p = await Geolocator.getCurrentPosition();
      _map?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(p.latitude, p.longitude), 16));
    } catch (_) {
      final l = Constant.userModel?.location;
      if (l?.latitude != null) _map?.animateCamera(CameraUpdate.newLatLngZoom(LatLng(l!.latitude!, l.longitude!), 16));
    }
  }

  void _zoneDikhao(MissionController c, Map<String, dynamic>? z) {
    _peechha = false;
    final b = c.zoneBounds(z);
    if (b != null) _map?.animateCamera(CameraUpdate.newLatLngBounds(b, 36));
  }

  @override
  void dispose() {
    _gps?.cancel();
    _map?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = missionC();
    final u = Constant.userModel;
    final l = u?.location;
    final shuru = l?.latitude != null && l!.latitude != 0 ? LatLng(l.latitude!, l.longitude!) : const LatLng(22.7613, 74.5925);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Padding(
        padding: EdgeInsets.only(bottom: widget.poora ? 0 : 6),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.poora ? 0 : 22),
          child: Stack(children: [
            Listener(
              onPointerDown: (_) => _peechha = false,
              child: Obx(() => GoogleMap(
                    initialCameraPosition: CameraPosition(target: shuru, zoom: 16),
                    style: _mapStyle,
                    myLocationEnabled: _ijazat,
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: false,
                    mapToolbarEnabled: false,
                    compassEnabled: false,
                    polygons: c.zonePolygons.toSet(),
                    // TabBarView ke swipe se map na atke
                    gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
                    onMapCreated: (m) {
                      _map = m;
                      _meriJagah();
                    },
                  )),
            ),
            // upar: order dhoondh rahe hain
            if (widget.khaali && !widget.poora)
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Entrance(
                  index: 1,
                  child: Obx(() {
                    final online = !Get.isRegistered<DashBoardController>() || Get.find<DashBoardController>().userModel.value.isActive == true;
                    return Container(
                      padding: const EdgeInsets.fromLTRB(10, 9, 14, 9),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: const [BoxShadow(color: Color(0x26000000), blurRadius: 14, offset: Offset(0, 4))],
                      ),
                      child: Row(children: [
                        online
                            ? const Radar(size: 40)
                            : const SizedBox(width: 40, height: 40, child: Icon(Icons.power_settings_new_rounded, color: Color(0xFF8A94A6), size: 28)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                            Text(online ? 'Looking for new orders' : 'You are offline',
                                style: const TextStyle(color: Color(0xFF14213A), fontSize: 15, fontFamily: AppThemeData.extraBold)),
                            Text(
                              online ? 'Stay online — new orders appear here' : 'Turn on the switch above to get orders',
                              style: const TextStyle(color: Color(0xFF5A6578), fontSize: 12, fontFamily: AppThemeData.semiBold),
                            ),
                          ]),
                        ),
                      ]),
                    );
                  }),
                ),
              ),
            // location band — ek tap mein chalu
            if (!_ijazat)
              Center(
                child: Press(
                  onTap: _ijazatMaango,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFE8460C)]),
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: const [BoxShadow(color: Color(0x55E8460C), blurRadius: 16, offset: Offset(0, 6))],
                    ),
                    child: const Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.my_location_rounded, color: Colors.white, size: 20),
                      SizedBox(width: 8),
                      Text('Turn on location', style: TextStyle(color: Colors.white, fontSize: 15, fontFamily: AppThemeData.extraBold)),
                    ]),
                  ),
                ),
              ),
            if (widget.khaali && !widget.poora) Positioned(left: 12, bottom: 12, child: ZoneChip(zoneId: u?.zoneId, onTap: _zoneDikhao)),
            if (widget.khaali || widget.poora)
              Positioned(
                right: 12,
                top: widget.poora ? MediaQuery.paddingOf(context).top + 74 : null,
                bottom: widget.poora ? null : 12,
                child: Press(
                  onTap: _meriJagah,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration:
                        const BoxDecoration(color: Colors.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 10)]),
                    child: const Icon(Icons.my_location_rounded, color: Color(0xFFE8620C)),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
