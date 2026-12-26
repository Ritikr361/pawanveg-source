import 'dart:math' as math;

import 'package:customer/app/khelo/creator_club_screen.dart';
import 'package:customer/app/khelo/games/catch_pizza.dart';
import 'package:customer/app/khelo/games/food_memory.dart';
import 'package:customer/app/khelo/games/food_quiz.dart';
import 'package:customer/app/khelo/games/perfect_chai.dart';
import 'package:customer/app/khelo/games/scratch_card.dart';
import 'package:customer/app/khelo/games/spin_wheel.dart';
import 'package:customer/app/khelo/games/tap_burger.dart';
import 'package:customer/app/khelo/khelo_coins.dart';
import 'package:customer/app/khelo/rewards_screen.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

// ============================================================================
//  KHELO & JEETO — neeche ka tab (Favourites ki jagah) — 16 Oct 2026, DEMO
// ----------------------------------------------------------------------------
//  Upar coins + agla inaam, 7 din ki streak, 7 game, inaam, Creator Club.
//  Favourites ab Profile mein hai.
// ============================================================================

class _Game {
  const _Game(this.id, this.naam, this.emoji, this.tag, this.rang, this.page);
  final String id;
  final String naam;
  final String emoji;
  final String tag;
  final List<Color> rang;
  final Widget Function() page;
}

final _games = <_Game>[
  _Game('spin', 'Daily Spin', '🎡', 'Once a day', [Color(0xFFFF5F6D), Color(0xFFFFC371)], () => const SpinWheelGame()),
  _Game('scratch', 'Scratch Card', '🎟️', 'Once a day', [Color(0xFFF7B733), Color(0xFFFC4A1A)], () => const ScratchCardGame()),
  _Game('catch', 'Catch the Pizza', '🍕', 'Up to 15 coins', [Color(0xFFFF8A00), Color(0xFFF00000)], () => const CatchPizzaGame()),
  _Game('tap', 'Tap the Burger', '🍔', 'Up to 15 coins', [Color(0xFF8E2DE2), Color(0xFFF00000)], () => const TapBurgerGame()),
  _Game('memory', 'Food Memory', '🧠', 'Up to 10 coins', [Color(0xFF11998E), Color(0xFF38EF7D)], () => const FoodMemoryGame()),
  _Game('chai', 'Perfect Chai', '☕', 'Up to 10 coins', [Color(0xFF8B4513), Color(0xFFD2691E)], () => const PerfectChaiGame()),
  _Game('quiz', 'Food Quiz', '❓', 'Up to 9 coins', [Color(0xFF2193B0), Color(0xFF6DD5ED)], () => const FoodQuizGame()),
];

class KheloScreen extends StatefulWidget {
  const KheloScreen({super.key});

  @override
  State<KheloScreen> createState() => _KheloScreenState();
}

class _KheloScreenState extends State<KheloScreen> {
  int _streak = 0;

  @override
  void initState() {
    super.initState();
    KheloCoins.load();
    KheloCoins.streakDekho().then((s) {
      if (mounted) setState(() => _streak = s);
    });
  }

  Future<void> _khelo(_Game g) async {
    await Get.to(g.page());
    if (mounted) setState(() {}); // "aaj khela" / coins taaza
  }

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final card = dark ? AppThemeData.grey900 : Colors.white;

