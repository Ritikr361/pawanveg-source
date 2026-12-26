import 'dart:async';
import 'dart:io' show Platform;

import 'package:audioplayers/audioplayers.dart';
import 'package:driver/app/home_screen/order_cards.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/controllers/home_screen_multiple_order_controller.dart';
import 'package:driver/models/order_model.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

/// ===========================================================================
///  NAYA ORDER — POORI SCREEN WALA ALERT ("call jaisa") — 30 Sep 2026
///
///  17 Aug ko hataya gaya tha, Sachin ne 30 Sep ko wapas maanga. Is baar
///  halka roop hai (purana commit c046f11 dekho):
///
///    - Ghanti yahan NAHI bajti. Notification khud FLAG_INSISTENT se
///      `new_order.mp3` baar-baar bajata hai — app ka engine der se jaage
///      tab bhi. Ye screen sirf use CHUP karti hai (notification hata kar).
///    - Screen Navigator ke UPAR baithti hai (GetMaterialApp ke `builder`
///      mein) — app ki apni `Get.offAll(...)` ise mita nahi sakti. Purane
///      alert mein yahi dikkat thi: ek pal dikhta aur gayab.
///    - 60 second baad ghanti apne aap chup, screen band. Order notification
///      mein (bina awaaz) pada rehta hai.
///
///  25 Oct 2026 (Sachin: "accha nahi dikh raha, reject ka button, accept ke
///  liye slider"): ab Rapido jaisa — kamai sabse badi, dukaan -> grahak,
///  doori, payment, bacha waqt; laal "Reject" aur "Swipe to accept".
///  Accept/Reject WAHI purana jaancha hua code karta hai jo home card karta
///  hai (HomeScreenMultipleOrderController.acceptOrder / rejectOrder) — yahan
///  apna alag paisa/status ka kaam nahi.
/// ===========================================================================

/// Abhi kaun sa order alert dikhana hai — `null` matlab koi nahi.
final ValueNotifier<Map<String, dynamic>?> orderAlertData = ValueNotifier<Map<String, dynamic>?>(null);

/// Alert ke batan dabne par kya karna hai — NotificationService bharta hai
/// (notification hatana, order ke parde par le jaana). Yahan se seedha import
/// nahi kiya taaki do file ek doosre ko gol-gol import na karein.
typedef OrderAlertAction = Future<void> Function(Map<String, dynamic> data, String result);
OrderAlertAction? onOrderAlertClosed;

/// Native (MainActivity.kt) wala raasta
const MethodChannel orderAlertChannel = MethodChannel('pawanveg/order_alert');

/// Alert band karo. result: 'view' | 'accept' | 'reject' | 'silence' | 'timeout'
Future<void> closeOrderAlert(String result) async {
  final data = orderAlertData.value;
  orderAlertData.value = null;
  if (data == null) return;
  try {
    if (result == 'view' || result == 'accept') {
      // PIN/pattern wala lock ho to wo maango, taaki seedha order dikhe
      await orderAlertChannel.invokeMethod('unlockMaango');
    }
    await orderAlertChannel.invokeMethod('lockScreenChhodo');
  } catch (_) {}
  final cb = onOrderAlertClosed;
  if (cb != null) await cb(data, result);
}

