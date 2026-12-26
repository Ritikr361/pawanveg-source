import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ============================================================================
//  HINDI AAWAZ WALA GUIDE — 7 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: driver (rider) jise phone chalana nahi aata, use Zomato/Swiggy jaisa
//  Hindi aawaz ke saath har kadam samjhao.
//
//  Kaise kaam karta hai:
//    1. Screen ke button ko `GuideTarget(id: 'home.newOrder', child: ...)` mein
//       lapeto. Ye sirf apni jagah yaad rakhta hai — GlobalKey nahi, isliye ek
//       hi id do jagah lag jaye to bhi app nahi tootta.
//    2. `guides.dart` mein har screen ka guide: kadam = (target id, Hindi line,
//       English line, aawaz ki file).
//    3. Screen pehli baar khule to `GuideRunner.pehliBaar(context, 'menu')` —
//       ek baar dekh liya to dobara apne aap nahi. ❓ button (`GuideHelpButton`)
//       se kabhi bhi dobara.
//
//  Aawaz pehle se bani hai (Gemini TTS, "Kore") — `assets/guide/<file>.mp3`.
//  Phone ki robot aawaz nahi, aur bina internet chalti hai.
// ============================================================================

class GuideStep {
  const GuideStep({this.target, required this.hi, required this.en, required this.audio, this.demo, this.ghanti = false});

  /// `GuideTarget` ki id. null = screen ke beech mein bina chamak ke.
  final String? target;

  /// Guide apna naqli order card dikhaye — kaunsa padaav: 'naya' (order aaya),
  /// 'dukaan' (accept ke baad), 'pickup', 'deliver'. null = asli screen.
  /// `demo.*` target isi card mein hain.
  final String? demo;

  /// Aawaz se pehle naye order wali ghanti bajao (`assets/guide_ghanti.mp3`).
  final bool ghanti;
  final String hi;
  final String en;

  /// `assets/guide/` ke andar file ka naam, bina `.mp3`.
  final String audio;
}

class Guide {
  const Guide({required this.id, required this.titleHi, required this.titleEn, required this.icon, required this.steps, this.open});

  final String id;
  final String titleHi;
  final String titleEn;
  final IconData icon;
  final List<GuideStep> steps;

  /// "Seekhiye" list se chalane par pehle ye screen kholo (null = jahan ho wahin).
  final Future<void> Function()? open;
}

// ----------------------------------------------------------------- targets

class _Jagah {
  static final Map<String, BuildContext> _map = {};
}

/// Kisi bhi widget ko guide ke liye nishaan banao.
class GuideTarget extends StatefulWidget {
  const GuideTarget({super.key, required this.id, required this.child});

  final String id;
  final Widget child;

  @override
  State<GuideTarget> createState() => _GuideTargetState();
}

class _GuideTargetState extends State<GuideTarget> {
  @override
  Widget build(BuildContext context) {
    _Jagah._map[widget.id] = context;
    return widget.child;
  }

  @override
  void dispose() {
    if (_Jagah._map[widget.id] == context) _Jagah._map.remove(widget.id);
    super.dispose();
  }
}

// ----------------------------------------------------------------- runner

class GuideRunner {
  static OverlayEntry? _entry;
  static final AudioPlayer _player = AudioPlayer();
  static final AudioPlayer _ghanti = AudioPlayer();
  static bool get chalRahaHai => _entry != null;

  static String _prefKey(String id) => 'guide_done_$id';

