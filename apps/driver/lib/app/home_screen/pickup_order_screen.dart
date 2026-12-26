import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/pickup_order_controller.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/models/cart_product_model.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// ============================================================================
//  PICKUP — dukaan se khana uthana (16 Oct 2026 naya roop)
// ----------------------------------------------------------------------------
//  Pehle: ek GIF, lambi English line, chhota checkbox, neeche patti.
//  Ab: dukaan ko dikhane ke liye bada order number, har item ka bada tick
//  (sab tick = "Confirm pickup" apne aap), aur ek bada button.
//
//  Logic PURANA hi: conformPickup sach ho → status 'In Transit' →
//  FireStoreUtils.setOrder → Get.back(result: true). Guide ke id wahi.
// ============================================================================

const _gehra = Color(0xFF14213A);
const _halka = Color(0xFF5A6578);
const _hara = Color(0xFF10B271);
const _naranga = Color(0xFFE8620C);

TextStyle _t(double size, String font, [Color color = _gehra]) => TextStyle(fontSize: size, fontFamily: font, color: color);

class PickupOrderScreen extends StatelessWidget {
  const PickupOrderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GetX(
        init: PickupOrderController(),
        builder: (controller) {
          if (controller.isLoading.value) return Constant.loader();
          return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: _PickupBody(controller: controller));
        });
  }
}

class _PickupBody extends StatefulWidget {
  final PickupOrderController controller;

  const _PickupBody({required this.controller});

  @override
  State<_PickupBody> createState() => _PickupBodyState();
}

class _PickupBodyState extends State<_PickupBody> {
  final _tick = <int>{};
  bool _bhej = false;

  PickupOrderController get c => widget.controller;
  List<CartProductModel> get _items => c.orderModel.value.products ?? [];

  void _badlo(int i) {
    HapticFeedback.selectionClick();
    setState(() => _tick.contains(i) ? _tick.remove(i) : _tick.add(i));
    c.conformPickup.value = _items.isNotEmpty && _tick.length == _items.length;
  }

  void _sab(bool v) {
    HapticFeedback.selectionClick();
    setState(() {
      _tick.clear();
      if (v) _tick.addAll(List.generate(_items.length, (i) => i));
    });
    c.conformPickup.value = v;
  }

  Future<void> _uthaya() async {
    if (c.conformPickup.value == false) {
      ShowToastDialog.showToast("Please tick all items first");
      return;
    }
    if (_bhej) return;
    setState(() => _bhej = true);
    HapticFeedback.heavyImpact();
    ShowToastDialog.showLoader("Please wait");
    // 12 Dec 2026 (C1/C4): sirf status — poora order nahi. Fail ho to screen
    // par hi raho, warna order "Shipped" par atak jaata aur driver aage badh jaata.
    final bool hoGaya = await FireStoreUtils.updateOrderFields(c.orderModel.value.id, {'status': Constant.orderInTransit});
    ShowToastDialog.closeLoader();
    if (!hoGaya) {
      if (mounted) setState(() => _bhej = false);
      ShowToastDialog.showToast("Could not save pickup. Check your internet and try again.");
      return;
    }
    c.orderModel.value.status = Constant.orderInTransit;
    Get.back(result: true);
  }

