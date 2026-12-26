import 'package:customer/guide/guides.dart';
import 'package:customer/guide/guide_core.dart';
import 'package:customer/utils/auto_location.dart';
import 'package:customer/app/dash_board_screens/dash_board_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/controllers/location_permission_controller.dart';
import 'package:customer/models/user_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/themes/responsive.dart';
import 'package:customer/themes/round_button_fill.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class LocationPermissionScreen extends StatelessWidget {
  const LocationPermissionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetBuilder(
      init: LocationPermissionController(),
      builder: (controller) {
        return Scaffold(
          body: Container(
            height: Responsive.height(100, context),
            width: Responsive.width(100, context),
            decoration:
                BoxDecoration(image: DecorationImage(image: themeChange.getThem() ? AssetImage("assets/images/location_bg_dark.png") : AssetImage("assets/images/location_bg.png"), fit: BoxFit.cover)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 35),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TranslatedText(
                    "Enable Location Services",
                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey200 : AppThemeData.grey900, fontSize: 22, fontFamily: AppThemeData.semiBold),
                  ),
                  TranslatedText(
                    "PawanVeg needs your current location to show nearby shops and deliver your food.",
                    textAlign: TextAlign.center,
                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey200 : AppThemeData.grey900, fontSize: 16, fontFamily: AppThemeData.bold),
                  ),
                  const SizedBox(
                    height: 32,
                  ),
                  // 🔴 13 Oct 2026 — sirf GPS. "Set From Map" aur "Enter Location
                  // Manually" hata diye (Sachin: select karne ka option nahi chahiye).
                  // GPS na mile to grahak isi screen par rehta hai.
                  GuideAuto(guide: Guides.location, child: GuideTarget(id: 'loc.current', child: RoundedButtonFill(
                    title: "Turn On Location",
                    color: AppThemeData.primary300,
                    textColor: AppThemeData.grey50,
                    onPress: () async {
                      // Wahi rasta jo splash par chalta hai — GPS band ho to
                      // Android ka "Turn on location?" parda bhi yahi dikhata hai.
                      ShowToastDialog.showLoader("Finding your location...");
                      final ShippingAddress? pata = await AutoLocation.abhiKaPata();
                      ShowToastDialog.closeLoader();
                      if (pata == null) {
                        // "Don't ask again" ho chuka ho to Android parda dikhata hi
                        // nahi — seedha app ki settings kholo.
                        if (await Geolocator.checkPermission() == LocationPermission.deniedForever) {
                          ShowToastDialog.showToast("Please allow location for PawanVeg in Settings.");
                          await Geolocator.openAppSettings();
                          return;
                        }
                        AutoLocation.gpsNahiMila();
                        return;
                      }
                      Constant.selectedLocation = pata;
                      Get.offAll(const DashBoardScreen());
                    },
                  ))),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
