import 'dart:convert';
import 'dart:developer';

import 'package:customer/app/chat_screens/driver_inbox_screen.dart';
import 'package:customer/app/chat_screens/restaurant_inbox_screen.dart';
import 'package:customer/app/dash_board_screens/dash_board_screen.dart';
import 'package:customer/app/help_support_screen/help_support_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/dash_board_controller.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/preferences.dart';
import 'package:customer/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

// ===========================================================================
//  GRAHAK KA NOTIFICATION CHANNEL
//
//  Android ka pakka niyam: channel ek baar ban jaye to uski awaaz aur
//  importance baad mein badli hi nahi ja sakti. Purana channel '0'
//  ("foodie-customer") kabhi sach mein banaya hi nahi jaata tha — code mein
//  sirf object banta tha, createNotificationChannel() kabhi call hi nahi
//  hota tha. Isliye Android khud ek default channel bana deta tha.
//  Ab naya id lagaya hai; aage awaaz badalni ho to _v2 karna padega.
//
//  Dhyan: grahak ko dukaan/driver jaisi tez, lagataar bajne wali ghanti
//  NAHI deni. Uske liye ye saada channel hi theek hai — phone ki apni
//  awaaz, ek baar. Order ka alert dukaan ke liye zaroori hai, grahak ke
//  liye pareshani ban jayega.
// ===========================================================================
const String kCustomerChannelId = 'pawanveg_customer_v1';
const String kCustomerChannelName = 'Order ki jaankari';
const String kCustomerChannelDesc = 'Aapke order se judi jaankari aur chat';

const AndroidNotificationChannel kCustomerChannel = AndroidNotificationChannel(
  kCustomerChannelId,
  kCustomerChannelName,
  description: kCustomerChannelDesc,
  importance: Importance.high,
  playSound: true,
  enableVibration: true,
);

/// orderId se ek pakka notification id banao (0 aur 1 chhod kar)
///
/// Pehle id hamesha 0 thi, isliye naya notification purane ko mita deta tha —
/// grahak ko sirf sabse aakhri wala dikhta tha.
int _idFromMessage(Map<String, dynamic> data) {
  final id = (data['orderId'] ?? '').toString();
  if (id.isEmpty) return DateTime.now().millisecondsSinceEpoch % 100000 + 2;
  return (id.hashCode & 0x7FFFFFFF) % 100000 + 2;
}

/// Notification banane wala saanjha code (foreground aur background dono).
///
/// Server ab DATA-ONLY message bhejta hai (orderNotifications.js), yaani
/// title/body `data` ke andar aate hain — `message.notification` khaali hota
/// hai. Purana code sirf `message.notification` dekhta tha, isliye naye
/// message par kuch dikhata hi nahi tha.
Future<void> showCustomerNotification(RemoteMessage message) async {
  final data = message.data;
  final title = (data['title'] ?? message.notification?.title ?? 'Pawanveg').toString();
  final body = (data['body'] ?? message.notification?.body ?? 'Aapke order mein update hai.').toString();

  final androidDetails = AndroidNotificationDetails(
    kCustomerChannelId,
    kCustomerChannelName,
    channelDescription: kCustomerChannelDesc,
    importance: Importance.high,
    priority: Priority.high,
    playSound: true,
    enableVibration: true,
    styleInformation: BigTextStyleInformation(body),
  );

  const darwinDetails = DarwinNotificationDetails(
    presentAlert: true,
    presentBadge: true,
    presentSound: true,
  );

  await FlutterLocalNotificationsPlugin().show(
    id: _idFromMessage(data),
    title: title,
    body: body,
    notificationDetails: NotificationDetails(android: androidDetails, iOS: darwinDetails),
    payload: jsonEncode(data),
  );
}

