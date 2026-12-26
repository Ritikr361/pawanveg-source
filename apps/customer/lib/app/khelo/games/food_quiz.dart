import 'dart:async';
import 'dart:math' as math;

import 'package:customer/app/khelo/khelo_widgets.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';

// Food Quiz — har round 3 sawaal, har sawaal 15 sec. Sahi jawab = 3 coins.
// Sawaal aam khane ke hain — kisi dukaan ke baare mein koi daava nahi.

class _Sawaal {
  const _Sawaal(this.q, this.options, this.sahi);
  final String q;
  final List<String> options;
  final int sahi; // options mein sahi ka index
}

const _sawaal = [
  _Sawaal('Which dish is made from a fermented rice and urad dal batter?', ['Dosa', 'Paratha', 'Poha', 'Kulcha'], 0),
  _Sawaal('Poha is made from which grain?', ['Wheat', 'Flattened rice', 'Corn', 'Barley'], 1),
  _Sawaal('Paneer is made from?', ['Soybean', 'Milk', 'Coconut', 'Rice'], 1),
  _Sawaal('Which country is pizza originally from?', ['France', 'USA', 'Italy', 'Spain'], 2),
  _Sawaal('Gulab jamun is usually soaked in?', ['Sugar syrup', 'Milk', 'Curd', 'Honey'], 0),
  _Sawaal('Dal bafla is a famous dish of which state?', ['Kerala', 'Punjab', 'Madhya Pradesh', 'Assam'], 2),
  _Sawaal('Which spice gives haldi doodh its yellow colour?', ['Saffron', 'Turmeric', 'Chilli', 'Cumin'], 1),
  _Sawaal('Idli is cooked by?', ['Frying', 'Baking', 'Steaming', 'Grilling'], 2),
  _Sawaal('Jalebi is fried and then dipped in?', ['Sugar syrup', 'Chocolate', 'Ghee', 'Rabri only'], 0),
  _Sawaal('Which of these is a South Indian breakfast?', ['Chole', 'Upma', 'Rajma', 'Kadhi'], 1),
  _Sawaal('Lassi is made from?', ['Curd', 'Tea', 'Coconut water', 'Lemon'], 0),
  _Sawaal('Noodles became popular worldwide from which country?', ['China', 'Brazil', 'Egypt', 'Mexico'], 0),
  _Sawaal('Sabudana khichdi is popular during?', ['Fasting days', 'Only weddings', 'Only winters', 'Only Diwali'], 0),
  _Sawaal('Which fruit is called the "king of fruits" in India?', ['Apple', 'Banana', 'Mango', 'Guava'], 2),
  _Sawaal('Masala chai is usually made with tea, milk and?', ['Spices', 'Salt water', 'Vinegar', 'Soda'], 0),
];

class FoodQuizGame extends StatefulWidget {
  const FoodQuizGame({super.key});

  @override
  State<FoodQuizGame> createState() => _FoodQuizGameState();
}

class _FoodQuizGameState extends State<FoodQuizGame> {
  static const _kulSawaal = 3;
  static const _waqt = 15;

  bool _chalu = false;
  List<_Sawaal> _round = [];
  int _abhi = 0;
  int _sahiJawab = 0;
  int? _chuna; // grahak ne kya chuna (null = abhi nahi)
  int _bacha = _waqt;
  Timer? _ghadi;

  void _shuru() {
    final sab = [..._sawaal]..shuffle(math.Random());
    setState(() {
      _round = sab.take(_kulSawaal).toList();
      _abhi = 0;
      _sahiJawab = 0;
      _chalu = true;
    });
    _naya();
  }

  void _naya() {
    _ghadi?.cancel();
    setState(() {
      _chuna = null;
      _bacha = _waqt;
    });
    _ghadi = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_bacha <= 1) {
        _ghadi?.cancel();
        _jawab(-1); // waqt khatam = galat
      } else {
        setState(() => _bacha--);
      }
    });
  }

  @override
  void dispose() {
    _ghadi?.cancel();
    super.dispose();
  }

  Future<void> _jawab(int i) async {
    if (_chuna != null) return;
    _ghadi?.cancel();
    final sahi = i == _round[_abhi].sahi;
    setState(() {
      _chuna = i;
      if (sahi) _sahiJawab++;
    });
    await Future.delayed(const Duration(milliseconds: 1100));
    if (!mounted) return;
    if (_abhi + 1 < _kulSawaal) {
      setState(() => _abhi++);
      _naya();
    } else {
      await kheloNateeja(
        context,
        game: 'quiz',
        naam: 'Food Quiz',
        scoreText: '$_sahiJawab / $_kulSawaal correct',
        coins: _sahiJawab * 3,
        dobara: _shuru,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return KheloGameScaffold(
      title: 'Food Quiz',
      rang: const [Color(0xFF2F6BFF), Color(0xFF1A3FAE)],
      child: !_chalu
          ? KheloShuru(
              emoji: '🤔',
              kaiseKhele: '3 quick food questions.\n15 seconds each. 3 coins for every right answer!',
              onStart: _shuru,
            )
          : _sawaalDikhao(),
    );
  }

  Widget _sawaalDikhao() {
    final s = _round[_abhi];
    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('Question ${_abhi + 1} of $_kulSawaal', style: const TextStyle(color: Colors.white, fontSize: 15, fontFamily: AppThemeData.semiBold)),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: _bacha <= 5 ? const Color(0xFFFF5A5A) : const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(20)),
            child: Text('⏱ ${_bacha}s', style: const TextStyle(color: Colors.white, fontSize: 15, fontFamily: AppThemeData.bold)),
          ),
        ]),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: _bacha / _waqt,
            minHeight: 6,
            backgroundColor: const Color(0x33FFFFFF),
            valueColor: const AlwaysStoppedAnimation(Colors.white),
          ),
        ),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 6))],
          ),
          child: Text(s.q, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, height: 1.35, fontFamily: AppThemeData.bold, color: Color(0xFF111827))),
        ),
        const SizedBox(height: 22),
        ...List.generate(s.options.length, (i) {
          Color rang = const Color(0x26FFFFFF);
          Color text = Colors.white;
          if (_chuna != null) {
            if (i == s.sahi) {
              rang = const Color(0xFF1BA672);
            } else if (i == _chuna) {
              rang = const Color(0xFFE53935);
            } else {
              text = const Color(0x99FFFFFF);
            }
          }
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Material(
              color: rang,
              borderRadius: BorderRadius.circular(16),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => _jawab(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 18),
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0x55FFFFFF))),
                  child: Row(children: [
                    Text(String.fromCharCode(65 + i), style: TextStyle(color: text, fontSize: 16, fontFamily: AppThemeData.bold)),
                    const SizedBox(width: 14),
                    Expanded(child: Text(s.options[i], style: TextStyle(color: text, fontSize: 17, fontFamily: AppThemeData.semiBold))),
                    if (_chuna != null && i == s.sahi) const Icon(Icons.check_circle, color: Colors.white),
                    if (_chuna != null && i == _chuna && i != s.sahi) const Icon(Icons.cancel, color: Colors.white),
                  ]),
                ),
              ),
            ),
          );
        }),
        if (_chuna == -1)
          const Text("Time's up!", textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 16, fontFamily: AppThemeData.bold)),
      ]),
    );
  }
}
