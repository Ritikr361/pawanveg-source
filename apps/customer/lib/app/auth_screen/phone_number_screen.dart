import 'package:customer/guide/guides.dart';
import 'package:customer/guide/guide_core.dart';
import 'package:country_code_picker/country_code_picker.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/controllers/phone_number_controller.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/themes/round_button_fill.dart';
import 'package:customer/themes/text_field_widget.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/utils/translation_notifier.dart';
import 'package:flutter/material.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

// 15 Oct 2026 (Sachin: sirf Mobile + Google, password kisi ko yaad nahi):
// "Continue with Email" aur "Sign up" hataye — naya number OTP ke baad khud
// SignupScreen par jaata hai (otp_screen.dart).
class PhoneNumberScreen extends StatelessWidget {
  const PhoneNumberScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
        init: PhoneNumberController(),
        builder: (controller) {
          return Scaffold(
            appBar: AppBar(
              actions: [GuideHelpButton(guide: Guides.phone, color: AppThemeData.primary300)],
              backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
            ),
            body: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TranslatedText(
                      "Enter your mobile number",
                      style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontSize: 22, fontFamily: AppThemeData.semiBold),
                    ),
                    TranslatedText(
                      "We will send you an OTP to log in. No password needed.",
                      style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500, fontSize: 16, fontFamily: AppThemeData.regular),
                    ),
                    const SizedBox(
                      height: 32,
                    ),
                    GuideTarget(id: 'phone.field', child: TextFieldWidget(
                      title: 'Phone Number',
                      controller: controller.phoneNUmberEditingController.value,
                      hintText: 'Enter Phone Number',
                      textInputType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                      textInputAction: TextInputAction.done,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp('[0-9]')),
                      ],
                      prefix: ValueListenableBuilder(
                          valueListenable: TranslationNotifier.refresh,
                          builder: (_, __, ___) {
                            return CountryCodePicker(
                              headerText: 'Select Country'.tr,
                              // Sirf +91 — grahak galti se +93 (Afghanistan) chun kar OTP par atak raha tha (12 Oct, live_sessions)
                              enabled: false,
                              countryFilter: const ['IN'],
                              onInit: (value) {
                                controller.countryCodeEditingController.value.text = '+91';
                                controller.countryISOCodeEditingController.value.text = 'IN';
                              },
                              dialogTextStyle: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontWeight: FontWeight.w500, fontFamily: AppThemeData.medium),
                              dialogBackgroundColor: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                              initialSelection: 'IN',
                              comparator: (a, b) => b.name!.compareTo(a.name.toString()),
                              textStyle: TextStyle(fontSize: 14, color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontFamily: AppThemeData.medium),
                              searchDecoration: InputDecoration(iconColor: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900),
                              searchStyle: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontWeight: FontWeight.w500, fontFamily: AppThemeData.medium),
                            );
                          }),
                    )),
                    const SizedBox(
                      height: 36,
                    ),
                    GuideTarget(id: 'phone.otp', child: RoundedButtonFill(
                      title: "Send OTP",
                      color: AppThemeData.primary300,
                      textColor: AppThemeData.grey50,
                      onPress: () async {
                        if (controller.phoneNUmberEditingController.value.text.isEmpty) {
                          ShowToastDialog.showToast("Please enter mobile number");
                        } else {
                          controller.sendCode();
                        }
                      },
                    )),
                  ],
                ),
              ),
            ),
          );
        });
  }
}
