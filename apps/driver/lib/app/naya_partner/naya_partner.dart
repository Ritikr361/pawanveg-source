import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:driver/app/naya_partner/avedan_jaanch_screen.dart';
import 'package:driver/app/naya_partner/registration_screen.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/models/user_model.dart';

// ============================================================================
//  NAYA RIDER — ad se aaya driver khud register kare (8 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: ads se seedha app download hoga aur naye account banenge — usmein
//  confusion nahi hona chahiye. Team jaanch (DL, RC, call) karke chalu karegi.
//
//  Raasta:
//    Welcome (welcome_screen.dart) -> "Become a rider" -> mobile OTP ya
//    email signup (purani screens; zone list mein "Other city" bhi) ->
//    RegistrationScreen (checklist: gaadi, kagaz, bank) -> Submit ->
//    AvedanJaanchScreen -> team `active: true` kare -> app apne aap Dashboard.
//
//  Pehchaan users/{uid} par:
//    applicationStatus: 'pending'        — signup par (signup_controller)
//    applicationSubmittedAt: timestamp   — Submit dabane par
//  Manzoori = `active: true` (admin panel se). `active` khud badalna Firestore
//  rules mein band hai — warna koi bhi khud ko chalu kar leta.
//
//  Pending driver Dashboard tak pahunchta hi nahi, isliye online hokar order
//  nahi le sakta. Dukaan app mein yahi file hai — dono saath badalna.
// ============================================================================

class NayaPartner {
  static const String helpline = '+918989161188';

  /// Ye aadmi abhi register ho raha hai / manzoori ka intezaar kar raha hai?
  static bool avedanChalu(UserModel? u) => u != null && u.active != true && u.applicationStatus == 'pending';

  /// Login/splash par: avedan wala user ho to sahi panna kholo. true = khol diya.
  static bool kholo(UserModel? u) {
    if (!avedanChalu(u)) return false;
    Constant.userModel = u;
    if (u!.applicationSubmittedAt != null) {
      Get.offAll(const AvedanJaanchScreen());
    } else {
      Get.offAll(const RegistrationScreen());
    }
    return true;
  }

  /// Signup ke turant baad — user record par avedan ka nishaan.
  static Future<void> shuru(String uid) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({'applicationStatus': 'pending'});
    } catch (e) {
      debugPrint('[nayaPartner] pending nahi likha: $e');
    }
  }
}
