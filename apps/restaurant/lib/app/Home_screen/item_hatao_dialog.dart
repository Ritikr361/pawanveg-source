// ============================================================================
//  "KOI ITEM NAHI HAI?" — 2 Sep 2026
// ----------------------------------------------------------------------------
//  SACHIN NE KYA KAHA (2 Sep 2026)
//
//  "Grahak ne 10 chapati, 1 matar paneer, 1 raita mangaya — par unme se koi
//   ek-do item available nahi hote, to store ko POORA order cancel karna
//   padta hai."
//
//  Poora order cancel karne ka matlab: baaki 2 item ka dhandha bhi gaya,
//  grahak ka poora khana gaya, aur order fail ki ginti mein chala gaya.
//  Jabki sirf ek cheez nahi thi.
//
//  Ab dukaan yahan se wo item nikal sakti hai aur baaki order aage badh jaata
//  hai. Grahak ko naya total bata diya jaata hai — pasand na aaye to wo apne
//  app se khud cancel kar sakta hai (ye suvidha pehle se hai).
//
// ----------------------------------------------------------------------------
//  🔴 YAHAN SE RAKAM KA KOI HISAAB NAHI HOTA — YE JAAN-BOOJH KAR HAI
//
//  Ye screen sirf itna likhti hai ki **kaun se item nahi hain** (`itemHatao`).
//  Naya total server banata hai — `functions/products/orderItemRemoval.js`.
//
//  Do wajah:
//    1. Poore order ka jod (subtotal, chhoot ka ratio, teen-chaar tarah ka
//       tax, packaging, platform fee, delivery) `customer/constant.dart` ke
//       `totalAmountData` mein hai. Use dukaan ke app mein dobara likhte to
//       do jagah do hisaab ho jaate — aur kabhi na kabhi alag ho jaate. Yahi
//       galti se bachne ke liye `refund.js` bhi rakam dobara hisaab nahi
//       karta.
//    2. Is app ko paise ka koi field likhne ki ijaazat hai hi nahi (17 Aug
//       2026 ka niyam). `totalAmount` badalna paise ka kaam hai.
//
//  ⚠️ Yahan kabhi `totalAmount` mat likhna. Naya hisaab chahiye to Cloud
//     Function mein jodo.
// ============================================================================

import 'package:restaurant/guide/guides.dart';
import 'package:restaurant/guide/guide_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:flutter/material.dart';
import 'package:restaurant/constant/collection_name.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/models/order_model.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/themes/round_button_fill.dart';
import 'package:restaurant/widget/translated_text.dart';

class ItemHataoDialog extends StatefulWidget {
  final OrderModel orderModel;
  final bool andhera;

  const ItemHataoDialog({super.key, required this.orderModel, required this.andhera});

  @override
  State<ItemHataoDialog> createState() => _ItemHataoDialogState();
}

class _ItemHataoDialogState extends State<ItemHataoDialog> {
  /// Jin item par nishaan laga hai — cart line ka `id`
  final Set<String> chune = {};
  bool bhejRaha = false;

