import 'dart:io';
import 'dart:typed_data';
import 'dart:convert';
import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:restaurant/app/chat_screens/restaurant_inbox_screen.dart';
import 'package:restaurant/app/dash_board_screens/dash_board_screen.dart';
import 'package:restaurant/app/help_support_screen/help_support_screen.dart';
import 'package:restaurant/app/order_alert_screen/order_alert_screen.dart';
import 'package:restaurant/service/audio_player_service.dart';
import 'package:restaurant/service/order_awaaz.dart';
import 'package:restaurant/controller/dash_board_controller.dart';
import 'package:restaurant/firebase_options.dart';
import 'package:restaurant/utils/fire_store_utils.dart';
import 'package:restaurant/utils/preferences.dart';

// ===========================================================================
//  NAYA ORDER WALA CHANNEL
//
//  🔴 30 Sep 2026 — "call jaisa" alert WAPAS (halka roop):
//  Order ka notification ab `fullScreenIntent` ke saath jaata hai. Phone
//  lock/band ho to Android poori screen kholta hai (OrderAlertScreen) —
//  lock screen ke upar, ghanti bajti hui, "View Order" / "Silence" ke saath.
//  Ghanti = notification ki apni awaaz (FLAG_INSISTENT, baar-baar).
//
//  Android 14+ par full-screen ki ijaazat na ho (Play declaration / user ne
//  setting band rakhi) to Android khud ise heads-up bana deta hai — wo bhi
//  FLAG_INSISTENT se bajta rehta hai. Yaani BINA ijaazat ke bhi pehle jaisa.
//
//  Channel `_v2` hi rakha hai — awaaz/importance NAHI badli (high +
//  new_order.mp3). Full-screen ke liye high kaafi hai, max ki zaroorat nahi.
//
//  17 AUG TAK KYA THA (aur kyun hataya tha):
//  Pehle ye "call jaisa" alert tha — poori screen kholta tha, ghanti tab tak
//  bajti thi jab tak koi chhoo na le, aur phone unlock hone par bhi app khud
//  saamne aa jaata tha. Uske liye teen aisi ijaazatein chahiye thi jinke liye
//  Play Store par alag-alag declaration bharni padti hai aur Google unhe
//  sirf calling/alarm app ko aasani se deta hai — food delivery app ko nahi.
//  Faisla hua ki itni mehnat aur Play Store ka jhanjhat iske laayak nahi.
//
//  ---------------------------------------------------------------------
//  CHANNEL KA ID BADALNA ZAROORI THA (_v1 se _v2)
//
//  Android ka pakka niyam: channel ek baar ban gaya to uski AWAAZ aur
//  IMPORTANCE baad mein badli hi nahi ja sakti. Jin phone par purana
//  `pawanveg_order_v1` channel ban chuka hai, wahan wo aaj bhi MAX awaaz
//  wala hi rahega — chahe hum yahan kuch bhi likh dein.
//
//  Isliye naya id `_v2` rakha hai, aur neeche purana channel MITA bhi dete
//  hain (warna dukaan wale ko settings mein do "Naya Order" dikhte).
// ===========================================================================
const String kOrderChannelIdPurana = 'pawanveg_order_v1';
const String kOrderChannelId = 'pawanveg_order_v2';
const String kOrderChannelName = 'Naya Order';
const String kOrderChannelDesc = 'Naya order aane par notification aata hai';

/// Naya order wala channel — apni ringtone, aam vibration, ek baar bajti hai.
const AndroidNotificationChannel kOrderChannel = AndroidNotificationChannel(
  kOrderChannelId,
  kOrderChannelName,
  description: kOrderChannelDesc,
  // high = banner upar aayega aur awaaz bajegi. max NAHI —
  // max ke saath Android ise "zaroori/call jaisa" maanta hai.
  importance: Importance.high,
  playSound: true,
  sound: RawResourceAndroidNotificationSound('new_order'), // res/raw/new_order.mp3
  enableVibration: true,
  enableLights: true,
);

