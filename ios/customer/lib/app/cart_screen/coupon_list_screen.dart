import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/controllers/cart_controller.dart';
import 'package:customer/models/coupon_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/themes/responsive.dart';
import 'package:customer/themes/text_field_widget.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/widget/my_separator.dart';
import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class CouponListScreen extends StatelessWidget {
  const CouponListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
        init: CartController(),
        builder: (controller) {
          return Scaffold(
            backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
            appBar: AppBar(
              backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
              centerTitle: false,
              titleSpacing: 0,
              title: TranslatedText(
                "Coupon Code",
                textAlign: TextAlign.start,
                style: TextStyle(
                  fontFamily: AppThemeData.medium,
                  fontSize: 16,
                  color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                ),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(55),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: TextFieldWidget(
                    hintText: 'Enter coupon code',
                    controller: controller.couponCodeController.value,
                    suffix: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: InkWell(
                        onTap: () {
                          // PAISE KA BUG (20 Aug 2026 mein pakda):
                          // Neeche list se "Tap To Apply" par ye jaanch pehle se thi ki
                          // chhoot cart ki rakam se zyada na ho — par YAHAN, code KHUD
                          // TYPE karke lagane par, koi jaanch thi hi nahi.
                          //
                          // Yaani ₹100 wala fixed coupon ₹80 ke cart par laga dete, to
                          // kul rakam MINUS mein chali jaati. COD par driver ko ulta
                          // paisa dena padta.
                          //
                          // Abhi database mein sirf ek 10% wala coupon hai isliye ye
                          // ho nahi raha tha — par jis din "₹50 off" wala coupon banega
                          // usi din ho jaata. Isliye dono raaston par ek hi jaanch.
                          final String likhaGayaCode = controller.couponCodeController.value.text.trim().toLowerCase();
                          final milteHue = controller.allCouponList.where((p0) => (p0.code ?? '').toLowerCase() == likhaGayaCode);

                          if (milteHue.isNotEmpty) {
                            CouponModel element = milteHue.first;
                            final double chhoot = Constant.calculateDiscount(
                              amount: controller.subTotal.value.toString(),
                              offerModel: element,
                            );

                            if (chhoot < controller.subTotal.value) {
                              controller.selectedCouponModel.value = element;
                              controller.calculatePrice();
                              Get.back();
                            } else {
                              ShowToastDialog.showToast("Coupon code not applied");
                            }
                          } else {
                            ShowToastDialog.showToast("Invalid Coupon");
                          }
                        },
                        child: TranslatedText(
                          "Apply",
                          textAlign: TextAlign.start,
                          style: TextStyle(
                            fontFamily: AppThemeData.semiBold,
                            fontSize: 16,
                            color: themeChange.getThem() ? AppThemeData.primary300 : AppThemeData.primary300,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            body: ListView.builder(
              shrinkWrap: true,
              itemCount: controller.couponList.length,
              itemBuilder: (context, index) {
                CouponModel couponModel = controller.couponList[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Container(
                    height: Responsive.height(16, context),
                    decoration: ShapeDecoration(
                      color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.only(topLeft: Radius.circular(10), bottomLeft: Radius.circular(10)),
                          child: Stack(
                            children: [
                              Image.asset(
                                "assets/images/ic_coupon_image.png",
                                height: Responsive.height(16, context),
                                fit: BoxFit.fill,
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: Align(
                                  alignment: Alignment.center,
                                  child: RotatedBox(
                                    quarterTurns: -1,
                                    child: TranslatedText(
                                      "${couponModel.discountType == "Fix Price" ? Constant.amountShow(amount: couponModel.discount) : "${couponModel.discount}%"} ${'Off'}",
                                      textAlign: TextAlign.start,
                                      style: TextStyle(
                                        fontFamily: AppThemeData.semiBold,
                                        fontSize: 16,
                                        color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey50,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    DottedBorder(
                                      options: RoundedRectDottedBorderOptions(
                                        strokeWidth: 1,
                                        radius: const Radius.circular(6),
                                        color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16),
                                        child: TranslatedText(
                                          "${couponModel.code}",
                                          textAlign: TextAlign.start,
                                          style: TextStyle(
                                            fontFamily: AppThemeData.semiBold,
                                            fontSize: 16,
                                            color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const Expanded(
                                        child: SizedBox(
                                      height: 10,
                                    )),
                                    InkWell(
                                      onTap: () {
                                        double couponAmount = Constant.calculateDiscount(amount: controller.subTotal.value.toString(), offerModel: couponModel);

                                        if (couponAmount < controller.subTotal.value) {
                                          controller.selectedCouponModel.value = couponModel;
                                          controller.calculatePrice();
                                          Get.back();
                                        } else {
                                          ShowToastDialog.showToast("Coupon code not applied");
                                        }
                                      },
                                      child: TranslatedText(
                                        "Tap To Apply",
                                        textAlign: TextAlign.start,
                                        style: TextStyle(
                                          fontFamily: AppThemeData.medium,
                                          color: themeChange.getThem() ? AppThemeData.primary300 : AppThemeData.primary300,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(
                                  height: 20,
                                ),
                                MySeparator(color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                const SizedBox(
                                  height: 20,
                                ),
                                TranslatedText(
                                  "${couponModel.description}",
                                  textAlign: TextAlign.start,
                                  style: TextStyle(
                                    fontFamily: AppThemeData.medium,
                                    fontSize: 16,
                                    color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                  ),
                                )
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        });
  }
}
