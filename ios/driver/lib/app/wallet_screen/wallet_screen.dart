import 'package:driver/app/wallet_screen/kharcha_screen.dart';
import 'package:driver/app/naya_partner/naya_partner.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:driver/app/order_list_screen/order_details_screen.dart';
import 'package:driver/app/wallet_screen/payment_list_screen.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/wallet_controller.dart';
import 'package:driver/models/order_model.dart';

import 'package:driver/utils/translation_notifier.dart';
import 'package:driver/widget/translated_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:driver/app/withdraw_method_setup_screens/payout_khaata_screen.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/models/wallet_transaction_model.dart';
import 'package:driver/models/withdrawal_model.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/themes/round_button_fill.dart';
import 'package:driver/themes/text_field_widget.dart';
import 'package:driver/utils/dark_theme_provider.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:driver/widget/my_separator.dart';

/// 25 Oct 2026: server ke purane Hinglish note screen par English mein
/// (earnings.js / cancelSettlement.js / doorQr ab English hi likhte hain, par
/// purani entries Firestore mein waise hi padi hain). Baaki note jaise ke taise.
String walletNoteEnglish(String? note) {
  final n = (note ?? '').trim();
  if (n.startsWith('COD order ka paisa kata')) return 'Cash order — collected from customer';
  if (n.startsWith('Order ki kamai jama hui')) return 'Order earning';
  if (n.startsWith('Darwaze par QR')) return 'Paid by QR at the door — earning added';
  if (n.startsWith('Cancel hua par trip')) return 'Cancelled order — delivery paid to you';
  return n;
}

class WalletScreen extends StatelessWidget {
  final bool? isAppBarShow;