/// iPhone ki order ghanti — ios/Runner/new_order.caf (Xcode Resources mein judi).
/// Server ke APNs payload mein bhi yahi naam jaata hai (IOS-SERVER-PUSH.md).
const String kIosOrderSound = 'new_order.caf';

/// Baaki har cheez (chat waghairah) ke liye saada channel.
const AndroidNotificationChannel kGeneralChannel = AndroidNotificationChannel(
  'pawanveg_general_v1',
  'Baaki jaankari',
  description: 'Chat aur doosri saadharan jaankari',
  importance: Importance.high,
);

/// Ye naye order ka notification hai ya nahi — server `data.type` bhejta hai.
bool _isOrderNotification(Map<String, dynamic> data) {
  final t = (data['type'] ?? '').toString();
  return t == 'order_placed' || t == 'new_order_placed' || t == 'schedule_order';
}

/// Notification ka chhota icon — res/drawable/ic_stat_order.xml.
/// ⚠️ '@mipmap/ic_launcher' MAT dena: plugin icon sirf `drawable` mein
/// dhoondhta hai, na mile to notification chup-chaap gayab ho sakta hai.
const String kNotifIcon = 'ic_stat_order';

/// Notification banane wala saanjha code (foreground aur background dono).
Future<void> _showOrderNotification(RemoteMessage message) async {
  final data = message.data;
  await _showNotificationFromData(
    Map<String, dynamic>.from(data),
    title: (data['title'] ?? message.notification?.title ?? 'Pawanveg').toString(),
    body: (data['body'] ?? message.notification?.body ?? 'New order received').toString(),
  );
}

/// [chup] = sach ho to bina awaaz, bina full-screen — "Silence"/timeout ke
/// baad order notification mein yaad ke liye pada rahe, par baje nahi.
Future<void> _showNotificationFromData(
  Map<String, dynamic> data, {
  required String title,
  required String body,
  bool chup = false,
}) async {
  final plugin = FlutterLocalNotificationsPlugin();
  final bool isOrder = _isOrderNotification(data);
  final bool bajao = isOrder && !chup;

  final channel = isOrder ? kOrderChannel : kGeneralChannel;

  final androidDetails = AndroidNotificationDetails(
    channel.id,
    channel.name,
    channelDescription: channel.description,
    importance: Importance.high,
    priority: Priority.high,
    // Order ke liye apni ringtone; baaki ke liye phone ki default
    sound: isOrder ? const RawResourceAndroidNotificationSound('new_order') : null,
    playSound: !chup,
    enableVibration: !chup,
    silent: chup,
    icon: kNotifIcon,
    ticker: isOrder ? 'New order' : null,

    // =====================================================================
    //  POORI SCREEN — incoming call jaisa (30 Sep 2026)
    //
    //  Phone lock/band ho to Android MainActivity ko lock screen ke upar
    //  khol deta hai; Dart wahan OrderAlertScreen dikhata hai. Phone chalu
    //  (unlock) ho to Android khud sirf heads-up dikhata hai — ye uska
    //  niyam hai. Ijaazat na ho (Android 14+) to bhi heads-up. Teeno haalat
    //  mein neeche wala FLAG_INSISTENT ghanti bajata rehta hai.
    // =====================================================================
    fullScreenIntent: false, // permission 8 Oct 2026 ko hatayi (manifest dekho)
    category: bajao ? AndroidNotificationCategory.call : null,
    visibility: isOrder ? NotificationVisibility.public : null,

    // =====================================================================
    //  AWAAZ AB BAJTI REHTI HAI — 21 August 2026
    //
    //  Sachin: "ek baar bajta hai aur band ho jata hai. Jab tak koi dekhe ya
    //  phone uthakar silent na kare, tab tak bajta rahe — taaki koi store ya
    //  driver order miss na kare."
    //
    //  `FLAG_INSISTENT` (Android ka apna jhanda, value 4) bilkul yahi karta
    //  hai: notification ki awaaz BAAR-BAAR bajti rehti hai jab tak
    //    - user notification ko hata na de, YA
    //    - notification panel (upar se neeche wala parda) khol na le, YA
    //    - notification par tap na kare
    //
    //  DHYAN: ye wo "poori screen wala call jaisa alert" NAHI hai jo 17 Aug
    //  ko hataya gaya tha. Uske liye Play Console par teen alag declaration
    //  bharni padti thi (aur Google wo food app ko deta nahi). Ye sirf ek
    //  saada jhanda hai — koi nayi permission, koi declaration nahi chahiye.
    //
    //  Sirf ORDER wale notification par lagta hai. Chat waghairah pehle
    //  jaise hi ek baar bajenge.
    // =====================================================================
    additionalFlags: bajao ? Int32List.fromList(<int>[4]) : null,

    // Tap karte hi notification hat jaye — aur awaaz bhi ruk jaye
    autoCancel: true,
    ongoing: false,
    styleInformation: BigTextStyleInformation(body),
  );

  // iPhone (21 Dec 2026): order par apni lambi ghanti (ios/Runner/new_order.caf,
  // ~27 sec — iOS 30 sec se lambi awaaz nahi bajata) aur "Time Sensitive", taaki
  // Focus/Do Not Disturb mein bhi aaye. Chup wala sirf list mein pada rahe.
  // Android par iska koi asar nahi.
  final darwinDetails = DarwinNotificationDetails(
    presentAlert: !chup,
    presentBanner: !chup,
    presentList: true,
    presentBadge: true,
    presentSound: !chup,
    sound: bajao ? kIosOrderSound : null,
    interruptionLevel: bajao ? InterruptionLevel.timeSensitive : InterruptionLevel.active,
    threadIdentifier: isOrder ? 'naya_order' : null,
  );

  if (chup) {
    // Pehle purana (bajta hua) hatao — sirf update karne par kuch phone
    // par insistent ghanti chalti reh sakti hai.
    await plugin.cancel(id: _idFromOrder(data));
  }
  await plugin.show(
    // Har order ka apna notification, taaki ek doosre ko na mitaye.
    // (pehle id hamesha 0 thi, isliye naya order purane ko mita deta tha)
    id: isOrder ? _idFromOrder(data) : 0,
    title: title,
    body: body,
    notificationDetails: NotificationDetails(android: androidDetails, iOS: darwinDetails),
    payload: jsonEncode(data),
  );
}

