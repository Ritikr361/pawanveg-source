import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:customer/app/restaurant_details_screen/restaurant_details_screen.dart';
import 'package:customer/models/product_model.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show Rect;
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

// ============================================================================
//  PRODUCT KA LINK — share karo, dabao to seedha app mein (8 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: grahak koi product WhatsApp par bheje; saamne wale ke paas app ho
//  to seedha app mein wahi product khule, na ho to Play Store.
//
//  Link: https://pawanveg-official.web.app/p/<productId>
//    - App laga hai  → Android App Links (manifest mein autoVerify) seedha
//      yahan bhejta hai. assetlinks.json Firebase Hosting khud deta hai.
//    - App nahi hai  → server (functions/products/shareLink.js) photo/naam
//      wala preview dikhata hai aur Play Store bhej deta hai.
//
//  Link app shuru hote hi aa sakta hai (splash/login abhi chal rahe) — isliye
//  id yaad rakhte hain aur dashboard taiyar hone par kholte hain.
// ============================================================================

class ProductLink {
  static const String host = 'pawanveg-official.web.app';

  static String url(String productId) => 'https://$host/p/$productId';

  static String? _baaki;
  static bool _dashboardTaiyar = false;
  static StreamSubscription<Uri>? _sub;

  static Future<void> share(ProductModel p) async {
    if (p.id == null) return;
    await Share.share('${p.name} — PawanVeg par dekhiye\n${url(p.id!)}', sharePositionOrigin: const Rect.fromLTWH(0, 0, 1, 1));
  }

  /// main() se, runApp se pehle. Await mat karo.
  static Future<void> shuru() async {
    try {
      final links = AppLinks();
      _sub ??= links.uriLinkStream.listen(_aaya);
    } catch (e) {
      debugPrint('[productLink] shuru nahi hua: $e');
    }
  }

  /// DashBoardController se — ab naya panna khol sakte hain.
  static void dashboardTaiyar() {
    _dashboardTaiyar = true;
    final id = _baaki;
    if (id != null) {
      _baaki = null;
      Future.delayed(const Duration(milliseconds: 600), () => _kholo(id));
    }
  }

  static void _aaya(Uri uri) {
    if (uri.host != host || uri.pathSegments.length < 2 || uri.pathSegments.first != 'p') return;
    final id = uri.pathSegments[1].trim();
    if (id.isEmpty) return;
    if (_dashboardTaiyar) {
      _kholo(id);
    } else {
      _baaki = id;
    }
  }

  static Future<void> _kholo(String id) async {
    try {
      final p = await FireStoreUtils.getProductById(id);
      if (p == null || p.vendorID == null) return;
      final v = await FireStoreUtils.getVendorById(p.vendorID!);
      if (v == null) return;
      // Search wala raasta hi — dukaan khulti hai aur wo item chamak kar dikhta hai
      Get.to(const RestaurantDetailsScreen(), arguments: {'vendorModel': v, 'productId': id}, preventDuplicates: false);
    } catch (e) {
      debugPrint('[productLink] product nahi khula ($id): $e');
    }
  }
}
