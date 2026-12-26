import 'package:driver/utils/preferences.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// ============================================================================
//  BATTERY / AUTO-START KI SETTING — 4 Oct 2026
// ----------------------------------------------------------------------------
//  Test phone (Oppo CPH2613) par pakda: location ki foreground service chal
//  rahi thi, notification bhi tha — par phone ka battery system ("Osense")
//  app ko FREEZE kar deta tha aur location Firestore tak pahunchti hi nahi
//  thi. Oppo/Vivo/Realme/OnePlus/Xiaomi sab aisa karte hain. Swiggy/Zomato
//  bhi rider se yahi setting karwate hain.
//
//  Sachin (4 Oct): "jab bahar driver app chalu karenge to kaise hoga?" — har
//  rider ka phone haath mein nahi le sakte. Isliye app khud batata hai:
//  online hote waqt ek parda, do button (battery + auto-start), jo seedha
//  sahi setting kholte hain. Rider "Done" dabaye to dobara nahi poochta —
//  par agar location rukne ki khabar (server se) aaye to `dobaraPoochho()`
//  phir se dikhata hai.
//
//  Dikhta sirf un kampaniyon par hai jahan ye dikkat hoti hai — Samsung/Pixel
//  par foreground service hi kaafi hai.
// ============================================================================
class BatterySetting {
  static const MethodChannel _ch = MethodChannel('pawanveg/battery');
  static const String _hoGayaKey = 'batterySettingHoGaya';

  static const List<String> _sakhtKampaniyan = [
    'oppo',
    'vivo',
    'realme',
    'oneplus',
    'xiaomi',
    'redmi',
    'poco',
    'iqoo',
    'huawei',
    'honor',
    'infinix',
    'tecno',
    'itel',
    'asus',
    'lenovo',
    'motorola',
  ];

  static Future<String> _kampani() async {
    try {
      return ((await _ch.invokeMethod<String>('kampani')) ?? '').toLowerCase();
    } catch (_) {
      return '';
    }
  }

  /// Ek kadam — gol number, kya karna hai, aur kholne ka button
  static Widget _kadam(int n, String kya, String button, VoidCallback tap) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFF3F5FA), borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Color(0xFFE8620C), shape: BoxShape.circle),
              child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(kya, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF14213A)))),
          ]),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFE8620C),
                side: const BorderSide(color: Color(0xFFE8620C)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: tap,
              child: Text(button, style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
      );

  /// Server ne bataya ki location ruk gayi thi — agli baar parda phir dikhao
  static Future<void> dobaraPoochho() => Preferences.setBoolean(_hoGayaKey, false);

  /// Online hote waqt bulao. Zaroorat na ho to kuch nahi karta.
  static Future<void> zaroorHoToDikhao() async {
    try {
      if (Preferences.getBoolean(_hoGayaKey)) return;
      final kampani = await _kampani();
      if (!_sakhtKampaniyan.any(kampani.contains)) return;

      // 16 Oct 2026: saada AlertDialog → do kadam wala saaf parda (button wahi kaam karte hain)
      await Get.dialog(
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Dialog(
            backgroundColor: Colors.white,
            insetPadding: const EdgeInsets.symmetric(horizontal: 20),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: const BoxDecoration(color: Color(0xFFFFF1E6), shape: BoxShape.circle),
                    child: const Icon(Icons.battery_charging_full_rounded, color: Color(0xFFE8620C), size: 34),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Keep location on',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900, color: Color(0xFF14213A))),
                const SizedBox(height: 6),
                const Text(
                  'Your phone may stop PawanVeg to save battery. Then you can miss orders. Do these 2 steps once:',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14, height: 1.35, color: Color(0xFF5A6578)),
                ),
                const SizedBox(height: 16),
                _kadam(1, 'Battery: choose "Unrestricted" / "No restrictions"', 'Open battery', () async {
                  try {
                    await _ch.invokeMethod('batterySettingKholo');
                  } catch (_) {}
                }),
                const SizedBox(height: 10),
                _kadam(2, 'Auto-start: turn it ON for PawanVeg', 'Open auto-start', () async {
                  bool khula = false;
                  try {
                    khula = (await _ch.invokeMethod<bool>('autoStartKholo')) ?? false;
                  } catch (_) {}
                  if (!khula) {
                    try {
                      await _ch.invokeMethod('batterySettingKholo');
                    } catch (_) {}
                  }
                }),
                const SizedBox(height: 18),
                SizedBox(
                  height: 54,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF10B271), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
                    onPressed: () async {
                      await Preferences.setBoolean(_hoGayaKey, true);
                      Get.back();
                    },
                    child: const Text('Done', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  ),
                ),
              ]),
            ),
          ),
        ),
        barrierDismissible: false,
      );
    } catch (e) {
      debugPrint('[battery] parda nahi dikha: $e');
    }
  }
}