/// 16 Oct 2026: app khud order bol raha ho to notification ki insistent ghanti
/// band — warna ghanti aur awaaz ek saath bajte the, kuch samajh nahi aata tha.
Future<void> orderNotificationChupKaro(String orderId) async {
  try {
    await FlutterLocalNotificationsPlugin().cancel(id: _idFromOrder({'orderId': orderId}));
  } catch (_) {}
}

/// orderId se ek pakka notification id banao (0 aur 1 chhod kar)
int _idFromOrder(Map<String, dynamic> data) {
  final id = (data['orderId'] ?? '').toString();
  if (id.isEmpty) return DateTime.now().millisecondsSinceEpoch % 100000 + 2;
  return (id.hashCode & 0x7FFFFFFF) % 100000 + 2;
}

// ===========================================================================
//  BACKGROUND HANDLER
//
//  Ye function tab chalta hai jab app background mein ho ya poori tarah band
//  ho. Pehle ye bilkul chalta hi nahi tha — iska register karne wala code
//  comment kiya hua tha aur @pragma bhi nahi laga tha. Isliye app band hone
//  par dukaan ko kuch pata hi nahi chalta tha.
//
//  Ye hissa alert hatane ke baad bhi ZAROORI hai — isi se app band hone par
//  notification banta hai.
//
//  @pragma('vm:entry-point') zaroori hai, warna release build mein Dart isko
//  bekaar samajh kar hata deta hai.
// ===========================================================================
@pragma('vm:entry-point')
Future<void> firebaseMessageBackgroundHandle(RemoteMessage message) async {
  // Background mein app naya chalu hota hai, isliye Firebase dobara jodna padta hai
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  log("BackGround Message :: ${message.messageId} :: ${message.data}");
  // iPhone: push mein `notification` (aps.alert) ho to iOS khud banner + ghanti
  // (aps.sound = new_order.caf) dikha chuka hai. Yahan dobara banaya to do
  // notification aur do ghanti. Data-only (content-available) ho tabhi banao.
  if (Platform.isIOS && message.notification != null) return;
  // 16 Oct 2026: naya order (schedule wala nahi) — pehle chup notification,
  // phir app khud order bolti hai, TAB ghanti wala notification. Ghanti aur
  // awaaz ek saath nahi.
  final d = Map<String, dynamic>.from(message.data);
  final t = (d['type'] ?? '').toString();
  if (t == 'order_placed' || t == 'new_order_placed') {
    final title = (d['title'] ?? message.notification?.title ?? 'Pawanveg').toString();
    final body = (d['body'] ?? message.notification?.body ?? 'New order received').toString();
    // iPhone: background handler ko iOS ~30 sec hi deta hai — 8 minute wala
    // "bol kar batao" chakkar wahan nahi chalega. Seedha ghanti wala notification.
    if (Platform.isIOS) {
      await _showNotificationFromData(d, title: title, body: body);
      return;
    }
    await _showNotificationFromData(d, title: title, body: body, chup: true);
    var bajRahi = false;
    final bola = await OrderAwaaz.backgroundMein(
      d,
      // ghanti = wahi insistent notification; band = chup wala (yaad ke liye pada rahe)
      ghantiChalu: () async {
        await FlutterLocalNotificationsPlugin().cancel(id: _idFromOrder(d));
        await _showNotificationFromData(d, title: title, body: body);
        bajRahi = true;
      },
      ghantiBand: () async {
        if (!bajRahi) return;
        await _showNotificationFromData(d, title: title, body: body, chup: true);
        bajRahi = false;
      },
    );
    debugPrint('[awaaz] bg bola=$bola');
    // Na bol paye (awaaz band / app zinda) to pehle jaisi ghanti
    if (!bola && !bajRahi) {
      await FlutterLocalNotificationsPlugin().cancel(id: _idFromOrder(d));
      await _showNotificationFromData(d, title: title, body: body);
    }
    return;
  }
  await _showOrderNotification(message);
}