  const WalletScreen({super.key, required this.isAppBarShow});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
        init: WalletController(),
        builder: (controller) {
          return Scaffold(
            appBar: isAppBarShow == true
                ? AppBar(
                    backgroundColor: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                    centerTitle: false,
                    iconTheme: IconThemeData(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, size: 20),
                    title: TranslatedText(
                      "Wallet",
                      style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontSize: 18, fontFamily: AppThemeData.medium),
                    ),
                  )
                : null,
            body: controller.isLoading.value
                ? Constant.loader()
                : Column(
                    children: [
                      // 16 Oct 2026: naya upar wala card (saaf home jaisa)
                      _hero(context, controller),
                      Expanded(
                        child: ValueListenableBuilder(
                            valueListenable: TranslationNotifier.refresh,
                            builder: (_, __, ___) {
                              return DefaultTabController(
                                length: 2,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    GuideTarget(id: 'wallet.tabs', child: TabBar(
                                      onTap: (value) {
                                        controller.selectedTabIndex.value = value;
                                      },
                                      tabAlignment: TabAlignment.start,
                                      labelStyle: const TextStyle(fontFamily: AppThemeData.semiBold),
                                      labelColor: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                                      unselectedLabelStyle: const TextStyle(fontFamily: AppThemeData.medium),
                                      unselectedLabelColor: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                      indicatorColor: AppThemeData.secondary300,
                                      indicatorWeight: 1,
                                      isScrollable: true,
                                      dividerColor: Colors.transparent,
                                      tabs: [
                                        // Tab(
                                        //   text: "Transaction History",
                                        // ),
                                        Tab(
                                          text: "Top up History".tr,
                                        ),
                                        Tab(
                                          text: "Withdrawal History".tr,
                                        ),
                                      ],
                                    )),
                                    Expanded(
                                      child: TabBarView(
                                        children: [
                                          // Padding(
                                          //   padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                          //   child: Column(
                                          //     crossAxisAlignment: CrossAxisAlignment.start,
                                          //     children: [
                                          //       SizedBox(
                                          //         width: 120,
                                          //         child: DropdownButtonFormField<String>(
                                          //             isExpanded: true,
                                          //             borderRadius: const BorderRadius.all(Radius.circular(0)),
                                          //             hint: TranslatedText(
                                          //               'Select zone',
                                          //               style: TextStyle(
                                          //                 fontSize: 14,
                                          //                 color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey700,
                                          //                 fontFamily: AppThemeData.regular,
                                          //               ),
                                          //             ),
                                          //             decoration: InputDecoration(
                                          //               errorStyle: const TextStyle(color: Colors.red),
                                          //               isDense: true,
                                          //               filled: true,
                                          //               fillColor: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                          //               disabledBorder: UnderlineInputBorder(
                                          //                 borderRadius: const BorderRadius.all(Radius.circular(400)),
                                          //                 borderSide: BorderSide(color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50, width: 1),
                                          //               ),
                                          //               focusedBorder: OutlineInputBorder(
                                          //                 borderRadius: const BorderRadius.all(Radius.circular(400)),
                                          //                 borderSide: BorderSide(color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300, width: 1),
                                          //               ),
                                          //               enabledBorder: OutlineInputBorder(
                                          //                 borderRadius: const BorderRadius.all(Radius.circular(400)),
                                          //                 borderSide: BorderSide(color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50, width: 1),
                                          //               ),
                                          //               errorBorder: OutlineInputBorder(
                                          //                 borderRadius: const BorderRadius.all(Radius.circular(400)),
                                          //                 borderSide: BorderSide(color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50, width: 1),
                                          //               ),
                                          //               border: OutlineInputBorder(
                                          //                 borderRadius: const BorderRadius.all(Radius.circular(400)),
                                          //                 borderSide: BorderSide(color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50, width: 1),
                                          //               ),
                                          //             ),
                                          //             initialValue: controller.selectedDropDownValue.value,
                                          //             onChanged: (value) {
                                          //               controller.selectedDropDownValue.value = value!;
                                          //               controller.update();
                                          //             },
                                          //             style: TextStyle(fontSize: 14, color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontFamily: AppThemeData.medium),
                                          //             items: controller.dropdownValue.map((item) {
                                          //               return DropdownMenuItem<String>(
                                          //                 value: item,
                                          //                 child: TranslatedText(item.toString()),
                                          //               );
                                          //             }).toList()),
                                          //       ),
                                          //       const SizedBox(
                                          //         height: 10,
                                          //       ),
                                          //       Expanded(
                                          //         child: Container(
                                          //           decoration: ShapeDecoration(
                                          //             color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                          //             shape: RoundedRectangleBorder(
                                          //               borderRadius: BorderRadius.circular(12),
                                          //             ),
                                          //           ),
                                          //           child: Padding(
                                          //             padding: const EdgeInsets.all(8.0),
                                          //             child: transactionCardForOrder(
                                          //               themeChange,
                                          //               controller.selectedDropDownValue.value == "Daily"
                                          //                   ? controller.dailyEarningList
                                          //                   : controller.selectedDropDownValue.value == "Monthly"
                                          //                       ? controller.monthlyEarningList
                                          //                       : controller.yearlyEarningList,
                                          //             ),
                                          //           ),
                                          //         ),
                                          //       )
                                          //     ],
                                          //   ),
                                          // ),
                                          controller.walletTopTransactionList.isEmpty
                                              ? Constant.showEmptyView(message: "Transaction history not found")
                                              : Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                                  child: Container(
                                                    decoration: ShapeDecoration(
                                                      color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(12),
                                                      ),
                                                    ),
                                                    child: Padding(
                                                      padding: const EdgeInsets.all(8.0),
                                                      child: ListView.separated(
                                                        padding: EdgeInsets.zero,
                                                        shrinkWrap: true,
                                                        itemCount: controller.walletTopTransactionList.length,
                                                        itemBuilder: (context, index) {
                                                          WalletTransactionModel walletTractionModel = controller.walletTopTransactionList[index];
                                                          return transactionCard(controller, themeChange, walletTractionModel);
                                                        },
                                                        separatorBuilder: (BuildContext context, int index) {
                                                          return Padding(
                                                            padding: const EdgeInsets.symmetric(vertical: 5),
                                                            child: MySeparator(color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                          controller.withdrawalList.isEmpty
                                              ? Constant.showEmptyView(message: "Withdrawal history not found")
                                              : Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                                  child: Container(
                                                    decoration: ShapeDecoration(
                                                      color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                                      shape: RoundedRectangleBorder(
                                                        borderRadius: BorderRadius.circular(12),
                                                      ),
                                                    ),
                                                    child: Padding(
                                                      padding: const EdgeInsets.all(8.0),
                                                      child: ListView.separated(
                                                        padding: EdgeInsets.zero,
                                                        shrinkWrap: true,
                                                        itemCount: controller.withdrawalList.length,
                                                        itemBuilder: (context, index) {
                                                          WithdrawalModel walletTractionModel = controller.withdrawalList[index];
                                                          return transactionCardWithdrawal(controller, themeChange, walletTractionModel);
                                                        },
                                                        separatorBuilder: (BuildContext context, int index) {
                                                          return Padding(
                                                            padding: const EdgeInsets.symmetric(vertical: 5),
                                                            child: MySeparator(color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                        ],
                                      ),
                                    )
                                  ],
                                ),
                              );
                            }),
                      ),
                    ],
                  ),
          );
        });
  }

  Future withdrawalCardBottomSheet(BuildContext context, WalletController controller) {
    return showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        isDismissible: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(30),
          ),
        ),
        clipBehavior: Clip.antiAliasWithSaveLayer,
        builder: (context) => FractionallySizedBox(
              heightFactor: 0.8,
              child: StatefulBuilder(builder: (context1, setState) {
                final themeChange = Provider.of<DarkThemeProvider>(context);
                return Obx(
                  () => Scaffold(
                    body: SingleChildScrollView(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TranslatedText(
                                      "Withdrawal",
                                      style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800, fontSize: 18, fontFamily: AppThemeData.semiBold),
                                    ),
                                  ),
                                  InkWell(
                                      onTap: () {
                                        Get.back();
                                      },
                                      child: const Icon(Icons.close)),
                                ],
                              ),
                            ),
                            TextFieldWidget(
                              title: 'Withdrawal amount',
                              controller: controller.amountTextFieldController.value,
                              hintText: 'Enter withdrawal amount',
                              textInputType: const TextInputType.numberWithOptions(signed: true, decimal: true),
                              textInputAction: TextInputAction.done,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(RegExp('[0-9]')),
                              ],
                              prefix: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                                child: TranslatedText(
                                  "${Constant.currencyModel!.symbol}",
                                  style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontFamily: AppThemeData.semiBold, fontSize: 18),
                                ),
                              ),
                            ),
                            TextFieldWidget(
                              title: 'Notes',
                              controller: controller.noteTextFieldController.value,
                              hintText: 'Add Notes',
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: TranslatedText(
                                "Select Withdraw Method",
                                style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800, fontSize: 16, fontFamily: AppThemeData.medium),
                              ),
                            ),
                            Container(
                              decoration: BoxDecoration(borderRadius: const BorderRadius.all(Radius.circular(20)), color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                child: Column(
                                  children: [
                                    Constant.userModel!.userBankDetails == null || Constant.userModel!.userBankDetails!.accountNumber.isEmpty
                                        ? const SizedBox()
                                        : InkWell(
                                            onTap: () {
                                              controller.selectedValue.value = 0;
                                            },
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 50,
                                                  height: 50,
                                                  decoration: ShapeDecoration(
                                                    shape: RoundedRectangleBorder(
                                                      side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets.all(10),
                                                    child: SvgPicture.asset("assets/icons/ic_building_four.svg"),
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: 10,
                                                ),
                                                Expanded(
                                                  child: TranslatedText(
                                                    "Bank Transfer",
                                                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontSize: 16, fontFamily: AppThemeData.medium),
                                                  ),
                                                ),
                                                Radio(
                                                  value: 0,
                                                  groupValue: controller.selectedValue.value,
                                                  activeColor: AppThemeData.secondary300,
                                                  onChanged: (value) {
                                                    controller.selectedValue.value = value!;
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                    const SizedBox(
                                      height: 10,
                                    ),
                                    controller.withdrawMethodModel.value.flutterWave == null || (controller.flutterWaveModel.value.isWithdrawEnabled == false)
                                        ? const SizedBox()
                                        : InkWell(
                                            onTap: () {
                                              controller.selectedValue.value = 1;
                                            },
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 50,
                                                  height: 50,
                                                  decoration: ShapeDecoration(
                                                    shape: RoundedRectangleBorder(
                                                      side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets.all(10),
                                                    child: Image.asset("assets/images/flutterwave.png"),
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: 10,
                                                ),
                                                Expanded(
                                                  child: TranslatedText(
                                                    "Flutter wave",
                                                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontSize: 16, fontFamily: AppThemeData.medium),
                                                  ),
                                                ),
                                                Radio(
                                                  value: 1,
                                                  groupValue: controller.selectedValue.value,
                                                  activeColor: AppThemeData.secondary300,
                                                  onChanged: (value) {
                                                    controller.selectedValue.value = value!;
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                    const SizedBox(
                                      height: 10,
                                    ),
                                    controller.withdrawMethodModel.value.paypal == null || (controller.payPalModel.value.isWithdrawEnabled == false)
                                        ? const SizedBox()
                                        : InkWell(
                                            onTap: () {
                                              controller.selectedValue.value = 2;
                                            },
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 50,
                                                  height: 50,
                                                  decoration: ShapeDecoration(
                                                    shape: RoundedRectangleBorder(
                                                      side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets.all(10),
                                                    child: Image.asset("assets/images/paypal.png"),
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: 10,
                                                ),
                                                Expanded(
                                                  child: TranslatedText(
                                                    "PayPal",
                                                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontSize: 16, fontFamily: AppThemeData.medium),
                                                  ),
                                                ),
                                                Radio(
                                                  value: 2,
                                                  groupValue: controller.selectedValue.value,
                                                  activeColor: AppThemeData.secondary300,
                                                  onChanged: (value) {
                                                    controller.selectedValue.value = value!;
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                    const SizedBox(
                                      height: 10,
                                    ),
                                    controller.withdrawMethodModel.value.razorpay == null || (controller.razorPayModel.value.isWithdrawEnabled == false)
                                        ? const SizedBox()
                                        : InkWell(
                                            onTap: () {
                                              controller.selectedValue.value = 3;
                                            },
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 50,
                                                  height: 50,
                                                  decoration: ShapeDecoration(
                                                    shape: RoundedRectangleBorder(
                                                      side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets.all(10),
                                                    child: Image.asset("assets/images/razorpay.png"),
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: 10,
                                                ),
                                                Expanded(
                                                  child: TranslatedText(
                                                    "RazorPay",
                                                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontSize: 16, fontFamily: AppThemeData.medium),
                                                  ),
                                                ),
                                                Radio(
                                                  value: 3,
                                                  groupValue: controller.selectedValue.value,
                                                  activeColor: AppThemeData.secondary300,
                                                  onChanged: (value) {
                                                    controller.selectedValue.value = value!;
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                    const SizedBox(
                                      height: 10,
                                    ),
                                    controller.withdrawMethodModel.value.stripe == null || (controller.stripeModel.value.isWithdrawEnabled == false)
                                        ? const SizedBox()
                                        : InkWell(
                                            onTap: () {
                                              controller.selectedValue.value = 4;
                                            },
                                            child: Row(
                                              children: [
                                                Container(
                                                  width: 50,
                                                  height: 50,
                                                  decoration: ShapeDecoration(
                                                    shape: RoundedRectangleBorder(
                                                      side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                      borderRadius: BorderRadius.circular(8),
                                                    ),
                                                  ),
                                                  child: Padding(
                                                    padding: const EdgeInsets.all(10),
                                                    child: Image.asset("assets/images/stripe.png"),
                                                  ),
                                                ),
                                                const SizedBox(
                                                  width: 10,
                                                ),
                                                Expanded(
                                                  child: TranslatedText(
                                                    "Stripe",
                                                    style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, fontSize: 16, fontFamily: AppThemeData.medium),
                                                  ),
                                                ),
                                                Radio(
                                                  value: 4,
                                                  groupValue: controller.selectedValue.value,
                                                  activeColor: AppThemeData.secondary300,
                                                  onChanged: (value) {
                                                    controller.selectedValue.value = value!;
                                                  },
                                                ),
                                              ],
                                            ),
                                          ),
                                  ],
                                ),
                              ),
                            )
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
                          title: "Withdraw",
                          height: 5.5,
                          color: AppThemeData.driverApp300,
                          textColor: AppThemeData.grey50,
                          fontSizes: 16,
                          onPress: () async {
                            if (controller.amountTextFieldController.value.text.isEmpty) {
                              ShowToastDialog.showToast("Please enter amount");
                            } else if (double.parse(Constant.minimumAmountToWithdrawal) > double.parse(controller.amountTextFieldController.value.text)) {
                              ShowToastDialog.showToast("${'Withdraw amount must be greater or equal to'.tr} ${Constant.amountShow(amount: Constant.minimumAmountToWithdrawal)}");
                            } else {
                              if (controller.isWithdrawBTnEnabled.value == true) {
                                controller.isWithdrawBTnEnabled.value = false;
                                WithdrawalModel withdrawHistory = WithdrawalModel(
                                  amount: controller.amountTextFieldController.value.text,
                                  driverID: controller.userModel.value.id,
                                  paymentStatus: "Pending",
                                  paidDate: Timestamp.now(),
                                  id: Constant.getUuid(),
                                  note: controller.noteTextFieldController.value.text,
                                  withdrawMethod: controller.selectedValue.value == 0
                                      ? "bank"
                                      : controller.selectedValue.value == 1
                                          ? "flutterwave"
                                          : controller.selectedValue.value == 2
                                              ? "paypal"
                                              : controller.selectedValue.value == 3
                                                  ? "razorpay"
                                                  : "stripe",
                                );
                                // ============================================
                                //  23 Aug 2026 — ab SERVER se, ek hi baar mein
                                // --------------------------------------------
                                //  PEHLE yahan do alag kaam hote the:
                                //
                                //    withdrawWalletAmount(...)  -> driver_payouts
                                //    updateUserWallet("-100")   -> wallet_amount
                                //
                                //  Pehla kaam niyam ki wajah se rok diya jaata
                                //  hai, par uski galti `catchError` nigal jaata
                                //  tha aur uska jawab kabhi jaancha hi nahi
                                //  jaata tha. Isliye request bane bina hi
                                //  **balance kat jaata tha** — driver ka paisa
                                //  gaayab (23 Aug ko sach mein hua).
                                //
                                //  Ab server ka `driverWithdrawRequest` teeno
                                //  kaam EK transaction mein karta hai: balance
                                //  ghatana, request banana, history mein entry.
                                //  Kuch bhi fail ho to paisa katta hi nahi.
                                // ============================================
                                await controller.serverWithdrawRequest(withdrawHistory);
                                controller.isWithdrawBTnEnabled.value = true;
                              }
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ));
  }

  InkWell transactionCardWithdrawal(WalletController controller, themeChange, WithdrawalModel transactionModel) {
    return InkWell(
      onTap: () async {},
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Container(
              decoration: ShapeDecoration(
                shape: RoundedRectangleBorder(
                  side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: SvgPicture.asset(
                  "assets/icons/ic_debit.svg",
                  height: 16,
                  width: 16,
                ),
              ),
            ),
            const SizedBox(
              width: 10,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            TranslatedText(
                              walletNoteEnglish(transactionModel.note),
                              style: TextStyle(
                                fontSize: 16,
                                fontFamily: AppThemeData.semiBold,
                                fontWeight: FontWeight.w600,
                                color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                              ),
                            ),
                            TranslatedText(
                              "(${transactionModel.withdrawMethod!.capitalizeString()})",
                              style: TextStyle(
                                fontSize: 14,
                                fontFamily: AppThemeData.medium,
                                fontWeight: FontWeight.w600,
                                color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        "-${Constant.amountShow(amount: (double.tryParse('${transactionModel.amount ?? 0}') ?? 0).abs().toString())}",
                        style: const TextStyle(
                          fontSize: 16,
                          fontFamily: AppThemeData.medium,
                          color: AppThemeData.danger300,
                        ),
                      )
                    ],
                  ),
                  const SizedBox(
                    height: 2,
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TranslatedText(
                          transactionModel.paymentStatus.toString(),
                          style: TextStyle(
                            fontSize: 14,
                            fontFamily: AppThemeData.semiBold,
                            fontWeight: FontWeight.w600,
                            color: transactionModel.paymentStatus == "Success"
                                ? AppThemeData.success400
                                : transactionModel.paymentStatus == "Pending"
                                    ? AppThemeData.driverApp300
                                    : AppThemeData.danger300,
                          ),
                        ),
                      ),
                      TranslatedText(
                        Constant.timestampToDateTime(transactionModel.paidDate!),
                        style: TextStyle(fontSize: 12, fontFamily: AppThemeData.medium, fontWeight: FontWeight.w500, color: themeChange.getThem() ? AppThemeData.grey200 : AppThemeData.grey700),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Widget transactionCardForOrder(themeChange, List<OrderModel> list) {
  //   return list.isEmpty
  //       ? Constant.showEmptyView(message: "Transaction history not found")
  //       : ListView.separated(
  //           padding: EdgeInsets.zero,
  //           shrinkWrap: true,
  //           itemCount: list.length,
  //           itemBuilder: (context, index) {
  //             OrderModel walletTractionModel = list[index];
  //
  //             double amount = 0;
  //             if (walletTractionModel.deliveryCharge != null && walletTractionModel.deliveryCharge!.isNotEmpty) {
  //               amount += double.parse(walletTractionModel.deliveryCharge!);
  //             }
  //
  //             if (walletTractionModel.tipAmount != null && walletTractionModel.tipAmount!.isNotEmpty) {
  //               amount += double.parse(walletTractionModel.tipAmount!);
  //             }
  //             double totalAmount = 0.0;
  //             if (walletTractionModel.paymentMethod == 'cod') {
  //               double subTotal = 0.0;
  //               double specialDiscountAmount = 0.0;
  //               double taxAmount = 0.0;
  //
  //               for (var element in walletTractionModel.products!) {
  //                 if (double.parse(element.discountPrice.toString()) <= 0) {
  //                   subTotal = subTotal +
  //                       double.parse(element.price.toString()) * double.parse(element.quantity.toString()) +
  //                       (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
  //                 } else {
  //                   subTotal = subTotal +
  //                       double.parse(element.discountPrice.toString()) * double.parse(element.quantity.toString()) +
  //                       (double.parse(element.extrasPrice.toString()) * double.parse(element.quantity.toString()));
  //                 }
  //               }
  //
  //               if (walletTractionModel.specialDiscount != null && walletTractionModel.specialDiscount!['special_discount'] != null) {
  //                 specialDiscountAmount = double.parse(walletTractionModel.specialDiscount!['special_discount'].toString());
  //               }
  //
  //               if (walletTractionModel.taxSetting != null) {
  //                 for (var element in walletTractionModel.taxSetting!) {
  //                   taxAmount = taxAmount + Constant.calculateTax(amount: (subTotal - double.parse(walletTractionModel.discount.toString()) - specialDiscountAmount).toString(), taxModel: element);
  //                 }
  //               }
  //
  //               totalAmount = (subTotal - double.parse(walletTractionModel.discount.toString()) - specialDiscountAmount) + taxAmount;
  //             }
  //
  //             return Column(
  //               children: [
  //                 Padding(
  //                   padding: const EdgeInsets.symmetric(vertical: 5),
  //                   child: Row(
  //                     children: [
  //                       Container(
  //                         decoration: ShapeDecoration(
  //                           shape: RoundedRectangleBorder(
  //                             side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100),
  //                             borderRadius: BorderRadius.circular(8),
  //                           ),
  //                         ),
  //                         child: Padding(
  //                           padding: const EdgeInsets.all(16),
  //                           child: SvgPicture.asset(
  //                             "assets/icons/ic_credit.svg",
  //                             height: 16,
  //                             width: 16,
  //                           ),
  //                         ),
  //                       ),
  //                       const SizedBox(
  //                         width: 10,
  //                       ),
  //                       Expanded(
  //                         child: Column(
  //                           crossAxisAlignment: CrossAxisAlignment.start,
  //                           children: [
  //                             Row(
  //                               children: [
  //                                 Expanded(
  //                                   child: TranslatedText(
  //                                     walletTractionModel.isFreeDelivery == true ? "Delivery charge paid by admin".tr : "Delivery charge paid by customer",
  //                                     style: TextStyle(
  //                                       fontSize: 16,
  //                                       fontFamily: AppThemeData.semiBold,
  //                                       fontWeight: FontWeight.w600,
  //                                       color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
  //                                     ),
  //                                   ),
  //                                 ),
  //                                 TranslatedText(
  //                                   Constant.amountShow(amount: amount.toString()),
  //                                   style: const TextStyle(
  //                                     fontSize: 16,
  //                                     fontFamily: AppThemeData.medium,
  //                                     color: AppThemeData.success400,
  //                                   ),
  //                                 )
  //                               ],
  //                             ),
  //                             const SizedBox(
  //                               height: 2,
  //                             ),
  //                             Row(
  //                               mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //                               children: [
  //                                 TranslatedText(
  //                                   Constant.timestampToDateTime(walletTractionModel.createdAt!),
  //                                   style: TextStyle(
  //                                       fontSize: 12, fontFamily: AppThemeData.medium, fontWeight: FontWeight.w500, color: themeChange.getThem() ? AppThemeData.grey200 : AppThemeData.grey700),
  //                                 ),
  //                                 if (walletTractionModel.paymentMethod == 'cod' && walletTractionModel.isFreeDelivery == false)
  //                                   TranslatedText(
  //                                     '(${"Cash"})',
  //                                     style: const TextStyle(
  //                                       fontSize: 14,
  //                                       fontFamily: AppThemeData.medium,
  //                                       color: AppThemeData.success400,
  //                                     ),
  //                                   )
  //                               ],
  //                             ),
  //                           ],
  //                         ),
  //                       ),
  //                     ],
  //                   ),
  //                 ),
  //                 if (walletTractionModel.paymentMethod == 'cod')
  //                   Padding(
  //                     padding: const EdgeInsets.symmetric(vertical: 5),
  //                     child: Row(
  //                       children: [
  //                         Container(
  //                           decoration: ShapeDecoration(
  //                             shape: RoundedRectangleBorder(
  //                               side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100),
  //                               borderRadius: BorderRadius.circular(8),
  //                             ),
  //                           ),
  //                           child: Padding(
  //                             padding: const EdgeInsets.all(16),
  //                             child: SvgPicture.asset(
  //                               "assets/icons/ic_debit.svg",
  //                               height: 16,
  //                               width: 16,
  //                             ),
  //                           ),
  //                         ),
  //                         const SizedBox(
  //                           width: 10,
  //                         ),
  //                         Expanded(
  //                           child: Column(
  //                             crossAxisAlignment: CrossAxisAlignment.start,
  //                             children: [
  //                               Row(
  //                                 children: [
  //                                   Expanded(
  //                                     child: TranslatedText(
  //                                       "COD restaurant payment\n(driver settlement)",
  //                                       style: TextStyle(
  //                                         fontSize: 16,
  //                                         fontFamily: AppThemeData.semiBold,
  //                                         fontWeight: FontWeight.w600,
  //                                         color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
  //                                       ),
  //                                     ),
  //                                   ),
  //                                   TranslatedText(
  //                                     Constant.amountShow(amount: totalAmount.toString()),
  //                                     style: const TextStyle(
  //                                       fontSize: 16,
  //                                       fontFamily: AppThemeData.medium,
  //                                       color: AppThemeData.danger300,
  //                                     ),
  //                                   )
  //                                 ],
  //                               ),
  //                               const SizedBox(
  //                                 height: 2,
  //                               ),
  //                               TranslatedText(
  //                                 Constant.timestampToDateTime(walletTractionModel.createdAt!),
  //                                 style:
  //                                     TextStyle(fontSize: 12, fontFamily: AppThemeData.medium, fontWeight: FontWeight.w500, color: themeChange.getThem() ? AppThemeData.grey200 : AppThemeData.grey700),
  //                               ),
  //                             ],
  //                           ),
  //                         ),
  //                       ],
  //                     ),
  //                   ),
  //               ],
  //             );
  //           },
  //           separatorBuilder: (BuildContext context, int index) {
  //             return Padding(
  //               padding: const EdgeInsets.symmetric(vertical: 5),
  //               child: MySeparator(color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
  //             );
  //           },
  //         );
  // }

  // ---------------------------------------------------------------------------
  //  16 Oct 2026: naya upar wala card + saaf line
  //  BUG theek: kata hua paisa pehle se MINUS mein jama hota hai, upar se "-"
  //  aur lagta tha — "-₹-281.00" dikhta tha. Ab nishaan (+/-) alag, rakam abs.
  // ---------------------------------------------------------------------------
  // 25 Oct 2026: kamai aur cash ka poora niyam ek jagah, saadi English mein.
  // 90% wala hissa server ke earnings.js AFFILIATE_HISSA se milna chahiye.
  void _kaiseChaltaHai() {
    final min = double.tryParse(Constant.minimumDepositToRideAccept) ?? 0;
    Widget line(IconData ic, String s) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(ic, color: const Color(0xFFE8620C), size: 22),
            const SizedBox(width: 10),
            Expanded(child: Text(s, style: const TextStyle(fontSize: 15, height: 1.35, color: Color(0xFF14213A), fontFamily: AppThemeData.medium))),
          ]),
        );
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('How your wallet works', style: TextStyle(fontSize: 20, fontFamily: AppThemeData.black, color: Color(0xFF14213A))),
            const SizedBox(height: 14),
            line(Icons.currency_rupee_rounded, 'On every order you earn 90% of the delivery charge + 100% of the tip.'),
            line(Icons.phone_android_rounded, 'Customer paid online: your earning is added to your wallet.'),
            line(Icons.payments_outlined, 'Customer paid cash: you collect the full bill. Keep your earning; the rest is company money, so your wallet shows it in minus.'),
            line(Icons.store_mall_directory_outlined, 'Pay that money online from the app — tap Pay / Top up. Your wallet goes back to ₹0.'),
            if (min < 0) line(Icons.block_rounded, 'If you owe more than ${Constant.amountShow(amount: min.abs().toString())}, new orders stop until you pay.'),
            line(Icons.account_balance_rounded, 'Wallet in plus? Tap Withdraw and the money is sent to your bank.'),
            const SizedBox(height: 4),
            TextButton.icon(
              onPressed: () => Constant.makePhoneCall(NayaPartner.helpline),
              icon: const Icon(Icons.call_rounded, size: 18),
              label: const Text('Questions? Call the office'),
            ),
          ]),
        ),
      ),
      isScrollControlled: true,
    );
  }

  Widget _hero(BuildContext context, WalletController controller) {
    final w = double.tryParse('${controller.userModel.value.walletAmount ?? 0}') ?? 0;
    final karz = w < 0;
    void nikalo() {
      if ((Constant.userModel!.userBankDetails != null && Constant.userModel!.userBankDetails!.accountNumber.isNotEmpty) ||
          controller.withdrawMethodModel.value.id != null) {
        controller.amountTextFieldController.value.text = '';
        controller.noteTextFieldController.value.text = '';
        withdrawalCardBottomSheet(context, controller);
      } else {
        ShowToastDialog.showToast("Please enter payment method");
      }
    }

    Widget btn(IconData ic, String s, VoidCallback tap, {bool mukhya = false}) => Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: tap,
            child: Container(
              height: 64,
              decoration: BoxDecoration(
                color: mukhya ? const Color(0xFFFFB347) : Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(ic, color: mukhya ? const Color(0xFF14213A) : Colors.white, size: 22),
                const SizedBox(height: 3),
                Text(s, style: TextStyle(fontSize: 12.5, fontFamily: AppThemeData.extraBold, color: mukhya ? const Color(0xFF14213A) : Colors.white)),
              ]),
            ),
          ),
        );

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0E1830), Color(0xFF1C2E57), Color(0xFF2B2160)]),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Wallet balance', style: TextStyle(fontSize: 13, fontFamily: AppThemeData.semiBold, color: Colors.white.withValues(alpha: 0.7))),
          const SizedBox(height: 2),
          Text(
            '${karz ? '-' : ''}${Constant.amountShow(amount: w.abs().toString())}',
            maxLines: 1,
            style: TextStyle(fontSize: 36, fontFamily: AppThemeData.black, color: karz ? const Color(0xFFFF8A80) : Colors.white),
          ),
          Text(
            karz ? 'You have to pay this to the company' : (w > 0 ? 'Company will pay you this' : 'All settled'),
            style: TextStyle(fontSize: 13, fontFamily: AppThemeData.semiBold, color: Colors.white.withValues(alpha: 0.75)),
          ),
          // 25 Oct 2026: naya rider minus dekh kar ghabra jaata tha — cash ka
          // niyam pehle sirf Hindi aawaz wali guide mein tha, screen par nahi
          if (karz)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text('This is customer cash you collected. Tap Pay / Top up to pay it online.',
                  style: TextStyle(fontSize: 12.5, fontFamily: AppThemeData.medium, color: Colors.white.withValues(alpha: 0.75))),
            ),
          const SizedBox(height: 6),
          InkWell(
            onTap: () => _kaiseChaltaHai(),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.info_outline_rounded, color: Color(0xFFFFC21A), size: 17),
                SizedBox(width: 5),
                Text('How does my wallet work?',
                    style: TextStyle(fontSize: 13, fontFamily: AppThemeData.bold, color: Color(0xFFFFC21A), decoration: TextDecoration.underline, decorationColor: Color(0xFFFFC21A))),
              ]),
            ),
          ),
          // 16 Dec 2026: auto payout ka bank khaata (dukaan ke apne driver ka nahi)
          if ((Constant.userModel?.vendorID ?? '').isEmpty)
            InkWell(
              onTap: () => Get.to(() => const PayoutKhaataScreen()),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.account_balance_outlined, color: Colors.white, size: 17),
                  SizedBox(width: 5),
                  Text('Payout bank account', style: TextStyle(fontSize: 13, fontFamily: AppThemeData.bold, color: Colors.white, decoration: TextDecoration.underline, decorationColor: Colors.white)),
                ]),
              ),
            ),
          const SizedBox(height: 10),
          Row(children: [
            btn(Icons.add_card_rounded, 'Pay / Top up', () => Get.to(const PaymentListScreen()), mukhya: true),
            const SizedBox(width: 8),
            GuideTarget(id: 'wallet.withdraw', child: btn(Icons.account_balance_rounded, 'Withdraw', nikalo)),
            const SizedBox(width: 8),
            GuideTarget(id: 'wallet.kharcha', child: btn(Icons.receipt_long_rounded, 'Cash spent', () => Get.to(() => const KharchaScreen()))),
          ]),
        ]),
      ),
    );
  }

  InkWell transactionCard(WalletController controller, themeChange, WalletTransactionModel transactionModel) {
    final amt = double.tryParse('${transactionModel.amount ?? 0}') ?? 0;
    final jama = transactionModel.isTopup == true && amt >= 0;
    final rang = jama ? AppThemeData.success400 : AppThemeData.danger300;
    return InkWell(
      onTap: () async {
        if (transactionModel.orderId != null && transactionModel.orderId?.isNotEmpty == true) {
          OrderModel? orderModel = await FireStoreUtils.getOrderById(transactionModel.orderId!);
          Get.to(const OrderDetailsScreen(), arguments: {"orderModel": orderModel});
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: rang.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
            child: Icon(jama ? Icons.south_west_rounded : Icons.north_east_rounded, color: rang, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                walletNoteEnglish(transactionModel.note),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 14.5, fontFamily: AppThemeData.bold, color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800),
              ),
              const SizedBox(height: 2),
              Text(
                Constant.timestampToDateTime(transactionModel.date!),
                style: TextStyle(fontSize: 12, fontFamily: AppThemeData.medium, color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Text(
            '${jama ? '+' : '-'}${Constant.amountShow(amount: amt.abs().toString())}',
            style: TextStyle(fontSize: 15.5, fontFamily: AppThemeData.black, color: rang),
          ),
        ]),
      ),
    );
  }
}
