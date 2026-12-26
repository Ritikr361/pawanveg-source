// ignore_for_file: non_constant_identifier_names

import 'dart:convert';
import 'package:customer/constant/constant.dart';
import 'package:customer/models/notification_model.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;

class SendNotification {

  // =========================================================================
  //  BAND KAR DIYA GAYA â€” jaan-boojh kar
  //
  //  Pehle yahan app Firebase ki SERVICE ACCOUNT CHAABI ek public URL se
  //  download karta tha (Constant.jsonNotificationFileURL) aur usse FCM
  //  bhejta tha. Us chaabi ke paas poore project ka admin access hota hai â€”
  //  matlab jo bhi ye app install karta, uske phone mein aapke poore database
  //  ko padhne aur mitane ki chaabi pahunch jaati thi.
  //
  //  Ab order ke saare notification SERVER se jaate hain â€” Cloud Function
  //  "orderNotifications" (firebase/functions/products/orderNotifications.js).
  //  Wahan Firebase khud apne project ka access deta hai, koi chaabi kahin
  //  bhejni nahi padti.
  //
  //  Isliye ye function ab kuch nahi karta. Ise wapas chalu MAT karna.
  //  (Chat aur dine-in ke notification abhi baaki hain â€” unke liye bhi
  //   Cloud Function banana hai, app se dobara nahi.)
  // =========================================================================
  static Future<String> getAccessToken() async {
    throw Exception(
        "Notification ab server (Cloud Function) se jaate hain. "
        "App se FCM bhejna band kiya gaya hai kyunki uske liye Firebase ki "
        "master chaabi phone tak bhejni padti thi.");
  }

  static Future<bool> sendFcmMessage(String type, String token, Map<String, dynamic>? payload) async {
    print(type);
    try {
      final String accessToken = await getAccessToken();
      debugPrint("accessToken=======>");
      debugPrint(accessToken);
      NotificationModel? notificationModel = await FireStoreUtils.getNotificationContent(type);

      final response = await http.post(
        Uri.parse('https://fcm.googleapis.com/v1/projects/${Constant.senderId}/messages:send'),
        headers: <String, String>{
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(
          <String, dynamic>{
            'message': {
              'token': token,
              'notification': {'body': notificationModel?.message ?? '', 'title': notificationModel?.subject ?? ''},
              'data': payload,
            }
          },
        ),
      );

      debugPrint("Notification=======>");
      debugPrint(response.statusCode.toString());
      debugPrint(response.body);
      return true;
    } catch (e) {
      debugPrint(e.toString());
      return false;
    }
  }

  static Future<bool> sendOneNotification({required String token, required String title, required String body, required Map<String, dynamic> payload}) async {
    try {
      final String accessToken = await getAccessToken();
      debugPrint("accessToken=======>");
      debugPrint(accessToken);

      final response = await http.post(
        Uri.parse('https://fcm.googleapis.com/v1/projects/${Constant.senderId}/messages:send'),
        headers: <String, String>{
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(
          <String, dynamic>{
            'message': {
              'token': token,
              'notification': {'body': body, 'title': title},
              'data': payload,
            }
          },
        ),
      );

      debugPrint("Notification=======>");
      debugPrint(response.statusCode.toString());
      debugPrint(response.body);
      return true;
    } catch (e) {
      debugPrint(e.toString());
      return false;
    }
  }

  static Future<bool> sendChatFcmMessage({
    required String title,
    required String message,
    required String token,
    Map<String, dynamic>? payload,
  }) async {
    try {
      final accessToken = await getAccessToken();

      final uri = Uri.parse(
        'https://fcm.googleapis.com/v1/projects/${Constant.senderId}/messages:send',
      );

      final body = {
        'message': {
          'token': token,
          'notification': {
            'title': title,
            'body': message,
          },
          if (payload != null && payload.isNotEmpty) 'data': payload.map((k, v) => MapEntry(k, v.toString())),
        }
      };

      final response = await http
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $accessToken',
            },
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 10));

      debugPrint('FCM Status Code: ${response.statusCode}');
      debugPrint('FCM Response: ${response.body}');

      return response.statusCode == 200;
    } catch (e, stack) {
      debugPrint('sendChatFcmMessage error: $e');
      debugPrintStack(stackTrace: stack);
      return false;
    }
  }
}