/// Poori app ko lapet kar alert ko sabse upar dikhata hai.
class OrderAlertHost extends StatelessWidget {
  final Widget child;
  const OrderAlertHost({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: orderAlertData,
      builder: (context, data, _) {
        if (data == null) return child;
        return Stack(
          children: [
            child,
            // Navigator ke bahar hai, isliye Directionality/Material khud dena padta hai
            Positioned.fill(
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Material(
                  color: Colors.transparent,
                  child: OrderAlertScreen(
                    // naya order = nayi screen (timer dobara shuru)
                    key: ValueKey(data['orderId']),
                    data: data,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

const _gehra = Color(0xFF14213A);
const _halka = Color(0xFF5A6578);
const _hara = Color(0xFF10B271);
const _laal = Color(0xFFFF3B47);
const _kesari = Color(0xFFE8620C);

class OrderAlertScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  const OrderAlertScreen({super.key, required this.data});

  @override
  State<OrderAlertScreen> createState() => _OrderAlertScreenState();
}

class _OrderAlertScreenState extends State<OrderAlertScreen> with SingleTickerProviderStateMixin {
  static const Duration _timeout = Duration(seconds: 60);
  Timer? _autoStop;
  Timer? _ghadi;
  late final AnimationController _pulse;
  late final DateTime _shuru = DateTime.now();
  bool _done = false;
  bool _kaamChalu = false;
  OrderModel? _order;
  bool _orderDhoondha = false;

  // iPhone (21 Dec 2026): iOS mein FLAG_INSISTENT jaisa kuch nahi, aur app
  // khuli ho to notification ki awaaz hum chup rakhte hain (dohri na baje).
  // Isliye sirf iPhone par yahi screen khud `new_order.mp3` loop mein bajati
  // hai — 60 sec timeout / batan dabte hi band. Android par ye player banta
  // hi nahi, wahan pehle jaisa notification hi bajata hai.
  AudioPlayer? _iosGhanti;

  Future<void> _iosGhantiChalu() async {
    try {
      final p = AudioPlayer();
      _iosGhanti = p;
      await p.setReleaseMode(ReleaseMode.loop);
      await p.setVolume(1.0);
      await p.play(AssetSource('audio/new_order.mp3'));
    } catch (_) {}
  }

  void _iosGhantiBand() {
    final p = _iosGhanti;
    _iosGhanti = null;
    if (p == null) return;
    p.stop().whenComplete(p.dispose).catchError((_) {});
  }

  String _s(String k) => (widget.data[k] ?? '').toString();

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
    // Koi na dekhe to 60 second baad chup — battery aur padosi dono bachein
    _autoStop = Timer(_timeout, () => _finish('timeout'));
    _ghadi = Timer.periodic(const Duration(seconds: 1), (_) => mounted ? setState(() {}) : null);
    if (Platform.isIOS) _iosGhantiChalu();
    _orderLao();
  }

  Future<void> _orderLao() async {
    final id = _s('orderId');
    OrderModel? o;
    if (id.isNotEmpty) {
      try {
        o = await FireStoreUtils.getOrderById(id);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _order = o;
      _orderDhoondha = true;
    });
  }

  void _finish(String result) {
    if (_done) return;
    _done = true;
    _autoStop?.cancel();
    _ghadi?.cancel();
    _iosGhantiBand();
    closeOrderAlert(result);
  }

  @override
  void dispose() {
    _autoStop?.cancel();
    _ghadi?.cancel();
    _iosGhantiBand();
    _pulse.dispose();
    super.dispose();
  }

  /// Bacha waqt — dispatch ki deadline ho to wahi, warna alert ka 60 sec
  int get _baaki {
    final tak = _order?.driverRequestDeadline?.toDate() ?? _shuru.add(_timeout);
    final b = tak.difference(DateTime.now()).inSeconds;
    return b < 0 ? 0 : b;
  }

  HomeScreenMultipleOrderController? _controller() {
    if (Constant.userModel == null) return null; // app abhi jaag hi raha hai
    return Get.isRegistered<HomeScreenMultipleOrderController>()
        ? Get.find<HomeScreenMultipleOrderController>()
        : Get.put(HomeScreenMultipleOrderController());
  }

  /// Order abhi bhi isi rider ka hai? (doosre ne le liya ho / grahak ne cancel kiya ho)
  Future<OrderModel?> _taazaOrder() async {
    final o = await FireStoreUtils.getOrderById(_s('orderId'));
    if (o == null || o.status != Constant.driverPending) return null;
    final mera = FireStoreUtils.getCurrentUid();
    if (o.pendingDriverId != null && o.pendingDriverId!.isNotEmpty && o.pendingDriverId != mera) return null;
    return o;
  }

  Future<void> _accept() async {
    if (_kaamChalu) return;
    final c = _controller();
    if (c == null || _order == null) {
      _finish('view'); // order ka data nahi mila — home par jaakar wahan se
      return;
    }
    setState(() => _kaamChalu = true);
    HapticFeedback.heavyImpact();
    try {
      final o = await _taazaOrder();
      if (o == null) {
        ShowToastDialog.showToast("This order is no longer available");
        _finish('reject');
        return;
      }
      await c.acceptOrder(o);
      _finish('accept');
    } catch (e) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Could not accept. Please try from the home screen.");
      _finish('view');
    }
  }

  Future<void> _reject() async {
    if (_kaamChalu) return;
    final c = _controller();
    setState(() => _kaamChalu = true);
    try {
      final o = c == null ? null : await _taazaOrder();
      if (o != null) await c!.rejectOrder(o);
    } catch (_) {
      ShowToastDialog.closeLoader();
    }
    _finish('reject');
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final baaki = _baaki;
    final kamai = o != null ? riderKiKamai(o) : null;
    final cash = o != null && ((o.paymentMethod ?? '').toLowerCase().contains('cod') || (o.paymentMethod ?? '').toLowerCase().contains('cash'));
    final dukaan = o?.vendor?.title ?? '';
    final dukaanPata = o?.vendor?.location ?? '';
    final grahakPata = o?.address?.locality ?? o?.address?.address ?? '';
    final doori = o != null ? riderKiDoori(o) : 0.0;
    // Naam aur saamaan order se — FCM wala sirf tab jab order na mile
    final grahak = (o?.author?.fullName() ?? '').trim().isNotEmpty ? o!.author!.fullName().trim() : (_s('customerName').isNotEmpty ? _s('customerName') : 'Customer');
    final saamaan = (o?.products ?? []).isNotEmpty
        ? o!.products!.map((p) => '${p.quantity ?? 1} x ${p.name ?? ''}').join(', ')
        : _s('itemsSummary');

    return PopScope(
      // Back se galti se band na ho — order chhoot jayega
      canPop: false,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF0E1830), Color(0xFF1C2E57), Color(0xFF3A1E12)],
              ),
            ),
            child: SafeArea(
              child: Column(children: [
                // ---- upar: dhadkan + New order + bacha waqt ----
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: Row(children: [
                    SizedBox(
                      width: 64,
                      height: 64,
                      child: Stack(alignment: Alignment.center, children: [
                        AnimatedBuilder(
                          animation: _pulse,
                          builder: (_, __) => CustomPaint(size: const Size.square(64), painter: _GherePainter(_pulse.value)),
                        ),
                        // 25 Oct 2026: PawanVeg ki pehchaan — safed logo, driver ka kesari
                        Container(
                          width: 46,
                          height: 46,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(color: _kesari, borderRadius: BorderRadius.circular(14)),
                          child: Image.asset('assets/images/ic_logo_mark.png', fit: BoxFit.contain),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('PAWANVEG RIDER', style: TextStyle(color: Color(0xFFFFB347), fontSize: 12.5, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                        Text('New order!', style: TextStyle(color: Colors.white, fontSize: 28, height: 1.1, fontWeight: FontWeight.w900)),
                      ]),
                    ),
                    _Ghadi(baaki: baaki, kul: _timeout.inSeconds),
                  ]),
                ),
                const SizedBox(height: 18),
                // ---- kamai — sabse badi ----
                Text('You earn', style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 15, fontWeight: FontWeight.w700)),
                Text(
                  kamai != null ? Constant.amountShow(amount: kamai.toString()) : '—',
                  style: const TextStyle(color: Color(0xFF7CF5C4), fontSize: 52, height: 1.1, fontWeight: FontWeight.w900),
                ),
                if (o != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      _Chip(Icons.route_rounded, '${doori.toStringAsFixed(1)} km'),
                      const SizedBox(width: 8),
                      _Chip(cash ? Icons.payments_rounded : Icons.phone_android_rounded,
                          cash ? 'Collect ${Constant.amountShow(amount: (o.totalAmount ?? 0).toString())}' : 'Paid online'),
                    ]),
                  ),
                const SizedBox(height: 18),
                // ---- dukaan -> grahak ----
                // Card upar, bacha khaali hissa beech mein — Reject/slider neeche angoothe ke paas
                Expanded(
                  child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: 16),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                    child: SingleChildScrollView(
                      child: o == null
                          ? _bina(context)
                          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              _Jagah(rang: _kesari, icon: Icons.storefront_rounded, upar: 'PICKUP', naam: dukaan, pata: dukaanPata),
                              Padding(
                                padding: const EdgeInsets.only(left: 17),
                                child: Container(width: 2, height: 18, color: const Color(0xFFE2E6EE)),
                              ),
                              _Jagah(
                                  rang: _hara,
                                  icon: Icons.location_on_rounded,
                                  upar: 'DROP',
                                  naam: grahak,
                                  pata: grahakPata),
                              if (saamaan.isNotEmpty) ...[
                                const Divider(height: 22),
                                Row(children: [
                                  const Icon(Icons.shopping_bag_rounded, color: _halka, size: 18),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(saamaan, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _gehra, fontSize: 14.5, fontWeight: FontWeight.w700))),
                                ]),
                              ],
                            ]),
                    ),
                  ),
                  ),
                ),
                const SizedBox(height: 14),
                // ---- neeche: Reject + Swipe to accept ----
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                  child: _kaamChalu
                      ? const SizedBox(height: 66, child: Center(child: CircularProgressIndicator(color: Colors.white)))
                      : Row(children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(33),
                            onTap: _reject,
                            child: Container(
                              width: 66,
                              height: 66,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _laal.withValues(alpha: 0.15),
                                border: Border.all(color: _laal, width: 2),
                              ),
                              child: const Icon(Icons.close_rounded, color: _laal, size: 32),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: o == null && _orderDhoondha
                                ? _SaadaButton(text: 'Open app', onTap: () => _finish('view'))
                                : SwipeToAccept(onAccept: _accept),
                          ),
                        ]),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('Reject', style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 12.5, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 22),
                    TextButton.icon(
                      onPressed: () => _finish('silence'),
                      icon: const Icon(Icons.notifications_off_rounded, color: Colors.white54, size: 18),
                      label: const Text('Silence', style: TextStyle(color: Colors.white54, fontSize: 13.5, fontWeight: FontWeight.w700)),
                    ),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// Order Firestore se na mila (test, ya net nahi) — jo FCM mein aaya wahi dikhao
  Widget _bina(BuildContext context) {
    if (!_orderDhoondha) {
      return const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(color: _hara)));
    }
    Widget row(IconData i, String l, String v) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Icon(i, color: _halka, size: 18),
            const SizedBox(width: 8),
            Text('$l: ', style: const TextStyle(color: _halka, fontSize: 14, fontWeight: FontWeight.w600)),
            Expanded(child: Text(v, style: const TextStyle(color: _gehra, fontSize: 15, fontWeight: FontWeight.w800))),
          ]),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_s('customerName').isNotEmpty) row(Icons.person_rounded, 'Customer', _s('customerName')),
      if (_s('itemsSummary').isNotEmpty) row(Icons.shopping_bag_rounded, 'Items', _s('itemsSummary')),
      if (_s('amount').isNotEmpty) row(Icons.receipt_long_rounded, 'Order value', _s('amount')),
      if (_s('customerName').isEmpty && _s('itemsSummary').isEmpty) row(Icons.info_rounded, 'Details', _s('body')),
    ]);
  }
}

