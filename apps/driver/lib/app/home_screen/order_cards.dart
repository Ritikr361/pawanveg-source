import 'dart:async';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:driver/app/home_screen/deliver_order_screen.dart';
import 'package:driver/app/home_screen/home_screen.dart';
import 'package:driver/app/home_screen/pickup_order_screen.dart';
import 'package:driver/app/mission_screen/mission_controller.dart';
import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/app/mission_screen/mission_hud.dart';
import 'package:driver/app/mission_screen/mission_screen.dart';
import 'package:driver/app/mission_screen/zone_live_map.dart';
import 'package:driver/app/wallet_screen/payment_list_screen.dart';
import 'package:driver/app/wallet_screen/wallet_screen.dart';
import 'package:driver/constant/collection_name.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/controllers/home_screen_multiple_order_controller.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/models/order_model.dart';
import 'package:driver/services/audio_player_service.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/utils/masked_call.dart';
import 'package:driver/utils/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:get/get.dart';

// ============================================================================
//  SAAF HOME — Rapido/Uber jaisa (16 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: "New/Active alag nahi chahiye ... 5 saal ka bachcha bhi chala le",
//  phir pehle design par: "bahut ghichu pichu hai".
//
//  Isliye: poore screen par map. Upar ek patli patti (menu · Online · wallet ·
//  aaj ka ring). Neeche SIRF EK cheez — jo us waqt zaroori ho:
//    offline        → bada "Go online"
//    paisa kam      → "Pay ₹X to get orders" + Pay now
//    online, khaali → chhoti goli "Looking for orders…"
//    naya order     → card: kahan se kahan, kamai, Accept
//    order chalu    → card: kahan jaana, Navigate · Call, ek bada button
//
//  Logic sab PURANA: acceptOrder/rejectOrder (HomeScreenMultipleOrderController),
//  PickupOrderScreen / DeliverOrderScreen (OTP, QR, cash wahin).
// ============================================================================

const _gehra = Color(0xFF14213A);
const _halka = Color(0xFF5A6578);
const _hara = Color(0xFF10B271);
const _naranga = Color(0xFFE8620C);

TextStyle _t(double size, String font, [Color color = _gehra]) => TextStyle(fontSize: size, fontFamily: font, color: color);

double _ank(String? s) => double.tryParse('${s ?? ''}'.trim()) ?? 0;

/// Affiliate rider ka hissa — delivery charge ka 90% (25 Oct 2026). Server ka
/// `earnings.js` AFFILIATE_HISSA bhi yahi hai, badlo to dono jagah.
const _affiliateHissa = 0.90;

/// Driver ki kamai — delivery charge ka 90% + poori tip
double _kamai(OrderModel o) =>
    ((_ank(o.deliveryCharge) * _affiliateHissa * 100).round() / 100) + (o.isFreeDelivery == true ? 0 : _ank(o.tipAmount));

/// Poori-screen order alert (order_alert_screen.dart) bhi yahi number dikhaye
double riderKiKamai(OrderModel o) => _kamai(o);
double riderKiDoori(OrderModel o) => _km(o);

bool _cash(OrderModel o) {
  final p = (o.paymentMethod ?? '').toLowerCase();
  return p.contains('cod') || p.contains('cash');
}

double _km(OrderModel o) =>
    Geolocator.distanceBetween(o.vendor?.latitude ?? 0, o.vendor?.longitude ?? 0, o.address?.location?.latitude ?? 0, o.address?.location?.longitude ?? 0) /
    1000;

String _jagah(OrderModel o) {
  final a = o.address;
  final s = [a?.locality, a?.landmark].where((x) => (x ?? '').trim().isNotEmpty).join(', ');
  return s.isNotEmpty ? s : (a?.address ?? '');
}

String _grahak(OrderModel o) => (o.author?.firstName ?? '').isNotEmpty ? '${o.author!.firstName} ${o.author!.lastName ?? ''}'.trim() : 'Customer';

BoxDecoration _safed([double r = 22]) => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(r),
      boxShadow: const [BoxShadow(color: Color(0x2E000000), blurRadius: 18, offset: Offset(0, 6))],
    );

