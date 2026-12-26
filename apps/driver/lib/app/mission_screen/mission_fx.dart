import 'dart:math' as math;

import 'package:flutter/material.dart';

// ============================================================================
//  MISSION KE ANIMATION — sab Flutter mein khud bane (16 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: "animation smooth hona chahiye". Isliye koi video/GIF/HTML nahi —
//  sab CustomPainter + AnimationController, seedha GPU par 60fps.
//  Har chalta hua animation RepaintBoundary mein, taaki baaki screen dobara
//  na bane. Ek widget = ek controller.
// ============================================================================

/// Halka sa upar-neeche tairna (tasveer zinda lage)
class Bob extends StatefulWidget {
  final Widget child;
  final double dy;
  final Duration period;

  const Bob({super.key, required this.child, this.dy = 4, this.period = const Duration(milliseconds: 2200)});

  @override
  State<Bob> createState() => _BobState();
}

class _BobState extends State<Bob> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.period)..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          child: widget.child,
          builder: (_, child) => Transform.translate(
            offset: Offset(0, -widget.dy * Curves.easeInOut.transform(_c.value)),
            child: child,
          ),
        ),
      );
}

/// Dhadkan — scale + chamakta ghera (LIVE, agla target)
class Pulse extends StatefulWidget {
  final Widget child;
  final Color glow;
  final double scale;
  final double radius;

  const Pulse({super.key, required this.child, this.glow = const Color(0xFFE8620C), this.scale = 1.06, this.radius = 999});

  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          child: widget.child,
          builder: (_, child) {
            final t = Curves.easeInOut.transform(_c.value);
            return Transform.scale(
              scale: 1 + (widget.scale - 1) * t,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.radius),
                  boxShadow: [BoxShadow(color: widget.glow.withValues(alpha: 0.18 + 0.32 * t), blurRadius: 8 + 14 * t, spreadRadius: 1 + 2 * t)],
                ),
                child: child,
              ),
            );
          },
        ),
      );
}

/// Chamak — tirchhi roshni beech se guzarti hai (sona, inaam, khula gift)
class Shine extends StatefulWidget {
  final Widget child;
  final Duration every;

  const Shine({super.key, required this.child, this.every = const Duration(milliseconds: 2600)});

  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.every)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          child: widget.child,
          builder: (_, child) {
            // pehle 45% waqt mein guzro, baaki mein ruko
            final t = (_c.value / 0.45).clamp(0.0, 1.0);
            final x = -1.5 + 3.0 * Curves.easeInOut.transform(t);
            return ShaderMask(
              blendMode: BlendMode.srcATop,
              shaderCallback: (r) => LinearGradient(
                begin: Alignment(x - 0.6, -1),
                end: Alignment(x + 0.6, 1),
                colors: const [Color(0x00FFFFFF), Color(0x88FFFFFF), Color(0x00FFFFFF)],
                stops: const [0.35, 0.5, 0.65],
              ).createShader(r),
              child: child,
            );
          },
        ),
      );
}

/// Number dheere se badhta hai (0 → 23)
class CountUp extends StatelessWidget {
  final int value;
  final TextStyle style;
  final String prefix;

  const CountUp(this.value, {super.key, required this.style, this.prefix = ''});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: Duration(milliseconds: 500 + math.min(value, 60) * 15),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text('$prefix${v.round()}', style: style),
      );
}

/// Gol ring jo bharti hai — gradient, gol sire, aage chamakta bindu
class ProgressRing extends StatelessWidget {
  final double value;
  final double size;
  final double stroke;
  final List<Color> colors;
  final Color track;
  final Widget? center;

  const ProgressRing({
    super.key,
    required this.value,
    this.size = 64,
    this.stroke = 7,
    this.colors = const [Color(0xFFFFB347), Color(0xFFE8460C)],
    this.track = const Color(0x22FFFFFF),
    this.center,
  });

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => SizedBox(
          width: size,
          height: size,
          child: RepaintBoundary(
            child: CustomPaint(
              painter: _RingPainter(v, stroke, colors, track),
              child: Center(child: center),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  final double v, stroke;
  final List<Color> colors;
  final Color track;

  _RingPainter(this.v, this.stroke, this.colors, this.track);

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = (s.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = track);
    if (v <= 0) return;
    final sweep = 2 * math.pi * v;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: math.max(sweep, 0.01),
        colors: colors,
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, p);
    final a = -math.pi / 2 + sweep;
    final dot = Offset(c.dx + r * math.cos(a), c.dy + r * math.sin(a));
    canvas.drawCircle(
        dot,
        stroke * 0.9,
        Paint()
          ..color = colors.last.withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawCircle(dot, stroke * 0.32, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.colors != colors;
}

/// Lambi patti — bharti hai aur andar dhaariyan chalti hain (XP)
class XpBar extends StatefulWidget {
  final double value;
  final double height;
  final List<Color> colors;
  final Color track;

  const XpBar({
    super.key,
    required this.value,
    this.height = 10,
    this.colors = const [Color(0xFFFFB347), Color(0xFFE8460C)],
    this.track = const Color(0x26FFFFFF),
  });

  @override
  State<XpBar> createState() => _XpBarState();
}

class _XpBarState extends State<XpBar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: widget.value.clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => SizedBox(
          height: widget.height,
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => CustomPaint(painter: _XpPainter(v, _c.value, widget.colors, widget.track), size: Size.infinite),
            ),
          ),
        ),
      );
}

