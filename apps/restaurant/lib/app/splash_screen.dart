import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:restaurant/controller/splash_controller.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/utils/dark_theme_provider.dart';

import 'package:restaurant/widget/translated_text.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetBuilder<SplashController>(
      init: SplashController(),
      builder: (controller) {
        return Scaffold(
          backgroundColor: AppThemeData.secondary300,
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Logo mein "pawanveg" naam pehle se hai, isliye neeche naam
                  // dobara nahi likha jaata. Pehle yahan CodeCanyon ka khaali
                  // safed chauras logo tha aur "Welcome to Pawanveg Restaurant".
                  Image.asset(
                    "assets/images/ic_logo.png",
                    width: MediaQuery.of(context).size.width * 0.55,
                  ),
                  const SizedBox(
                    height: 14,
                  ),
                  TranslatedText(
                    "Your store partner app",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppThemeData.grey50,
                      fontSize: 16,
                      fontFamily: AppThemeData.medium,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