  /// Screen pehli baar khuli ho to guide chalao. Har screen ke initState se
  /// (post-frame) bulao.
  static Future<void> pehliBaar(BuildContext context, Guide guide) async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool(_prefKey(guide.id)) == true) return;
    } catch (_) {
      return;
    }
    // Screen ko jamne do (list, Obx) — warna target abhi bane hi nahi hote.
    await Future.delayed(const Duration(milliseconds: 700));
    if (!context.mounted || chalRahaHai) return;
    await start(context, guide);
  }

  static Future<void> start(BuildContext context, Guide guide) async {
    if (chalRahaHai) return;
    final overlay = Overlay.of(context, rootOverlay: true);
    final done = Completer<void>();
    _entry = OverlayEntry(
      builder: (_) => _GuideLayer(
        guide: guide,
        onBand: (poora) async {
          _entry?.remove();
          _entry = null;
          await rokho();
          await _yaadRakho(guide.id, poora);
          if (!done.isCompleted) done.complete();
        },
      ),
    );
    overlay.insert(_entry!);
    return done.future;
  }

  static Future<void> bajao(String audio) async {
    try {
      await _ghanti.stop();
      await _player.stop();
      await _player.play(AssetSource('guide/$audio.mp3'));
    } catch (e) {
      debugPrint('[guide] aawaz nahi baji ($audio): $e');
    }
  }

  static Future<void> rokho() async {
    try {
      await _player.stop();
      await _ghanti.stop();
    } catch (_) {}
  }

  /// Naqli order ke saath asli order wali ghanti — kuch second.
  static Future<void> ghantiBajao() async {
    try {
      await _player.stop();
      await _ghanti.stop();
      await _ghanti.play(AssetSource('guide_ghanti.mp3'));
    } catch (e) {
      debugPrint('[guide] ghanti nahi baji: $e');
    }
  }

  static Future<void> _yaadRakho(String id, bool poora) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_prefKey(id), true);
    } catch (_) {}
    // Admin dekh sake kaunsi dukaan kahan atki — sirf poora dekha hua guide.
    if (!poora) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return;
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'guidesDekhe': FieldValue.arrayUnion([id]),
      });
    } catch (e) {
      debugPrint('[guide] progress save nahi hua: $e');
    }
  }

  /// "Seekhiye" se chalaya — screen khulte hi apne aap wala dobara na chale.
  static Future<void> dekhaHuaMaano(String id) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_prefKey(id), true);
    } catch (_) {}
  }

  /// Saare guide dobara "naye" (Seekhiye screen ka "sab phir se dikhao").
  static Future<void> sabRiset(Iterable<String> ids) async {
    try {
      final p = await SharedPreferences.getInstance();
      for (final id in ids) {
        await p.remove(_prefKey(id));
      }
    } catch (_) {}
  }
}

// ----------------------------------------------------------------- overlay UI

class _GuideLayer extends StatefulWidget {
  const _GuideLayer({required this.guide, required this.onBand});

  final Guide guide;
  final Future<void> Function(bool poora) onBand;

  @override
  State<_GuideLayer> createState() => _GuideLayerState();
}

