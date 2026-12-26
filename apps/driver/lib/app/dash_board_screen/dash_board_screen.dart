import 'package:driver/app/dash_board_screen/saaf_drawer.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/app/change_langauge/change_language_screen.dart';
import 'package:driver/app/change_password_screen/change_password_screen.dart';
import 'package:driver/app/chat_screens/driver_inbox_screen.dart';
import 'package:driver/app/help_support_screen/help_support_screen.dart';
import 'package:driver/app/home_screen/home_screen.dart';
import 'package:driver/app/home_screen/home_screen_multiple_order.dart';
import 'package:driver/app/order_list_screen/order_list_screen.dart';
import 'package:driver/app/terms_and_condition/terms_and_condition_screen.dart';
import 'package:driver/app/verification_screen/verification_screen.dart';
import 'package:driver/app/wallet_screen/wallet_screen.dart';
import 'package:driver/app/withdraw_method_setup_screens/withdraw_method_setup_screen.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/themes/app_them_data.dart';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class DashBoardScreen extends StatelessWidget {
  const DashBoardScreen({super.key});

  // Pehle yahan ek "ROK" lagi thi — jab tak order alert ki teeno ijaazat
  // na mil jaayein, dashboard khulta hi nahi tha. Alert hi hata diya gaya
  // hai, isliye ab koi rok nahi — app seedha khulta hai.
  @override
  Widget build(BuildContext context) {
    return GetX(
      init: DashBoardController(),
      builder: (controller) {
        return Scaffold(
            drawerEnableOpenDragGesture: false,
            // 16 Oct 2026: saaf home (multiple-order) ki apni upar wali patti hai — wahan AppBar nahi
            appBar: controller.drawerIndex.value == 0 &&
                    Constant.singleOrderReceive != true &&
                    !(Constant.userModel?.vendorID?.isEmpty == true && Constant.userModel?.isAutoVerify == false && Constant.userModel?.isDocumentVerify == false)
                ? null
                // 16 Oct 2026: saaf AppBar — "Welcome Back" ki jagah screen ka naam, ☰, ?, aur ghar
                : AppBar(
                    backgroundColor: Colors.white,
                    surfaceTintColor: Colors.white,
                    titleSpacing: 0,
                    title: Text(
                      _pannaNaam(controller.drawerIndex.value, controller.userModel.value.isAutoVerify == false),
                      style: const TextStyle(color: Color(0xFF14213A), fontSize: 19, fontFamily: AppThemeData.black),
                    ),
                    leading: Builder(builder: (context) {
                      return GuideTarget(
                        id: 'dash.menu',
                        child: IconButton(onPressed: () => Scaffold.of(context).openDrawer(), icon: const Icon(Icons.menu_rounded, color: Color(0xFF14213A))),
                      );
                    }),
                    actions: [
                      GuideTarget(
                        id: 'dash.help',
                        child: GuideHelpButton(
                            key: ValueKey('guide-${controller.drawerIndex.value}'),
                            guide: Guides.dashKa(controller.drawerIndex.value, controller.userModel.value.isAutoVerify == false),
                            color: const Color(0xFF123A6B)),
                      ),
                      if (controller.drawerIndex.value != 0)
                        IconButton(
                          tooltip: 'Home',
                          onPressed: () => controller.drawerIndex.value = 0,
                          icon: const Icon(Icons.home_rounded, color: Color(0xFFE8620C)),
                        ),
                      const SizedBox(width: 4),
                    ],
                  ),
            drawer: const DrawerView(),
            body: controller.drawerIndex.value == 0
                ? Constant.singleOrderReceive == true
                    ? const HomeScreen(
                        isAppBarShow: false,
                      )
                    : const HomeScreenMultipleOrder()
                : controller.drawerIndex.value == 1
                    ? const OrderListScreen()
                    : controller.drawerIndex.value == 2
                        ? const WalletScreen(
                            isAppBarShow: false,
                          )
                        : controller.drawerIndex.value == 3
                            ? const WithdrawMethodSetupScreen()
                            : controller.userModel.value.isAutoVerify == false
                                ? controller.drawerIndex.value == 4
                                    ? const VerificationScreen()
                                    : controller.drawerIndex.value == 5
                                        ? const DriverInboxScreen()
                                        : controller.drawerIndex.value == 6
                                            ? const ChangeLanguageScreen()
                                            : controller.drawerIndex.value == 7
                                                ? HelpSupportScreen()
                                                : controller.drawerIndex.value == 8
                                                    ? const TermsAndConditionScreen(type: "temsandcondition")
                                                    : controller.drawerIndex.value == 9
                                                        ? const TermsAndConditionScreen(type: "privacy")
                                                        : ChangePasswordScreen()
                                : controller.drawerIndex.value == 4
                                    ? const DriverInboxScreen()
                                    : controller.drawerIndex.value == 5
                                        ? const ChangeLanguageScreen()
                                        : controller.drawerIndex.value == 6
                                            ? HelpSupportScreen()
                                            : controller.drawerIndex.value == 7
                                                ? const TermsAndConditionScreen(type: "temsandcondition")
                                                : controller.drawerIndex.value == 8
                                                    ? const TermsAndConditionScreen(type: "privacy")
                                                    : ChangePasswordScreen());
      },
    );
  }
}

// Menu (DrawerView) ab saaf_drawer.dart mein — 16 Oct 2026 naya roop

/// drawerIndex → screen ka naam (body wale kram jaisa hi; kagaz-jaanch wale
/// driver ke liye Documents 4 par, baaki ek aage)
String _pannaNaam(int i, bool kagaz) {
  const pehle = {0: 'Home', 1: 'My orders', 2: 'Wallet', 3: 'Bank / UPI'};
  if (pehle.containsKey(i)) return pehle[i]!;
  final baaki = kagaz
      ? const ['Documents', 'Inbox', 'Language', 'Help & Support', 'Terms', 'Privacy Policy', 'Change Password']
      : const ['Inbox', 'Language', 'Help & Support', 'Terms', 'Privacy Policy', 'Change Password'];
  final k = i - 4;
  return k >= 0 && k < baaki.length ? baaki[k] : '';
}
