import 'dart:developer';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:restaurant/app/order_alert_screen/order_alert_screen.dart';

/// Naye order ki ghanti. Bajti MainActivity mein hai (res/raw/new_order, alarm ki
/// awaaz, audio focus nahi) — doosre app ka notification ise nahi kaat-ta.
class AudioPlayerService with WidgetsBindingObserver {
  static const MethodChannel _channel = MethodChannel('pawanveg/awaaz');

  static bool _isPlaying = false;
  static bool _judaHai = false;

  static Future<void> initAudio() async {
    if (_judaHai) return;
    _judaHai = true;
    WidgetsBinding.instance.addObserver(AudioPlayerService());
  }

  /// Ghanti chal nahi rahi ho to shuru karo; chal rahi ho to beech mein mat todo
  static Future<void> bandHoToBajao() => playSound(true, alertParBhi: true);

  static Future<void> playSound(bool isPlay, {bool alertParBhi = false}) async {
    try {
      if (isPlay) {
        // Alert khula ho to sirf OrderAwaaz ka chakkar ghanti bajata hai
        if (orderAlertData.value != null && !alertParBhi) return;
        _isPlaying = true;
        log("PlaySound :: START");
        await _channel.invokeMethod('ghantiChalu');
      } else {
        _isPlaying = false;
        log("PlaySound :: STOP");
        await _channel.invokeMethod('ghantiBand');
      }
    } catch (e) {
      log("Error in playSound: $e");
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    log("AppLifecycleState :: $state");
    if (state == AppLifecycleState.resumed && _isPlaying) {
      try {
        await _channel.invokeMethod('ghantiChalu');
      } catch (e) {
        log("Error in playSound: $e");
      }
    }
  }
}
