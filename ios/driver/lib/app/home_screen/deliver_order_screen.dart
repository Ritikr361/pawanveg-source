import 'package:driver/app/chat_screens/chat_screen.dart';
import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/deliver_order_controller.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/models/user_model.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:driver/utils/masked_call.dart';
import 'package:driver/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// ============================================================================
//  DELIVER — grahak ko khana dena (16 Oct 2026 naya roop)
// ----------------------------------------------------------------------------
//  Pehle: chhota checkbox, item list, neeche patti — aur CASH KITNA LENA HAI
//  likha hi nahi tha (guide bolta tha "yahan likha hota hai").
//  Ab: grahak + Call/Chat/Raasta, paise ka bada dabba (cash ki rakam ya
//  "online mil gaya"), ek tick "Food given", ek bada "Delivered".
//
//  Logic PURANA hi: DeliverOrderController.completedOrder / openDoorQr.
//  Cash ki rakam = order.totalAmount (grahak ne checkout par jo dekhi —
//  order_details_controller jaisa hi). Purane order mein na ho to rakam nahi.
// ============================================================================

const _gehra = Color(0xFF14213A);
const _halka = Color(0xFF5A6578);
const _hara = Color(0xFF10B271);
const _naranga = Color(0xFFE8620C);

TextStyle _t(double size, String font, [Color color = _gehra]) => TextStyle(fontSize: size, fontFamily: font, color: color);

class DeliverOrderScreen extends StatelessWidget {
  const DeliverOrderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GetX(
        init: DeliverOrderController(),
        builder: (controller) {
          if (controller.isLoading.value) return Constant.loader();
          return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: _Body(c: controller));
        });
  }
}

class _Body extends StatelessWidget {
  final DeliverOrderController c;

  const _Body({required this.c});

  Future<void> _chat() async {
    ShowToastDialog.showLoader("Please wait");
    UserModel? customer = await FireStoreUtils.getUserProfile(c.orderModel.value.authorID.toString());
    UserModel? driver = await FireStoreUtils.getUserProfile(FireStoreUtils.getCurrentUid());
    ShowToastDialog.closeLoader();
    if (customer == null || driver == null) return;
    Get.to(const ChatScreen(), arguments: {
      "senderName": driver.fullName(),
      "senderId": driver.id,
      "senderProfileUrl": driver.profilePictureURL ?? "",
      "receivedName": customer.fullName(),
      "receivedId": customer.id,
      "receivedProfileUrl": customer.profilePictureURL ?? "",
      "orderId": c.orderModel.value.id,
      "token": customer.fcmToken,
      "chatType": Constant.userRoleDriver,
    });
  }

  Future<void> _poora() async {
    if (c.conformPickup.value == false) {
      ShowToastDialog.showToast(c.isCod ? "Tick: food given and cash collected" : "Tick: food given");
      return;
    }
    HapticFeedback.heavyImpact();
    await c.completedOrder();
  }

  // 25 Oct 2026: tick dabane par dikhta nahi tha — `_Body` StatelessWidget hai
  // aur GetX sirf apne builder mein padhi value sunta hai, yahan ki nahi. Obx
  // `conformPickup` padh kar screen dobara banata hai (pickup setState se karta hai).
  @override
  Widget build(BuildContext context) => Obx(() => _banao(context));