class NotificationService {
  FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  // ==========================================================================
  //  🔴 1 Sep 2026 — SETUP AB PERMISSION KE BAHAR HAI
  //
  //  Sachin: "kuch mobile mein bina zyada permission mange push notification
  //           baj jata hai, lekin kuch mein pehle app ke andar jao, saari
  //           permission do, phir notification sound bajta hai."
  //
  //  ASLI WAJAH — do alag Android:
  //    Android 12 aur neeche : `POST_NOTIFICATIONS` naam ki permission hai hi
  //                            nahi. Maango to turant "authorized" mil jaata
  //                            hai, isliye pehle hi push par awaaz baj jaati
  //                            hai.
  //    Android 13 (API 33)+  : OS poochta hai. Jab tak dukaandar "Allow" na
  //                            dabaye, Android har notification CHUP-CHAAP
  //                            gira deta hai — na banner, na awaaz, na error.
  //
  //  App isse aur bura bana deti thi. Pehle POORA setup permission ke ANDAR
  //  tha:
  //      if (authorized) { initialize(); _createChannels(); ... }
  //
  //  Yaani permission na mile to channel bhi nahi banta aur plugin bhi
  //  initialize nahi hota — jabki in dono ko permission ki zaroorat hi nahi
  //  hai. Nateeja: dukaandar baad mein Settings se permission de bhi de, to
  //  bhi app dobara kholna padta tha, warna kuch nahi hota tha.
  //
  //  Ab kram ULTA hai — pehle poora setup, phir permission. Jis pal
  //  permission milegi (Settings se bhi), notification usi pal se chalne
  //  lagega.
  //
  //  ⚠️ Server Android par DATA-ONLY message bhejta hai (taaki apni
  //  `new_order.mp3` baj sake), yaani notification APP KHUD banata hai.
  //  Isliye plugin ka initialize aur channel dono ka hona zaroori hai —
  //  Android inhe apne aap nahi banata.
  // ==========================================================================
  Future<void> initInfo() async {
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: false, // hum khud apne channel se dikhate hain, warna do baar dikhega
      badge: true,
      sound: false,
    );

