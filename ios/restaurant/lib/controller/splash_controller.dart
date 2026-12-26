import 'package:restaurant/app/naya_partner/welcome_screen.dart';
import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/app/naya_partner/naya_partner.dart';
import 'dart:async';
import 'package:restaurant/app/auth_screen/login_screen.dart';
import 'package:restaurant/app/dash_board_screens/app_not_access_screen.dart';
import 'package:restaurant/app/dash_board_screens/dash_board_screen.dart';
import 'package:restaurant/app/help_support_screen/help_support_screen.dart';
import 'package:restaurant/app/maintenance_mode_screen/maintenance_mode_screen.dart';
import 'package:restaurant/app/update_screen/force_update_screen.dart';
import 'package:restaurant/app/subscription_plan_screen/subscription_plan_screen.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:restaurant/models/vendor_model.dart';
import 'package:restaurant/utils/fire_store_utils.dart';
import 'package:restaurant/utils/naram_update.dart';
import 'package:restaurant/utils/notification_service.dart';
import 'package:restaurant/utils/preferences.dart';

class SplashController extends GetxController {
  @override
  void onInit() {
    Timer(const Duration(seconds: 3), () => redirectScreen());
    super.onInit();
  }

  Future<void> redirectScreen() async {
    if (await FireStoreUtils.isMaintenanceMode() == true) {
      Get.offAll(() => MaintenanceModeScreen());
      return;
    }

    // Zaroori update ka pehra — maintenance ke turant baad, baaki har cheez se
    // pehle. Yahi ek jagah hai jahan se app ka har raasta guzarta hai.
    //
    // Ye jaanch chup-chaap fail hoti hai (dekho zarooriUpdateChahiye) —
    // internet na ho to dukaan ka app rukega nahi.
    if (await FireStoreUtils.zarooriUpdateChahiye() == true) {
      Get.offAll(() => const ForceUpdateScreen());
      return;
    }

    // ------------------------------------------------------------------
    //  Naram update ka banner — Play ka wo parda jo neeche se aata hai
    //  ("Update available ... You can keep using this app").
    //
    //  Upar wali rok se yahan tak wahi dukaan pahunchi hai jiski app chalne
    //  layak hai. Uske liye update zaroori nahi, bas achha hai — isliye
    //  banner, rok nahi.
    //
    //  ⚠️ `await` JAAN-BOOJH KAR nahi lagaya. `startFlexibleUpdate()` tab
    //     tak poora nahi hota jab tak download khatam na ho jaye — wo kai
    //     minute le sakta hai. Await karte to app splash par hi atki
    //     rehti. Wo function apni har galti khud sambhalta hai.
    //
    //  🟢 Ye app Play par LIVE hai (versionCode 32) — isliye teeno app mein
    //     se sirf yahi ek hai jismein ye banner AAJ jaancha ja sakta hai.
    // ------------------------------------------------------------------
    unawaited(NaramUpdate.dekho());

    {
      if (Preferences.getBoolean(Preferences.isClickOnNotification) != true) {
        // 27 Oct 2026: `isFinishOnBoardingKey` sirf purani intro screen lagati
        // thi. 8 Oct se uski jagah Welcome hai jo ye nishaan kabhi nahi lagata —
        // isliye naye install par login ke BAAD bhi har baar app kholne par
        // Welcome aata tha (aur naye order ke alert se khulne par bhi). Login
        // ho to Welcome kabhi nahi.
        if (Preferences.getBoolean(Preferences.isFinishOnBoardingKey) == false && FirebaseAuth.instance.currentUser == null) {
          // 8 Oct 2026: intro slide ki jagah Welcome — purana partner ya naya
          Get.offAll(const WelcomeScreen());
        } else {
          bool isLogin = await FireStoreUtils.isLogin();
          if (isLogin == true) {
            await FireStoreUtils.getUserProfile(FireStoreUtils.getCurrentUid()).then((value) async {
              if (value != null) {
                Constant.userModel = value;
                if (Constant.userModel?.role == Constant.userRoleVendor) {
                  // Naya partner ka avedan (8 Oct 2026) — sign out nahi, apna panna
                  if (NayaPartner.kholo(Constant.userModel)) {
                    ShowToastDialog.closeLoader();
                    return;
                  }
                  if (Constant.userModel?.active == true) {
                    Constant.userModel?.fcmToken = await NotificationService.getToken();
                    await FireStoreUtils.updateUser(Constant.userModel!);
                    bool isPlanExpire = false;
                    if (Constant.userModel?.subscriptionPlan?.id != null) {
                      if (Constant.userModel?.subscriptionExpiryDate == null) {
                        if (Constant.userModel?.subscriptionPlan?.expiryDay == '-1') {
                          isPlanExpire = false;
                        } else {
                          isPlanExpire = true;
                        }
                      } else {
                        DateTime expiryDate = Constant.userModel!.subscriptionExpiryDate!.toDate();
                        isPlanExpire = expiryDate.isBefore(DateTime.now());
                      }
                    } else {
                      isPlanExpire = true;
                    }
                    if (Constant.userModel?.subscriptionPlanId == null || isPlanExpire == true) {
                      if (Constant.adminCommission?.isEnabled == false && Constant.isSubscriptionModelApplied == false) {
                        // 27 Oct 2026: notification se khulne par pehle yahan kuch nahi hota tha
                        // (handleMessageClick comment tha) — app splash par atak jaata. Ab hamesha dashboard;
                        // notification ka kaam NotificationService khud karta hai.
                        Get.offAll(const DashBoardScreen());
                      } else {
                        Get.offAll(const SubscriptionPlanScreen());
                      }
                    } else if (Constant.userModel!.subscriptionPlan?.features?.restaurantMobileApp == true) {
                      // 27 Oct 2026: notification se khulne par pehle yahan kuch nahi hota tha
                      // (handleMessageClick comment tha) — app splash par atak jaata. Ab hamesha dashboard;
                      // notification ka kaam NotificationService khud karta hai.
                      Get.offAll(const DashBoardScreen());
                    } else {
                      Get.offAll(const AppNotAccessScreen());
                    }
                  } else {
                    await FirebaseAuth.instance.signOut();
                    Get.offAll(const LoginScreen());
                  }
                } else if (Constant.userModel?.role == Constant.userRoleEmployee) {
                  // Naya partner ka avedan (8 Oct 2026) — sign out nahi, apna panna
                  if (NayaPartner.kholo(Constant.userModel)) {
                    ShowToastDialog.closeLoader();
                    return;
                  }
                  if (Constant.userModel?.active == true) {
                    Constant.userModel?.fcmToken = await NotificationService.getToken();
                    await FireStoreUtils.updateUser(Constant.userModel!);
                    VendorModel? vendor = await FireStoreUtils.getVendorById(Constant.userModel!.vendorID!);
                    bool isPlanExpire = false;
                    if (vendor?.subscriptionPlan?.id != null) {
                      if (vendor?.subscriptionExpiryDate == null) {
                        if (vendor?.subscriptionPlan?.expiryDay == '-1') {
                          isPlanExpire = false;
                        } else {
                          isPlanExpire = true;
                        }
                      } else {
                        DateTime expiryDate = vendor!.subscriptionExpiryDate!.toDate();
                        isPlanExpire = expiryDate.isBefore(DateTime.now());
                      }
                    } else {
                      isPlanExpire = true;
                    }
                    if (vendor?.subscriptionPlanId == null || isPlanExpire == true) {
                      if (Constant.adminCommission?.isEnabled == false && Constant.isSubscriptionModelApplied == false) {
                        Get.offAll(const DashBoardScreen());
                      }
                    } else if (vendor!.subscriptionPlan?.features?.restaurantMobileApp == true) {
                      Get.offAll(const DashBoardScreen());
                    } else {
                      Get.offAll(const AppNotAccessScreen());
                    }
                  } else {
                    await FirebaseAuth.instance.signOut();
                    Get.offAll(const LoginScreen());
                  }
                } else {
                  await FirebaseAuth.instance.signOut();
                  Get.offAll(const LoginScreen());
                }
              }
            });
          } else {
            await FirebaseAuth.instance.signOut();
            Get.offAll(const WelcomeScreen());
          }
        }
      } else {
        Get.to(HelpSupportScreen(isNavigateViaNotification: true));
      }
    }
  }
}