/// Bacha waqt — gol ghadi, 10 sec se kam par laal
class _Ghadi extends StatelessWidget {
  final int baaki;
  final int kul;
  const _Ghadi({required this.baaki, required this.kul});

  @override
  Widget build(BuildContext context) {
    final kam = baaki <= 10;
    return SizedBox(
      width: 56,
      height: 56,
      child: Stack(alignment: Alignment.center, children: [
        CircularProgressIndicator(
          value: kul == 0 ? 0 : (baaki / kul).clamp(0.0, 1.0),
          strokeWidth: 5,
          backgroundColor: Colors.white12,
          color: kam ? _laal : const Color(0xFF7CF5C4),
        ),
        Text('$baaki', style: TextStyle(color: kam ? _laal : Colors.white, fontSize: 18, fontWeight: FontWeight.w900)),
      ]),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Chip(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: Colors.white, size: 16),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 13.5, fontWeight: FontWeight.w800)),
        ]),
      );
}

class _Jagah extends StatelessWidget {
  final Color rang;
  final IconData icon;
  final String upar;
  final String naam;
  final String pata;
  const _Jagah({required this.rang, required this.icon, required this.upar, required this.naam, required this.pata});

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: rang.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: Icon(icon, color: rang, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(upar, style: TextStyle(color: rang, fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
            Text(naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _gehra, fontSize: 17, fontWeight: FontWeight.w900)),
            if (pata.isNotEmpty)
              Text(pata, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _halka, fontSize: 13.5, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]);
}

class _SaadaButton extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const _SaadaButton({required this.text, required this.onTap});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 66,
        child: ElevatedButton(
          onPressed: onTap,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: _hara,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(33)),
          ),
          child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)),
        ),
      );
}

