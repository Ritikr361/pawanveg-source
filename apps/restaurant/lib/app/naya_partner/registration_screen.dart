import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:restaurant/app/add_restaurant_screen/add_restaurant_screen.dart';
import 'package:restaurant/app/naya_partner/avedan_jaanch_screen.dart';
import 'package:restaurant/app/naya_partner/naya_partner.dart';
import 'package:restaurant/app/naya_partner/welcome_screen.dart';
import 'package:restaurant/app/splash_screen.dart';
import 'package:restaurant/app/verification_screen/verification_screen.dart';
import 'package:restaurant/app/withdraw_method_setup_screens/withdraw_method_setup_screen.dart';
import 'package:restaurant/app/working_hours_screen/working_hours_screen.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/guide/guide_core.dart';
import 'package:restaurant/guide/guides.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/utils/fire_store_utils.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ============================================================================
//  "Registration poora kijiye" — checklist (8 Oct 2026, naya_partner.dart dekho)
// ----------------------------------------------------------------------------
//  Har kadam purani screen kholta hai (AddRestaurant, WorkingHours,
//  Verification, bank) — wapas aane par tick lagta hai. Dukaan ki jaankari
//  zaroori, baaki "baad mein" bhi ho sakte hain. Submit ke baad jaanch.
// ============================================================================

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final Set<String> _dekha = {};
  bool _load = true;

  String get _uid => FireStoreUtils.getCurrentUid();
  bool get _dukaanBani => (Constant.userModel?.vendorID ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _taazaKaro();
  }

  Future<void> _taazaKaro() async {
    try {
      final u = await FireStoreUtils.getUserProfile(_uid);
      if (u != null) Constant.userModel = u;
      final p = await SharedPreferences.getInstance();
      for (final k in ['hours', 'docs', 'bank']) {
        if (p.getBool('np_${_uid}_$k') == true) _dekha.add(k);
      }
    } catch (_) {}
    if (mounted) setState(() => _load = false);
  }

  Future<void> _kholo(String kadam, Widget screen) async {
    if (kadam != 'shop' && !_dukaanBani) {
      ShowToastDialog.showToast('Please add your store details first');
      return;
    }
    await Get.to(() => screen);
    if (kadam != 'shop') {
      try {
        final p = await SharedPreferences.getInstance();
        await p.setBool('np_${_uid}_$kadam', true);
      } catch (_) {}
      _dekha.add(kadam);
    }
    await _taazaKaro();
  }

  Future<void> _submit() async {
    if (!_dukaanBani) {
      ShowToastDialog.showToast('Please add your store details first');
      return;
    }
    ShowToastDialog.showLoader('Please wait');
    try {
      await FirebaseFirestore.instance.collection('users').doc(_uid).update({'applicationSubmittedAt': FieldValue.serverTimestamp()});
      final u = await FireStoreUtils.getUserProfile(_uid);
      if (u != null) Constant.userModel = u;
      ShowToastDialog.closeLoader();
      // Auto-approve chalu ho to seedha app, warna jaanch wala panna
      if (Constant.userModel?.active == true) {
        Get.offAll(() => const SplashScreen());
      } else {
        Get.offAll(() => const AvedanJaanchScreen());
      }
    } catch (e) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast('Not submitted - check internet and try again');
    }
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    Constant.userModel = null;
    Get.offAll(() => const WelcomeScreen());
  }

  @override
  Widget build(BuildContext context) {
    final naam = '${Constant.userModel?.firstName ?? ''} ${Constant.userModel?.lastName ?? ''}'.trim();
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: AppThemeData.secondary300, // dukaan app ka brand laal
        foregroundColor: Colors.white,
        automaticallyImplyLeading: false,
        title: const Text('Register your store', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [
          GuideHelpButton(guide: Guides.registration),
          PopupMenuButton<String>(
            iconColor: Colors.white,
            onSelected: (_) => _logout(),
            itemBuilder: (_) => const [PopupMenuItem(value: 'out', child: Text('Log out'))],
          ),
        ],
      ),
      body: _load
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                Text(naam.isEmpty ? 'Welcome!' : 'Welcome, $naam!',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF14213A))),
                const SizedBox(height: 4),
                const Text('Complete these steps. Our team will check and start your store.',
                    style: TextStyle(fontSize: 15, color: Color(0xFF5A6578))),
                const SizedBox(height: 16),
                _kadam(1, 'Your account', Constant.userModel?.phoneNumber ?? Constant.userModel?.email ?? '', Icons.person_rounded,
                    done: true, zaroori: true),
                GuideTarget(
                  id: 'reg.shop',
                  child: _kadam(2, 'Store details', 'Name, photo, location, type of food', Icons.storefront_rounded,
                      done: _dukaanBani, zaroori: true, onTap: () => _kholo('shop', const AddRestaurantScreen())),
                ),
                GuideTarget(
                  id: 'reg.hours',
                  child: _kadam(3, 'Opening hours', 'When is your store open?', Icons.schedule_rounded,
                      done: _dekha.contains('hours'), onTap: () => _kholo('hours', const WorkingHoursScreen())),
                ),
                GuideTarget(
                  id: 'reg.docs',
                  child: _kadam(4, 'Documents', 'FSSAI certificate, ID proof', Icons.verified_user_outlined,
                      done: _dekha.contains('docs'), onTap: () => _kholo('docs', const VerificationScreen())),
                ),
                GuideTarget(
                  id: 'reg.bank',
                  child: _kadam(5, 'Bank account', 'To receive your earnings', Icons.account_balance_rounded,
                      done: _dekha.contains('bank'), onTap: () => _kholo('bank', const WithdrawMethodSetupScreen())),
                ),
                const SizedBox(height: 20),
                GuideTarget(
                  id: 'reg.submit',
                  child: SizedBox(
                    height: 54,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _dukaanBani ? AppThemeData.success400 : const Color(0xFFB8C0CC),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: _submit,
                      child: const Text('Submit application', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text('Steps 3–5 can also be done later from Profile.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Color(0xFF5A6578))),
                const SizedBox(height: 18),
                TextButton.icon(
                  onPressed: () => Constant.makePhoneCall(NayaPartner.helpline),
                  icon: const Icon(Icons.call_rounded),
                  label: const Text('Need help? Call +91 89891 61188'),
                ),
              ],
            ),
    );
  }

  Widget _kadam(int n, String title, String sub, IconData icon, {required bool done, bool zaroori = false, VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: done ? AppThemeData.success400 : const Color(0xFFE8EEF6),
                child: done ? const Icon(Icons.check_rounded, color: Colors.white) : Icon(icon, color: AppThemeData.primary300),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Flexible(
                      child: Text('$n. $title', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: Color(0xFF14213A))),
                    ),
                    const SizedBox(width: 6),
                    if (zaroori && !done)
                      const Text('Required', style: TextStyle(fontSize: 12, color: AppThemeData.danger300, fontWeight: FontWeight.w700)),
                    if (!zaroori && !done) const Text('Optional', style: TextStyle(fontSize: 12, color: Color(0xFF8A94A6))),
                  ]),
                  if (sub.isNotEmpty) Text(sub, style: const TextStyle(fontSize: 13, color: Color(0xFF5A6578))),
                ]),
              ),
              if (onTap != null) const Icon(Icons.chevron_right_rounded, color: Color(0xFF8A94A6)),
            ]),
          ),
        ),
      ),
    );
  }
}
