import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/app/wallet_screen/payment_list_screen.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// ============================================================================
//  ONLINE / OFFLINE — home par bada switch (16 Oct 2026)
//  Sachin: "online/offline wala switch home screen par hi dikhna chahiye".
//  Pehle sirf drawer mein tha. Dono jagah DashBoardController.onlineBadlo.
// ============================================================================

class OnlineSwitch extends StatelessWidget {
  const OnlineSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<DashBoardController>()) return const SizedBox.shrink();
    final c = Get.find<DashBoardController>();
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Obx(() {
        final on = c.userModel.value.isActive == true;
        final busy = c.onlineBadalRaha.value;
        return Press(
          onTap: busy
              ? null
              : () {
                  HapticFeedback.mediumImpact();
                  c.onlineBadlo(!on);
                },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: on ? const [Color(0xFF0E9F6E), Color(0xFF12C27E)] : const [Color(0xFF3A4458), Color(0xFF59647A)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(color: (on ? const Color(0xFF10B271) : const Color(0xFF3A4458)).withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6)),
              ],
            ),
            child: Row(children: [
              SizedBox(
                width: 18,
                child: on ? const LiveDot(color: Colors.white) : Icon(Icons.power_settings_new_rounded, size: 18, color: Colors.white.withValues(alpha: 0.8)),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  layoutBuilder: (cur, pehle) => Stack(alignment: Alignment.centerLeft, children: [...pehle, if (cur != null) cur]),
                  child: Column(
                    key: ValueKey(on),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(on ? 'You\'re online' : 'You\'re offline',
                          style: const TextStyle(color: Colors.white, fontSize: 16.5, fontFamily: AppThemeData.extraBold)),
                      Text(on ? 'Receiving new orders' : 'Go online to get orders',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 12, fontFamily: AppThemeData.semiBold)),
                    ],
                  ),
                ),
              ),
              // switch — ghundi phisalti hai
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 64,
                height: 34,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: on ? 0.28 : 0.18), borderRadius: BorderRadius.circular(20)),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 4, offset: Offset(0, 2))],
                    ),
                    child: busy
                        ? const Padding(padding: EdgeInsets.all(7), child: CircularProgressIndicator(strokeWidth: 2.2, color: Color(0xFF59647A)))
                        : Icon(on ? Icons.check_rounded : Icons.close_rounded, size: 17, color: on ? const Color(0xFF10B271) : const Color(0xFF59647A)),
                  ),
                ),
              ),
            ]),
          ),
        );
      }),
    );
  }
}

/// Wallet kam hai — kitna bharna hai + "Pay now" (seedha Top up, rakam pehle se bhari).
/// Pehle sirf ek line thi: "You have to minimum ₹X wallet amount to receiving Order".
class WalletDueCard extends StatelessWidget {
  final double wallet;

  const WalletDueCard({super.key, required this.wallet});

  @override
  Widget build(BuildContext context) {
    final min = double.tryParse(Constant.minimumDepositToRideAccept) ?? 0;
    final baaki = (min - wallet).ceil();
    if (baaki <= 0) return const SizedBox.shrink();
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Entrance(
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF4E8),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFFFC999)),
          ),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(color: Color(0xFFFFE2C7), shape: BoxShape.circle),
              child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFFE8620C), size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text('Pay ₹$baaki to get orders', style: const TextStyle(color: Color(0xFF14213A), fontSize: 15, fontFamily: AppThemeData.extraBold)),
                Text('Wallet balance: ${Constant.amountShow(amount: wallet.toString())}',
                    style: const TextStyle(color: Color(0xFF5A6578), fontSize: 12, fontFamily: AppThemeData.semiBold)),
              ]),
            ),
            const SizedBox(width: 8),
            Press(
              onTap: () => Get.to(() => const PaymentListScreen(), arguments: {'rakam': baaki}),
              child: Shine(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFE8460C)]),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: const [BoxShadow(color: Color(0x44E8460C), blurRadius: 10, offset: Offset(0, 4))],
                  ),
                  child: const Text('Pay now', style: TextStyle(color: Colors.white, fontSize: 14, fontFamily: AppThemeData.black)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