    return Scaffold(
      backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
          children: [
            // 16 Oct 2026 (Sachin): Creator Club sabse zyada fayda dega — sabse UPAR, bada
            const _CreatorHero(),
            const SizedBox(height: 16),
            _upar(),
            const SizedBox(height: 16),
            _streakPatti(card, heading, halka),
            const SizedBox(height: 22),
            _sirlekh('Play & earn', 'Up to ${KheloCoins.gameRozHadd} coins a day from games', heading, halka),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _games.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.05),
              itemBuilder: (_, i) => _gameCard(_games[i]),
            ),
            const SizedBox(height: 24),
            _sirlekh('Rewards', 'Use coins on your next order', heading, halka, onAll: () => Get.to(const RewardsScreen())),
            const SizedBox(height: 12),
            SizedBox(
              height: 168,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: KheloCoins.inaam.value.map((r) => _inaamCard(r, card, heading, halka)).toList(),
              ),
            ),
            const SizedBox(height: 24),
            _sirlekh('More ways to earn', '', heading, halka),
            const SizedBox(height: 10),
            _kamaiRow('🛵', 'Every delivered order', '+50', card, heading),
            _kamaiRow('📅', 'First order of the week', '+50', card, heading),
            _kamaiRow('🔥', '7-day app streak', '+50', card, heading),
            _kamaiRow('🎬', 'Post a reel about PawanVeg', 'up to ₹5,000', card, heading, onTap: () => Get.to(const CreatorClubScreen())),
            const SizedBox(height: 12),
            Center(
              child: TextButton.icon(
                onPressed: () => _hisaabDikhao(context),
                icon: const Icon(Icons.receipt_long_rounded, size: 18),
                label: const Text('Coin history'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- upar: coins + agla inaam ----------------
  Widget _upar() {
    return ValueListenableBuilder<int>(
      valueListenable: KheloCoins.balance,
      builder: (_, c, __) {
        final agla = KheloCoins.inaam.value.firstWhere((r) => r.coins > c, orElse: () => KheloCoins.inaam.value.last);
        final p = (c / agla.coins).clamp(0.0, 1.0);
        return Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(colors: [Color(0xFFF00000), Color(0xFFFF6A00)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            boxShadow: const [BoxShadow(color: Color(0x40F00000), blurRadius: 18, offset: Offset(0, 8))],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Khelo & Jeeto', style: TextStyle(color: Colors.white, fontSize: 26, fontFamily: AppThemeData.bold)),
                  SizedBox(height: 2),
                  Text('Play games, earn coins, get free food', style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 14, fontFamily: AppThemeData.medium)),
                ]),
              ),
              const Text('🏆', style: TextStyle(fontSize: 44)),
            ]),
            const SizedBox(height: 18),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              const Text('🪙', style: TextStyle(fontSize: 30)),
              const SizedBox(width: 8),
              Text('$c', style: const TextStyle(color: Colors.white, fontSize: 40, height: 1, fontFamily: AppThemeData.bold)),
              const SizedBox(width: 6),
              const Padding(padding: EdgeInsets.only(bottom: 4), child: Text('coins', style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 16))),
              const Spacer(),
              GestureDetector(
                onTap: () => Get.to(const RewardsScreen()),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                  child: const Text('Redeem', style: TextStyle(color: Color(0xFFF00000), fontFamily: AppThemeData.bold)),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(value: p, minHeight: 10, backgroundColor: const Color(0x40FFFFFF), color: const Color(0xFFFFD54F)),
            ),
            const SizedBox(height: 6),
            Text(
              c >= agla.coins ? '${agla.emoji} ${agla.naam} unlocked! Redeem now' : '${agla.coins - c} coins more for ${agla.emoji} ${agla.naam}',
              style: const TextStyle(color: Colors.white, fontSize: 13, fontFamily: AppThemeData.semiBold),
            ),
          ]),
        );
      },
    );
  }

  Widget _streakPatti(Color card, Color heading, Color halka) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('🔥', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 6),
          Text('Day $_streak streak', style: TextStyle(color: heading, fontSize: 16, fontFamily: AppThemeData.bold)),
          const Spacer(),
          Text('Day 7 = +50 coins', style: TextStyle(color: halka, fontSize: 12)),
        ]),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(7, (i) {
            final hua = i < _streak;
            final aakhri = i == 6;
            return Column(children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hua ? const Color(0xFFFF6A00) : (aakhri ? const Color(0xFFFFF4D6) : const Color(0xFFF1F1F1)),
                  border: aakhri ? Border.all(color: const Color(0xFFFFC107), width: 2) : null,
                ),
                child: hua ? const Icon(Icons.check_rounded, color: Colors.white, size: 20) : Text(aakhri ? '🎁' : '${i + 1}', style: TextStyle(color: halka, fontFamily: AppThemeData.bold)),
              ),
            ]);
          }),
        ),
      ]),
    );
  }

  Widget _sirlekh(String t, String sub, Color heading, Color halka, {VoidCallback? onAll}) {
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: TextStyle(color: heading, fontSize: 20, fontFamily: AppThemeData.bold)),
          if (sub.isNotEmpty) Text(sub, style: TextStyle(color: halka, fontSize: 13)),
        ]),
      ),
      if (onAll != null) TextButton(onPressed: onAll, child: Text('See all', style: TextStyle(color: AppThemeData.primary300))),
    ]);
  }

  Widget _gameCard(_Game g) {
    final ekBaar = g.tag == 'Once a day';
    final hoGaya = ekBaar && KheloCoins.aajKhela(g.id) >= 1;
    return GestureDetector(
      onTap: () => _khelo(g),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(colors: g.rang, begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: [BoxShadow(color: g.rang.last.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 6))],
        ),
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Text(g.naam, style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.15, fontFamily: AppThemeData.bold))),
            Text(g.emoji, style: const TextStyle(fontSize: 30)),
          ]),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(10)),
            child: Text(hoGaya ? 'Done today ✓' : g.tag, style: const TextStyle(color: Colors.white, fontSize: 11, fontFamily: AppThemeData.semiBold)),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Text(hoGaya ? 'Tomorrow' : 'Play ▶', style: TextStyle(color: g.rang.last, fontSize: 12, fontFamily: AppThemeData.bold)),
          ),
        ]),
      ),
    );
  }

  Widget _inaamCard(Inaam r, Color card, Color heading, Color halka) {
    return GestureDetector(
      onTap: () => Get.to(const RewardsScreen()),
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10)]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.emoji, style: const TextStyle(fontSize: 38)),
          const Spacer(),
          Text(r.naam, style: TextStyle(color: heading, fontSize: 15, fontFamily: AppThemeData.bold)),
          const SizedBox(height: 4),
          Text('🪙 ${r.coins}', style: const TextStyle(color: Color(0xFFB7791F), fontSize: 14, fontFamily: AppThemeData.bold)),
        ]),
      ),
    );
  }

  Widget _kamaiRow(String emoji, String kya, String kitna, Color card, Color heading, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          Text(emoji, style: const TextStyle(fontSize: 22)),
          const SizedBox(width: 12),
          Expanded(child: Text(kya, style: TextStyle(color: heading, fontSize: 15, fontFamily: AppThemeData.medium))),
          Text(kitna, style: const TextStyle(color: Color(0xFF1BA672), fontSize: 15, fontFamily: AppThemeData.bold)),
        ]),
      ),
    );
  }

  void _hisaabDikhao(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: KheloCoins.hisaab(),
            builder: (context, snap) {
              final h = snap.data ?? [];
              return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Coin history', style: TextStyle(fontSize: 20, fontFamily: AppThemeData.bold)),
                const SizedBox(height: 12),
                if (!snap.hasData) const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator())),
                if (snap.hasData && h.isEmpty) const Text('No coins yet. Play a game to start!'),
                ...h.take(15).map((e) {
                  final c = (e['c'] as num).toInt();
                  final t = DateTime.fromMillisecondsSinceEpoch((e['t'] as num).toInt());
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: Text('${e['kya']}'),
                    subtitle: Text('${t.day}/${t.month} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}'),
                    trailing: Text(c > 0 ? '+$c' : '$c', style: TextStyle(fontFamily: AppThemeData.bold, color: c > 0 ? const Color(0xFF1BA672) : Colors.red)),
                  );
                }),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

