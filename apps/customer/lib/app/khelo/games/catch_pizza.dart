import 'dart:math' as math;

import 'package:customer/app/khelo/khelo_widgets.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

// ============================================================================
//  CATCH THE PIZZA — 30 sec, upar se khana girta hai, plate se pakdo.
//  🌶️ pakdi to -2 aur plate hilti hai. Speed dheere-dheere badhti hai.
//  Coins = score / 2 (max 15).
// ============================================================================

const _khana = ['🍕', '🍔', '🍟', '🥪', '🍩'];
const _mirchi = '🌶️';

class _Girta {
  _Girta(this.x, this.y, this.emoji, this.speed);
  double x; // 0..1 chaudai ka hissa
  double y; // pixel
  final String emoji;
  final double speed; // pixel / sec
  bool gaya = false;
}

class CatchPizzaGame extends StatefulWidget {
  const CatchPizzaGame({super.key});

  @override
  State<CatchPizzaGame> createState() => _CatchPizzaGameState();
}

class _CatchPizzaGameState extends State<CatchPizzaGame> with SingleTickerProviderStateMixin {
  static const _kul = 30.0; // second
  static const _plateW = 96.0;
  static const _emojiSize = 44.0;

  late final Ticker _ticker = createTicker(_tick);
  final _rnd = math.Random();
  final List<_Girta> _sab = [];

  bool _chalu = false;
  int _score = 0;
  double _bacha = _kul;
  double _plateX = 0.5; // 0..1
  double _agleKa = 0; // agla khana kab
  Duration _pichhla = Duration.zero;
  double _hil = 0; // mirchi par plate hilna
  String? _pop; // +1 / -2 dikhane ke liye
  int _popId = 0;
  Size _naap = Size.zero;

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _shuru() {
    setState(() {
      _sab.clear();
      _score = 0;
      _bacha = _kul;
      _plateX = 0.5;
      _agleKa = 0;
      _pichhla = Duration.zero;
      _hil = 0;
      _pop = null;
      _chalu = true;
    });
    _ticker.stop();
    _ticker.start();
  }

  void _tick(Duration abhi) {
    final dt = _pichhla == Duration.zero ? 0.016 : (abhi - _pichhla).inMicroseconds / 1e6;
    _pichhla = abhi;
    if (!_chalu || _naap == Size.zero) return;

    final beeta = _kul - _bacha; // kitna khel ho chuka
    _bacha -= dt;
    if (_bacha <= 0) {
      _bacha = 0;
      _khatam();
      return;
    }

    // naya khana — samay ke saath jaldi-jaldi
    _agleKa -= dt;
    if (_agleKa <= 0) {
      final mirchi = _rnd.nextDouble() < 0.18;
      _sab.add(_Girta(
        0.08 + _rnd.nextDouble() * 0.84,
        -_emojiSize,
        mirchi ? _mirchi : _khana[_rnd.nextInt(_khana.length)],
        180 + beeta * 9 + _rnd.nextDouble() * 80,
      ));
      _agleKa = (0.85 - beeta * 0.018).clamp(0.32, 0.85);
    }

    final plateY = _naap.height - 90;
    final plateCx = _plateX * _naap.width;
    for (final g in _sab) {
      g.y += g.speed * dt;
      final gx = g.x * _naap.width;
      // plate ke paas pahuncha?
      if (!g.gaya && g.y + _emojiSize >= plateY && g.y <= plateY + 20 && (gx - plateCx).abs() < _plateW / 2 + 10) {
        g.gaya = true;
        if (g.emoji == _mirchi) {
          _score = math.max(0, _score - 2);
          _hil = 1;
          _popKaro('-2');
        } else {
          _score += 1;
          _popKaro('+1');
        }
      }
      if (g.y > _naap.height) g.gaya = true;
    }
    _sab.removeWhere((g) => g.gaya);
    if (_hil > 0) _hil = math.max(0, _hil - dt * 4);
    if (mounted) setState(() {});
  }

  void _popKaro(String t) {
    _pop = t;
    _popId++;
  }

  Future<void> _khatam() async {
    _chalu = false;
    _ticker.stop();
    if (!mounted) return;
    setState(() {});
    await kheloNateeja(
      context,
      game: 'catch',
      naam: 'Catch the Pizza',
      scoreText: 'You caught $_score!',
      coins: (_score / 2).floor().clamp(0, 15),
      dobara: _shuru,
    );
  }

  @override
  Widget build(BuildContext context) {
    return KheloGameScaffold(
      title: 'Catch the Pizza',
      rang: const [Color(0xFFFF8A00), Color(0xFFF00000)],
      child: !_chalu && _bacha == _kul
          ? KheloShuru(
              emoji: '🍕',
              kaiseKhele: 'Drag the plate left and right to catch the food.\nAvoid the 🌶️ chilli — it costs 2 points!',
              onStart: _shuru,
            )
          : LayoutBuilder(builder: (context, c) {
              _naap = Size(c.maxWidth, c.maxHeight);
              final plateY = c.maxHeight - 90;
              final hilX = math.sin(_hil * 30) * 10 * _hil;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: (d) => setState(() => _plateX = (_plateX + d.delta.dx / c.maxWidth).clamp((_plateW / 2 + 4) / c.maxWidth, 1 - (_plateW / 2 + 4) / c.maxWidth)),
                onTapDown: (d) => setState(() => _plateX = (d.localPosition.dx / c.maxWidth).clamp((_plateW / 2 + 4) / c.maxWidth, 1 - (_plateW / 2 + 4) / c.maxWidth)),
                child: Stack(children: [
                  // score + samay
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 8,
                    child: Row(children: [
                      _chip('🍽️  $_score'),
                      const Spacer(),
                      _chip('⏱  ${_bacha.ceil()}s'),
                    ]),
                  ),
                  // samay ki patti
                  Positioned(
                    left: 16,
                    right: 16,
                    top: 56,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: _bacha / _kul,
                        minHeight: 6,
                        backgroundColor: const Color(0x33FFFFFF),
                        valueColor: const AlwaysStoppedAnimation(Colors.white),
                      ),
                    ),
                  ),
                  for (final g in _sab)
                    Positioned(
                      left: g.x * c.maxWidth - _emojiSize / 2,
                      top: g.y,
                      child: Text(g.emoji, style: const TextStyle(fontSize: _emojiSize, height: 1)),
                    ),
                  // plate
                  Positioned(
                    left: _plateX * c.maxWidth - _plateW / 2 + hilX,
                    top: plateY,
                    child: Container(
                      width: _plateW,
                      height: 26,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(30)),
                        border: Border.all(color: _hil > 0 ? Colors.redAccent : const Color(0xFFFFD66B), width: 3),
                        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 6))],
                      ),
                    ),
                  ),
                  // +1 / -2 ka pop
                  if (_pop != null)
                    Positioned(
                      left: _plateX * c.maxWidth - 30,
                      top: plateY - 70,
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(_popId),
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 600),
                        builder: (_, t, __) => Opacity(
                          opacity: 1 - t,
                          child: Transform.translate(
                            offset: Offset(0, -30 * t),
                            child: SizedBox(
                              width: 60,
                              child: Text(_pop!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: _pop!.startsWith('-') ? const Color(0xFFFFE0E0) : Colors.white,
                                    fontSize: 28,
                                    fontFamily: AppThemeData.bold,
                                    shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6)],
                                  )),
                            ),
                          ),
                        ),
                      ),
                    ),
                ]),
              );
            }),
    );
  }

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppThemeData.bold)),
      );
}
