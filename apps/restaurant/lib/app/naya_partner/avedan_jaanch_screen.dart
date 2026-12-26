import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:restaurant/app/naya_partner/naya_partner.dart';
import 'package:restaurant/app/naya_partner/registration_screen.dart';
import 'package:restaurant/app/naya_partner/welcome_screen.dart';
import 'package:restaurant/app/splash_screen.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/guide/guide_core.dart';
import 'package:restaurant/guide/guides.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/utils/fire_store_utils.dart';

// ============================================================================
//  "Jaanch chal rahi hai" — Submit ke baad (8 Oct 2026, naya_partner.dart)
// ----------------------------------------------------------------------------
//  Pehle manzoori na ho to app toast dikha kar Login par fek deta tha aur
//  dukaanwala samajh nahi paata tha kya hua. Ab ye panna, helpline ka button,
//  aur team `active: true` karte hi app apne aap Splash se Dashboard.
// ============================================================================

class AvedanJaanchScreen extends StatefulWidget {
  const AvedanJaanchScreen({super.key});

  @override
  State<AvedanJaanchScreen> createState() => _AvedanJaanchScreenState();
}

class _AvedanJaanchScreenState extends State<AvedanJaanchScreen> {
  StreamSubscription? _sun;

  @override
  void initState() {
    super.initState();
    final uid = FireStoreUtils.getCurrentUid();
    _sun = FirebaseFirestore.instance.collection('users').doc(uid).snapshots().listen((d) {
      if (d.data()?['active'] == true) {
        _sun?.cancel();
        Get.offAll(() => const SplashScreen());
      }
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _sun?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [GuideHelpButton(guide: Guides.avedanJaanch, color: AppThemeData.primary300)],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const CircleAvatar(
                radius: 44,
                backgroundColor: Color(0xFFE8F7F0),
                child: Icon(Icons.hourglass_top_rounded, size: 44, color: AppThemeData.success400),
              ),
              const SizedBox(height: 20),
              const Text('Application submitted!',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Color(0xFF14213A))),
              const SizedBox(height: 10),
              const Text(
                'Our team is checking your store details. We will call you within 24 hours. '
                'Your store will start automatically once approved.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, height: 1.4, color: Color(0xFF5A6578)),
              ),
              const Spacer(),
              GuideTarget(
                id: 'jaanch.call',
                child: SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppThemeData.success400,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => Constant.makePhoneCall(NayaPartner.helpline),
                    icon: const Icon(Icons.call_rounded),
                    label: const Text('Call PawanVeg  +91 89891 61188', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              GuideTarget(
                id: 'jaanch.edit',
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => Get.to(() => const RegistrationScreen()),
                  child: const Text('View / edit my application'),
                ),
              ),
              TextButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  Constant.userModel = null;
                  Get.offAll(() => const WelcomeScreen());
                },
                child: const Text('Log out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
