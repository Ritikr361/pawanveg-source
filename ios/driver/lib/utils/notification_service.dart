import 'dart:typed_data';
import 'dart:convert';
import 'dart:developer';
import 'dart:io' show Platform;
import 'package:driver/app/chat_screens/chat_screen.dart';
import 'package:driver/app/dash_board_screen/dash_board_screen.dart';
import 'package:driver/app/order_alert_screen/order_alert_screen.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/firebase_options.dart';
import 'package:driver/models/user_model.dart';
import 'package:driver/services/audio_player_service.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:driver/utils/preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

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
//  bajti thi jab tak driver chhoo na le, aur phone unlock hone par bhi app
//  khud saamne aa jaata tha. Uske liye teen aisi ijaazatein chahiye thi
//  jinke liye Play Store par alag-alag declaration bharni padti hai aur
//  Google unhe sirf calling/alarm app ko aasani se deta hai — food delivery
//  app ko nahi. Faisla hua ki itni mehnat aur jhanjhat iske laayak nahi.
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
//  hain (warna driver ko settings mein do "Naya Order" dikhte).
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
  return t == 'new_order_driver' || t == 'order_placed' || t == 'schedule_order';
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

  // =====================================================================
  //  iPhone (21 Dec 2026)
  //  Order ki ghanti = ios/Runner/new_order.caf (Android wali new_order.mp3
  //  ko ~27 sec loop karke bana — iOS notification ki awaaz 30 sec tak hi
  //  bajti hai, FLAG_INSISTENT jaisa kuch nahi). timeSensitive = Focus /
  //  Do Not Disturb mein bhi aaye (entitlement Runner.entitlements mein).
  //  Android par ye hissa padha hi nahi jaata.
  // =====================================================================
  final darwinDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBanner: true,
    presentList: true,
    presentBadge: true,
    presentSound: !chup,
    sound: bajao ? 'new_order.caf' : null,
    interruptionLevel: bajao
        ? InterruptionLevel.timeSensitive
        : (chup ? InterruptionLevel.passive : InterruptionLevel.active),
  );

  if (chup) {
    // Pehle purana (bajta hua) hatao — sirf update karne par kuch phone
    // par insistent ghanti chalti reh sakti hai.
    await plugin.cancel(id: _idFromOrder(data));
  }
  await plugin.show(
    // Har order ka apna notification, taaki ek doosre ko na mitaye.
    id: isOrder ? _idFromOrder(data) : 0,
    title: title,
    body: body,
    notificationDetails: NotificationDetails(android: androidDetails, iOS: darwinDetails),
    payload: jsonEncode(data),
  );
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
//  par driver ko kuch pata hi nahi chalta tha.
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
    await Firebase.initializeApp(options: DefaultFirebaseOptions.forInit);
  }
  log("BackGround Message :: ${message.messageId} :: ${message.data}");
  // iPhone: server `apns` mein alert bhejta hai to iOS khud notification
  // (new_order.caf ke saath) dikha chuka hota hai. Yahan dobara banaya to
  // do notification + do ghanti. Sirf data-only (content-available) aaye
  // tab hi yahan se banao. Android par kuch nahi badla.
  if (Platform.isIOS && message.notification != null) return;
  await _showOrderNotification(message);
}

class NotificationService {
  FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