// ---------------------------------------------------------------------------
//  Poora home: map + upar patti + neeche ek cheez
// ---------------------------------------------------------------------------
class SaafHome extends StatelessWidget {
  final HomeScreenMultipleOrderController controller;

  const SaafHome({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final dukaanKa = Constant.userModel?.vendorID?.isEmpty != true;
    final dash = Get.find<DashBoardController>();
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Stack(children: [
        const Positioned.fill(child: ZoneLiveMap(khaali: false, poora: true)),
        Positioned(top: 0, left: 0, right: 0, child: _TopBar(dukaanKa: dukaanKa)),
        // madad (?) — menu ke neeche chhota gola; Hindi guide wahi purana
        Positioned(
          left: 12,
          top: MediaQuery.paddingOf(context).top + 74,
          child: GuideTarget(
            id: 'dash.help',
            child: Container(
              width: 46,
              height: 46,
              decoration: _safed(23),
              child: Center(child: GuideHelpButton(guide: Guides.dashKa(0, dash.userModel.value.isAutoVerify == false), color: const Color(0xFF123A6B))),
            ),
          ),
        ),
        Positioned(left: 12, right: 12, bottom: 12, child: SafeArea(top: false, child: _Neeche(controller: controller, dukaanKa: dukaanKa))),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
//  Upar ki patti — ☰ · Online · ₹ wallet · aaj ka ring
// ---------------------------------------------------------------------------
class _TopBar extends StatelessWidget {
  final bool dukaanKa;

  const _TopBar({required this.dukaanKa});

  @override
  Widget build(BuildContext context) {
    final dash = Get.find<DashBoardController>();
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Obx(() {
          final u = dash.userModel.value;
          final on = u.isActive == true;
          final busy = dash.onlineBadalRaha.value;
          final wallet = double.tryParse('${u.walletAmount ?? 0}') ?? 0;
          final kam = wallet < (double.tryParse(Constant.minimumDepositToRideAccept) ?? 0);
          return Row(children: [
            GuideTarget(
              id: 'dash.menu',
              child: Press(
                onTap: () => _menuKholo(context),
                child: Container(width: 48, height: 48, decoration: _safed(24), child: const Icon(Icons.menu_rounded, color: _gehra)),
              ),
            ),
            const SizedBox(width: 8),
            // Online / Offline — goli
            Expanded(
              child: GuideTarget(
                id: 'home.online',
                child: Press(
                  onTap: busy
                      ? null
                      : () {
                          HapticFeedback.mediumImpact();
                          dash.onlineBadlo(!on);
                        },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 48,
                    padding: const EdgeInsets.only(left: 14, right: 5),
                    decoration: BoxDecoration(
                      color: on ? _hara : const Color(0xFF4A5468),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [BoxShadow(color: (on ? _hara : Colors.black).withValues(alpha: 0.3), blurRadius: 12, offset: const Offset(0, 4))],
                    ),
                    child: Row(children: [
                      on ? const LiveDot(color: Colors.white) : const Icon(Icons.power_settings_new_rounded, color: Colors.white70, size: 16),
                      const SizedBox(width: 6),
                      Expanded(child: Text(on ? 'Online' : 'Offline', style: _t(16, AppThemeData.black, Colors.white))),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: 50,
                        height: 38,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(20)),
                        child: AnimatedAlign(
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutBack,
                          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            child: busy
                                ? const Padding(padding: EdgeInsets.all(8), child: CircularProgressIndicator(strokeWidth: 2))
                                : Icon(on ? Icons.check_rounded : Icons.close_rounded, size: 18, color: on ? _hara : const Color(0xFF4A5468)),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
            if (!dukaanKa) ...[
              const SizedBox(width: 8),
              // wallet — kam ho to laal
              Press(
                onTap: () => Get.to(const WalletScreen(isAppBarShow: true)),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: _safed(24),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.account_balance_wallet_rounded, size: 18, color: kam ? const Color(0xFFFF3B47) : _naranga),
                    const SizedBox(width: 5),
                    Text('₹${wallet.round()}', style: _t(14.5, AppThemeData.black, kam ? const Color(0xFFFF3B47) : _gehra)),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              const _AajRing(),
            ],
          ]);
        }),
      ),
    );
  }
}

/// Home ka apna Scaffold (bina drawer) beech mein hai — upar wala dhoondho
/// jisme drawer hai (DashBoardScreen). Scaffold.of() pehla hi pakadta tha.
void _menuKholo(BuildContext context) {
  ScaffoldState? s = Scaffold.maybeOf(context);
  while (s != null && !s.hasDrawer) {
    s = s.context.findAncestorStateOfType<ScaffoldState>();
  }
  s?.openDrawer();
}

/// Aaj ka ring (4/5) — Missions ka darwaza
class _AajRing extends StatelessWidget {
  const _AajRing();

  @override
  Widget build(BuildContext context) {
    final c = missionC();
    return Obx(() {
      final t = c.aajKaTarget, target = mInt(t?['orders']), aaj = c.aaj;
      return Press(
        onTap: () => Get.to(() => const MissionScreen(), transition: Transition.downToUp),
        child: Stack(clipBehavior: Clip.none, children: [
          Container(
            width: 48,
            height: 48,
            decoration: _safed(24),
            child: Center(
              child: ProgressRing(
                value: target == 0 ? 0 : aaj / target,
                size: 40,
                stroke: 4,
                track: const Color(0xFFEEF0F5),
                colors: aaj >= target && target > 0 ? const [Color(0xFF7CF5C4), _hara] : const [Color(0xFFFFB347), Color(0xFFE8460C)],
                center: Text('$aaj/$target', style: _t(11, AppThemeData.black)),
              ),
            ),
          ),
          if (c.pendingInaam > 0)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(color: Color(0xFFFFC21A), shape: BoxShape.circle),
                child: Center(child: Text('${c.pendingInaam}', style: _t(10.5, AppThemeData.black))),
              ),
            ),
        ]),
      );
    });
  }
}

// ---------------------------------------------------------------------------
//  Neeche — sirf ek cheez
// ---------------------------------------------------------------------------
class _Neeche extends StatelessWidget {
  final HomeScreenMultipleOrderController controller;
  final bool dukaanKa;

  const _Neeche({required this.controller, required this.dukaanKa});

  @override
  Widget build(BuildContext context) {
    final dash = Get.find<DashBoardController>();
    return Obx(() {
      final naye = controller.newOrder.map((e) => '$e').toList();
      final chalu = controller.activeOrder.map((e) => '$e').toList();
      final on = dash.userModel.value.isActive == true;
      final wallet = double.tryParse('${controller.driverModel.value.walletAmount ?? 0}') ?? 0;
      final min = double.tryParse(Constant.minimumDepositToRideAccept) ?? 0;
      final demoK = MissionController.demo ? _demoKaunsa.value : -1;

      Widget w;
      String key;
      if (demoK >= 0) {
        key = 'demo$demoK';
        w = demoK == 0 ? _NayaCard(o: _demoOrder(0), controller: controller, demo: true) : _ChaluCard(o: _demoOrder(demoK), demo: true);
      } else if (naye.isNotEmpty) {
        key = 'naya';
        w = _Pager(ids: naye, naya: true, controller: controller);
      } else if (chalu.isNotEmpty) {
        key = 'chalu';
        w = _Pager(ids: chalu, naya: false, controller: controller);
      } else if (!on) {
        key = 'offline';
        w = _GoOnline(onTap: () => dash.onlineBadlo(true));
      } else if (!dukaanKa && wallet < min) {
        key = 'paisa';
        w = _PayNow(baaki: (min - wallet).ceil(), wallet: wallet);
      } else {
        key = 'khoj';
        w = const _Khoj();
      }
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (MissionController.demo) _demoButtons(),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, a) => SlideTransition(
            position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a),
            child: FadeTransition(opacity: a, child: child),
          ),
          child: KeyedSubtree(key: ValueKey(key), child: w),
        ),
      ]);
    });
  }
}

class _GoOnline extends StatelessWidget {
  final VoidCallback onTap;

