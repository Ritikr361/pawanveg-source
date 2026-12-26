import 'dart:math' as math;

import 'package:customer/app/khelo/khelo_coins.dart';
import 'package:customer/app/khelo/khelo_widgets.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';

// Daily Spin — din mein ek baar. 8 khaane, sui upar. Jahan ruke utne coins.

const _khaane = [2, 5, 3, 10, 2, 15, 5, 8];
const _rang = [
  Color(0xFFF00000),
  Color(0xFFFFB300),
  Color(0xFFFF6D00),
  Color(0xFF7B1FA2),
  Color(0xFFD81B60),
  Color(0xFF1BA672),
  Color(0xFF1E88E5),
  Color(0xFFFF8F00),
];

class SpinWheelGame extends StatefulWidget {
  const SpinWheelGame({super.key});

  @override
  State<SpinWheelGame> createState() => _SpinWheelGameState();
}

class _SpinWheelGameState extends State<SpinWheelGame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  late Animation<double> _ghoom = const AlwaysStoppedAnimation(0);
  double _kona = 0; // abhi pahiya kitna ghooma (radian)
  bool _ghoomRaha = false;
  late bool _aajHoGaya = KheloCoins.aajKhela('spin') >= 1;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _spin() async {
    if (_ghoomRaha || _aajHoGaya) return;
    final r = math.Random();
    final jeeta = r.nextInt(_khaane.length);
    final hissa = 2 * math.pi / _khaane.length;
    // Khaana `jeeta` ka beech sui (upar) ke neeche aaye:
    // khaana i ka beech = i*hissa + hissa/2 (upar se ghadi ki disha). Pahiya
    // kona K ghoome to upar wala bindu = -K. Isliye K = -(beech) + 2πn.
    final beech = jeeta * hissa + hissa / 2 + (r.nextDouble() - 0.5) * hissa * 0.6;
    var lakshya = -beech;
    while (lakshya < _kona + 6 * 2 * math.pi) {
      lakshya += 2 * math.pi;
    }
    _ghoom = Tween(begin: _kona, end: lakshya).animate(CurvedAnimation(parent: _c, curve: Curves.easeOutCubic));
    setState(() => _ghoomRaha = true);
    _c.reset();
    await _c.forward();
    if (!mounted) return;
    _kona = lakshya % (2 * math.pi);
    setState(() {
      _ghoomRaha = false;
      _aajHoGaya = true;
    });
    final coins = _khaane[jeeta];
    await kheloNateeja(
      context,
      game: 'spin',
      naam: 'Daily Spin',
      scoreText: 'You won $coins coins!',
      coins: coins,
      dobara: () => Navigator.of(context).maybePop(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chaudai = math.min(MediaQuery.of(context).size.width - 48, 340.0);
    return KheloGameScaffold(
      title: 'Daily Spin',
      rang: const [Color(0xFFFF6A00), Color(0xFFD7263D)],
      child: Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
            _aajHoGaya ? 'Come back tomorrow!' : 'Spin once a day and win coins',
            style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppThemeData.bold),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: chaudai,
            height: chaudai + 20,
            child: Stack(alignment: Alignment.topCenter, children: [
              Positioned(
                top: 20,
                child: Container(
                  decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x55000000), blurRadius: 20, offset: Offset(0, 8))]),
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) => Transform.rotate(
                      angle: _ghoomRaha ? _ghoom.value : _kona,
                      child: CustomPaint(size: Size.square(chaudai), painter: _Pahiya()),
                    ),
                  ),
                ),
              ),
              // Beech ka gola
              Positioned(
                top: 20 + chaudai / 2 - 32,
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFFFB300), width: 4),
                    boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 8)],
                  ),
                  alignment: Alignment.center,
                  child: const Text('🪙', style: TextStyle(fontSize: 28)),
                ),
              ),
              // Sui (upar)
              const Positioned(top: 0, child: Icon(Icons.arrow_drop_down_rounded, size: 70, color: Colors.white, shadows: [Shadow(color: Color(0x66000000), blurRadius: 6)])),
            ]),
          ),
          const SizedBox(height: 28),
          Opacity(
            opacity: _aajHoGaya || _ghoomRaha ? 0.5 : 1,
            child: KheloButton(text: _ghoomRaha ? 'Spinning...' : (_aajHoGaya ? 'Spun today' : 'SPIN'), onTap: _spin),
          ),
        ]),
      ),
    );
  }
}

class _Pahiya extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final hissa = 2 * math.pi / _khaane.length;
    final rect = Rect.fromCircle(center: c, radius: r);
    for (var i = 0; i < _khaane.length; i++) {
      // -π/2 se shuru = upar se, ghadi ki disha
      final shuru = -math.pi / 2 + i * hissa;
      canvas.drawArc(rect, shuru, hissa, true, Paint()..color = _rang[i]);
      canvas.drawArc(rect, shuru, hissa, true, Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2);
      // Number khaane ke beech mein
      final beech = shuru + hissa / 2;
      canvas.save();
      canvas.translate(c.dx + math.cos(beech) * r * 0.68, c.dy + math.sin(beech) * r * 0.68);
      canvas.rotate(beech + math.pi / 2);
      final tp = TextPainter(
        text: TextSpan(text: '${_khaane[i]}', style: const TextStyle(color: Colors.white, fontSize: 28, fontFamily: AppThemeData.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    canvas.drawCircle(c, r, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8);
    // Kinare ki battiyan
    for (var i = 0; i < 16; i++) {
      final a = i * 2 * math.pi / 16;
      canvas.drawCircle(Offset(c.dx + math.cos(a) * (r - 4), c.dy + math.sin(a) * (r - 4)), 3.5, Paint()..color = const Color(0xFFFFE082));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