class _GuideLayerState extends State<_GuideLayer> with SingleTickerProviderStateMixin {
  int _i = 0;
  Rect? _rect;
  late final AnimationController _dhadkan =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  static const _rang = Color(0xFF123A6B); // navy chamak — kesari driver app par saaf dikhti hai

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _dikhao());
  }

  @override
  void dispose() {
    _dhadkan.dispose();
    super.dispose();
  }

  List<GuideStep> get _steps => widget.guide.steps;

  // Har _dikhao ki apni "baari". Aage/Peeche jaldi dabane par purana _dikhao
  // (jo abhi target dhoondh raha tha) beech mein ruk jaata hai — pehle wo bhi
  // _i++ kar deta tha aur ek saath do kadam chhoot jaate the (7 Oct 2026).
  int _baari = 0;

  Future<void> _dikhao() async {
    final meri = ++_baari;
    final step = _steps[_i];
    Rect? rect;
    BuildContext? ctx;
    if (step.target != null) {
      // Target thoda der se ban sakta hai (list, Obx) — 1.2 sec tak dekho.
      for (var n = 0; n < 6; n++) {
        final c = _Jagah._map[step.target];
        if (c != null && c.mounted) {
          ctx = c;
          break;
        }
        await Future.delayed(const Duration(milliseconds: 200));
        if (!mounted || meri != _baari) return;
      }
      // Target is waqt screen par nahi (khaali list, permission) — kadam CHHODTE
      // NAHI: dabba beech mein aata hai aur aawaz bolti hai. Pehle chupchaap aage
      // badh jaata tha, dukaanwala samajh hi nahi paata tha kya hua.
    }
    if (ctx != null && ctx.mounted) {
      try {
        await Scrollable.ensureVisible(ctx, alignment: 0.35, duration: const Duration(milliseconds: 300));
      } catch (_) {}
      await Future.delayed(const Duration(milliseconds: 60));
      if (!mounted || meri != _baari) return;
      final box = ctx.mounted ? ctx.findRenderObject() : null;
      if (box is RenderBox && box.attached && box.hasSize) {
        final o = box.localToGlobal(Offset.zero);
        rect = o & box.size;
      }
    }
    if (!mounted || meri != _baari) return;
    setState(() => _rect = rect);
    if (step.ghanti) {
      await GuideRunner.ghantiBajao();
      await Future.delayed(const Duration(milliseconds: 3200));
      if (!mounted || meri != _baari) return;
    }
    GuideRunner.bajao(step.audio);
  }

  void _aage() {
    if (_i >= _steps.length - 1) {
      widget.onBand(true);
      return;
    }
    setState(() {
      _i++;
      _rect = null;
    });
    _dikhao();
  }

  void _peeche() {
    if (_i == 0) return;
    setState(() {
      _i--;
      _rect = null;
    });
    _dikhao();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final pad = MediaQuery.of(context).padding;
    final step = _steps[_i];
    final hole = _rect?.inflate(8);
    final demo = step.demo != null;

    // Dabba: target neeche aadhe mein ho to upar, warna neeche.
    final upar = hole != null && hole.center.dy > size.height * 0.55;
    const bubbleW = 340.0;
    final w = math.min(bubbleW, size.width - 24);
    final left = hole == null ? (size.width - w) / 2 : (hole.center.dx - w / 2).clamp(12.0, size.width - w - 12);

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // Kaala parda + chamakta chhed
          Positioned.fill(
            child: GestureDetector(
              onTap: () {}, // neeche ke button galti se na dabein
              child: AnimatedBuilder(
                animation: _dhadkan,
                builder: (_, __) => CustomPaint(painter: _Parda(hole: demo ? null : hole, t: _dhadkan.value, rang: _rang)),
              ),
            ),
          ),
          // Naqli order: parde ke UPAR (andhera nahi), aur chamak card ke upar
          // alag se — warna parda card ko bhi dhak deta.
          if (demo)
            Positioned(
              left: 16,
              right: 16,
              top: pad.top + 56,
              child: IgnorePointer(child: _NaqliOrder(padaav: step.demo!)),
            ),
          if (demo && hole != null)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _dhadkan,
                  builder: (_, __) => CustomPaint(painter: _Parda(hole: hole, t: _dhadkan.value, rang: _rang, sirfGhera: true)),
                ),
              ),
            ),
          Positioned(
            left: left,
            width: w,
            top: hole == null ? null : (upar ? null : math.min(hole.bottom + 14, size.height - 260)),
            bottom: hole == null ? null : (upar ? math.max(size.height - hole.top + 14, pad.bottom + 12) : null),
            child: hole == null ? const SizedBox.shrink() : _dabba(step, w),
          ),
          if (hole == null) Center(child: _dabba(step, w)),
        ],
      ),
    );
  }

  Widget _dabba(GuideStep step, double w) {
    final last = _i == _steps.length - 1;
    return Container(
      width: w,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 18, offset: Offset(0, 6))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(
              child: Text('${widget.guide.titleHi} · ${_i + 1}/${_steps.length}',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFFB44A06))),
            ),
            IconButton(
              tooltip: 'फिर से सुनिए / Play again',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.volume_up_rounded, color: Color(0xFF123A6B)),
              onPressed: () => GuideRunner.bajao(step.audio),
            ),
          ]),
          Text(step.hi, style: const TextStyle(fontSize: 19, height: 1.35, fontWeight: FontWeight.w700, color: Color(0xFF14213A))),
          const SizedBox(height: 4),
          Text(step.en, style: const TextStyle(fontSize: 13, height: 1.3, color: Color(0xFF5A6578))),
          const SizedBox(height: 8),
          Row(children: [
            TextButton(onPressed: () => widget.onBand(false), child: const Text('छोड़िए / Skip')),
            const Spacer(),
            if (_i > 0)
              IconButton(tooltip: 'पीछे / Back', onPressed: _peeche, icon: const Icon(Icons.arrow_back_rounded)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF123A6B), minimumSize: const Size(96, 44)),
              onPressed: _aage,
              child: Text(last ? 'समझ गया ✓' : 'आगे →', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ]),
        ],
      ),
    );
  }
}

class _Parda extends CustomPainter {
  _Parda({required this.hole, required this.t, required this.rang, this.sirfGhera = false});

