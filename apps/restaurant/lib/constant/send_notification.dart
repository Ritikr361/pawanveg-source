// ignore_for_file: non_constant_identifier_names

import 'dart:convert';

import 'package:restaurant/constant/constant.dart';
import 'package:flutter/cupertino.dart';
import 'package:http/http.dart' as http;
import 'package:restaurant/models/notification_model.dart';
import 'package:restaurant/utils/fire_store_utils.dart';

class SendNotification {

  // =========================================================================
  //  BAND KAR DIYA GAYA - jaan-boojh kar
  //
  //  Pehle yahan app Firebase ki SERVICE ACCOUNT CHAABI ek public URL se
  //  download karta tha (Constant.jsonNotificationFileURL) aur usse FCM
  //  bhejta tha. Us chaabi ke paas poore project ka admin access hota hai -
  //  matlab jo bhi ye app install karta, uske phone mein aapke poore database
  //  ko padhne aur mitane ki chaabi pahunch jaati thi.
  //
  //  Ab order ke saare notification SERVER se jaate hain - Cloud Function
  //  "orderNotifications" (firebase/functions/products/orderNotifications.js).
  //  Wahan Firebase khud apne project ka access deta hai, koi chaabi kahin
  //  bhejni nahi padti.
  //
  //  Isliye ye function ab kuch nahi karta. Ise wapas chalu MAT karna.
  //  (Chat aur dine-in ke notification abhi baaki hain - unke liye bhi
  //   Cloud Function banana hai, app se dobara nahi.)
  // =========================================================================
  static Future<String> getAccessToken() async {
    throw Exception(
        "Notification ab server (Cloud Function) se jaate hain. "
        "App se FCM bhejna band kiya gaya hai kyunki uske liye Firebase ki "
        "master chaabi phone tak bhejni padti thi.");
  }

  static Future<bool> sendFcmMessage(
      String type, String token, Map<String, dynamic>? payload) async {
    print(type);
    try {
      final String accessToken = await getAccessToken();
      debugPrint("accessToken=======>");
      debugPrint(accessToken);
      NotificationModel? notificationModel =
          await FireStoreUtils.getNotificationContent(type);

      final response = await http.post(
        Uri.parse(
            'https://fcm.googleapis.com/v1/projects/${Constant.senderId}/messages:send'),
        headers: <String, String>{
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(
          <String, dynamic>{
            'message': {
              'token': token,
              'notification': {
                'body': notificationModel!.message ?? '',
                'title': notificationModel.subject ?? ''
              },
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

  static Future<bool> sendOneNotification(
      {required String token,
      required String title,
      required String body,
      required Map<String, dynamic> payload}) async {
    try {
      final String accessToken = await getAccessToken();
      debugPrint("accessToken=======>");
      debugPrint(accessToken);

      final response = await http.post(
        Uri.parse(
            'https://fcm.googleapis.com/v1/projects/${Constant.senderId}/messages:send'),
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

  static Future<bool> sendChatFcmMessage(String title, String message,
      String token, Map<String, dynamic>? payload) async {
    try {
      final String accessToken = await getAccessToken();
      final response = await http.post(
        Uri.parse(
            'https://fcm.googleapis.com/v1/projects/${Constant.senderId}/messages:send'),
        headers: <String, String>{
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: jsonEncode(
          <String, dynamic>{
            'message': {
              'token': token,
              'notification': {'body': message, 'title': title},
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
      print(e);
      return false;
    }
  }
}
