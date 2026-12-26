import 'dart:async';
import 'dart:io' show Platform;
import 'dart:developer';
import 'dart:isolate';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:restaurant/models/cart_product_model.dart';
import 'package:restaurant/models/order_model.dart';
import 'package:restaurant/service/audio_player_service.dart';
import 'package:restaurant/utils/notification_service.dart';
import 'package:restaurant/utils/preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ============================================================================
//  ORDER BOL KAR BATANA — 16 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: dukaanwala bahut vyast hai, phone dekhne ka time nahi — "jo bhi
//  order aaye, app bol kar bataye ki PawanVeg se order aaya hai, yahi item
//  banana hai, kya aap bana payenge? Jab tak accept ya reject na kare, bolta
//  rahe." Menu mein 5-7 hazaar item — isliye pehle se record nahi, har baar
//  phone ki apni Hindi awaaz (Android TTS, net ke bina bhi) usi waqt bolti hai.
//
//  Chakkar: ghanti rok → bolo → ghanti ~10 sec → phir bolo ... jab tak naya
//  order (status 'Order Placed') bacha hai. Accept/Reject hote hi HomeController
//  ki list khaali → band().
//
//  ⚠️ App khula ho tab sabse pakka (counter wala phone/tablet). App band ho to
//     purani notification wali ghanti hi bajti hai — Xiaomi/Oppo background
//     mein app ki aawaz rok dete hain.
// ============================================================================

class OrderAwaaz {
  static final FlutterTts _tts = FlutterTts();
  static bool _taiyar = false;
  static bool _chalu = false;
  static List<OrderModel> _orders = [];
  static const _bandKey = 'orderAwaazBand';
  static const _googleTts = 'com.google.android.tts';
  static const _volume = MethodChannel('pawanveg/awaaz');
  // Jin order par "Silence" daba diya — unke liye ghanti/bolna dobara nahi
  static final Set<String> _chupOrder = {};

  // App ka main isolate zinda hai — iska nishaan. Process mare to apne aap gayab.
  static const _portNaam = 'pv_order_awaaz';
  static ReceivePort? _port;
  static void _mainZinda() {
    if (_port != null) return;
    _port = ReceivePort();
    IsolateNameServer.removePortNameMapping(_portNaam);
    IsolateNameServer.registerPortWithName(_port!.sendPort, _portNaam);
  }

  /// Bolte waqt media volume poora (MainActivity), band hone par wapas
  static Future<void> _volumeFull(bool full) async {
    try {
      await _volume.invokeMethod(full ? 'full' : 'wapas');
    } catch (_) {}
  }

  /// Dukaanwala chahe to bolna band kar sake (sirf ghanti rahe)
  static bool get chaluHai => !Preferences.getBoolean(_bandKey);
  static Future<void> setChalu(bool v) async {
    await Preferences.setBoolean(_bandKey, !v);
    // Sirf bolna band — naye order ki ghanti chakkar mein chalti rehti hai
    if (!v) {
      try {
        await _tts.stop();
      } catch (_) {}
    }
  }

