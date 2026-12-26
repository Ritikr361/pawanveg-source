import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:restaurant/app/naya_partner/avedan_jaanch_screen.dart';
import 'package:restaurant/app/naya_partner/registration_screen.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/models/user_model.dart';
import 'package:restaurant/themes/app_them_data.dart';

// ============================================================================
//  NAYA PARTNER — ad se aaya dukaanwala khud register kare (8 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: ads se seedha app download hoga aur naye account banenge — usmein
//  confusion nahi hona chahiye. Team jaanch karke dukaan chalu karegi.
//
//  Raasta:
//    Welcome (welcome_screen.dart) -> "Register my store" -> mobile OTP ya
//    email signup (purani screens) -> RegistrationScreen (checklist: dukaan,
//    samay, kagaz, bank) -> Submit -> AvedanJaanchScreen ("jaanch chal rahi
//    hai", team ka call) -> team `active: true` kare -> app apne aap Dashboard.
//
//  Pehchaan users/{uid} par:
//    applicationStatus: 'pending'        — signup par (signup_controller)
//    applicationSubmittedAt: timestamp   — Submit dabane par
//  Manzoori = `active: true` (admin panel se). `active` khud badalna Firestore
//  rules mein band hai — warna koi bhi khud ko chalu kar leta.
//
//  Jab tak manzoori nahi, server (functions/products/nayaPartner.js) dukaan
//  ka zoneId chhupa kar rakhta hai — grahak ko dukaan dikhti hi nahi.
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

  /// Dukaan zone ke bahar hai — avedan ke dauraan bhi aage badhne do (team
  /// dekh legi). Avedan nahi hai to purana niyam: rok.
  static Future<bool> baharZoneChalega() async {
    if (!avedanChalu(Constant.userModel)) return false;
    final haan = await Get.dialog<bool>(AlertDialog(
      title: const Text('Outside our delivery area'),
      content: const Text("PawanVeg doesn't deliver in this area yet. You can still apply — our team will contact you when we start here."),
      actions: [
        TextButton(onPressed: () => Get.back(result: false), child: const Text('Change location')),
        TextButton(
          onPressed: () => Get.back(result: true),
          child: Text('Apply anyway', style: TextStyle(color: AppThemeData.secondary300)),
        ),
      ],
    ));
    return haan == true;
  }
}