/// "Swipe to accept" — Rapido jaisa. Galti se tap par accept nahi hota;
/// 85% tak kheenchne par hi. Chhodne par gola wapas.
class SwipeToAccept extends StatefulWidget {
  final VoidCallback onAccept;
  const SwipeToAccept({super.key, required this.onAccept});

  @override
  State<SwipeToAccept> createState() => _SwipeToAcceptState();
}

class _SwipeToAcceptState extends State<SwipeToAccept> with SingleTickerProviderStateMixin {
  static const double _gola = 58;
  double _x = 0;
  bool _hoGaya = false;
  late final AnimationController _chamak = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _chamak.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final max = c.maxWidth - _gola - 8;
      final bhara = max <= 0 ? 0.0 : (_x / max).clamp(0.0, 1.0);
      return Container(
        height: 66,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFF12C27E), Color(0xFF0E9F6E)]),
          borderRadius: BorderRadius.circular(33),
          boxShadow: const [BoxShadow(color: Color(0x5510B271), blurRadius: 18, offset: Offset(0, 6))],
        ),
        child: Stack(alignment: Alignment.centerLeft, children: [
          // chalti chamak — "kheencho" ka ishaara
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(33),
              child: AnimatedBuilder(
                animation: _chamak,
                builder: (_, __) => FractionalTranslation(
                  translation: Offset(-1 + _chamak.value * 2, 0),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.18), Colors.white.withValues(alpha: 0)]),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Opacity(
              opacity: 1 - bhara,
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(width: 40),
                Text('Swipe to accept', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                SizedBox(width: 6),
                Icon(Icons.keyboard_double_arrow_right_rounded, color: Colors.white, size: 24),
              ]),
            ),
          ),
          Positioned(
            left: 4 + _x,
            child: GestureDetector(
              onHorizontalDragUpdate: (d) {
                if (_hoGaya) return;
                setState(() => _x = (_x + d.delta.dx).clamp(0.0, max));
              },
              onHorizontalDragEnd: (_) {
                if (_hoGaya) return;
                if (_x >= max * 0.85) {
                  setState(() {
                    _x = max;
                    _hoGaya = true;
                  });
                  widget.onAccept();
                } else {
                  setState(() => _x = 0);
                }
              },
              child: Container(
                width: _gola,
                height: _gola,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Icon(_hoGaya ? Icons.check_rounded : Icons.arrow_forward_rounded, color: _hara, size: 30),
              ),
            ),
          ),
        ]),
      );
    });
  }
}

/// Phailte ghere (radar jaisa) — order aa raha hai
class _GherePainter extends CustomPainter {
  final double t;

  _GherePainter(this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    for (var i = 0; i < 3; i++) {
      final x = (t / 2 + i / 3) % 1;
      canvas.drawCircle(
        o,
        r * (0.45 + 0.55 * x),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = const Color(0xFF7CF5C4).withValues(alpha: 0.55 * (1 - x)),
      );
    }
  }

  @override
  bool shouldRepaint(_GherePainter o) => o.t != t;
}
