import 'dart:async';
import 'dart:io';

import 'package:driver/utils/preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// ============================================================================
//  ONLINE RAHNE TAK LOCATION — Dart ka hissa (25 Oct 2026)
// ----------------------------------------------------------------------------
//  Asli kaam native `LocationSeva.kt` karti hai (app band ho tab bhi chalti
//  hai). Yahan teen cheezein:
//    chalu / band        — Online / Offline par
//  "Allow all the time" (background location) 25 Oct ko HATAYA — Play ka
//  khatra. Service app khule hote shuru hoti hai, isliye uske bina bhi chalti hai.
// ============================================================================
class LocationSeva {
  static const _ch = MethodChannel('pawanveg/location_seva');

  static Future<bool> chalu(int doori) async {
    if (!Platform.isAndroid) return false;
    try {
      return await _ch.invokeMethod<bool>('chalu', {'doori': doori}) ?? false;
    } catch (e) {
      debugPrint('[location-seva] chalu nahi hui: $e');
      return false;
    }
  }

  static Future<void> band() async {
    if (!Platform.isAndroid) return;
    try {
      await _ch.invokeMethod('band');
    } catch (_) {}
  }
}

/// 25 Oct 2026: naya order aate hi app khud saamne (Rapido jaisa) —
/// "Display over other apps" (android OrderUparReceiver.kt). Din mein ek baar.
class OrderUpar {
  static const _ch = MethodChannel('pawanveg/location_seva');

  static Future<void> poocho() async {
    if (!Platform.isAndroid) return;
    try {
      if (await _ch.invokeMethod<bool>('overlayHai') == true) return;
    } catch (_) {
      return;
    }
    final aakhri = Preferences.getInt('overlayPoochha');
    if (DateTime.now().millisecondsSinceEpoch - aakhri < const Duration(hours: 20).inMilliseconds) return;
    Preferences.setInt('overlayPoochha', DateTime.now().millisecondsSinceEpoch);

    final haan = await Get.dialog<bool>(
          AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Never miss an order', style: TextStyle(fontWeight: FontWeight.w900)),
            content: const Text(
              'Allow PawanVeg Rider to appear on top, so a new order pops up on your screen even when you are using Maps or your phone is locked.\n\nOn the next screen, turn on "Allow display over other apps". If you see a list of apps, find "Pawanveg Driver" and turn it on.',
              style: TextStyle(fontSize: 14.5, height: 1.35, color: Color(0xFF14213A)),
            ),
            actions: [
              TextButton(onPressed: () => Get.back(result: false), child: const Text('Not now')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE8620C)),
                onPressed: () => Get.back(result: true),
                child: const Text('Turn on'),
              ),
            ],
          ),
          barrierDismissible: false,
        ) ??
        false;
    if (!haan) return;
    try {
      await _ch.invokeMethod('overlayMaango');
    } catch (_) {}
  }
}