class _XpPainter extends CustomPainter {
  final double v, t;
  final List<Color> colors;
  final Color track;

  _XpPainter(this.v, this.t, this.colors, this.track);

  @override
  void paint(Canvas canvas, Size s) {
    final r = Radius.circular(s.height / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, r), Paint()..color = track);
    if (v <= 0) return;
    final w = math.max(s.height, s.width * v);
    final fill = RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, s.height), r);
    canvas.save();
    canvas.clipRRect(fill);
    canvas.drawRect(fill.outerRect, Paint()..shader = LinearGradient(colors: colors).createShader(fill.outerRect));
    // chalti dhaariyan
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.16);
    final gap = s.height * 1.6;
    for (double x = -gap * 2 + t * gap * 2; x < w + gap; x += gap * 2) {
      canvas.drawPath(
        Path()
          ..moveTo(x, s.height)
          ..lineTo(x + gap, 0)
          ..lineTo(x + gap * 1.8, 0)
          ..lineTo(x + gap * 0.8, s.height)
          ..close(),
        stripe,
      );
    }
    // upar ki chamak
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(2, 1.5, math.max(0, w - 4), s.height * 0.32), r),
      Paint()..color = Colors.white.withValues(alpha: 0.28),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_XpPainter o) => o.v != v || o.t != t;
}

/// Ghoomti kirnein — inaam ke peechhe (jashn wala dialog)
class Rays extends StatefulWidget {
  final double size;
  final Color color;

  const Rays({super.key, this.size = 220, this.color = const Color(0xFFFFC21A)});

  @override
  State<Rays> createState() => _RaysState();
}

class _RaysState extends State<Rays> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => CustomPaint(size: Size.square(widget.size), painter: _RaysPainter(_c.value * 2 * math.pi, widget.color)),
        ),
      );
}

class _RaysPainter extends CustomPainter {
  final double a;
  final Color color;

  _RaysPainter(this.a, this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final r = s.width / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    // translate ke baad kendra (0,0) hai — shader bhi wahin
    final p = Paint()
      ..shader =
          RadialGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: Offset.zero, radius: r));
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(a);
    const n = 12;
    for (var i = 0; i < n; i++) {
      final t = i * 2 * math.pi / n;
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(r * math.cos(t - 0.11), r * math.sin(t - 0.11))
          ..lineTo(r * math.cos(t + 0.11), r * math.sin(t + 0.11))
          ..close(),
        p,
      );
    }
    canvas.restore();
    canvas.drawCircle(
        c, r * 0.42, Paint()..shader = RadialGradient(colors: [Colors.white.withValues(alpha: 0.9), Colors.white.withValues(alpha: 0)]).createShader(rect));
  }

  @override
  bool shouldRepaint(_RaysPainter o) => o.a != a;
}

/// Confetti — kaagaz ke tukde girte, ghoomte (ek baar, 2.6 sec)
class Confetti extends StatefulWidget {
  final int count;

  const Confetti({super.key, this.count = 90});

  @override
  State<Confetti> createState() => _ConfettiState();
}

class _Bit {
  final double x, vx, vy, spin, size, phase;
  final Color color;
  final bool gol;

  _Bit(math.Random r)
      : x = 0.5 + (r.nextDouble() - 0.5) * 0.3,
        vx = (r.nextDouble() - 0.5) * 1.5,
        vy = -(0.9 + r.nextDouble() * 0.9),
        spin = (r.nextDouble() - 0.5) * 16,
        size = 5 + r.nextDouble() * 6,
        phase = r.nextDouble() * 6.28,
        color = const [Color(0xFFFFC21A), Color(0xFFE8460C), Color(0xFF2F6BFF), Color(0xFF10B271), Color(0xFFFF4D8A), Color(0xFF7B2FF7)][r.nextInt(6)],
        gol = r.nextInt(4) == 0;
}

