import 'dart:developer';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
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
        await _ghanti(true);
      } else {
        _isPlaying = false;
        log("PlaySound :: STOP");
        await _ghanti(false);
      }
    } catch (e) {
      log("Error in playSound: $e");
    }
  }

  // --------------------------------------------------------------------------
  //  iPhone (21 Dec 2026): wahan MainActivity nahi hai, isliye `pawanveg/awaaz`
  //  channel hai hi nahi. Ghanti Dart se (audioplayers) bajti hai — wahi
  //  new_order.mp3 (assets/ mein copy), loop mein, silent switch par bhi.
  //  Dhyan: iOS app background/band ho to ye nahi bajegi — tab sirf push
  //  notification ki awaaz (APNs) aati hai.
  // --------------------------------------------------------------------------
  static AudioPlayer? _iosPlayer;

  static Future<void> _ghanti(bool chalu) async {
    if (!Platform.isIOS) {
      await _channel.invokeMethod(chalu ? 'ghantiChalu' : 'ghantiBand');
      return;
    }
    if (!chalu) {
      await _iosPlayer?.stop();
      return;
    }
    final player = _iosPlayer ??= AudioPlayer();
    if (player.state == PlayerState.playing) return;
    await player.setAudioContext(AudioContext(
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playback,
        options: const {AVAudioSessionOptions.mixWithOthers},
      ),
    ));
    await player.setReleaseMode(ReleaseMode.loop);
    await player.play(AssetSource('new_order.mp3'));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) async {
    log("AppLifecycleState :: $state");
    if (state == AppLifecycleState.resumed && _isPlaying) {
      try {
        await _ghanti(true);
      } catch (e) {
        log("Error in playSound: $e");
      }
    }
  }
}