  const _GoOnline({required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: _safed(),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('You are offline', style: _t(17, AppThemeData.black)),
          const SizedBox(height: 2),
          Text('Go online to start getting orders', style: _t(13, AppThemeData.semiBold, _halka)),
          const SizedBox(height: 12),
          Press(
            onTap: () {
              HapticFeedback.mediumImpact();
              onTap();
            },
            child: Pulse(
              glow: _hara,
              scale: 1.02,
              radius: 16,
              child: Container(
                height: 58,
                alignment: Alignment.center,
                decoration:
                    BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF12C27E), Color(0xFF0E9F6E)]), borderRadius: BorderRadius.circular(16)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.power_settings_new_rounded, color: Colors.white, size: 24),
                  const SizedBox(width: 8),
                  Text('Go online', style: _t(19, AppThemeData.black, Colors.white)),
                ]),
              ),
            ),
          ),
        ]),
      );
}

class _PayNow extends StatelessWidget {
  final int baaki;
  final double wallet;

  const _PayNow({required this.baaki, required this.wallet});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        decoration: _safed(),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Pay ₹$baaki to get orders', style: _t(16.5, AppThemeData.black)),
              Text('Wallet: ${Constant.amountShow(amount: wallet.toString())}', style: _t(12.5, AppThemeData.semiBold, const Color(0xFFFF3B47))),
            ]),
          ),
          Press(
            onTap: () => Get.to(() => const PaymentListScreen(), arguments: {'rakam': baaki}),
            child: Shine(
              child: Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                alignment: Alignment.center,
                decoration:
                    BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFE8460C)]), borderRadius: BorderRadius.circular(14)),
                child: Text('Pay now', style: _t(16, AppThemeData.black, Colors.white)),
              ),
            ),
          ),
        ]),
      );
}