// ===========================================================================
//  BACKGROUND HANDLER
//
//  Ye tab chalta hai jab app background mein ho ya poori tarah band ho.
//  Pehle ye sirf ek line log karta tha aur uska register karne wala code
//  COMMENT kiya hua tha. Us par kisi ka dhyan isliye nahi gaya kyunki server
//  tab `notification` bhejta tha aur Android khud notification bana deta tha.
//
//  Ab server data-only bhejta hai (taaki dukaan ka tez alert chal sake), aur
//  data-only par Android khud kuch nahi banata. Matlab is handler ke bina
//  grahak ko app band hone par KOI notification jaata hi nahi tha.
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
  await showCustomerNotification(message);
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
      const AndroidInitializationSettings initializationSettingsAndroid = AndroidInitializationSettings('@mipmap/ic_launcher');
      var iosInitializationSettings = const DarwinInitializationSettings();
      final InitializationSettings initializationSettings = InitializationSettings(android: initializationSettingsAndroid, iOS: iosInitializationSettings);
      await flutterLocalNotificationsPlugin.initialize(
          settings: initializationSettings,
          onDidReceiveNotificationResponse: (response) {
            if (response.payload != null) {
              final data = jsonDecode(response.payload!);
              final String type = data['type'] ?? '';
              final String role = data['chatType'] ?? '';
              handleMessageClick(type: type, role: role, isBgApp: false);
            }
          });

      // Channel SACH MEIN banao. Pehle sirf object banta tha par
      // createNotificationChannel() kabhi call hi nahi hota tha.
      await _createChannel();

      setupInteractedMessage();
    }
  }

  Future<void> _createChannel() async {
    final android = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    await android.createNotificationChannel(kCustomerChannel);
    // Android 13+ par notification ki alag permission maangni padti hai
    await android.requestNotificationsPermission();
    log("Notification channel ban gaya: $kCustomerChannelId");
  }

  Future<void> setupInteractedMessage() async {
    // Dhyan: onBackgroundMessage yahan register NAHI hota — use runApp() se
    // pehle main.dart mein register karna padta hai, warna app band hone par
    // chalta hi nahi. Pehle wo yahin comment kiya hua pada tha.

    FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
      log("::::::::::::onMessage::::::::::::::::: ${message.data}");
      // Server ab data-only bhejta hai, isliye `message.notification` khaali
      // hota hai. Purana code sirf usi ko dekhta tha aur kuch dikhata hi nahi tha.
      await showCustomerNotification(message);
    });
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage? message) {
      log("::::::::::::onMessageOpenedApp:::::::::::::::::");
      if (message != null) {
        final String type = message.data['type'] ?? '';
        final String role = message.data['chatType'] ?? '';
        handleMessageClick(type: type, role: role, isBgApp: true);
      }
    });
    FirebaseMessaging.instance.getInitialMessage().then((message) {
      log("::::::::::::getInitialMessage:::::::::::::::::");
      if (message != null) {
        final String type = message.data['type'] ?? '';
        final String role = message.data['chatType'] ?? '';
        handleMessageClick(type: type, role: role, isBgApp: true);
      }
    });
    log("::::::::::::Permission authorized:::::::::::::::::");
    await FirebaseMessaging.instance.subscribeToTopic("customer");
  }

  static Future<String?> getToken() async {
    try {
      return await FirebaseMessaging.instance.getToken();
    } catch (e) {
      return "";
    }
  }

  Future<void> handleMessageClick({required String type, required String role, required bool isBgApp}) async {
    final String uid = FireStoreUtils.getCurrentUid();
    if (type == 'admin_chat' && uid.isNotEmpty) {
      await Preferences.setBoolean(Preferences.isClickOnNotification, true);
      if (isBgApp == false) {
        Get.offAll(HelpSupportScreen(isNavigateViaNotification: true));
      }
    } else if (type == 'orderChat') {
      DashBoardController dashBoardScreen = Get.put(DashBoardController());
      dashBoardScreen.selectedIndex.value = 4;
      Get.offAll(DashBoardScreen());
      if (role == Constant.userRoleVendor) {
        Get.to(RestaurantInboxScreen());
      } else {
        Get.to(DriverInboxScreen());
      }
    }
  }

  /// Purana naam — kahin aur se bulaya jaata ho to tootna nahi chahiye.
  ///
  /// Ab asli kaam showCustomerNotification() karta hai (foreground aur
  /// background dono ke liye ek hi jagah), taaki dono mein alag-alag
  /// bartaav na ho jaye.
  void display(RemoteMessage message) async {
    await showCustomerNotification(message);
  }
}
