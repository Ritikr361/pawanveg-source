import 'package:driver/app/auth_screen/login_screen.dart';
import 'package:driver/utils/location_seva.dart';
import 'package:driver/app/auth_screen/phone_number_screen.dart';
import 'package:driver/app/auth_screen/signup_screen.dart';
import 'package:driver/app/mission_screen/mission_controller.dart';
import 'package:driver/app/naya_partner/welcome_screen.dart';
import 'package:driver/app/edit_profile_screen/edit_profile_screen.dart';
import 'package:driver/app/mission_screen/mission_art.dart';
import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/app/mission_screen/mission_hud.dart';
import 'package:driver/app/mission_screen/mission_screen.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/guide/seekhiye_screen.dart';
import 'package:driver/services/audio_player_service.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/themes/custom_dialog_box.dart';
import 'package:driver/utils/dark_theme_provider.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:driver/utils/network_image_widget.dart';
import 'package:driver/utils/preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

// ============================================================================
//  MENU (DRAWER) — naya saaf roop (16 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: "sabhi screen check karo, best kaam karo" — saaf home jaisa.
//  Upar driver ka card (photo, naam, level). Phir 4 bade dabbe — Orders,
//  Wallet, Missions, Seekhiye. Baaki choti list, sabse neeche Log out.
//
//  Kaun sa item kis drawerIndex par jaata hai — PURANE drawer jaisa hi
//  (kagaz-jaanch wale driver ke liye ek number aage). Guide ke target id wahi.
// ============================================================================

const _gehra = Color(0xFF14213A);
const _halka = Color(0xFF5A6578);
const _naranga = Color(0xFFE8620C);

class DrawerView extends StatelessWidget {
  const DrawerView({super.key});

  /// kagaz-jaanch wala driver (Documents ka item dikhta hai) → baaki sab ek aage
  static bool get _kagazWala =>
      (Constant.userModel?.vendorID?.isEmpty == true || Constant.userModel?.vendorID == null) && Constant.userModel?.isAutoVerify == false;

  static void _jao(DashBoardController c, int index) {
    Get.back();
    c.drawerIndex.value = index;
  }

