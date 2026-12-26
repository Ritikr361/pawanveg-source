import 'dart:async';
import 'dart:math' as math;

import 'package:customer/app/khelo/khelo_widgets.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';

// Food Memory — 4x4 patte, 8 khane ke jode milao. Kam chaal = zyada coins.

const _khana = ['🍕', '🍔', '🍜', '🥪', '🍩', '🌮', '🍦', '🥤'];

class FoodMemoryGame extends StatefulWidget {
  const FoodMemoryGame({super.key});

  @override
  State<FoodMemoryGame> createState() => _FoodMemoryGameState();
}

class _FoodMemoryGameState extends State<FoodMemoryGame> {
  bool _chalu = false;
  late List<String> _patte;
  final Set<int> _khule = {};
  final Set<int> _mile = {};
  int _chaal = 0;
  int _second = 0;
  bool _ruko = false; // do galat patte palatne tak tap band
  Timer? _ghadi;

  void _shuru() {
    _ghadi?.cancel();
    setState(() {
      _patte = [..._khana, ..._khana]..shuffle(math.Random());
      _khule.clear();
      _mile.clear();
      _chaal = 0;
      _second = 0;
      _ruko = false;
      _chalu = true;
    });
    _ghadi = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _second++);
    });
  }

  @override
  void dispose() {
    _ghadi?.cancel();
    super.dispose();
  }

  Future<void> _tap(int i) async {
    if (_ruko || _khule.contains(i) || _mile.contains(i)) return;
    setState(() => _khule.add(i));
    if (_khule.length < 2) return;
    _chaal++;
    final j = _khule.toList();
    if (_patte[j[0]] == _patte[j[1]]) {
      setState(() {
        _mile.addAll(j);
        _khule.clear();
      });
      if (_mile.length == _patte.length) await _khatam();
    } else {
      _ruko = true;
      await Future.delayed(const Duration(milliseconds: 750));
      if (!mounted) return;
      setState(() {
        _khule.clear();
        _ruko = false;
      });
    }
  }

  Future<void> _khatam() async {
    _ghadi?.cancel();
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    final coins = _chaal <= 12 ? 10 : (_chaal <= 18 ? 6 : 3);
    await kheloNateeja(
      context,
      game: 'memory',
      naam: 'Food Memory',
      scoreText: 'All pairs found!\n$_chaal moves · $_second sec',
      coins: coins,
      dobara: _shuru,
    );
  }

  @override
  Widget build(BuildContext context) {
    return KheloGameScaffold(
      title: 'Food Memory',
      rang: const [Color(0xFF0F9B8E), Color(0xFF0B6E63)],
      child: !_chalu
          ? KheloShuru(
              emoji: '🧠',
              kaiseKhele: 'Flip two cards at a time and find all 8 food pairs.\nFewer moves = more coins!',
              onStart: _shuru,
            )
          : Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  _goli('Moves', '$_chaal'),
                  _goli('Pairs', '${_mile.length ~/ 2}/8'),
                  _goli('Time', '${_second}s'),
                ]),
              ),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: GridView.builder(
                      padding: const EdgeInsets.all(16),
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 4, mainAxisSpacing: 10, crossAxisSpacing: 10),
                      itemCount: _patte.length,
                      itemBuilder: (_, i) => _Patta(
                        emoji: _patte[i],
                        khula: _khule.contains(i) || _mile.contains(i),
                        mila: _mile.contains(i),
                        onTap: () => _tap(i),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
    );
  }

  Widget _goli(String naam, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: const Color(0x26FFFFFF), borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Text(naam, style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12, fontFamily: AppThemeData.medium)),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontFamily: AppThemeData.bold)),
        ]),
      );
}

/// Ek patta — rotateY se palat-ta hai
class _Patta extends StatelessWidget {
  const _Patta({required this.emoji, required this.khula, required this.mila, required this.onTap});
  final String emoji;
  final bool khula;
  final bool mila;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: khula ? 1 : 0),
        duration: const Duration(milliseconds: 300),
        builder: (_, v, __) {
          final saamne = v > 0.5; // aadha ghoomne ke baad khana dikhe
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.001)
              ..rotateY(math.pi * v),
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()..rotateY(saamne ? math.pi : 0),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                decoration: BoxDecoration(
                  color: saamne ? (mila ? const Color(0xFFDFF7EE) : Colors.white) : const Color(0xFF13C4B3),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: mila ? const Color(0xFF1BA672) : const Color(0x66FFFFFF), width: 2),
                  boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 3))],
                ),
                alignment: Alignment.center,
                child: saamne
                    ? Text(emoji, style: const TextStyle(fontSize: 34))
                    : const Text('?', style: TextStyle(color: Colors.white, fontSize: 26, fontFamily: AppThemeData.bold)),
              ),
            ),
          );
        },
      ),
    );
  }
}
