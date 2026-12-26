import 'dart:math' as math;

import 'package:customer/app/khelo/khelo_coins.dart';
import 'package:customer/app/khelo/khelo_widgets.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';

// Scratch Card — din mein ek baar. Ungli se ghiso, ~55% khule to poora inaam.

const _inaam = [3, 5, 5, 8, 10, 12];

class ScratchCardGame extends StatefulWidget {
  const ScratchCardGame({super.key});

  @override
  State<ScratchCardGame> createState() => _ScratchCardGameState();
}

class _ScratchCardGameState extends State<ScratchCardGame> {
  static const _jaal = 12; // 12x12 khaane — kitna ghisa ye ginne ke liye

  final int _coins = _inaam[math.Random().nextInt(_inaam.length)];
  final List<Offset?> _rekha = []; // null = ungli uthi
  final Set<int> _ghise = {};
  bool _khul = false;
  late final bool _aajHoGaya = KheloCoins.aajKhela('scratch') >= 1;

  void _ghiso(Offset p, Size size) {
    if (_khul) return;
    setState(() => _rekha.add(p));
    final x = (p.dx / size.width * _jaal).floor();
    final y = (p.dy / size.height * _jaal).floor();
    // Ungli mote brush jaisi — aas-paas ke khaane bhi
    for (var dx = -1; dx <= 1; dx++) {
      for (var dy = -1; dy <= 1; dy++) {
        final a = x + dx, b = y + dy;
        if (a >= 0 && a < _jaal && b >= 0 && b < _jaal) _ghise.add(b * _jaal + a);
      }
    }
    if (_ghise.length >= _jaal * _jaal * 0.55) _kholo();
  }

  Future<void> _kholo() async {
    if (_khul) return;
    setState(() => _khul = true);
    await Future.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    await kheloNateeja(
      context,
      game: 'scratch',
      naam: 'Scratch Card',
      scoreText: 'You won $_coins coins!',
      coins: _coins,
      dobara: () => Navigator.of(context).maybePop(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chaudai = math.min(MediaQuery.of(context).size.width - 64, 320.0);
    return KheloGameScaffold(
      title: 'Scratch Card',
      rang: const [Color(0xFFFFC23D), Color(0xFFE08A00)],
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
            _aajHoGaya ? 'Come back tomorrow for a new card!' : 'Scratch the card with your finger',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppThemeData.bold),
          ),
          const SizedBox(height: 28),
          if (_aajHoGaya)
            const Text('🎟️', style: TextStyle(fontSize: 120))
          else
            Container(
              width: chaudai,
              height: chaudai,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 20, offset: Offset(0, 10))],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Stack(fit: StackFit.expand, children: [
                  // Andar ka inaam
                  Container(
                    color: Colors.white,
                    alignment: Alignment.center,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text('🪙', style: TextStyle(fontSize: 70)),
                      Text('$_coins', style: const TextStyle(fontSize: 54, fontFamily: AppThemeData.bold, color: Color(0xFF7A4B00))),
                      const Text('COINS', style: TextStyle(fontSize: 16, letterSpacing: 3, fontFamily: AppThemeData.bold, color: Color(0xFFB07A00))),
                    ]),
                  ),
                  // Upar ki parat — ghisne par mitti hai
                  AnimatedOpacity(
                    opacity: _khul ? 0 : 1,
                    duration: const Duration(milliseconds: 500),
                    child: LayoutBuilder(
                      builder: (_, c) => GestureDetector(
                        onPanStart: (d) => _ghiso(d.localPosition, c.biggest),
                        onPanUpdate: (d) => _ghiso(d.localPosition, c.biggest),
                        onPanEnd: (_) => setState(() => _rekha.add(null)),
                        child: CustomPaint(size: c.biggest, painter: _Parat(_rekha)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 24),
          if (!_aajHoGaya && !_khul)
            const Text('Win up to 12 coins', style: TextStyle(color: Colors.white, fontSize: 15, fontFamily: AppThemeData.semiBold)),
        ]),
      ),
    );
  }
}

/// Sunehri parat — saveLayer ke andar BlendMode.clear se ghisa hua hissa mitta hai
class _Parat extends CustomPainter {
  _Parat(this.rekha);
  final List<Offset?> rekha;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.saveLayer(rect, Paint());
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE8C66A), Color(0xFFF8E7A8), Color(0xFFC9A13B), Color(0xFFF3DC8C)],
        ).createShader(rect),
    );
    // Parat par likha
    final tp = TextPainter(
      text: const TextSpan(children: [
        TextSpan(text: '✨\n', style: TextStyle(fontSize: 40)),
        TextSpan(text: 'SCRATCH HERE', style: TextStyle(color: Color(0xFF8A6512), fontSize: 22, letterSpacing: 2, fontFamily: AppThemeData.bold)),
      ]),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    tp.paint(canvas, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));

    final mitao = Paint()
      ..blendMode = BlendMode.clear
      ..strokeWidth = 46
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final path = Path();
    var naya = true;
    for (final p in rekha) {
      if (p == null) {
        naya = true;
        continue;
      }
      if (naya) {
        path.moveTo(p.dx, p.dy);
        path.lineTo(p.dx + 0.1, p.dy);
        naya = false;
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path, mitao);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Parat old) => true;
}