class _Khoj extends StatelessWidget {
  const _Khoj();

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
          decoration: _safed(30),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Radar(size: 36),
            const SizedBox(width: 8),
            Text('Looking for orders…', style: _t(15, AppThemeData.extraBold)),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
//  Order ke card
// ---------------------------------------------------------------------------
class _Pager extends StatefulWidget {
  final List<String> ids;
  final bool naya;
  final HomeScreenMultipleOrderController controller;

  const _Pager({required this.ids, required this.naya, required this.controller});

  @override
  State<_Pager> createState() => _PagerState();
}

class _PagerState extends State<_Pager> {
  int i = 0;

  @override
  Widget build(BuildContext context) {
    if (i >= widget.ids.length) i = 0;
    final id = widget.ids[i];
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (widget.ids.length > 1)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            for (var k = 0; k < widget.ids.length; k++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Press(
                  onTap: () => setState(() => i = k),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color: k == i ? _gehra : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8)],
                    ),
                    child: Text('Order ${k + 1}', style: _t(13, AppThemeData.extraBold, k == i ? Colors.white : _gehra)),
                  ),
                ),
              ),
          ]),
        ),
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        key: ValueKey(id),
        stream: FirebaseFirestore.instance.collection(CollectionName.restaurantOrders).doc(id).snapshots(),
        builder: (_, snap) {
          final d = snap.data?.data();
          if (d == null) {
            return snap.hasData
                ? const SizedBox.shrink()
                : Container(height: 110, decoration: _safed(), child: const Center(child: CircularProgressIndicator()));
          }
          final o = OrderModel.fromJson(d);
          return widget.naya ? _NayaCard(o: o, controller: widget.controller) : _ChaluCard(o: o);
        },
      ),
    ]);
  }
}

/// Naya order — kahan se kahan, kamai, Accept
class _NayaCard extends StatelessWidget {
  final OrderModel o;
  final HomeScreenMultipleOrderController controller;
  final bool demo;