    // ---- 1. Setup (permission se AZAAD) ----
    // drawable hi chahiye, mipmap nahi (kNotifIcon ke upar wajah likhi hai)
    const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings(kNotifIcon);
    var iosInitializationSettings = const DarwinInitializationSettings();
    final InitializationSettings initializationSettings = InitializationSettings(android: initializationSettingsAndroid, iOS: iosInitializationSettings);
    await flutterLocalNotificationsPlugin.initialize(
        settings: initializationSettings,
        onDidReceiveNotificationResponse: (response) async {
          if (response.payload != null) {
            await _routeFromPayload(Map<String, dynamic>.from(jsonDecode(response.payload!)));
          }
        });

    // App poori tarah band tha aur notification se khula — us haalat ka
    // payload alag jagah milta hai.
    final launch = await flutterLocalNotificationsPlugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      final p = launch?.notificationResponse?.payload;
      if (p != null) {
        // await mat karo — warna baaki setup ruk jayega
        _routeFromPayload(Map<String, dynamic>.from(jsonDecode(p)));
      }
    }

    // Channel SACH MEIN banao. Pehle sirf object banta tha par
    // createNotificationChannel() kabhi call hi nahi hota tha, isliye
    // Android khud default (chup) channel bana deta tha.
    await _createChannels();

    // Alert ke batan dabne par kya ho — order_alert_screen.dart bulata hai
    onOrderAlertClosed = _orderAlertBandHua;

    setupInteractedMessage();

    // ---- 2. Ab permission maango ----
    // Har app-open par maanga jaata hai jab tak mil na jaye. Android khud
    // hi do "Don't allow" ke baad dialog dikhana band kar deta hai — us
    // haalat mein `notificationBand` sach ho jaata hai aur home screen par
    // laal patti dikhne lagti hai.
    await FirebaseMessaging.instance.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
    await haalDekho();
  }

  // ==========================================================================
  //  NOTIFICATION KI PERMISSION — haal aur sudhaar
  // --------------------------------------------------------------------------
  //  `notificationBand` sach hone par home screen par laal patti dikhti hai.
  //  Bina iske dukaandar ko kabhi pata hi nahi chalta ki uske phone par
  //  notification band pade hain — aur order chup-chaap chhootte rehte hain.
  //  Yahi 21 Aug 2026 wali "dukaan ka notification nahi baj raha" shikayat ka
  //  doosra aadha hissa hai.
  // ==========================================================================
  static final RxBool notificationBand = false.obs;

  /// Abhi permission hai ya nahi — patti isi se chalti hai.
  static Future<void> haalDekho() async {
    try {
      final status = await Permission.notification.status;
      notificationBand.value = !status.isGranted;
    } catch (e) {
      // Kisi wajah se poocha na ja sake to patti mat dikhao — jhooti
      // chetavni se bekaar ka darr failta hai.
      notificationBand.value = false;
      log('[fcm] permission ka haal nahi mila: $e');
    }
  }

  /// Patti par tap karne par: pehle seedha maango; na mile to phone ki
  /// settings khol do.
  ///
  /// ⚠️ `Permission.notification.status` par BHAROSA MAT KARNA — Android par
  /// wo "hamesha ke liye mana" (permanentlyDenied) kabhi lautata hi nahi, bas
  /// `denied` deta hai. Android mein aisa poochhne ka koi tareeka hai hi nahi.
  /// (1 Sep 2026 ko phone par yahi pakda gaya: dukaandar ne patti dabayi, na
  /// dialog aaya na settings khuli — kyunki `status.isPermanentlyDenied`
  /// hamesha false tha aur dono raaste chhoot gaye.)
  ///
  /// Isliye ab hisaab seedha hai: maango, aur phir bhi na mile to settings
  /// khol do. Dukaandar ne khud "chalu karne ke liye yahan dabayein" dabaya
  /// hai — use kahin to pahunchna hi chahiye, chup-chaap kuch na hona sabse
  /// bura hai.
  static Future<void> maangoYaSettingKholo() async {
    try {
      if ((await Permission.notification.status).isGranted) {
        notificationBand.value = false;
        return;
      }

      // Ye dialog dikhata hai; Android ne dialog band kar rakha ho to
      // chup-chaap `denied` lauta deta hai.
      final naya = await Permission.notification.request();
      if (naya.isGranted) {
        notificationBand.value = false;
        return;
      }

      // Yahan tak aaye matlab ya to dialog aaya hi nahi, ya dukaandar ne mana
      // kar diya. Dono haalat mein settings hi ek raasta hai.
      //
      // ⚠️ `openAppSettings()` (permission_handler) "App info" wala parda
      // kholta hai. Stock Android par wahan "Notifications" ki line hoti hai,
      // par XIAOMI/HyperOS par HOTI HI NAHI — 1 Sep 2026 ko Momo Street ke
      // phone par khud dekha, dukaandar wahan pahunch kar bhi atak jaata.
      // Isliye pehle apna channel, jo SEEDHA us parde par le jaata hai jahan
      // sabse upar "Show notifications" ka toggle hota hai.
      bool khula = false;
      try {
        khula = (await _settingChannel.invokeMethod<bool>('kholo')) ?? false;
      } catch (e) {
        log('[fcm] notification settings nahi khul payi: $e');
      }
      if (!khula) await openAppSettings();

      notificationBand.value = true;
    } catch (e) {
      log('[fcm] permission maangne mein dikkat: $e');
    }
  }

  /// Seedha notification settings kholne wala raasta (MainActivity.kt mein).
  static const MethodChannel _settingChannel = MethodChannel('pawanveg/notification_settings');

  Future<void> _createChannels() async {
    final android = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;

    // Purana "call jaisa" channel mita do. Jin phone par app pehle se laga
    // hai wahan wo settings mein pada rah jaata (MAX awaaz ke saath) aur
    // dukaan wale ko do "Naya Order" dikhte.
    try {
      await android.deleteNotificationChannel(channelId: kOrderChannelIdPurana);
    } catch (e) {
      log("purana channel mita nahi paye (koi baat nahi): $e");
    }

    await android.createNotificationChannel(kOrderChannel);
    await android.createNotificationChannel(kGeneralChannel);
    // ⚠️ Yahan pehle `android.requestNotificationsPermission()` bhi tha. Hata
    // diya — 1 Sep 2026 ko setup permission ke bahar nikalne ke baad `_createChannels()`
    // sabse pehle chalta hai, isliye permission ka dialog CHANNEL BANANE WALE
    // function se nikal raha tha, aur uske turant baad `initInfo()` dobara
    // maang raha tha. Do maang, aur dialog galat jagah se. Ab permission sirf
    // ek jagah maangi jaati hai — `initInfo()` ke aakhir mein.
    log("Notification channel ban gaye: $kOrderChannelId");
  }

  // ==========================================================================
  //  ORDER ALERT (poori screen) — 30 Sep 2026
  // ==========================================================================

  /// Jin order ka alert is baar app chalte dikh chuka — ek order ka alert do
  /// baar na baje (full-screen se khula, phir notification par tap, waghairah).
  static final Set<String> _alertDikhChuka = <String>{};

  /// Order ki poori screen kholo.
  static Future<void> openOrderAlert(Map<String, dynamic> data) async {
    final orderId = (data['orderId'] ?? '').toString();
    if (orderId.isEmpty || _alertDikhChuka.contains(orderId)) {
      // Pehle dikh chuka — lock screen wala flag na chhoote
      try {
        await orderAlertChannel.invokeMethod('lockScreenChhodo');
      } catch (_) {}
      return;
    }
    _alertDikhChuka.add(orderId);
    orderAlertData.value = Map<String, dynamic>.from(data);
    log('[alert] poori screen -> $orderId');
  }

  /// Alert ke batan: 'view' | 'silence' | 'timeout'
  static Future<void> _orderAlertBandHua(Map<String, dynamic> data, String result) async {
    final plugin = FlutterLocalNotificationsPlugin();
    try {
      if (result == 'view') {
        // Dukaandar dekh raha hai — notification ki zaroorat nahi
        await plugin.cancel(id: _idFromOrder(data));
        if (Get.isRegistered<DashBoardController>()) {
          Get.find<DashBoardController>().selectedIndex.value = 0; // Home = order list
        }
      } else {
        // Ghanti chup, par order yaad ke liye notification mein pada rahe
        await _showNotificationFromData(
          data,
          title: (data['title'] ?? 'New order').toString(),
          body: (data['body'] ?? '').toString(),
          chup: true,
        );
        // Sirf Silence par chup; 60 second ka timeout hone par ghanti accept tak chalti hai
        if (result == 'silence') {
          await OrderAwaaz.chupKaro((data['orderId'] ?? '').toString());
          await AudioPlayerService.playSound(false);
        }
      }
    } catch (e) {
      log('[alert] band karne mein dikkat: $e');
    }
  }

  /// Full-screen ki ijaazat hai? (Android 13 aur neeche hamesha true)
  static Future<bool> canUseFullScreenIntent() async {
    try {
      return (await orderAlertChannel.invokeMethod<bool>('canUseFullScreenIntent')) ?? true;
    } catch (_) {
      return true;
    }
  }

  // --------------------------------------------------------------------------
  //  Android 14+ par ijaazat EK BAAR poochho — rok NAHI.
  //
  //  17 Aug se pehle wala "ROK" (bina ijaazat dashboard hi na khule) Sachin ko
  //  nahi chahiye. Yahan sirf ek dialog hai, "Not now" dabao to dobara kabhi
  //  nahi poochega. Ijaazat na bhi mile to order heads-up se bajta hi rahega.
  // --------------------------------------------------------------------------
  static const String _fsiPoochaKey = 'fsiPromptShown';

  static Future<void> fullScreenEkBaarPoocho() async {
    try {
      if (Preferences.getBoolean(_fsiPoochaKey)) return;
      if (await canUseFullScreenIntent()) return;
      await Preferences.setBoolean(_fsiPoochaKey, true);
      await Get.dialog(
        AlertDialog(
          title: const Text('Allow full-screen order alerts'),
          content: const Text(
            'Turn on "Full-screen notifications" for this app so new orders appear on your lock screen like an incoming call.\n\n'
            'Without it, orders will still ring as a normal notification.',
          ),
          actions: [
            TextButton(onPressed: () => Get.back(), child: const Text('Not now')),
            TextButton(
              onPressed: () async {
                Get.back();
                try {
                  await orderAlertChannel.invokeMethod('openFullScreenIntentSettings');
                } catch (_) {}
              },
              child: const Text('Allow'),
            ),
          ],
        ),
      );
    } catch (e) {
      log('[alert] full-screen wala sawaal nahi dikha: $e');
    }
  }

  // --------------------------------------------------------------------------
  //  27 Oct 2026: naya order aate hi app khud saamne (OrderUparReceiver.kt) —
  //  driver app jaisa. Uske liye "Display over other apps" chahiye. Din mein
  //  ek baar poochte hain; "Not now" par app waise hi chalta hai.
  // --------------------------------------------------------------------------
  static Future<void> overlayPoocho() async {
    if (!Platform.isAndroid) return;
    try {
      if (await orderAlertChannel.invokeMethod<bool>('overlayHai') == true) return;
    } catch (_) {
      return;
    }
    final aakhri = Preferences.getInt('overlayPoochha');
    if (DateTime.now().millisecondsSinceEpoch - aakhri < const Duration(hours: 20).inMilliseconds) return;
    await Preferences.setInt('overlayPoochha', DateTime.now().millisecondsSinceEpoch);

    final haan = await Get.dialog<bool>(
          AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('Never miss an order', style: TextStyle(fontWeight: FontWeight.w900)),
            content: const Text(
              'Allow PawanVeg Store to appear on top, so a new order pops up on your screen even when you are using another app or your phone is locked.\n\n'
              'On the next screen, find PawanVeg in the list and turn on "Allow display over other apps".',
              style: TextStyle(fontSize: 14.5, height: 1.35, color: Color(0xFF14213A)),
            ),
            actions: [
              TextButton(onPressed: () => Get.back(result: false), child: const Text('Not now')),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF123A6B)),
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
      await orderAlertChannel.invokeMethod('overlayMaango');
    } catch (_) {}
  }

  /// Notification ka payload padh kar sahi jagah bhejo
  static Future<void> _routeFromPayload(Map<String, dynamic> data) async {
    if (_isOrderNotification(data)) {
      // Full-screen se khula ho ya tap se — pehli baar ho to poori screen
      await openOrderAlert(data);
      return;
    }
    final type = (data['type'] ?? '').toString();
    await NotificationService().handleMessageClick(type: type, isBgApp: false);
  }

  Future<void> handleMessageClick({required String type, required bool isBgApp}) async {
    final String uid = FireStoreUtils.getCurrentUid();
    if (type == 'admin_chat' && uid.isNotEmpty) {
      await Preferences.setBoolean(Preferences.isClickOnNotification, true);
      if (isBgApp == false) {
        Get.offAll(HelpSupportScreen(isNavigateViaNotification: true));
      } else if (type == 'orderChat') {
        DashBoardController dashBoardScreen = Get.put(DashBoardController());
        dashBoardScreen.selectedIndex.value = 0;
        Get.offAll(DashBoardScreen());
        Get.offAll(RestaurantInboxScreen());
      }
    }
  }

  Future<void> setupInteractedMessage() async {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      log("::::::::::::onMessage:::::::::::::::::  ${message.data}");
      // Notification hamesha — ghanti wahi bajata hai.
      // 16 Oct 2026: app saamne ho aur "bol kar batao" chalu ho to notification
      // CHUP — ghanti/awaaz OrderAwaaz baari-baari bajata hai.
      final d = Map<String, dynamic>.from(message.data);
      if (_isOrderNotification(d) && WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await _showNotificationFromData(d,
            title: (d['title'] ?? message.notification?.title ?? 'Pawanveg').toString(),
            body: (d['body'] ?? message.notification?.body ?? 'New order received').toString(),
            chup: true);
      } else {
        await _showOrderNotification(message);
      }
      // App saamne khula ho to poori screen seedha, notification ka intezaar nahi
      if (_isOrderNotification(message.data) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await openOrderAlert(Map<String, dynamic>.from(message.data));
      }
    });
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage? message) async {
      if (message != null) {
        await _routeFromPayload(Map<String, dynamic>.from(message.data));
      }
    });
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      log("::::::::::::getInitialMessage:::::::::::::::::");
      if (message != null) {
        // iPhone: app band tha aur iOS ke order notification par tap se khula —
        // Android ki tarah seedha order alert dikhao.
        if (Platform.isIOS && _isOrderNotification(Map<String, dynamic>.from(message.data))) {
          openOrderAlert(Map<String, dynamic>.from(message.data));
          return;
        }
        final String type = message.data['type'] ?? '';
        handleMessageClick(type: type, isBgApp: true);
      }
    });
    log("::::::::::::Permission authorized:::::::::::::::::");
    await FirebaseMessaging.instance.subscribeToTopic("restaurant");
  }

  static Future<String?> getToken() async {
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      return "";
    }
  }

  /// Purana naam bacha kar rakha hai taaki baaki code na toote.
  void display(RemoteMessage message) async {
    await _showOrderNotification(message);
  }
}