  static Future<void> _ready() async {
    if (_taiyar) return;
    try {
      // Samsung ka apna engine (com.samsung.SMT) default hota hai aur usme Hindi
      // nahi hoti — chup rehta tha, koi error bhi nahi (3 Nov 2026). Google wala ho to wahi.
      // Engine chunna sirf Android par hota hai — iPhone par getEngines hai hi
      // nahi (pehle wahi exception poora setup rok deta tha).
      dynamic engines;
      if (Platform.isAndroid) {
        engines = await _tts.getEngines;
        if (engines is List && engines.contains(_googleTts)) {
          await _tts.setEngine(_googleTts);
        }
      } else if (Platform.isIOS) {
        // iPhone: silent switch par bhi bole, aur ghanti ke saath mile
        await _tts.setSharedInstance(true);
        await _tts.setIosAudioCategory(
          IosTextToSpeechAudioCategory.playback,
          [IosTextToSpeechAudioCategoryOptions.mixWithOthers],
          IosTextToSpeechAudioMode.defaultMode,
        );
      }
      debugPrint('[awaaz] engine=$engines hi=${await _tts.isLanguageAvailable('hi-IN')}');
      await _tts.setLanguage('hi-IN');
      await _tts.setSpeechRate(0.42); // dheere aur saaf
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true);
      _taiyar = true;
    } catch (e) {
      log('[awaaz] taiyar nahi: $e');
    }
  }

  /// Ek order ki line — "2 Paneer Butter Masala Half, 4 Butter Roti"
  static String _items(OrderModel o) {
    final list = <String>[];
    // type saaf likha — `?? []` se dynamic ban kar `where` crash hota tha (16 Oct)
    for (final CartProductModel p in o.products ?? const <CartProductModel>[]) {
      final opts = p.variantInfo?.variantOptions?.values ?? const <dynamic>[];
      final v = opts.map((e) => '$e').where((String e) => e.trim().isNotEmpty).join(' ');
      list.add('${p.quantity ?? 1} ${p.name ?? ''}${v.isEmpty ? '' : ' $v'}'.trim());
    }
    return list.join(', ');
  }

  /// Har item: ginti Hindi awaaz mein (hi-IN "5" ko "पाँच" padhta hai), naam
  /// + variant Indian-English mein — "पाँच Burger, तीन Pizza"
  static List<(String, String)> _itemHisse(OrderModel o) {
    final out = <(String, String)>[];
    for (final CartProductModel p in o.products ?? const <CartProductModel>[]) {
      final opts = p.variantInfo?.variantOptions?.values ?? const <dynamic>[];
      final v = opts.map((e) => '$e').where((String e) => e.trim().isNotEmpty).join(' ');
      out.add(('hi-IN', '${p.quantity ?? 1}'));
      out.add(('en-IN', '${p.name ?? ''}${v.isEmpty ? '' : ' $v'},'.trim()));
    }
    if (out.isEmpty) out.add(('en-IN', _items(o)));
    return out;
  }

  /// Bolne ke hisse — Hindi line Hindi awaaz mein, item ke naam (English mein
  /// likhe) Indian-English awaaz mein. Akeli Hindi awaaz English naam chhod
  /// deti thi (Sachin: "item ka naam wala sound nahi aaya").
  static List<(String, String)> _hisse(List<OrderModel> orders) {
    final o = orders.first;
    final pichhe = StringBuffer();
    if (o.takeAway == true) pichhe.write('ग्राहक खुद लेने आएगा। ');
    if (orders.length > 1) pichhe.write('कुल ${orders.length} नए ऑर्डर इंतज़ार में हैं। ');
    pichhe.write('क्या आप यह ऑर्डर बना पाएंगे? हाँ के लिए हरा बटन दबाइए, नहीं के लिए लाल बटन।');
    return [
      ('hi-IN', 'पवनवेग से नया ऑर्डर आया है।'),
      // Sachin (17 Oct): ginti Hindi mein ("पाँच"), naam English awaaz mein
      ..._itemHisse(o),
      if ((o.notes ?? '').trim().isNotEmpty) ('en-IN', 'Note: ${o.notes!.trim()}'),
      ('hi-IN', pichhe.toString()),
    ];
  }

  static Future<void> _bolo(List<(String, String)> hisse) async {
    for (final (bhasha, line) in hisse) {
      if (line.trim().isEmpty) continue;
      debugPrint('[awaaz] bolo $bhasha: $line');
      try {
        await _tts.setLanguage(bhasha);
        await _tts.setSpeechRate(bhasha == 'en-IN' ? 0.40 : 0.42);
        await _tts.speak(line);
      } catch (e) {
        log('[awaaz] $bhasha nahi bol paya: $e');
      }
    }
  }

  /// HomeController har badlaav par bulata hai — naye order ki list
  static Future<void> naye(List<OrderModel> list) async {
    _mainZinda();
    debugPrint('[awaaz] naye ${list.length} chalu=$_chalu setting=$chaluHai');
    final baaki = list.where((o) => !_chupOrder.contains(o.id)).toList();
    if (baaki.isEmpty) {
      await band();
      return;
    }
    _orders = baaki;
    if (_chalu) return; // chakkar pehle se chal raha hai — agli baar nayi list bolega
    _chalu = true;
    await _ready();
    unawaited(_chakkar());
  }

  static Future<void> _chakkar() async {
    debugPrint('[awaaz] chakkar shuru');
    while (_chalu && _orders.isNotEmpty) {
      // Notification ki ghanti hamesha band — doosre app ka notification use
      // kaat deta tha aur wo wapas nahi aati thi. App ki apni ghanti nahi kat-ti.
      for (final o in _orders) {
        if ((o.id ?? '').isNotEmpty) await orderNotificationChupKaro(o.id!);
      }
      if (!_chalu) break;
      await _volumeFull(true);
      // Bolna band ho to sirf ghanti, bina toote
      if (!chaluHai) {
        await AudioPlayerService.bandHoToBajao();
        await Future.delayed(const Duration(seconds: 3));
        continue;
      }
      // Ghanti chup — tab bolo. Dono saath bajte the to kuch samajh nahi aata tha.
      await AudioPlayerService.playSound(false);
      await Future.delayed(const Duration(milliseconds: 400));
      List<(String, String)> hisse;
      try {
        hisse = _hisse(_orders);
      } catch (e) {
        debugPrint('[awaaz] line nahi bani: $e');
        hisse = [('hi-IN', 'पवनवेग से नया ऑर्डर आया है। कृपया फ़ोन देखिए।')];
      }
      await _bolo(hisse);
      if (!_chalu) break;
      // Beech mein ghanti ~6 sec, phir chup aur ~2 sec saans — phir bolo
      await AudioPlayerService.playSound(true, alertParBhi: true);
      await Future.delayed(const Duration(seconds: 6));
      if (!_chalu) break;
      await AudioPlayerService.playSound(false);
      await Future.delayed(const Duration(seconds: 2));
    }
  }

  /// Alert ka "Silence" — is order ke liye ghanti aur bolna band
  static Future<void> chupKaro(String orderId) async {
    _chupOrder.add(orderId);
    _orders = _orders.where((o) => o.id != orderId).toList();
    if (_orders.isEmpty) {
      await band();
      await AudioPlayerService.playSound(false);
    }
  }

  static Future<void> band() async {
    if (!_chalu && _orders.isEmpty) return;
    _chalu = false;
    _orders = [];
    try {
      await _tts.stop();
    } catch (_) {}
    await _volumeFull(false);
  }

  /// 16 Oct 2026: APP BAND ho tab bhi bolo. Sachin ne recent apps saaf kiye
  /// (MIUI "OneKeyClean") to app mar gayi aur order aane par sirf ghanti baji —
  /// Home ki list hi nahi chal rahi thi. FCM ka background handler naye
  /// isolate mein jagta hai; wahin se ek baar poora order bol dete hain, phir
  /// notification ki ghanti (baar-baar) shuru. App kholte hi upar wala chakkar.
  /// [true] = bol diya.
  ///
  /// Sachin (17 Oct): "ek baar hi bola" — ab accept/reject hone tak baar-baar:
  /// ghanti band → bolo → ghanti [ghantiChalu] ~8 sec → order ka haal dekho →
  /// phir bolo. FCM ka background kaam JobScheduler par chalta hai (10 min ki
  /// hadd), isliye 8 minute tak chakkar; uske baad sirf ghanti bajti rehti hai.
  static Future<bool> backgroundMein(
    Map<String, dynamic> data, {
    required Future<void> Function() ghantiChalu,
    required Future<void> Function() ghantiBand,
  }) async {
    // App zinda hai (sirf peeche gayi) to Home ka chakkar khud bolega — dohra nahi
    if (IsolateNameServer.lookupPortByName(_portNaam) != null) return false;
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool(_bandKey) == true) return false;
    } catch (_) {}
    final id = (data['orderId'] ?? '').toString();
    await _ready();
    final ant = DateTime.now().add(const Duration(minutes: 8));
    var bola = false;
    var hisse = <(String, String)>[('hi-IN', 'पवनवेग से नया ऑर्डर आया है। कृपया ऐप खोलकर देखिए।')];
    while (DateTime.now().isBefore(ant)) {
      // Order ab bhi naya hai? (net na mile to purani line se bolte raho)
      if (id.isNotEmpty) {
        try {
          final doc = await FirebaseFirestore.instance.collection('restaurant_orders').doc(id).get().timeout(const Duration(seconds: 5));
          if (doc.exists) {
            final o = OrderModel.fromJson(doc.data()!);
            if (o.status != 'Order Placed') {
              debugPrint('[awaaz] bg order ho gaya: ${o.status}');
              await ghantiBand();
              return bola;
            }
            hisse = [
              ..._hisse([o]).where((h) => !h.$2.startsWith('क्या')),
              ('hi-IN', 'क्या आप यह ऑर्डर बना पाएंगे? ऐप खोलकर हाँ या ना दबाइए।'),
            ];
          }
        } catch (e) {
          debugPrint('[awaaz] bg order nahi mila: $e');
        }
      }
      // Beech mein app khul gayi to wahan ka chakkar sambhal lega
      if (IsolateNameServer.lookupPortByName(_portNaam) != null) return bola;
      await ghantiBand();
      await Future.delayed(const Duration(milliseconds: 400));
      try {
        debugPrint('[awaaz] bg bolo $id');
        await _bolo(hisse).timeout(const Duration(seconds: 30));
        bola = true;
      } catch (e) {
        debugPrint('[awaaz] bg nahi bol paya: $e');
      }
      await ghantiChalu();
      await Future.delayed(const Duration(seconds: 8));
    }
    return bola;
  }

  /// Home ka "Awaaz test karein" — ek baar namoona (asli order nahi)
  static Future<void> namoona() async {
    await _ready();
    await _tts.stop();
    await _volumeFull(true);
    await _bolo([
      ('hi-IN', 'पवनवेग से नया ऑर्डर आया है।'),
      ('hi-IN', '2'),
      ('en-IN', 'Paneer Butter Masala,'),
      ('hi-IN', '4'),
      ('en-IN', 'Butter Roti,'),
      ('hi-IN', '1'),
      ('en-IN', 'Sweet Lassi'),
      ('hi-IN', 'क्या आप यह ऑर्डर बना पाएंगे? हाँ के लिए हरा बटन दबाइए, नहीं के लिए लाल बटन।'),
    ]);
    if (!_chalu) await _volumeFull(false);
  }
}
