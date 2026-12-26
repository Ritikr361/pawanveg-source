import 'package:driver/app/order_list_screen/order_details_screen.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/controllers/order_list_controller.dart';
import 'package:driver/models/order_model.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

// ============================================================================
//  MERE ORDER — 16 Oct 2026 naya roop
// ----------------------------------------------------------------------------
//  Pehle: har order ek lamba dabba (Order ID / Status / Date / poora pata ...).
//  Ab: upar aaj ki ginti + kamai, din ke hisaab se khaane (Today / Yesterday /
//  tareekh), har order ek line — dukaan → grahak, samay, kamai, haal.
//  Tap → wahi purana OrderDetailsScreen. Data wahi (OrderListController).
// ============================================================================

const _gehra = Color(0xFF14213A);
const _halka = Color(0xFF5A6578);
const _hara = Color(0xFF10B271);

TextStyle _t(double size, String font, [Color color = _gehra]) => TextStyle(fontSize: size, fontFamily: font, color: color);

double _ank(String? s) => double.tryParse('${s ?? ''}'.trim()) ?? 0;

/// Driver ki kamai — delivery charge ka 90% + poori tip (home ke card jaisa,
/// order_cards.dart `_affiliateHissa`)
double _kamai(OrderModel o) =>
    ((_ank(o.deliveryCharge) * 0.90 * 100).round() / 100) + (o.isFreeDelivery == true ? 0 : _ank(o.tipAmount));

String _din(DateTime d) {
  final aaj = DateTime.now();
  final a = DateTime(aaj.year, aaj.month, aaj.day), b = DateTime(d.year, d.month, d.day);
  final farak = a.difference(b).inDays;
  if (farak == 0) return 'Today';
  if (farak == 1) return 'Yesterday';
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]}';
}

String _samay(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
}

class OrderListScreen extends StatelessWidget {
  const OrderListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return GetX(
        init: OrderListController(),
        builder: (controller) {
          return Scaffold(
            backgroundColor: const Color(0xFFF3F5FA),
            body: controller.isLoading.value
                ? Constant.loader()
                : Constant.userModel?.isAutoVerify == false && Constant.userModel?.isDocumentVerify == false
                    ? _KagazBaaki()
                    : MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: _Suchi(list: controller.orderList)),
          );
        });
  }
}

class _Suchi extends StatelessWidget {
  final List<OrderModel> list;

  const _Suchi({required this.list});

  @override
  Widget build(BuildContext context) {
    if (list.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.receipt_long_rounded, size: 64, color: Color(0xFFCBD2DE)),
          const SizedBox(height: 10),
          Text('No orders yet', style: _t(18, AppThemeData.black)),
          Text('Go online — your orders will show here', style: _t(13, AppThemeData.semiBold, _halka)),
        ]),
      );
    }
    final aaj = list.where((o) => o.createdAt != null && _din(o.createdAt!.toDate()) == 'Today').toList();
    final aajPoore = aaj.where((o) => o.status == Constant.orderCompleted).toList();
    final aajKamai = aajPoore.fold<double>(0, (s, o) => s + _kamai(o));

    // din ke hisaab se khaane
    final rows = <Widget>[];
    String? pichla;
    for (final o in list) {
      final d = o.createdAt?.toDate();
      final din = d == null ? '' : _din(d);
      if (din != pichla) {
        rows.add(Padding(padding: const EdgeInsets.fromLTRB(4, 16, 4, 8), child: Text(din, style: _t(15, AppThemeData.black, _halka))));
        pichla = din;
      }
      rows.add(_Line(o: o));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // aaj ka chhota hisaab
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0E1830), Color(0xFF1C2E57)]),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Today', style: _t(13, AppThemeData.semiBold, Colors.white70)),
                Text('${aajPoore.length} delivered', style: _t(22, AppThemeData.black, Colors.white)),
              ]),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('You earned', style: _t(13, AppThemeData.semiBold, Colors.white70)),
              Text(Constant.amountShow(amount: aajKamai.toString()), style: _t(22, AppThemeData.black, const Color(0xFF7CF5C4))),
            ]),
          ]),
        ),
        ...rows,
      ],
    );
  }
}

/// Ek order — dukaan → grahak, samay, kamai, haal
class _Line extends StatelessWidget {
  final OrderModel o;

  const _Line({required this.o});

  @override
  Widget build(BuildContext context) {
    final d = o.createdAt?.toDate();
    final poora = o.status == Constant.orderCompleted;
    final radd = (o.status ?? '').toLowerCase().contains('reject') || (o.status ?? '').toLowerCase().contains('cancel');
    final rang = poora ? _hara : (radd ? AppThemeData.danger300 : const Color(0xFFE8620C));
    final haal = poora
        ? 'Delivered'
        : radd
            ? 'Cancelled'
            : switch (o.status) {
                Constant.orderShipped => 'Ready at shop',
                Constant.orderInTransit => 'On the way',
                Constant.driverAccepted => 'Accepted',
                _ => 'Running',
              };
    final jagah = [o.address?.locality, o.address?.landmark].where((x) => (x ?? '').trim().isNotEmpty).join(', ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Get.to(const OrderDetailsScreen(), arguments: {"orderModel": o}),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: rang.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(13)),
              child: Icon(poora ? Icons.check_rounded : (radd ? Icons.close_rounded : Icons.delivery_dining_rounded), color: rang),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.vendor?.title ?? 'Shop', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15.5, AppThemeData.extraBold)),
                Text(
                  [if (jagah.isNotEmpty) 'to $jagah', if (d != null) _samay(d)].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _t(12.5, AppThemeData.semiBold, _halka),
                ),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(radd ? '—' : '+${Constant.amountShow(amount: _kamai(o).toString())}', style: _t(15.5, AppThemeData.black, radd ? _halka : _hara)),
              Text(haal, style: _t(11.5, AppThemeData.bold, rang)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Kagaz abhi jaanch mein (purane jaisa — "View Status" Documents kholta hai)
class _KagazBaaki extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(color: Color(0xFFFFF1E6), shape: BoxShape.circle),
              child: const Icon(Icons.badge_rounded, color: Color(0xFFE8620C), size: 40),
            ),
            const SizedBox(height: 14),
            Text('Documents under review', textAlign: TextAlign.center, style: _t(20, AppThemeData.black)),
            const SizedBox(height: 6),
            Text('We will tell you when your documents are approved.', textAlign: TextAlign.center, style: _t(14, AppThemeData.semiBold, _halka)),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFE8620C),
                  minimumSize: const Size(200, 50),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              onPressed: () {
                DashBoardController dashBoardController = Get.put(DashBoardController());
                dashBoardController.drawerIndex.value = 4;
              },
              child: const Text('View status', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            ),
          ]),
        ),
      );
}