  /// Inbox=4, Language=5, Help=6, Terms=7, Privacy=8, Password=9 (+1 kagaz wale ko)
  static int _ank(int n) => _kagazWala ? n + 1 : n;

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    final apna = Constant.userModel?.vendorID?.isEmpty == true; // PawanVeg ka driver (dukaan ka nahi)
    return GetX(
      init: DashBoardController(),
      builder: (controller) {
        return GuideAuto(
          guide: Guides.drawer,
          child: Drawer(
            backgroundColor: const Color(0xFFF3F5FA),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.15,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _Upar(controller: controller, apna: apna),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      // online — home jaisa hi switch (drawer ka purana target)
                      GuideTarget(
                        id: 'drawer.online',
                        child: _Dabba(
                          child: Row(children: [
                            Icon(Icons.power_settings_new_rounded, color: controller.userModel.value.isActive == true ? const Color(0xFF10B271) : _halka),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(controller.userModel.value.isActive == true ? 'You are online' : 'You are offline',
                                  style: const TextStyle(fontSize: 15.5, fontFamily: AppThemeData.extraBold, color: _gehra)),
                            ),
                            CupertinoSwitch(
                              value: controller.userModel.value.isActive ?? false,
                              activeTrackColor: const Color(0xFF10B271),
                              onChanged: controller.onlineBadlo,
                            ),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // 4 bade dabbe
                      Row(children: [
                        Expanded(
                          child: GuideTarget(
                            id: 'drawer.Orders',
                            child: _Tile(icon: Icons.receipt_long_rounded, rang: const Color(0xFF2F6BFF), naam: 'My orders', onTap: () => _jao(controller, 1)),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: apna
                              ? GuideTarget(
                                  id: 'drawer.Wallet',
                                  child: _Tile(
                                    icon: Icons.account_balance_wallet_rounded,
                                    rang: _naranga,
                                    naam: 'Wallet',
                                    neeche: '₹${(double.tryParse('${controller.userModel.value.walletAmount ?? 0}') ?? 0).round()}',
                                    onTap: () => _jao(controller, 2),
                                  ),
                                )
                              : GuideTarget(
                                  id: 'drawer.seekhiye',
                                  child: _Tile(
                                    icon: Icons.record_voice_over_rounded,
                                    rang: const Color(0xFF7B2FF7),
                                    naam: 'सीखिए',
                                    neeche: 'Learn the app',
                                    onTap: () {
                                      Get.back();
                                      Get.to(() => const SeekhiyeScreen());
                                    },
                                  ),
                                ),
                        ),
                      ]),
                      if (apna) ...[
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            child: _Tile(
                              art: MissionArt.trophy,
                              rang: const Color(0xFFE0A000),
                              naam: 'Missions',
                              neeche: 'Win rewards',
                              onTap: () {
                                Get.back();
                                Get.to(() => const MissionScreen());
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: GuideTarget(
                              id: 'drawer.seekhiye',
                              child: _Tile(
                                icon: Icons.record_voice_over_rounded,
                                rang: const Color(0xFF7B2FF7),
                                naam: 'सीखिए',
                                neeche: 'Learn the app',
                                onTap: () {
                                  Get.back();
                                  Get.to(() => const SeekhiyeScreen());
                                },
                              ),
                            ),
                          ),
                        ]),
                      ],
                      const SizedBox(height: 16),
                      _Dabba(
                        padding: EdgeInsets.zero,
                        child: Column(children: [
                          if (apna)
                            GuideTarget(
                              id: 'drawer.Withdrawal Method',
                              child: _Line(icon: Icons.account_balance_rounded, naam: 'Bank / UPI for payouts', onTap: () => _jao(controller, 3)),
                            ),
                          if (_kagazWala)
                            GuideTarget(
                              id: 'drawer.Document Verification',
                              child: _Line(icon: Icons.badge_rounded, naam: 'My documents', onTap: () => _jao(controller, 4)),
                            ),
                          _Line(icon: Icons.chat_bubble_rounded, naam: 'Inbox', onTap: () => _jao(controller, _ank(4))),
                          GuideTarget(
                            id: 'drawer.Help & Support',
                            child: _Line(icon: Icons.support_agent_rounded, naam: 'Help & Support', onTap: () => _jao(controller, _ank(6)), aakhri: true),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 12),
                      _Dabba(
                        padding: EdgeInsets.zero,
                        child: Column(children: [
                          _Line(icon: Icons.translate_rounded, naam: 'Language', onTap: () => _jao(controller, _ank(5))),
                          _Line(
                            icon: Icons.dark_mode_rounded,
                            naam: 'Dark mode',
                            peeche: CupertinoSwitch(
                              value: controller.isDarkModeSwitch.value,
                              activeTrackColor: _naranga,
                              onChanged: (value) {
                                controller.isDarkModeSwitch.value = value;
                                if (value) {
                                  Preferences.setString(Preferences.themKey, "Dark");
                                  themeChange.darkTheme = 0;
                                } else if (controller.isDarkMode.value == "Light") {
                                  Preferences.setString(Preferences.themKey, "Light");
                                  themeChange.darkTheme = 1;
                                } else {
                                  Preferences.setString(Preferences.themKey, "");
                                  themeChange.darkTheme = 2;
                                }
                              },
                            ),
                          ),
                          _Line(
                            icon: Icons.share_rounded,
                            naam: 'Share app',
                            onTap: () {
                              Get.back();
                              Share.share(Constant.shareAppText(), subject: 'Pawanveg');
                            },
                          ),
                          _Line(
                            icon: Icons.star_rounded,
                            naam: 'Rate the app',
                            onTap: () {
                              Get.back();
                              InAppReview.instance.requestReview();
                            },
                          ),
                          _Line(icon: Icons.description_rounded, naam: 'Terms and Conditions', onTap: () => _jao(controller, _ank(7))),
                          _Line(
                              icon: Icons.privacy_tip_rounded,
                              naam: 'Privacy Policy',
                              onTap: () => _jao(controller, _ank(8)),
                              aakhri: Constant.userModel?.provider != 'email'),
                          if (Constant.userModel?.provider == 'email')
                            _Line(icon: Icons.lock_rounded, naam: 'Change Password', onTap: () => _jao(controller, _ank(9)), aakhri: true),
                        ]),
                      ),
                      const SizedBox(height: 16),
                      Press(
                        onTap: () => _logout(context),
                        child: Container(
                          height: 52,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFFFC9CC)),
                          ),
                          child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.logout_rounded, color: AppThemeData.danger300),
                            SizedBox(width: 8),
                            Text('Log out', style: TextStyle(fontSize: 16, fontFamily: AppThemeData.extraBold, color: AppThemeData.danger300)),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: TextButton(
                          onPressed: () => _deleteAccount(context),
                          child: const Text('Delete account', style: TextStyle(fontSize: 13, fontFamily: AppThemeData.semiBold, color: Color(0xFF8A94A6))),
                        ),
                      ),
                      // DEMO APK (--dart-define=MISSION_DEMO=true) mein hi — login wali screens
                      // bina logout ke dekhne ko. Koi button dabana nahi (asli OTP/signup chalega).
                      if (MissionController.demo)
                        Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                          for (final (n, w) in [
                            ('Preview: Welcome', const WelcomeScreen()),
                            ('Preview: Phone', const PhoneNumberScreen()),
                            ('Preview: Signup', const SignupScreen()),
                            ('Preview: Login', const LoginScreen()),
                          ])
                            ActionChip(label: Text(n), onPressed: () {
                              Get.back();
                              Get.to(() => w);
                            }),
                        ]),
                      Center(
                        child: Text('Version ${Constant.appVersion}',
                            style: const TextStyle(fontSize: 12, fontFamily: AppThemeData.medium, color: Color(0xFFA7AFC0))),
                      ),
                      SizedBox(height: MediaQuery.paddingOf(context).bottom + 16),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // Log out / Delete — purane drawer ka logic jaisa ka taisa
  static void _logout(BuildContext context) {
    Get.back();
    showDialog(
        context: context,
        builder: (BuildContext context) {
          return CustomDialogBox(
            title: "Log out",
            descriptions: "Are you sure you want to log out? You will need to enter your credentials to log back in.",
            positiveString: "Log out",
            negativeString: "Cancel",
            positiveClick: () async {
              await AudioPlayerService.playSound(false);
              Constant.userModel!.fcmToken = "";
              // 25 Oct 2026: logout = offline, warna native LocationSeva location bhejti rehti
              Constant.userModel!.isActive = false;
              await LocationSeva.band();
              await FireStoreUtils.updateUser(Constant.userModel!);
              await FirebaseAuth.instance.signOut();
              Get.offAll(const LoginScreen());
            },
            negativeClick: () {
              Get.back();
            },
            img: Image.asset('assets/images/ic_logout.gif', height: 50, width: 50),
          );
        });
  }

  static void _deleteAccount(BuildContext context) {
    showDialog(
        context: context,
        builder: (BuildContext context) {
          return CustomDialogBox(
            title: "Delete Account",
            descriptions: "Are you sure you want to delete your account? This action is irreversible and will permanently remove all your data.",
            positiveString: "Delete",
            negativeString: "Cancel",
            positiveClick: () async {
              ShowToastDialog.showLoader("Please wait");
              await FireStoreUtils.deleteUser().then((value) {
                ShowToastDialog.closeLoader();
                if (value == true) {
                  ShowToastDialog.showToast("Account deleted successfully");
                  Get.offAll(const LoginScreen());
                } else {
                  ShowToastDialog.showToast("Contact Administrator");
                }
              });
            },
            negativeClick: () {
              Get.back();
            },
            img: Image.asset('assets/icons/delete_dialog.gif', height: 50, width: 50),
          );
        });
  }
}

/// Upar ka card — photo, naam, phone, level
class _Upar extends StatelessWidget {
  final DashBoardController controller;
  final bool apna;

  const _Upar({required this.controller, required this.apna});

  @override
  Widget build(BuildContext context) {
    final u = Constant.userModel;
    return Container(
      padding: EdgeInsets.fromLTRB(18, MediaQuery.paddingOf(context).top + 18, 12, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0E1830), Color(0xFF1C2E57), Color(0xFF2B2160)]),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(26)),
      ),
      child: Row(children: [
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: (u?.profilePictureURL ?? '').trim().isEmpty
              // photo nahi — naam ka pehla akshar
              ? Container(
                  width: 60,
                  height: 60,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFE8460C)])),
                  child: Text((u?.firstName ?? '?').trim().isEmpty ? '?' : u!.firstName!.trim()[0].toUpperCase(),
                      style: const TextStyle(fontSize: 26, fontFamily: AppThemeData.black, color: Colors.white)),
                )
              : ClipOval(child: NetworkImageWidget(imageUrl: u!.profilePictureURL.toString(), height: 60, width: 60)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(u?.fullName() ?? '',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 19, fontFamily: AppThemeData.black, color: Colors.white)),
            if ((u?.phoneNumber ?? '').isNotEmpty)
              Text('${u?.countryCode ?? ''} ${u?.phoneNumber}'.trim(),
                  style: TextStyle(fontSize: 13, fontFamily: AppThemeData.semiBold, color: Colors.white.withValues(alpha: 0.7))),
            if (apna) ...[
              const SizedBox(height: 6),
              Builder(builder: (_) {
                final c = missionC();
                return Obx(() {
                  final lv = c.level;
                  return Press(
                    onTap: () {
                      Get.back();
                      Get.to(() => const MissionScreen());
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
                      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Art(MissionArt.shield(lv.a, lv.b), size: 20),
                        const SizedBox(width: 4),
                        Text('LV ${lv.n} · ${lv.naam} Rider', style: TextStyle(fontSize: 12, fontFamily: AppThemeData.extraBold, color: lv.a)),
                      ]),
                    ),
                  );
                });
              }),
            ],
          ]),
        ),
        IconButton(
          onPressed: () {
            Get.back();
            Get.to(const EditProfileScreen());
          },
          icon: const Icon(Icons.edit_rounded, color: Colors.white70, size: 20),
        ),
      ]),
    );
  }
}

