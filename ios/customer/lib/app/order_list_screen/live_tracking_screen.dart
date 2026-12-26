
import 'dart:math' as math;

import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/live_tracking_controller.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/widget/osm_map/map_controller.dart';
import 'package:flutter/material.dart';

import 'package:flutter_map/flutter_map.dart' as flutterMap;
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:latlong2/latlong.dart' as location;
import 'package:provider/provider.dart';

// ============================================================================
//  RIDER KI PATTI — 4 Oct 2026
//  Sachin: "rider kahan hai, kahan tak aaya hai — grahak ko app mein dikhna
//  chahiye." Map ke neeche: rider ka naam, wo abhi kya kar raha hai, aapse kitni
//  door hai, aur location KITNI PURANI hai. Purani location ko taaza dikhana
//  grahak ke saath dhokha hai (admin map par Vinod 28 min purani jagah par the).
// ============================================================================
class _RiderPatti extends StatelessWidget {
  final LiveTrackingController controller;
  final bool dark;
  const _RiderPatti({required this.controller, required this.dark});

  static double _km(double a1, double o1, double a2, double o2) {
    const r = 6371.0;
    final dLat = (a2 - a1) * math.pi / 180, dLon = (o2 - o1) * math.pi / 180;
    final h = math.pow(math.sin(dLat / 2), 2) + math.cos(a1 * math.pi / 180) * math.cos(a2 * math.pi / 180) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(h));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      // "x min pehle" har 20 sec mein taaza
      stream: Stream.periodic(const Duration(seconds: 20)),
      builder: (_, __) => Obx(() {
        final d = controller.driverUserModel.value;
        final o = controller.orderModel.value;
        if (d.location?.latitude == null) {
          return _card(const Text("Waiting for the rider's location…"));
        }
        final kahan = o.status == Constant.orderInTransit ? "On the way to you" : "Going to pick up your order";
        String door = '';
        final g = o.address?.location;
        if (g?.latitude != null && g?.longitude != null) {
          final km = _km(d.location!.latitude!, d.location!.longitude!, g!.latitude!, g.longitude!);
          door = km < 1 ? '${(km * 1000).round()} m from you' : '${km.toStringAsFixed(1)} km from you';
        }
        final kab = controller.driverLocationKab.value;
        String taaza = '';
        bool purani = false;
        if (kab != null) {
          final min = DateTime.now().difference(kab).inMinutes;
          taaza = min < 1 ? 'Live' : 'Updated $min min ago';
          purani = min >= 5;
        }
        return _card(Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text("${d.firstName ?? 'Rider'} ${d.lastName ?? ''}".trim(), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          const SizedBox(height: 2),
          Text(door.isEmpty ? kahan : '$kahan · $door'),
          if (taaza.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(purani ? "$taaza — the rider's phone may be offline" : taaza,
                style: TextStyle(fontSize: 12, color: purani ? Colors.red : Colors.green.shade700)),
          ],
        ]));
      }),
    );
  }

  Widget _card(Widget child) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: dark ? AppThemeData.grey900 : Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black26)],
        ),
        child: DefaultTextStyle.merge(style: TextStyle(color: dark ? Colors.white : Colors.black87), child: child),
      );
}

class LiveTrackingScreen extends StatelessWidget {
  const LiveTrackingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
        init: LiveTrackingController(),
        builder: (controller) {
          return Scaffold(
            backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
            appBar: AppBar(
              backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
              centerTitle: false,
              titleSpacing: 0,
            ),
            body: controller.isLoading.value
                ? Constant.loader()
                : Stack(children: [
                  Positioned.fill(child: Constant.selectedMapType == 'osm'
                    ? flutterMap.FlutterMap(
                        mapController: controller.osmMapController,
                        options: flutterMap.MapOptions(
                          initialCenter: location.LatLng(controller.driverUserModel.value.location?.latitude ?? 20.5937, controller.driverUserModel.value.location?.longitude ?? 78.9629),
                          initialZoom: 10,
                        ),
                        children: [
                          flutterMap.TileLayer(
                            urlTemplate: kOsmTileUrl,
                            userAgentPackageName: kOsmTilePackage,
                          ),
                          flutterMap.MarkerLayer(markers: controller.orderModel.value.id == null ? [] : controller.osmMarkers),
                          if (controller.routePoints.isNotEmpty)
                            flutterMap.PolylineLayer(
                              polylines: [
                                flutterMap.Polyline(
                                  points: controller.routePoints,
                                  strokeWidth: 5.0,
                                  color: Colors.blue,
                                ),
                              ],
                            ),
                        ],
                      )
                    : Obx(
                        () => GoogleMap(
                          padding: EdgeInsets.only(top: 300),
                          myLocationEnabled: true,
                          myLocationButtonEnabled: true,
                          mapType: MapType.terrain,
                          zoomControlsEnabled: false,
                          polylines: Set<Polyline>.of(controller.polyLines.values),
                          markers: Set<Marker>.of(controller.markers.values),
                          onMapCreated: (GoogleMapController mapController) {
                            controller.mapController = mapController;
                          },
                          initialCameraPosition: CameraPosition(
                            zoom: 16,
                            // Rider ki location na ho to Jhabua (pehle yahan America ka 45.52 tha)
                            target: LatLng(controller.driverUserModel.value.location?.latitude ?? 22.7625,
                                controller.driverUserModel.value.location?.longitude ?? 74.5968),
                          ),
                        ),
                      )),
                  Positioned(left: 12, right: 12, bottom: 16, child: _RiderPatti(controller: controller, dark: themeChange.getThem())),
                ]),
          );
        });
  }
}
