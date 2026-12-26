import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:customer/app/dash_board_screens/dash_board_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/controllers/dash_board_controller.dart';
import 'package:customer/controllers/redeem_gift_card_controller.dart';
import 'package:customer/models/gift_cards_order_model.dart';
import 'package:customer/models/wallet_transaction_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/themes/round_button_fill.dart';
import 'package:customer/themes/text_field_widget.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:flutter/material.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:customer/utils/wallet_service.dart';

class RedeemGiftCardScreen extends StatelessWidget {
  const RedeemGiftCardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
        init: RedeemGiftCardController(),
        builder: (controller) {
          return Scaffold(
            appBar: AppBar(
              backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
              centerTitle: false,
              titleSpacing: 0,
            ),
            body: InkWell(
              onTap: () {
                FocusScope.of(context).unfocus();
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TranslatedText(
                      "Redeem Gift Card",
                      style: TextStyle(
                        fontSize: 24,
                        color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                        fontFamily: AppThemeData.semiBold,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    TranslatedText(
                      "Enter your gift card code to enjoy discounts and special offers on your orders.",
                      style: TextStyle(
                        fontSize: 16,
                        color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                        fontFamily: AppThemeData.regular,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(
                      height: 20,
                    ),
                    TextFieldWidget(
                      title: 'Gift Code',
                      controller: controller.giftCodeController.value,
                      hintText: 'Enter gift code',
                      textInputType: TextInputType.number,
                      prefix: Padding(
                        padding: const EdgeInsets.all(10),
                        child: SvgPicture.asset("assets/icons/ic_gift_code.svg"),
                      ),
                    ),
                    TextFieldWidget(
                      title: 'Gift Pin',
                      controller: controller.giftPinController.value,
                      hintText: 'Enter gift pin',
                      textInputType: TextInputType.number,
                      prefix: Padding(
                        padding: const EdgeInsets.all(10),
                        child: SvgPicture.asset("assets/icons/ic_gift_pin.svg"),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            bottomNavigationBar: Container(
              color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: RoundedButtonFill(
                  title: "Redeem",
                  height: 5.5,
                  color: AppThemeData.primary300,
                  textColor: AppThemeData.grey50,
                  fontSizes: 16,
                  // =========================================================
                  //  Gift card bhunana — ab poora SERVER par
                  //
                  //  PEHLE KYA THA: saari jaanch (code, pin, expiry, "pehle
                  //  redeem to nahi hua") YAHIN app mein hoti thi, aur phir
                  //  app khud wallet mein paisa daal deta tha.
                  //
                  //  Do bade chhed the:
                  //    1. `gift_purchases` har logged-in aadmi ke liye khuli
                  //       thi — koi bhi SAARE gift card ke code aur pin padh
                  //       kar unhe apne wallet mein bhun sakta tha.
                  //    2. Do phone se ek saath dabaane par ek hi card do baar
                  //       bhun sakta tha (jaanch aur likhna alag-alag the).
                  //
                  //  Ab Cloud Function ek hi transaction mein jaanch karta hai,
                  //  card par "redeem" ka nishaan lagata hai aur paisa deta hai.
                  // =========================================================
                  onPress: () async {
                    final code = controller.giftCodeController.value.text.replaceAll(" ", "");
                    final pin = controller.giftPinController.value.text.trim();

                    if (code.isEmpty) {
                      ShowToastDialog.showToast("Please Enter Gift Code");
                      return;
                    }
                    if (pin.isEmpty) {
                      ShowToastDialog.showToast("Please Enter Gift Pin");
                      return;
                    }

                    ShowToastDialog.showLoader("Please wait");
                    final res = await WalletService.redeemGiftCard(giftCode: code, giftPin: pin);
                    ShowToastDialog.closeLoader();

                    if (!res.ok) {
                      ShowToastDialog.showToast(res.error ?? "Gift card bhun nahi paye.");
                      return;
                    }

                    if (Constant.walletSetting == true) {
                      Get.offAll(const DashBoardScreen());
                      DashBoardController dashController = Get.put(DashBoardController());
                      dashController.selectedIndex.value = 2;
                    }
                    ShowToastDialog.showToast(
                        "${Constant.amountShow(amount: res.amount.toString())} wallet mein aa gaye.");
                  },
                ),
              ),
            ),
          );
        });
  }
}