class _ConfettiState extends State<Confetti> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..forward();
  late final _bits = List.generate(widget.count, (_) => _Bit(_r));
  final _r = math.Random();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(size: Size.infinite, painter: _ConfettiPainter(_bits, _c.value)),
          ),
        ),
      );
}

class _ConfettiPainter extends CustomPainter {
  final List<_Bit> bits;
  final double t;

  _ConfettiPainter(this.bits, this.t);

  @override
  void paint(Canvas canvas, Size s) {
    final sec = t * 2.6;
    final fade = t < 0.75 ? 1.0 : (1 - (t - 0.75) / 0.25);
    for (final b in bits) {
      // fenko upar, phir gravity se neeche + hawa mein jhoolna
      final x = (b.x + b.vx * sec * 0.35 + math.sin(sec * 3 + b.phase) * 0.015) * s.width;
      final y = s.height * 0.42 + (b.vy * sec + 0.9 * sec * sec) * s.height * 0.35;
      if (y > s.height + 20) continue;
      final p = Paint()..color = b.color.withValues(alpha: fade.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(b.spin * sec);
      if (b.gol) {
        canvas.drawCircle(Offset.zero, b.size * 0.45, p);
      } else {
        // 3D jaisa palatna — chaudai cos se
        final w = b.size * (0.35 + 0.65 * math.cos(sec * 6 + b.phase).abs());
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: w, height: b.size * 0.55), p);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}

/// Andar aate waqt — neeche se upar + fade, ek ke baad ek (list ke card)
class Entrance extends StatelessWidget {
  final Widget child;
  final int index;

  const Entrance({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 420 + 70 * math.min(index, 8)),
        curve: Curves.easeOutCubic,
        child: child,
        builder: (_, v, child) {
          // index ke hisaab se thoda der se shuru
          final d = (math.min(index, 8) * 0.08).clamp(0.0, 0.6);
          final t = ((v - d) / (1 - d)).clamp(0.0, 1.0);
          return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 24 * (1 - t)), child: child));
        },
      );
}

/// Dabane par halka sa dabna (har tap-wala card)
class Press extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;

  const Press({super.key, required this.child, this.onTap});

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> {
  bool _neeche = false;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: (_) => setState(() => _neeche = true),
        onTapCancel: () => setState(() => _neeche = false),
        onTapUp: (_) => setState(() => _neeche = false),
        onTap: widget.onTap,
        child: AnimatedScale(scale: _neeche ? 0.97 : 1, duration: const Duration(milliseconds: 120), child: widget.child),
      );
}

/// LIVE ka laal bindu jo lehrata hai
class LiveDot extends StatefulWidget {
  final Color color;

  const LiveDot({super.key, this.color = const Color(0xFFFF3B47)});

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox(
          width: 14,
          height: 14,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) => CustomPaint(painter: _DotPainter(_c.value, widget.color)),
          ),
        ),
      );
}

class _DotPainter extends CustomPainter {
  final double t;
  final Color c;

  _DotPainter(this.t, this.c);

  @override
  void paint(Canvas canvas, Size s) {
    final o = s.center(Offset.zero);
    canvas.drawCircle(o, 3 + 4 * t, Paint()..color = c.withValues(alpha: 0.45 * (1 - t)));
    canvas.drawCircle(o, 3.5, Paint()..color = c);
  }

  @override
  bool shouldRepaint(_DotPainter o) => o.t != t;
}

/// Radar — order dhoondhte waqt phailte ghere
class Radar extends StatefulWidget {
  final double size;
  final Color color;

  const Radar({super.key, this.size = 44, this.color = const Color(0xFFE8620C)});

  @override
  State<Radar> createState() => _RadarState();
}

class _RadarState extends State<Radar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: AnimatedBuilder(animation: _c, builder: (_, __) => CustomPaint(painter: _RadarPainter(_c.value, widget.color))),
        ),
      );
}

class _RadarPainter extends CustomPainter {
  final double t;
  final Color c;

  _RadarPainter(this.t, this.c);

  @override
  void paint(Canvas canvas, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    for (var i = 0; i < 3; i++) {
      final x = (t + i / 3) % 1;
      canvas.drawCircle(
          o,
          r * (0.25 + 0.75 * x),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = c.withValues(alpha: 0.6 * (1 - x)));
    }
    canvas.drawCircle(o, r * 0.22, Paint()..color = c);
    canvas.drawCircle(o, r * 0.09, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_RadarPainter o) => o.t != t;
}