  const _NayaCard({required this.o, required this.controller, this.demo = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: _safed(),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const LiveDot(color: _hara),
          const SizedBox(width: 6),
          Text('New order', style: _t(15, AppThemeData.black, _hara)),
          const Spacer(),
          if (o.driverRequestDeadline != null) _UltiGinti(tak: o.driverRequestDeadline!.toDate()),
        ]),
        const SizedBox(height: 8),
        GuideTarget(
          id: 'home.kamai',
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(o.vendor?.title ?? 'Shop', maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(18, AppThemeData.black)),
                Text('to ${_jagah(o)} · ${_km(o).toStringAsFixed(1)} km',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13, AppThemeData.semiBold, _halka)),
              ]),
            ),
            const SizedBox(width: 10),
            Text(Constant.amountShow(amount: _kamai(o).toString()), style: _t(26, AppThemeData.black, _hara)),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          GuideTarget(
            id: 'home.reject0',
            child: Press(
              onTap: () => demo ? _demoToast() : controller.rejectOrder(o),
              child: Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(color: const Color(0xFFF1F3F7), borderRadius: BorderRadius.circular(16)),
                child: const Icon(Icons.close_rounded, color: _halka, size: 28),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: GuideTarget(
              id: 'home.accept0',
              child: Press(
                onTap: () {
                  HapticFeedback.heavyImpact();
                  demo ? _demoToast() : controller.acceptOrder(o);
                },
                child: Shine(
                  child: Container(
                    height: 58,
                    alignment: Alignment.center,
                    decoration:
                        BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF12C27E), Color(0xFF0E9F6E)]), borderRadius: BorderRadius.circular(16)),
                    child: Text('Accept', style: _t(20, AppThemeData.black, Colors.white)),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ]),
    );
  }
}

/// Accept ka bacha waqt
class _UltiGinti extends StatefulWidget {
  final DateTime tak;

  const _UltiGinti({required this.tak});

  @override
  State<_UltiGinti> createState() => _UltiGintiState();
}

class _UltiGintiState extends State<_UltiGinti> {
  Timer? _ghadi;
  late final int _kul = math.max(1, widget.tak.difference(DateTime.now()).inSeconds);

  @override
  void initState() {
    super.initState();
    _ghadi = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
  }

  @override
  void dispose() {
    _ghadi?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baaki = widget.tak.difference(DateTime.now()).inSeconds;
    if (baaki <= 0) return const SizedBox.shrink();
    final kam = baaki <= 10;
    return ProgressRing(
      value: baaki / _kul,
      size: 38,
      stroke: 4,
      track: const Color(0xFFEEF0F5),
      colors: kam ? const [Color(0xFFFF8A80), Color(0xFFFF3B47)] : const [Color(0xFF7CF5C4), _hara],
      center: Text('$baaki', style: _t(13, AppThemeData.black, kam ? const Color(0xFFFF3B47) : _gehra)),
    );
  }
}

/// Chalta order — kahan jaana hai, aur ek bada button
class _ChaluCard extends StatelessWidget {
  final OrderModel o;
  final bool demo;

  const _ChaluCard({required this.o, this.demo = false});

  bool get _dukaanPar => o.status != Constant.orderInTransit;

  Future<void> _aage() async {
    HapticFeedback.mediumImpact();
    if (demo) return _demoToast();
    if (_dukaanPar) {
      await Get.to(const PickupOrderScreen(), arguments: {"orderModel": o});
    } else {
      final v = await Get.to(const DeliverOrderScreen(), arguments: {"orderModel": o});
      if (v != null) await AudioPlayerService.playSound(false);
    }
  }

  void _raasta() {
    if (demo) return _demoToast();
    if (_dukaanPar) {
      Utils.redirectMap(name: o.vendor?.title ?? 'Shop', latitude: o.vendor?.latitude ?? 0, longLatitude: o.vendor?.longitude ?? 0);
    } else {
      Utils.redirectMap(name: _grahak(o), latitude: o.address?.location?.latitude ?? 0, longLatitude: o.address?.location?.longitude ?? 0);
    }
  }

  void _call() {
    if (demo) return _demoToast();
    if (!_dukaanPar) {
      MaskedCall.lagao(orderId: o.id, seedhaNumber: o.author?.phoneNumber ?? '');
      return;
    }
    final n = o.vendor?.phonenumber;
    if ((n ?? '').isNotEmpty) Constant.makePhoneCall(n!);
  }

