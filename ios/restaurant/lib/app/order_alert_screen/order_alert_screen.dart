import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/models/order_model.dart';
import 'package:restaurant/utils/fire_store_utils.dart';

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
///  Ye screen koi order accept/reject NAHI karti — "View Order" sirf app ke
///  order wale parde par le jaata hai, jahan dukaandar time chun kar accept
///  karta hai (wahi purana, jaancha hua rasta).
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

/// Alert band karo. result: 'view' | 'silence' | 'timeout'
Future<void> closeOrderAlert(String result) async {
  final data = orderAlertData.value;
  orderAlertData.value = null;
  if (data == null) return;
  try {
    if (result == 'view') {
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

// ===========================================================================
//  27 Oct 2026 — naya roop, driver app jaisa (0c040f5)
//
//  Sachin: "jaisa driver app mein kiya". PawanVeg logo + "PAWANVEG STORE",
//  bacha waqt ki gol ghadi, order ki rakam sabse badi, Cash/Paid online,
//  grahak aur poori item list (Firestore se taaza order — FCM wala data sirf
//  tab jab order na mile).
//
//  Accept/Reject yahan JAAN-BOOJH KAR NAHI hai: dukaan accept karte waqt
//  banne ka time daalti hai (home_screen.dart ka dialog) aur reject par
//  refund chalta hai. Wo jaancha hua rasta hi rehne do — "Open order"
//  seedha order ki list par le jaata hai.
// ===========================================================================
const Color _navy = Color(0xFF123A6B);
const Color _hara = Color(0xFF16A34A);
const Color _laal = Color(0xFFE5484D);
const Color _gehra = Color(0xFF14213A);
const Color _halka = Color(0xFF6B7385);

class OrderAlertScreen extends StatefulWidget {
  final Map<String, dynamic> data;
  const OrderAlertScreen({super.key, required this.data});

  @override
  State<OrderAlertScreen> createState() => _OrderAlertScreenState();
}

class _OrderAlertScreenState extends State<OrderAlertScreen> with SingleTickerProviderStateMixin {
  static const Duration _timeout = Duration(seconds: 60);
  Timer? _autoStop;
  Timer? _tik;
  late final AnimationController _pulse;
  bool _done = false;
  int _baaki = _timeout.inSeconds;
  OrderModel? _order;
  bool _orderDhoondha = false;

  String _s(String k) => (widget.data[k] ?? '').toString();

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
    // Koi na dekhe to 60 second baad chup — battery aur padosi dono bachein
    _autoStop = Timer(_timeout, () => _finish('timeout'));
    _tik = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _baaki > 0) setState(() => _baaki--);
    });
    _orderLao();
  }

  Future<void> _orderLao() async {
    final id = _s('orderId');
    OrderModel? o;
    if (id.isNotEmpty) {
      try {
        o = await FireStoreUtils.getOrderByOrderId(id);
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
    _tik?.cancel();
    closeOrderAlert(result);
  }

  @override
  void dispose() {
    _autoStop?.cancel();
    _tik?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final orderId = _s('orderId');
    final shortId = orderId.length > 8 ? orderId.substring(0, 8).toUpperCase() : orderId.toUpperCase();
    final pm = (o?.paymentMethod ?? _s('paymentMethod')).toLowerCase();
    final cash = pm.contains('cod') || pm.contains('cash');
    final rakam = o?.totalAmount != null ? Constant.amountShow(amount: o!.totalAmount.toString()) : _s('amount');
    final grahak = (o?.author?.fullName() ?? '').trim().isNotEmpty
        ? o!.author!.fullName().trim()
        : (_s('customerName').isNotEmpty ? _s('customerName') : 'Customer');
    final items = o?.products ?? [];
    final kitneItem = items.fold<int>(0, (s, p) => s + (p.quantity ?? 1));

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
                colors: [Color(0xFF0B1A33), Color(0xFF123A6B), Color(0xFF0E3B2A)],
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
                        Container(
                          width: 46,
                          height: 46,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: _navy,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Image.asset('assets/images/ic_logo_mark.png', fit: BoxFit.contain),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('PAWANVEG STORE',
                            style: TextStyle(color: Color(0xFF8FB8FF), fontSize: 12.5, fontWeight: FontWeight.w900, letterSpacing: 1.4)),
                        const Text('New order!',
                            style: TextStyle(color: Colors.white, fontSize: 28, height: 1.1, fontWeight: FontWeight.w900)),
                        if (shortId.isNotEmpty)
                          Text('#$shortId',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 13, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    _Ghadi(baaki: _baaki, kul: _timeout.inSeconds),
                  ]),
                ),
                const SizedBox(height: 18),
                // ---- order ki rakam — sabse badi ----
                Text('Order value',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 15, fontWeight: FontWeight.w700)),
                Text(
                  rakam.isNotEmpty ? rakam : '—',
                  style: const TextStyle(color: Color(0xFF7CF5C4), fontSize: 48, height: 1.1, fontWeight: FontWeight.w900),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    if (kitneItem > 0) ...[
                      _Chip(Icons.shopping_bag_rounded, kitneItem == 1 ? '1 item' : '$kitneItem items'),
                      const SizedBox(width: 8),
                    ],
                    if (pm.isNotEmpty)
                      _Chip(cash ? Icons.payments_rounded : Icons.phone_android_rounded, cash ? 'Cash on delivery' : 'Paid online'),
                  ]),
                ),
                const SizedBox(height: 18),
                // ---- grahak + saamaan ----
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      width: double.infinity,
                      margin: const EdgeInsets.symmetric(horizontal: 16),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22)),
                      child: SingleChildScrollView(
                        child: !_orderDhoondha
                            ? const SizedBox(height: 120, child: Center(child: CircularProgressIndicator(color: _navy)))
                            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(color: _navy.withValues(alpha: 0.1), shape: BoxShape.circle),
                                    child: const Icon(Icons.person_rounded, color: _navy, size: 20),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      const Text('CUSTOMER',
                                          style: TextStyle(color: _halka, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 1)),
                                      Text(grahak, style: const TextStyle(color: _gehra, fontSize: 17, fontWeight: FontWeight.w900)),
                                    ]),
                                  ),
                                ]),
                                const Divider(height: 24),
                                if (items.isNotEmpty)
                                  ...items.map((p) => Padding(
                                        padding: const EdgeInsets.only(bottom: 8),
                                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                            decoration:
                                                BoxDecoration(color: _hara.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                                            child: Text('${p.quantity ?? 1} x',
                                                style: const TextStyle(color: _hara, fontSize: 14, fontWeight: FontWeight.w900)),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(p.name ?? '',
                                                style: const TextStyle(color: _gehra, fontSize: 15.5, fontWeight: FontWeight.w700)),
                                          ),
                                        ]),
                                      ))
                                else if (_s('itemsSummary').isNotEmpty)
                                  Text(_s('itemsSummary'),
                                      style: const TextStyle(color: _gehra, fontSize: 15.5, fontWeight: FontWeight.w700))
                                else if (_s('body').isNotEmpty)
                                  Text(_s('body'), style: const TextStyle(color: _gehra, fontSize: 15, fontWeight: FontWeight.w600)),
                              ]),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // ---- neeche: bada Open order + chhota Silence ----
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: SizedBox(
                    width: double.infinity,
                    height: 62,
                    child: ElevatedButton.icon(
                      onPressed: () => _finish('view'),
                      icon: const Icon(Icons.receipt_long_rounded, color: Colors.white),
                      label: const Text('Open order',
                          style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _hara,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(31)),
                      ),
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _finish('silence'),
                  icon: const Icon(Icons.notifications_off_rounded, color: Colors.white54, size: 18),
                  label: const Text('Silence', style: TextStyle(color: Colors.white54, fontSize: 14, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 4),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Logo ke peeche phailte ghere
class _GherePainter extends CustomPainter {
  final double t;
  _GherePainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    for (var i = 0; i < 2; i++) {
      final v = (t + i * 0.5) % 1.0;
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF7CF5C4).withValues(alpha: (1 - v) * 0.7);
      canvas.drawCircle(c, 22 + v * 12, p);
    }
  }

  @override
  bool shouldRepaint(_GherePainter old) => old.t != t;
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
        SizedBox.expand(
          child: CircularProgressIndicator(
            value: kul == 0 ? 0 : (baaki / kul).clamp(0.0, 1.0),
            strokeWidth: 5,
            backgroundColor: Colors.white12,
            color: kam ? _laal : const Color(0xFF7CF5C4),
          ),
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