  @override
  Widget build(BuildContext context) {
    final o = c.orderModel.value;
    final items = _items;
    final pakka = c.conformPickup.value;
    final taiyar = o.status == Constant.orderShipped;
    return Scaffold(
      backgroundColor: const Color(0xFFF3F5FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: _gehra,
        titleSpacing: 0,
        title: Text('Pick up order', style: _t(18, AppThemeData.black)),
        actions: [GuideHelpButton(guide: Guides.pickup, color: const Color(0xFF123A6B))],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          // dukaan + bada order number (dukaan wale ko dikhane ke liye)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: _naranga.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.storefront_rounded, color: _naranga),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.vendor?.title ?? 'Shop', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(18, AppThemeData.black)),
                    Text(taiyar ? 'Food is ready' : 'Food is being prepared', style: _t(13, AppThemeData.bold, taiyar ? _hara : _halka)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration:
                    BoxDecoration(color: const Color(0xFFFFF4EA), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFFFD3AE))),
                child: Column(children: [
                  Text('Tell the shop this order number', style: _t(12, AppThemeData.semiBold, _halka)),
                  const SizedBox(height: 2),
                  Text(Constant.orderId(orderId: o.id ?? ''), style: _t(26, AppThemeData.black, _naranga).copyWith(letterSpacing: 1.5)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 18),
          Row(children: [
            Text('Check the items', style: _t(18, AppThemeData.black)),
            const Spacer(),
            Text('${_tick.length}/${items.length}', style: _t(14, AppThemeData.black, _tick.length == items.length && items.isNotEmpty ? _hara : _halka)),
          ]),
          const SizedBox(height: 10),
          for (var i = 0; i < items.length; i++) _ItemLine(p: items[i], tick: _tick.contains(i), onTap: () => _badlo(i)),
          const SizedBox(height: 6),
          // sab sahi — ek tap (guide ka target wahi)
          GuideTarget(
            id: 'pickup.confirm',
            child: Press(
              onTap: () => _sab(!pakka),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: pakka ? const Color(0xFFE9FBF2) : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: pakka ? _hara : const Color(0xFFE2E6EE), width: 1.5),
                ),
                child: Row(children: [
                  _Gola(tick: pakka, size: 30),
                  const SizedBox(width: 12),
                  Expanded(child: Text('All items are correct', style: _t(16, AppThemeData.extraBold, pakka ? _hara : _gehra))),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 18),
          // kise dena hai — chhota
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
            child: Row(children: [
              const Icon(Icons.location_on_rounded, color: _hara),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Deliver to ${o.author?.fullName() ?? ''}', style: _t(14.5, AppThemeData.extraBold)),
                  Text(o.address?.getFullAddress().trim() ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: _t(12.5, AppThemeData.medium, _halka)),
                ]),
              ),
            ]),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: GuideTarget(
            id: 'pickup.button',
            child: Press(
              onTap: _uthaya,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: pakka ? const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFE8460C)]) : null,
                  color: pakka ? null : const Color(0xFFDDE1EA),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.shopping_bag_rounded, color: pakka ? Colors.white : _halka),
                  const SizedBox(width: 10),
                  Text('Picked up — go to customer', style: _t(17, AppThemeData.black, pakka ? Colors.white : _halka)),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ek item — bada "2×", naam, variant/addon chhote, daayein tick
class _ItemLine extends StatelessWidget {
  final CartProductModel p;
  final bool tick;
  final VoidCallback onTap;

  const _ItemLine({required this.p, required this.tick, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final extra = <String>[
      if (p.variantInfo?.variantOptions != null) ...p.variantInfo!.variantOptions!.entries.map((e) => '${e.key}: ${e.value}'),
      if (p.extras != null) ...p.extras!.map((e) => '$e'),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Press(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: tick ? _hara : Colors.white, width: 1.5),
          ),
          child: Row(children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: tick ? const Color(0xFFE9FBF2) : const Color(0xFFFFF4EA), borderRadius: BorderRadius.circular(14)),
              child: Text('${p.quantity ?? 1}×', style: _t(18, AppThemeData.black, tick ? _hara : _naranga)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name ?? '', style: _t(15.5, AppThemeData.extraBold)),
                if (extra.isNotEmpty) Text(extra.join(' · '), style: _t(12.5, AppThemeData.medium, _halka)),
              ]),
            ),
            const SizedBox(width: 8),
            _Gola(tick: tick),
          ]),
        ),
      ),
    );
  }
}

/// Tick ka gola — ho jaane par uchhal kar hara
class _Gola extends StatelessWidget {
  final bool tick;
  final double size;

  const _Gola({required this.tick, this.size = 28});

  @override
  Widget build(BuildContext context) => AnimatedScale(
        scale: tick ? 1 : 0.9,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: tick ? _hara : Colors.white,
            shape: BoxShape.circle,
            border: Border.all(color: tick ? _hara : const Color(0xFFCBD2DE), width: 2),
          ),
          child: tick ? Icon(Icons.check_rounded, color: Colors.white, size: size * 0.65) : null,
        ),
      );
}
