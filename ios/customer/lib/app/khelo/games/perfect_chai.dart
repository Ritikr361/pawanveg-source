import 'dart:math' as math;

import 'package:customer/app/khelo/khelo_widgets.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';

// ============================================================================
//  PERFECT CHAI — cup mein chai upar-neeche hoti hai, hare hisse mein STOP dabao.
//  5 round, har round hara hissa chhota aur chai tez. Perfect 10 / Good 5 / Miss 0.
//  Coins = total / 5 (max 10).
// ============================================================================

class PerfectChaiGame extends StatefulWidget {
  const PerfectChaiGame({super.key});

  @override
  State<PerfectChaiGame> createState() => _PerfectChaiGameState();
}

class _PerfectChaiGameState extends State<PerfectChaiGame> with SingleTickerProviderStateMixin {
  static const _round = 5;

  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));
  final _rnd = math.Random();

  bool _shuruHua = false;
  int _abhiRound = 0; // 0.._round-1
  int _total = 0;
  double _zoneBeech = 0.7;
  double _zoneChaudai = 0.22;
  bool _ruka = false; // STOP dab chuka, nateeja dikh raha
  String _nateeja = '';
  Color _nateejaRang = Colors.white;
  final List<int> _ank = [];

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _shuru() {
    setState(() {
      _shuruHua = true;
      _abhiRound = 0;
      _total = 0;
      _ank.clear();
    });
    _naya();
  }

  void _naya() {
    _ruka = false;
    _nateeja = '';
    _zoneChaudai = 0.22 - _abhiRound * 0.03; // 0.22 .. 0.10
    _zoneBeech = 0.35 + _rnd.nextDouble() * 0.45;
    _c.duration = Duration(milliseconds: (1400 - _abhiRound * 170).clamp(700, 1400));
    _c.value = 0;
    _c.repeat(reverse: true);
    if (mounted) setState(() {});
  }

  Future<void> _stop() async {
    if (_ruka || !_c.isAnimating) return;
    _c.stop();
    final v = _c.value;
    final door = (v - _zoneBeech).abs();
    int a;
    if (door <= _zoneChaudai / 2) {
      a = 10;
      _nateeja = 'PERFECT! +10';
      _nateejaRang = const Color(0xFFB9F6CA);
    } else if (door <= _zoneChaudai / 2 + 0.08) {
      a = 5;
      _nateeja = 'Good +5';
      _nateejaRang = const Color(0xFFFFF59D);
    } else {
      a = 0;
      _nateeja = v > _zoneBeech ? 'Too much!' : 'Too little!';
      _nateejaRang = const Color(0xFFFFCDD2);
    }
    setState(() {
      _ruka = true;
      _total += a;
      _ank.add(a);
    });
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    if (_abhiRound + 1 >= _round) {
      await kheloNateeja(
        context,
        game: 'chai',
        naam: 'Perfect Chai',
        scoreText: 'Your score: $_total / ${_round * 10}',
        coins: (_total / 5).floor().clamp(0, 10),
        dobara: _shuru,
      );
    } else {
      _abhiRound++;
      _naya();
    }
  }

  @override
  Widget build(BuildContext context) {
    return KheloGameScaffold(
      title: 'Perfect Chai',
      rang: const [Color(0xFFB0651F), Color(0xFF5D3317)],
      child: !_shuruHua
          ? KheloShuru(
              emoji: '☕',
              kaiseKhele: 'The chai goes up and down.\nTap STOP when it is in the green zone.\n5 rounds — it gets faster!',
              onStart: _shuru,
            )
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(children: [
                  _chip('Round ${math.min(_abhiRound + 1, _round)}/$_round'),
                  const Spacer(),
                  _chip('⭐  $_total'),
                ]),
              ),
              const SizedBox(height: 10),
              // har round ke ank
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_round, (i) {
                  final a = i < _ank.length ? _ank[i] : null;
                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: a == null
                          ? const Color(0x22FFFFFF)
                          : a == 10
                              ? const Color(0xFF2E7D32)
                              : a == 5
                                  ? const Color(0xFFF9A825)
                                  : const Color(0xFFC62828),
                      border: Border.all(color: const Color(0x55FFFFFF)),
                    ),
                    child: Text(a == null ? '' : '$a', style: const TextStyle(color: Colors.white, fontSize: 13, fontFamily: AppThemeData.bold)),
                  );
                }),
              ),
              Expanded(
                child: Center(
                  child: AnimatedBuilder(
                    animation: _c,
                    builder: (_, __) => _cup(_c.value),
                  ),
                ),
              ),
              SizedBox(
                height: 40,
                child: AnimatedOpacity(
                  opacity: _ruka ? 1 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: Text(_nateeja, style: TextStyle(color: _nateejaRang, fontSize: 26, fontFamily: AppThemeData.bold)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(40, 8, 40, 28),
                child: SizedBox(
                  width: double.infinity,
                  child: Material(
                    color: _ruka ? const Color(0x55FFFFFF) : Colors.white,
                    borderRadius: BorderRadius.circular(32),
                    elevation: 6,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(32),
                      onTap: _stop,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 18),
                        child: Text('STOP', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF5D3317), fontSize: 24, fontFamily: AppThemeData.bold, letterSpacing: 2)),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
    );
  }

  /// Cup + chai ka level + hara hissa (side mein naap)
  Widget _cup(double level) {
    const cupH = 260.0, cupW = 190.0;
    final zNeeche = (_zoneBeech - _zoneChaudai / 2).clamp(0.0, 1.0);
    final zUpar = (_zoneBeech + _zoneChaudai / 2).clamp(0.0, 1.0);
    return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      // naap ki patti
      Container(
        width: 22,
        height: cupH,
        decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(11)),
        child: Stack(children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: zNeeche * cupH,
            height: (zUpar - zNeeche) * cupH,
            child: Container(decoration: BoxDecoration(color: const Color(0xFF43A047), borderRadius: BorderRadius.circular(11))),
          ),
          Positioned(
            left: -2,
            right: -2,
            bottom: level * cupH - 3,
            child: Container(height: 6, decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(3))),
          ),
        ]),
      ),
      const SizedBox(width: 18),
      // cup
      Stack(clipBehavior: Clip.none, children: [
        Container(
          width: cupW,
          height: cupH,
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8F0),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(10), bottom: Radius.circular(60)),
            boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 10))],
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(children: [
            // hara hissa cup ke andar halka
            Positioned(
              left: 0,
              right: 0,
              bottom: zNeeche * cupH,
              height: (zUpar - zNeeche) * cupH,
              child: Container(color: const Color(0x3343A047)),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: level * cupH,
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFD9A066), Color(0xFF8D5524)]),
                ),
              ),
            ),
          ]),
        ),
        // handle
        Positioned(
          right: -46,
          top: 50,
          child: Container(
            width: 60,
            height: 100,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFFFFF8F0), width: 14),
              borderRadius: BorderRadius.circular(40),
            ),
          ),
        ),
        // bhaap
        Positioned(
          left: 0,
          right: 0,
          top: -50,
          child: Opacity(
            opacity: 0.5 + 0.5 * level,
            child: const Text('〰️ 〰️', textAlign: TextAlign.center, style: TextStyle(fontSize: 26, color: Colors.white)),
          ),
        ),
      ]),
    ]);
  }

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppThemeData.bold)),
      );
}
