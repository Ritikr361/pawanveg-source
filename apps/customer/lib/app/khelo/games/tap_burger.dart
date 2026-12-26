import 'dart:async';
import 'dart:math' as math;

import 'package:customer/app/khelo/khelo_widgets.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';

// ============================================================================
//  TAP THE BURGER — 3x3 plate, khana thodi der ke liye nikalta hai, dabao.
//  Khana = +1, 🌶️ = -2. 25 sec, waqt ke saath tez. Coins = score / 2 (max 15).
// ============================================================================

const _khana = ['🍔', '🍕', '🍟', '🥪', '🌮', '🍩'];
const _mirchi = '🌶️';

class _Khana {
  _Khana(this.emoji, this.jaayega);
  final String emoji;
  final DateTime jaayega;
  bool daba = false;
}

class TapBurgerGame extends StatefulWidget {
  const TapBurgerGame({super.key});

  @override
  State<TapBurgerGame> createState() => _TapBurgerGameState();
}

class _TapBurgerGameState extends State<TapBurgerGame> {
  static const _kul = 25;

  final _rnd = math.Random();
  final List<_Khana?> _plate = List<_Khana?>.filled(9, null);
  Timer? _ghadi; // har second
  Timer? _chakkar; // khana nikalne ka
  bool _shuruHua = false;
  bool _chalu = false;
  int _score = 0;
  int _bacha = _kul;
  final Map<int, String> _pop = {}; // plate -> +1/-2
  int _popId = 0;

  @override
  void dispose() {
    _ghadi?.cancel();
    _chakkar?.cancel();
    super.dispose();
  }

  void _shuru() {
    _ghadi?.cancel();
    _chakkar?.cancel();
    setState(() {
      for (var i = 0; i < 9; i++) {
        _plate[i] = null;
      }
      _pop.clear();
      _score = 0;
      _bacha = _kul;
      _shuruHua = true;
      _chalu = true;
    });
    _ghadi = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _bacha--);
      if (_bacha <= 0) _khatam();
    });
    _agla();
  }

  /// Ek khana nikalo, phir agla — beete samay ke saath jaldi
  void _agla() {
    if (!_chalu || !mounted) return;
    final beeta = _kul - _bacha;
    final rukna = (950 - beeta * 26).clamp(420, 950).toInt(); // kitni der dikhe
    final ab = DateTime.now();
    // purane hatao
    for (var i = 0; i < 9; i++) {
      if (_plate[i] != null && _plate[i]!.jaayega.isBefore(ab)) _plate[i] = null;
    }
    final khaali = [for (var i = 0; i < 9; i++) if (_plate[i] == null) i];
    if (khaali.isNotEmpty) {
      final i = khaali[_rnd.nextInt(khaali.length)];
      final mirchi = _rnd.nextDouble() < 0.22;
      _plate[i] = _Khana(mirchi ? _mirchi : _khana[_rnd.nextInt(_khana.length)], ab.add(Duration(milliseconds: rukna)));
    }
    setState(() {});
    _chakkar = Timer(Duration(milliseconds: (rukna * 0.6).toInt()), _agla);
  }

  void _dabaya(int i) {
    final k = _plate[i];
    if (!_chalu || k == null || k.daba) return;
    setState(() {
      k.daba = true;
      if (k.emoji == _mirchi) {
        _score = math.max(0, _score - 2);
        _pop[i] = '-2';
      } else {
        _score++;
        _pop[i] = '+1';
      }
      _popId++;
      _plate[i] = null;
    });
  }

  Future<void> _khatam() async {
    if (!_chalu) return;
    _chalu = false;
    _ghadi?.cancel();
    _chakkar?.cancel();
    if (!mounted) return;
    setState(() {
      for (var i = 0; i < 9; i++) {
        _plate[i] = null;
      }
    });
    await kheloNateeja(
      context,
      game: 'tap',
      naam: 'Tap the Burger',
      scoreText: 'You tapped $_score!',
      coins: (_score / 2).floor().clamp(0, 15),
      dobara: _shuru,
    );
  }

  @override
  Widget build(BuildContext context) {
    return KheloGameScaffold(
      title: 'Tap the Burger',
      rang: const [Color(0xFF7B2FF7), Color(0xFFE5004F)],
      child: !_shuruHua
          ? KheloShuru(
              emoji: '🍔',
              kaiseKhele: 'Food pops up on the plates — tap it fast!\nDon\'t tap the 🌶️ chilli, it costs 2 points.',
              onStart: _shuru,
            )
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Row(children: [
                  _chip('🍔  $_score'),
                  const Spacer(),
                  _chip('⏱  ${_bacha}s'),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 14, crossAxisSpacing: 14),
                        itemCount: 9,
                        itemBuilder: (_, i) => _plateBanao(i),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
    );
  }

  Widget _plateBanao(int i) {
    final k = _plate[i];
    return GestureDetector(
      onTapDown: (_) => _dabaya(i),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0x26FFFFFF),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0x40FFFFFF)),
        ),
        child: Stack(alignment: Alignment.center, children: [
          // plate
          Container(
            width: 70,
            height: 70,
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Color(0x44000000), blurRadius: 10, offset: Offset(0, 5))],
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (c, a) => ScaleTransition(scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack), child: c),
            child: k == null
                ? const SizedBox(key: ValueKey('khaali'))
                : Text(k.emoji, key: ValueKey(k), style: const TextStyle(fontSize: 44, height: 1)),
          ),
          if (_pop[i] != null)
            TweenAnimationBuilder<double>(
              key: ValueKey('$i-$_popId-${_pop[i]}'),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 550),
              builder: (_, t, __) => Opacity(
                opacity: 1 - t,
                child: Transform.translate(
                  offset: Offset(0, -40 * t),
                  child: Text(_pop[i]!,
                      style: TextStyle(
                        color: _pop[i]!.startsWith('-') ? const Color(0xFFFFE0E0) : Colors.white,
                        fontSize: 26,
                        fontFamily: AppThemeData.bold,
                        shadows: const [Shadow(color: Color(0x66000000), blurRadius: 6)],
                      )),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _chip(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: const Color(0x33000000), borderRadius: BorderRadius.circular(20)),
        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppThemeData.bold)),
      );
}