  Future<void> initInfo() async {
    await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
      alert: false, // hum khud apne channel se dikhate hain, warna do baar dikhega
      badge: true,
      sound: false,
    );
    var request = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );

    if (request.authorizationStatus == AuthorizationStatus.authorized || request.authorizationStatus == AuthorizationStatus.provisional) {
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
    }
  }

  Future<void> _createChannels() async {
    final android = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;

    // Purana "call jaisa" channel mita do. Jin phone par app pehle se laga
    // hai wahan wo settings mein pada rah jaata (MAX awaaz ke saath) aur
    // driver ko do "Naya Order" dikhte.
    try {
      await android.deleteNotificationChannel(channelId: kOrderChannelIdPurana);
    } catch (e) {
      log("purana channel mita nahi paye (koi baat nahi): $e");
    }

    await android.createNotificationChannel(kOrderChannel);
    await android.createNotificationChannel(kGeneralChannel);
    // Android 13+ par notification ki alag permission maangni padti hai
    await android.requestNotificationsPermission();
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
    // App ki apni (URL wali) ghanti bhi baj rahi ho to band — do ghanti ek
    // saath na bajein. Alert ke dauraan AudioPlayerService khud chup rehta hai.
    await AudioPlayerService.playSound(false);
    orderAlertData.value = Map<String, dynamic>.from(data);
    log('[alert] poori screen -> $orderId');
  }

  /// Alert ke batan: 'view' | 'silence' | 'timeout'
  static Future<void> _orderAlertBandHua(Map<String, dynamic> data, String result) async {
    final plugin = FlutterLocalNotificationsPlugin();
    try {
      // 25 Oct 2026: alert se hi accept/reject (slider) — tab bhi notification hatao
      if (result == 'view' || result == 'accept' || result == 'reject') {
        // Driver dekh raha hai — notification ki zaroorat nahi
        await plugin.cancel(id: _idFromOrder(data));
        if (Get.isRegistered<DashBoardController>()) {
          Get.find<DashBoardController>().drawerIndex.value = 0; // Home = order
        }
      } else {
        // Ghanti chup, par order yaad ke liye notification mein pada rahe
        await _showNotificationFromData(
          data,
          title: (data['title'] ?? 'New order').toString(),
          body: (data['body'] ?? '').toString(),
          chup: true,
        );
        await AudioPlayerService.playSound(false);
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

  /// Notification ka payload padh kar sahi jagah bhejo
  static Future<void> _routeFromPayload(Map<String, dynamic> data) async {
    if (_isOrderNotification(data)) {
      // Full-screen se khula ho ya tap se — pehli baar ho to poori screen
      await openOrderAlert(data);
      return;
    }
    final String type = (data['type'] ?? '').toString();
    final String role = (data['chatType'] ?? '').toString();
    final String orderId = (data['orderId'] ?? '').toString();
    final String senderId = (data['senderId'] ?? '').toString();
    await NotificationService().handleMessageClick(type: type, role: role, orderId: orderId, senderId: senderId);
  }

  Future<void> handleMessageClick({required String type, String? senderId, String? orderId, required String role}) async {
    final String uid = FireStoreUtils.getCurrentUid();
    if (type == 'admin_chat' && uid.isNotEmpty) {
      DashBoardController controller = Get.put(DashBoardController());
      controller.drawerIndex.value = 7;
      Get.offAll(DashBoardScreen());
    } else if (type == 'orderChat') {
      ShowToastDialog.showLoader("Please wait");
      log("Customer Notification :: $senderId :: ${FireStoreUtils.getCurrentUid()}");
      UserModel? customer = await FireStoreUtils.getUserProfile(senderId.toString());
      UserModel? driver = await FireStoreUtils.getUserProfile(FireStoreUtils.getCurrentUid());
      ShowToastDialog.closeLoader();
      DashBoardController dashBoardScreen = Get.put(DashBoardController());
      dashBoardScreen.drawerIndex.value = 5;
      Get.offAll(DashBoardScreen());
      Get.to(const ChatScreen(), arguments: {
        "senderName": driver!.fullName(),
        "senderId": driver.id,
        "senderProfileUrl": driver.profilePictureURL ?? "",
        "receivedName": customer!.fullName(),
        "receivedId": customer.id,
        "receivedProfileUrl": customer.profilePictureURL ?? "",
        "orderId": orderId,
        "token": customer.fcmToken,
        "chatType": Constant.userRoleDriver,
      });
    }
  }

  Future<void> setupInteractedMessage() async {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      log("::::::::::::onMessage:::::::::::::::::  ${message.data}");
      // Sirf tab chup notification jab poori screen sach mein khulegi. orderId
      // khaali ho ya is order ka alert pehle dikh chuka ho (dobara offer) to
      // openOrderAlert kuch nahi kholta — tab neeche wala bajne wala raasta.
      final String iosOrderId = (message.data['orderId'] ?? '').toString();
      final bool iosSaamneOrder = Platform.isIOS &&
          _isOrderNotification(message.data) &&
          iosOrderId.isNotEmpty &&
          !_alertDikhChuka.contains(iosOrderId) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
      if (iosSaamneOrder) {
        // iPhone + app saamne: poori screen khud loop mein ghanti bajati hai
        // (order_alert_screen.dart), isliye notification BINA awaaz — warna
        // .caf aur loop dono ek saath bajte. Yaad ke liye list mein rahe.
        final d = Map<String, dynamic>.from(message.data);
        await _showNotificationFromData(
          d,
          title: (d['title'] ?? message.notification?.title ?? 'Pawanveg').toString(),
          body: (d['body'] ?? message.notification?.body ?? 'New order received').toString(),
          chup: true,
        );
        await openOrderAlert(d);
        return;
      }
      // Notification hamesha — ghanti wahi bajata hai
      await _showOrderNotification(message);
      // App saamne khula ho to poori screen seedha, notification ka intezaar nahi
      if (_isOrderNotification(message.data) &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        await openOrderAlert(Map<String, dynamic>.from(message.data));
      }
    });
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage? message) async {
      log("::::::::::::onMessageOpenedApp:::::::::::::::::");
      if (message != null) {
        await _routeFromPayload(Map<String, dynamic>.from(message.data));
      }
    });
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      log("::::::::::::getInitialMessage:::::::::::::::::");
      if (message != null) {
        _routeFromPayload(Map<String, dynamic>.from(message.data));
      }
    });
    log("::::::::::::Permission authorized:::::::::::::::::");
    await FirebaseMessaging.instance.subscribeToTopic("driver");
  }

  static Future<String?> getToken() async {
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      return "";
    }
  }
}