/// Creator Club ka bada chalta card — Khelo ke sabse upar.
/// Rang dheere-dheere sarakte hain, ₹5,000 chamakta hai, button dhadakta hai.
class _CreatorHero extends StatefulWidget {
  const _CreatorHero();

  @override
  State<_CreatorHero> createState() => _CreatorHeroState();
}

class _CreatorHeroState extends State<_CreatorHero> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 3))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Get.to(const CreatorClubScreen()),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final dhadkan = 1 + 0.06 * math.sin(t * math.pi * 4).abs();
          return Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              gradient: LinearGradient(
                colors: const [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045), Color(0xFF833AB4)],
                begin: Alignment(-1 + 2 * t, -1),
                end: Alignment(1 + 2 * t, 1),
                tileMode: TileMode.mirror,
              ),
              boxShadow: const [BoxShadow(color: Color(0x55FD1D1D), blurRadius: 22, offset: Offset(0, 10))],
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: const Text('NEW · CREATOR CLUB', style: TextStyle(color: Color(0xFFFD1D1D), fontSize: 11, letterSpacing: 1, fontFamily: AppThemeData.bold)),
                ),
                const Spacer(),
                Transform.rotate(angle: 0.15 * math.sin(t * math.pi * 2), child: const Text('🎬', style: TextStyle(fontSize: 38))),
              ]),
              const SizedBox(height: 10),
              const Text('Make a reel about PawanVeg', style: TextStyle(color: Colors.white, fontSize: 20, fontFamily: AppThemeData.bold)),
              const SizedBox(height: 2),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Text('Win up to ', style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 18, fontFamily: AppThemeData.semiBold)),
                ShaderMask(
                  shaderCallback: (r) => LinearGradient(
                    colors: const [Colors.white, Color(0xFFFFF176), Colors.white],
                    stops: [(t - 0.2).clamp(0.0, 1.0), t, (t + 0.2).clamp(0.0, 1.0)],
                  ).createShader(r),
                  child: const Text('₹5,000', style: TextStyle(color: Colors.white, fontSize: 40, height: 1, fontFamily: AppThemeData.bold)),
                ),
              ]),
              const SizedBox(height: 4),
              const Text('Post on Instagram, Facebook or YouTube', style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 13)),
              const SizedBox(height: 14),
              // Views ki seedhi — kitne views par kitna (16 Oct: pehle ek kone mein
              // chhota "₹500 → ₹5,000" tha, Sachin: "accha karo")
              Container(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                decoration: BoxDecoration(
                  color: const Color(0x26FFFFFF),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0x40FFFFFF)),
                ),
                child: Row(children: [
                  for (final (i, s) in const [('1K', '₹500'), ('5K', '₹1,000'), ('20K', '₹2,500'), ('50K+', '₹5,000')].indexed) ...[
                    if (i > 0) Container(width: 1, height: 30, color: const Color(0x40FFFFFF)),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        // FittedBox — chhote phone par bhi ek hi line mein, kabhi na toote
                        child: Column(children: [
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(s.$2, maxLines: 1, style: TextStyle(color: i == 3 ? const Color(0xFFFFF176) : Colors.white, fontSize: 15, fontFamily: AppThemeData.bold)),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('${s.$1} views', maxLines: 1, style: const TextStyle(color: Color(0xD9FFFFFF), fontSize: 11, fontFamily: AppThemeData.medium)),
                          ),
                        ]),
                      ),
                    ),
                  ],
                ]),
              ),
              const SizedBox(height: 14),
              Transform.scale(
                scale: 1 + (dhadkan - 1) * 0.5,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))]),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.videocam_rounded, color: Color(0xFFFD1D1D), size: 20),
                    SizedBox(width: 8),
                    Text('Submit your reel', style: TextStyle(color: Color(0xFFFD1D1D), fontSize: 16, fontFamily: AppThemeData.bold)),
                    SizedBox(width: 6),
                    Icon(Icons.arrow_forward_rounded, color: Color(0xFFFD1D1D), size: 18),
                  ]),
                ),
              ),
            ]),
          );
        },
      ),
    );
  }
}