  @override
  Widget build(BuildContext context) {
    final andhera = widget.andhera;
    final saamaan = widget.orderModel.products ?? [];

    // Saare item hata dene ka matlab hai order hi cancel — us haalat mein
    // "Reject" hi sahi kaam hai, isliye yahan se rok dete hain.
    final sabChuneHue = chune.length >= saamaan.length;

    return GuideAuto(guide: Guides.itemHatao, child: AlertDialog(
      backgroundColor: andhera ? AppThemeData.grey900 : AppThemeData.grey50,
      title: TranslatedText(
        "Which item is unavailable?",
        style: TextStyle(
          fontFamily: AppThemeData.semiBold,
          fontSize: 17,
          color: andhera ? AppThemeData.grey50 : AppThemeData.grey900,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TranslatedText(
              "Tick whatever you do not have today. It will be removed from the order and the "
              "rest of the order will go ahead. The customer will be told the new total.",
              style: TextStyle(
                fontFamily: AppThemeData.regular,
                fontSize: 13,
                height: 1.4,
                color: andhera ? AppThemeData.grey300 : AppThemeData.grey600,
              ),
            ),
            const SizedBox(height: 12),
            ...saamaan.map((p) {
              final id = p.id ?? '';
              final laga = chune.contains(id);
              return GuideTarget(id: 'hatao.list', child: CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                value: laga,
                activeColor: AppThemeData.danger300,
                onChanged: bhejRaha
                    ? null
                    : (v) => setState(() {
                          if (v == true) {
                            chune.add(id);
                          } else {
                            chune.remove(id);
                          }
                        }),
                title: Text(
                  "${p.quantity}x ${p.name}",
                  style: TextStyle(
                    fontFamily: AppThemeData.medium,
                    fontSize: 15,
                    color: andhera ? AppThemeData.grey100 : AppThemeData.grey800,
                    decoration: laga ? TextDecoration.lineThrough : TextDecoration.none,
                  ),
                ),
                subtitle: Text(
                  Constant.amountShow(
                    amount: (((double.tryParse(p.discountPrice ?? '0') ?? 0) > 0
                                ? (double.tryParse(p.discountPrice ?? '0') ?? 0)
                                : (double.tryParse(p.price ?? '0') ?? 0)) *
                            (double.tryParse(p.quantity.toString()) ?? 0))
                        .toString(),
                  ),
                  style: const TextStyle(
                    fontFamily: AppThemeData.regular,
                    fontSize: 12,
                    color: AppThemeData.grey500,
                  ),
                ),
              ));
            }),
            if (sabChuneHue && saamaan.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: TranslatedText(
                  "If nothing is available, use 'Reject' instead. "
                  "The customer gets a full refund.",
                  style: const TextStyle(
                    fontFamily: AppThemeData.medium,
                    fontSize: 13,
                    height: 1.4,
                    color: AppThemeData.danger300,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: bhejRaha ? null : () => Navigator.pop(context),
          child: TranslatedText(
            "Cancel",
            style: TextStyle(
              fontFamily: AppThemeData.medium,
              color: andhera ? AppThemeData.grey300 : AppThemeData.grey600,
            ),
          ),
        ),
        SizedBox(
          width: 150,
          child: GuideTarget(id: 'hatao.ok', child: RoundedButtonFill(
            title: bhejRaha ? "Please wait..." : "Remove (${chune.length})",
            height: 5,
            color: AppThemeData.secondary300,
            textColor: AppThemeData.grey50,
            onPress: () async {
              if (bhejRaha) return;
              if (chune.isEmpty) {
                ShowToastDialog.showToast("Tick an item first");
                return;
              }
              if (sabChuneHue) {
                ShowToastDialog.showToast("If nothing is available, use 'Reject'");
                return;
              }
              await _bhejo();
            },
          )),
        ),
      ],
    ));
  }

  // --------------------------------------------------------------------------
  //  Sirf ek field likhta hai — `itemHatao`
  // --------------------------------------------------------------------------
  //  🔴 `updateOrder()` JAAN-BOOJH KAR NAHI use kiya. Wo poora order document
  //     dobara `.set()` karta hai, yaani us waqt app ke paas jo copy hai wahi
  //     server par likh jaati hai. Server ne beech mein naya `products` aur
  //     `totalAmount` likh diya ho to wo MIT jaata — aur grahak ko purana total
  //     dikhne lagta.
  //
  //     (Bilkul wahi jaal jo `updateUser()` mein tha: poora record likhne se
  //      beech mein aaya refund mit jaata tha. CLAUDE.md mein poori baat hai.)
  //
  //  Isliye yahan seedha ek field ka `update()` hai.
  Future<void> _bhejo() async {
    setState(() => bhejRaha = true);
    try {
      await FirebaseFirestore.instance
          .collection(CollectionName.restaurantOrders)
          .doc(widget.orderModel.id)
          .update({'itemHatao': chune.toList()});

      if (mounted) Navigator.pop(context, true);
      ShowToastDialog.showToast("Item removed. The customer will be informed.");
    } catch (e) {
      if (mounted) setState(() => bhejRaha = false);
      ShowToastDialog.showToast("Could not do it. Check your internet and try again.");
    }
  }
}

/// Naye order wale card se bulane ke liye
///
/// ============================================================================
///  🔴 YAHAN SE KUCH POP MAT KARNA — 2 Sep 2026 ko yahi galti ki thi
/// ----------------------------------------------------------------------------
///  Pehle yahan `Navigator.pop(context)` tha, ye soch kar ki naya order kisi
///  parde (bottom sheet / dialog) mein khulta hai aur use band karna hai.
///
///  **Wo galat tha.** `newOrderWidget()` home screen ki LIST ka ek card hai —
///  uske upar koi parda hai hi nahi. Isliye wo pop poore HOME SCREEN ko hata
///  deta tha aur **screen safed ho jaati thi**. Sachin ne pehli hi jaanch mein
///  pakda.
///
///  Kuch band karne ki zaroorat hai bhi nahi: order ki list Firestore ke live
///  stream par hai (`home_controller.dart` ka `getOrder()` -> `.snapshots()`),
///  isliye server ka likha naya `products` aur `totalAmount` card mein apne aap
///  aa jaata hai. Purani copy bachti hi nahi, isliye Accept par purana
///  `totalAmount` likhne ka khatra bhi nahi hai.
/// ============================================================================
Future<void> itemHataoKholo(BuildContext context, OrderModel orderModel, bool andhera) async {
  await showDialog<bool>(
    context: context,
    builder: (_) => ItemHataoDialog(orderModel: orderModel, andhera: andhera),
  );
}