  Widget _banao(BuildContext context) {
    final o = c.orderModel.value;
    final pakka = c.conformPickup.value;
    final rakam = o.totalAmount;
    return Scaffold(
      backgroundColor: const Color(0xFFF3F5FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _gehra,
        titleSpacing: 0,
        title: Text('Deliver order', style: _t(18, AppThemeData.black)),
        actions: [GuideHelpButton(guide: Guides.deliver, color: const Color(0xFF123A6B))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // grahak
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: _hara.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.person_rounded, color: _hara),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.author?.fullName() ?? 'Customer', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(18, AppThemeData.black)),
                    Text(o.address?.getFullAddress().trim() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(13, AppThemeData.medium, _halka)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                Expanded(
                  child: GuideTarget(
                    id: 'deliver.call',
                    child: _Button(
                      icon: Icons.call_rounded,
                      naam: 'Call',
                      rang: _hara,
                      onTap: () => MaskedCall.lagao(orderId: o.id, seedhaNumber: "${o.author?.countryCode ?? ''}${o.author?.phoneNumber ?? ''}"),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(child: _Button(icon: Icons.chat_bubble_rounded, naam: 'Chat', rang: const Color(0xFF7B2FF7), onTap: _chat)),
                const SizedBox(width: 8),
                Expanded(
                  child: _Button(
                    icon: Icons.navigation_rounded,
                    naam: 'Map',
                    rang: const Color(0xFF2F6BFF),
                    onTap: () => Utils.redirectMap(
                      name: o.author?.firstName ?? 'Customer',
                      latitude: o.address?.location?.latitude ?? 0,
                      longLatitude: o.address?.location?.longitude ?? 0,
                    ),
                  ),
                ),
              ]),
            ]),
          ),
          const SizedBox(height: 14),
          // paisa — sabse zaroori
          _Paisa(c: c, rakam: rakam),
          const SizedBox(height: 18),
          Text('Give ${c.totalQuantity.value} item${c.totalQuantity.value == 1 ? '' : 's'}', style: _t(18, AppThemeData.black)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Column(children: [
              for (final p in o.products ?? [])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Container(
                      width: 38,
                      height: 38,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: const Color(0xFFF1F3F7), borderRadius: BorderRadius.circular(11)),
                      child: Text('${p.quantity ?? 1}×', style: _t(15, AppThemeData.black)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(p.name ?? '', style: _t(15, AppThemeData.bold))),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          GuideTarget(
            id: 'deliver.confirm',
            child: Press(
              onTap: () {
                HapticFeedback.selectionClick();
                c.conformPickup.value = !pakka;
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: pakka ? const Color(0xFFE9FBF2) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: pakka ? _hara : const Color(0xFFE2E6EE), width: 1.5),
                ),
                child: Row(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: pakka ? _hara : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: pakka ? _hara : const Color(0xFFCBD2DE), width: 2),
                    ),
                    child: pakka ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(c.isCod ? 'Food given and cash collected' : 'Food given to the customer',
                        style: _t(16, AppThemeData.extraBold, pakka ? _hara : _gehra)),
                  ),
                ]),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: GuideTarget(
            id: 'deliver.button',
            child: Press(
              onTap: _poora,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: pakka ? const LinearGradient(colors: [Color(0xFF12C27E), Color(0xFF0E9F6E)]) : null,
                  color: pakka ? null : const Color(0xFFDDE1EA),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.check_circle_rounded, color: pakka ? Colors.white : _halka),
                  const SizedBox(width: 10),
                  Text('Delivered', style: _t(18, AppThemeData.black, pakka ? Colors.white : _halka)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Paise ka dabba — cash kitna / online mil gaya / QR
class _Paisa extends StatelessWidget {
  final DeliverOrderController c;
  final num? rakam;

  const _Paisa({required this.c, required this.rakam});

  @override
  Widget build(BuildContext context) {
    if (c.isPaidAtDoor) {
      return _dabba(
        rang: _hara,
        icon: Icons.verified_rounded,
        upar: 'Paid online',
        neeche: 'Do NOT take cash from the customer',
      );
    }
    if (!c.isCod) {
      return _dabba(rang: _hara, icon: Icons.verified_rounded, upar: 'Already paid online', neeche: 'Just hand over the food');
    }
    final hai = rakam != null && rakam! > 0;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4EA),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFFFD3AE)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.payments_rounded, color: _naranga),
          const SizedBox(width: 8),
          Text('Collect cash', style: _t(15, AppThemeData.extraBold, _naranga)),
        ]),
        const SizedBox(height: 4),
        Text(hai ? Constant.amountShow(amount: rakam.toString()) : 'See order details', style: _t(hai ? 34 : 18, AppThemeData.black)),
        const SizedBox(height: 12),
        GuideTarget(
          id: 'deliver.qr',
          child: Press(
            onTap: () => c.openDoorQr(),
            child: Container(
              height: 50,
              decoration:
                  BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: _naranga.withValues(alpha: 0.5))),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.qr_code_2_rounded, color: _naranga),
                const SizedBox(width: 8),
                Text('Customer wants to pay online? Show QR', style: _t(13.5, AppThemeData.extraBold, _naranga)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _dabba({required Color rang, required IconData icon, required String upar, required String neeche}) => Container(
        padding: const EdgeInsets.all(16),
        decoration:
            BoxDecoration(color: const Color(0xFFE9FBF2), borderRadius: BorderRadius.circular(22), border: Border.all(color: rang.withValues(alpha: 0.5))),
        child: Row(children: [
          Icon(icon, color: rang, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(upar, style: _t(18, AppThemeData.black, rang)),
              Text(neeche, style: _t(13.5, AppThemeData.bold, _gehra)),
            ]),
          ),
        ]),
      );
}

class _Button extends StatelessWidget {
  final IconData icon;
  final String naam;
  final Color rang;
  final VoidCallback onTap;

  const _Button({required this.icon, required this.naam, required this.rang, required this.onTap});

  @override
  Widget build(BuildContext context) => Press(
        onTap: onTap,
        child: Container(
          height: 50,
          decoration: BoxDecoration(color: rang.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 20, color: rang),
            const SizedBox(width: 6),
            Text(naam, style: _t(14, AppThemeData.extraBold, rang)),
          ]),
        ),
      );
}
