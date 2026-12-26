import 'dart:math' as math;

import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';

// ============================================================================
//  KHANE WALA LOADER — 15 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: "jab bhi loading ho to usme aaye pizza, burger, noodles, sandwich."
//  Preview pehle HTML mein dikhaya, pasand aaya, phir yahan laga.
//
//  Safed gol ghera, kinare par ghoomti laal ring, andar khana ek-ek karke
//  uchhal kar aata hai (har ek 0.8 sec). Neeche badalta text.
//
//  Do jagah lagta hai:
//   - Constant.loader()       → poore panne ka loader (text ke saath)
//   - ShowToastDialog.showLoader → EasyLoading ka popup (sirf ghera; neeche
//                                  ka "Please wait" EasyLoading khud likhta hai)
//
//  ⚠️ Constant.loader() photo ke placeholder jaisi CHHOTI jagah par bhi lagta
//     hai — isliye LayoutBuilder: jagah kam ho to text gayab aur ghera chhota.
// ============================================================================

const _khana = ['🍕', '🍔', '🍜', '🥪'];
const _baatein = ['Pizza on the way', 'Burgers loading', 'Noodles cooking', 'Sandwich coming'];

class KhanaLoader extends StatefulWidget {
  const KhanaLoader({super.key, this.text = true});

  /// false = sirf ghera (EasyLoading popup ke andar)
  final bool text;

  @override
  State<KhanaLoader> createState() => _KhanaLoaderState();
}

class _KhanaLoaderState extends State<KhanaLoader> with TickerProviderStateMixin {
  // Ek chakkar = chaaron khana (4 x 0.8 sec)
  late final AnimationController _khanaCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
  late final AnimationController _ringCtrl = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();

  @override
  void dispose() {
    _khanaCtrl.dispose();
    _ringCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final jagah = math.min(c.maxWidth, c.maxHeight);
      final textDikhao = widget.text && c.maxHeight >= 220 && c.maxWidth >= 200;
      // Bada ghera 112; chhoti jagah mein us hisaab se chhota (kam se kam 28)
      final ghera = jagah.isFinite ? (jagah * 0.7).clamp(28.0, 112.0) : 112.0;
      final gol = textDikhao ? 112.0 : ghera;

      return Center(
        child: AnimatedBuilder(
          animation: _khanaCtrl,
          builder: (context, _) {
            final t = _khanaCtrl.value * _khana.length; // 0..4
            final kaunsa = t.floor() % _khana.length;
            final p = t - t.floor(); // is khane ka 0..1
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: gol + 12,
                  height: gol + 12,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: gol,
                        height: gol,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          boxShadow: [BoxShadow(color: AppThemeData.primary300.withValues(alpha: 0.18), blurRadius: 24, offset: const Offset(0, 6))],
                        ),
                      ),
                      RotationTransition(
                        turns: _ringCtrl,
                        child: CustomPaint(size: Size.square(gol + 12), painter: _Ring(AppThemeData.primary300, gol < 60 ? 3 : 4)),
                      ),
                      _khanaUchhal(_khana[kaunsa], p, gol * 0.5),
                    ],
                  ),
                ),
                if (textDikhao) ...[
                  const SizedBox(height: 6),
                  // Neeche parchhai — khana uchhle to sikud jaaye
                  Transform.scale(
                    scaleX: 1 - 0.3 * math.sin(p * math.pi * 2).abs(),
                    child: Container(
                      width: 56,
                      height: 8,
                      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Opacity(
                    opacity: _dikhna(p),
                    child: Text(
                      '${_baatein[kaunsa]}${'.' * ((p * 4).floor() % 4)}',
                      style: TextStyle(
                        color: Theme.of(context).brightness == Brightness.dark ? AppThemeData.grey50 : AppThemeData.grey900,
                        fontSize: 14,
                        fontFamily: AppThemeData.semiBold,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      );
    });
  }

  /// 0→0.24: neeche se uchhal kar aaye, 0.24→0.8: halka thumak, 0.8→1: upar ud jaaye
  Widget _khanaUchhal(String emoji, double p, double size) {
    double y, scale, ghoom, opacity;
    if (p < 0.24) {
      final k = Curves.easeOutBack.transform(p / 0.24);
      y = 30 * (1 - k);
      scale = 0.4 + 0.6 * k;
      ghoom = -0.35 * (1 - k);
      opacity = (p / 0.12).clamp(0.0, 1.0);
    } else if (p < 0.8) {
      final k = (p - 0.24) / 0.56;
      y = -6 * math.sin(k * math.pi);
      scale = 1 + 0.04 * math.sin(k * math.pi);
      ghoom = 0;
      opacity = 1;
    } else {
      final k = Curves.easeIn.transform((p - 0.8) / 0.2);
      y = -30 * k;
      scale = 1 - 0.6 * k;
      ghoom = 0.35 * k;
      opacity = 1 - k;
    }
    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(0, y * size / 56),
        child: Transform.rotate(
          angle: ghoom,
          child: Transform.scale(scale: scale, child: Text(emoji, style: TextStyle(fontSize: size, height: 1))),
        ),
      ),
    );
  }

  double _dikhna(double p) {
    if (p < 0.15) return p / 0.15;
    if (p > 0.85) return (1 - p) / 0.15;
    return 1;
  }
}

/// Ghere ke kinare par aadhi laal ring (upar-daayein), jo ghoomti hai
class _Ring extends CustomPainter {
  _Ring(this.rang, this.motai);
  final Color rang;
  final double motai;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = rang
      ..style = PaintingStyle.stroke
      ..strokeWidth = motai
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromLTWH(motai / 2, motai / 2, size.width - motai, size.height - motai), -math.pi / 2, math.pi / 2, false, paint);
  }

  @override
  bool shouldRepaint(covariant _Ring old) => old.rang != rang || old.motai != motai;
}