  final Rect? hole;
  final bool sirfGhera;
  final double t;
  final Color rang;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0xB3000000);
    if (hole == null) {
      canvas.drawRect(Offset.zero & size, dim);
      return;
    }
    final r = RRect.fromRectAndRadius(hole!, const Radius.circular(14));
    if (sirfGhera) {
      _ghera(canvas, r);
      return;
    }
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(r);
    canvas.drawPath(path, dim);
    _ghera(canvas, r);
  }

  // Dhadakta ghera
  void _ghera(Canvas canvas, RRect r) {
    canvas.drawRRect(r, Paint()..color = rang..style = PaintingStyle.stroke..strokeWidth = 3);
    final bahar = r.inflate(4 + 10 * t);
    canvas.drawRRect(
        bahar,
        Paint()
          ..color = rang.withValues(alpha: (1 - t) * 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(_Parda old) => old.hole != hole || old.t != t || old.sirfGhera != sirfGhera;
}

// ----------------------------------------------------------------- naqli order

/// Driver ke ek order ka poora safar — naqli, sirf dikhane ke liye (8 Oct 2026).
/// Har padaav asli screen ke button jaisa dikhta hai, label bhi wahi (English);
/// Hindi aawaz samjhati hai.
class _NaqliOrder extends StatelessWidget {
  const _NaqliOrder({required this.padaav});

  final String padaav;

  static const _hara = Color(0xFF10B271);
  static const _laal = Color(0xFFFF3840);
  static const _neela = Color(0xFF123A6B);
  static const _gehra = Color(0xFF1F2937);
  static const _halka = Color(0xFF4B5563);

  Widget _row(String a, String b, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(
              child: Text(a,
                  style: TextStyle(fontSize: 15, color: bold ? _gehra : _halka, fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
          Text(b, style: TextStyle(fontSize: 15, color: _gehra, fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
        ]),
      );

  Widget _button(String t, Color c, {IconData? icon}) => Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(22)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, color: Colors.white, size: 18), const SizedBox(width: 6)],
          Text(t, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _paisa(String a, String b, Color c, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(a,
                  style: TextStyle(fontSize: 14, color: bold ? _gehra : _halka, fontWeight: bold ? FontWeight.w700 : FontWeight.w400))),
          Text(b, style: TextStyle(fontSize: 15, color: c, fontWeight: FontWeight.w800)),
        ]),
      );

  Widget _tick(String t) => Row(children: [
        const Icon(Icons.check_box_outline_blank_rounded, color: _hara, size: 22),
        const SizedBox(width: 8),
        Expanded(child: Text(t, style: const TextStyle(fontSize: 15, color: _hara, fontWeight: FontWeight.w600))),
      ]);

  Widget _jagah(IconData icon, Color c, String naam, String pata, {String? callId}) => Row(children: [
        Icon(icon, color: c, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(naam, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _gehra)),
            Text(pata, style: const TextStyle(fontSize: 13, color: _halka)),
          ]),
        ),
        if (callId != null)
          GuideTarget(
            id: callId,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFD1D5DB))),
              child: const Icon(Icons.call_rounded, color: _hara, size: 20),
            ),
          ),
      ]);

  Widget _items() => GuideTarget(
        id: 'demo.items',
        child: Column(children: [
          _row('3 x Tawa Roti', ''),
          _row('1 x Paneer Butter Masala', ''),
          _row('2 x Chaas', ''),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final List<Widget> andar;
    switch (padaav) {
      case 'wallet':
        // Asli hisaab functions/products/earnings.js: COD par (kamai - grahak
        // ka total), online/QR par sirf kamai. Shaam ko cash jama, wallet 0.
        return GuideTarget(
          id: 'demo.card',
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const Expanded(child: Text('Wallet (example)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _gehra))),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: const Color(0xFFFFF1E6), borderRadius: BorderRadius.circular(8)),
                    child: const Text('DEMO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFB44A06))),
                  ),
                ]),
                const Divider(height: 18),
                GuideTarget(id: 'demo.wCash', child: _paisa('Cash order — collected from customer', '-₹265', _laal)),
                GuideTarget(
                  id: 'demo.wKamai',
                  child: Column(children: [
                    _paisa('Your earning (cash order)', '+₹30', _hara),
                    _paisa('QR / online order — your earning', '+₹30', _hara),
                  ]),
                ),
                const Divider(height: 14),
                GuideTarget(id: 'demo.wBaki', child: _paisa('Wallet balance', '-₹205', _laal, bold: true)),
                const SizedBox(height: 10),
                GuideTarget(
                  id: 'demo.wHisaab',
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(color: const Color(0xFFE8F7F0), borderRadius: BorderRadius.circular(10)),
                    child: const Text('Tap Pay → pay ₹205 online → wallet ₹0',
                        style: TextStyle(fontSize: 14, color: _gehra, fontWeight: FontWeight.w600)),
                  ),
                ),
              ],
            ),
          ),
        );
      case 'dukaan':
        andar = [
          _jagah(Icons.storefront_rounded, _neela, 'Sharma Bhojnalaya', 'Main Market, Jhabua', callId: 'demo.callDukaan'),
          const SizedBox(height: 10),
          _jagah(Icons.location_on_rounded, _laal, 'Ramesh Kumar', 'Rajwada Chowk, Jhabua', callId: 'demo.callGrahak'),
          const SizedBox(height: 12),
          GuideTarget(id: 'demo.raasta', child: _button('Redirect Google Map', _neela, icon: Icons.navigation_rounded)),
          const SizedBox(height: 8),
          GuideTarget(id: 'demo.aage', child: _button('Reached restaurant for Pickup', _hara)),
        ];
        break;
      case 'pickup':
        andar = [
          const Text('Sharma Bhojnalaya', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _gehra)),
          const Divider(height: 16),
          _items(),
          const Divider(height: 16),
          GuideTarget(id: 'demo.pickupTick', child: _tick('Confirm Pickup')),
          const SizedBox(height: 12),
          GuideTarget(id: 'demo.pickedUp', child: _button('Picked Order', _hara)),
        ];
        break;
      case 'deliver':
        andar = [
          _jagah(Icons.location_on_rounded, _laal, 'Ramesh Kumar', 'Rajwada Chowk, Jhabua', callId: 'demo.callGrahak'),
          const Divider(height: 16),
          GuideTarget(id: 'demo.cash', child: _row('Cash to collect', '₹265', bold: true)),
          const SizedBox(height: 10),
          GuideTarget(
            id: 'demo.qr',
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(border: Border.all(color: _neela), borderRadius: BorderRadius.circular(20)),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.qr_code_2_rounded, color: _neela, size: 20),
                SizedBox(width: 6),
                Text('Online payment (QR)', style: TextStyle(color: _neela, fontSize: 15, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
          const SizedBox(height: 10),
          GuideTarget(id: 'demo.deliverTick', child: _tick('Give 6 Items to the customer')),
          const SizedBox(height: 12),
          GuideTarget(id: 'demo.delivered', child: _button('Make Order Delivered', _hara)),
        ];
        break;
      default: // 'naya' — order ki request
        andar = [
          _jagah(Icons.storefront_rounded, _neela, 'Sharma Bhojnalaya', 'Main Market, Jhabua'),
          const SizedBox(height: 10),
          _jagah(Icons.location_on_rounded, _laal, 'Ramesh Kumar', 'Rajwada Chowk, Jhabua'),
          const Divider(height: 18),
          GuideTarget(
            id: 'demo.kamai',
            child: Column(children: [
              _row('Distance', '2.4 km'),
              _row('Your earning', '₹30', bold: true),
            ]),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: GuideTarget(id: 'demo.reject', child: _button('Reject', _laal))),
            const SizedBox(width: 10),
            Expanded(child: GuideTarget(id: 'demo.accept', child: _button('Accept', _hara))),
          ]),
        ];
    }
    return GuideTarget(
      id: 'demo.card',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              const Expanded(
                child: Text('Order #DEMO1234', style: TextStyle(fontSize: 13, color: _halka, fontWeight: FontWeight.w600)),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFFFFF1E6), borderRadius: BorderRadius.circular(8)),
                child: const Text('DEMO', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFFB44A06))),
              ),
            ]),
            const SizedBox(height: 8),
            ...andar,
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------- ❓ button

/// AppBar mein lagao. Screen pehli baar khule to guide apne aap chalta hai,
/// aur dabane par kabhi bhi dobara.
class GuideHelpButton extends StatefulWidget {
  const GuideHelpButton({super.key, required this.guide, this.color, this.apneAap = true});

  final Guide guide;
  final Color? color;
  final bool apneAap;

  @override
  State<GuideHelpButton> createState() => _GuideHelpButtonState();
}

class _GuideHelpButtonState extends State<GuideHelpButton> {
  @override
  void initState() {
    super.initState();
    if (widget.apneAap) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) GuideRunner.pehliBaar(context, widget.guide);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'मदद / Help',
      icon: Icon(Icons.help_outline_rounded, color: widget.color ?? Colors.white),
      onPressed: () => GuideRunner.start(context, widget.guide),
    );
  }
}

/// Bina AppBar wali jagah (dialog) ke liye: pehli baar khule to guide.
class GuideAuto extends StatefulWidget {
  const GuideAuto({super.key, required this.guide, required this.child});

  final Guide guide;
  final Widget child;

  @override
  State<GuideAuto> createState() => _GuideAutoState();
}

class _GuideAutoState extends State<GuideAuto> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) GuideRunner.pehliBaar(context, widget.guide);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