  @override
  Widget build(BuildContext context) {
    final taiyar = o.status == Constant.orderShipped;
    final naam = _dukaanPar ? (o.vendor?.title ?? 'Shop') : _grahak(o);
    final pata = _dukaanPar ? (o.vendor?.location ?? '') : _jagah(o);
    final (sandesh, rang) =
        _dukaanPar ? (taiyar ? ('Food is ready', _hara) : ('Being prepared', _halka)) : (_cash(o) ? ('Collect cash', _naranga) : ('Paid online', _hara));
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: _safed(),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        // kadam — ek line
        Row(children: [
          _bindu(true),
          _lakeer(!_dukaanPar),
          _bindu(!_dukaanPar),
          _lakeer(false),
          _bindu(false),
          const SizedBox(width: 10),
          Text(_dukaanPar ? 'Go to shop' : 'Go to customer', style: _t(13, AppThemeData.black, _naranga)),
          const Spacer(),
          Text(sandesh, style: _t(13, AppThemeData.extraBold, rang)),
        ]),
        const SizedBox(height: 10),
        Press(
          onTap: demo ? _demoToast : () => Get.to(const HomeScreen(isAppBarShow: true), arguments: {"orderModel": o}),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(18, AppThemeData.black)),
                if (pata.isNotEmpty) Text(pata, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13, AppThemeData.semiBold, _halka)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFFA7AFC0)),
          ]),
        ),
        const SizedBox(height: 12),
        Row(children: [
          GuideTarget(id: 'home.raasta', child: _gol(Icons.navigation_rounded, const Color(0xFF2F6BFF), _raasta)),
          const SizedBox(width: 8),
          GuideTarget(id: _dukaanPar ? 'home.callDukaan' : 'home.callGrahak', child: _gol(Icons.call_rounded, _hara, _call)),
          const SizedBox(width: 10),
          Expanded(
            child: GuideTarget(
              id: 'home.aage',
              child: Press(
                onTap: _aage,
                child: Shine(
                  child: Container(
                    height: 58,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient:
                          LinearGradient(colors: _dukaanPar ? const [Color(0xFFFFB347), Color(0xFFE8460C)] : const [Color(0xFF12C27E), Color(0xFF0E9F6E)]),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(_dukaanPar ? 'Picked up' : 'Delivered', style: _t(19, AppThemeData.black, Colors.white)),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ]),
    );
  }

  static Widget _bindu(bool chalu) => Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: chalu ? _naranga : const Color(0xFFDDE1EA), shape: BoxShape.circle),
      );

  static Widget _lakeer(bool chalu) => Container(width: 18, height: 3, color: chalu ? _naranga : const Color(0xFFDDE1EA));

  static Widget _gol(IconData ic, Color rang, VoidCallback tap) => Press(
        onTap: tap,
        child: Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(color: rang.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
          child: Icon(ic, color: rang, size: 26),
        ),
      );
}

// ---- DEMO (sirf --dart-define=MISSION_DEMO=true wala test APK) — card ka
//      design dekhne ko nakli order. Koi button Firestore nahi chhoota. ----
final _demoKaunsa = (-1).obs; // -1 band, 0 naya, 1 dukaan, 2 grahak

void _demoToast() => ShowToastDialog.showToast('Demo only — nothing saved');

OrderModel _demoOrder(int k) => OrderModel.fromJson({
      'id': 'demo',
      'status': k == 2 ? Constant.orderInTransit : (k == 1 ? Constant.orderShipped : Constant.driverPending),
      'deliveryCharge': '30',
      'tip_amount': '10',
      'payment_method': 'cod',
      'driverRequestDeadline': Timestamp.fromDate(DateTime.now().add(const Duration(seconds: 45))),
      'vendor': {'title': 'Apna Restaurant', 'location': 'Bus Stand Road, Jhabua', 'latitude': 22.7738, 'longitude': 74.5923, 'phonenumber': ''},
      'author': {'firstName': 'Rahul', 'lastName': 'Sharma', 'phoneNumber': ''},
      'address': {
        'locality': 'Rajwada Chowk',
        'landmark': 'Near Gopal Mandir',
        'location': {'latitude': 22.7612, 'longitude': 74.5951}
      },
    });

Widget _demoButtons() => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        for (final (k, s) in [(0, 'New'), (1, 'Shop'), (2, 'Customer')])
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Press(
              onTap: () => _demoKaunsa.value = _demoKaunsa.value == k ? -1 : k,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(color: const Color(0xCC14213A), borderRadius: BorderRadius.circular(12)),
                child: Text('Demo: $s', style: _t(11.5, AppThemeData.bold, Colors.white)),
              ),
            ),
          ),
      ]),
    );