class _Dabba extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;

  const _Dabba({required this.child, this.padding = const EdgeInsets.fromLTRB(14, 8, 8, 8)});

  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        clipBehavior: Clip.antiAlias,
        child: child,
      );
}

/// Bada dabba — gol rangeen icon + naam
class _Tile extends StatelessWidget {
  final IconData? icon;
  final String? art;
  final Color rang;
  final String naam;
  final String? neeche;
  final VoidCallback onTap;

  const _Tile({this.icon, this.art, required this.rang, required this.naam, this.neeche, required this.onTap});

  @override
  Widget build(BuildContext context) => Press(
        onTap: onTap,
        child: Container(
          height: 96,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(color: rang.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
              child: Center(child: art != null ? Art(art!, size: 26) : Icon(icon, color: rang, size: 21)),
            ),
            const Spacer(),
            Text(naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontFamily: AppThemeData.black, color: _gehra)),
            if (neeche != null) Text(neeche!, maxLines: 1, style: const TextStyle(fontSize: 11.5, fontFamily: AppThemeData.semiBold, color: _halka)),
          ]),
        ),
      );
}

/// Choti line — icon · naam · >
class _Line extends StatelessWidget {
  final IconData icon;
  final String naam;
  final VoidCallback? onTap;
  final Widget? peeche;
  final bool aakhri;

  const _Line({required this.icon, required this.naam, this.onTap, this.peeche, this.aakhri = false});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(border: aakhri ? null : const Border(bottom: BorderSide(color: Color(0xFFF0F2F6)))),
          child: Row(children: [
            Icon(icon, size: 21, color: _halka),
            const SizedBox(width: 12),
            Expanded(child: Text(naam, style: const TextStyle(fontSize: 14.5, fontFamily: AppThemeData.bold, color: _gehra))),
            peeche ?? const Icon(Icons.chevron_right_rounded, color: Color(0xFFA7AFC0)),
          ]),
        ),
      );
}
