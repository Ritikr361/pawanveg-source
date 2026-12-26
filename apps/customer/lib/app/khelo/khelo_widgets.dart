import 'package:customer/app/khelo/khelo_coins.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';

// Khelo ke saare game ek jaisa dikhen — upar ki patti, coins, aur aakhir ka parda.

/// Coins ki chhoti goli (🪙 120)
class CoinGoli extends StatelessWidget {
  const CoinGoli({super.key, this.halka = false});
  final bool halka;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: KheloCoins.balance,
      builder: (_, c, __) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: halka ? const Color(0x33FFFFFF) : const Color(0xFFFFF4D6),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: halka ? const Color(0x55FFFFFF) : const Color(0xFFFFD66B)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Text('🪙', style: TextStyle(fontSize: 16)),
          const SizedBox(width: 6),
          Text('$c',
              style: TextStyle(fontSize: 15, fontFamily: AppThemeData.bold, color: halka ? Colors.white : const Color(0xFF7A4B00))),
        ]),
      ),
    );
  }
}

/// Har game ka dhaancha: rangeen parda, upar naam + coins
class KheloGameScaffold extends StatelessWidget {
  const KheloGameScaffold({super.key, required this.title, required this.rang, required this.child, this.neeche});
  final String title;
  final List<Color> rang;
  final Widget child;
  final Widget? neeche;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: rang)),
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 16, 4),
              child: Row(children: [
                IconButton(onPressed: () => Navigator.of(context).maybePop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                Expanded(child: Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontFamily: AppThemeData.bold))),
                const CoinGoli(halka: true),
              ]),
            ),
            Expanded(child: child),
            if (neeche != null) neeche!,
          ]),
        ),
      ),
    );
  }
}

/// Khel ke shuru ka parda — "kaise khele" + Start
class KheloShuru extends StatelessWidget {
  const KheloShuru({super.key, required this.emoji, required this.kaiseKhele, required this.onStart, this.button = 'Start'});
  final String emoji;
  final String kaiseKhele;
  final VoidCallback onStart;
  final String button;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(emoji, style: const TextStyle(fontSize: 90)),
          const SizedBox(height: 16),
          Text(kaiseKhele, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.4, fontFamily: AppThemeData.medium)),
          const SizedBox(height: 10),
          Text('Today: ${KheloCoins.aajGameSe()}/${KheloCoins.gameRozHadd} game coins earned',
              style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 13, fontFamily: AppThemeData.regular)),
          const SizedBox(height: 28),
          KheloButton(text: button, onTap: onStart),
        ]),
      ),
    );
  }
}

class KheloButton extends StatelessWidget {
  const KheloButton({super.key, required this.text, required this.onTap, this.safed = true});
  final String text;
  final VoidCallback onTap;
  final bool safed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: safed ? Colors.white : AppThemeData.primary300,
      borderRadius: BorderRadius.circular(30),
      elevation: 4,
      child: InkWell(
        borderRadius: BorderRadius.circular(30),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 44, vertical: 14),
          child: Text(text, style: TextStyle(color: safed ? AppThemeData.primary300 : Colors.white, fontSize: 18, fontFamily: AppThemeData.bold)),
        ),
      ),
    );
  }
}

/// Khel khatam — score dikhao, coins jodo. `dobara` = phir se khelo.
Future<void> kheloNateeja(
  BuildContext context, {
  required String game,
  required String naam,
  required String scoreText,
  required int coins,
  required VoidCallback dobara,
}) async {
  final mile = await KheloCoins.gameSeKamao(game, naam, coins);
  if (!context.mounted) return;
  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(mile > 0 ? '🎉' : '🙂', style: const TextStyle(fontSize: 56)),
          const SizedBox(height: 8),
          Text(scoreText, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontFamily: AppThemeData.bold)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(14)),
            child: Text(
              mile > 0 ? '+$mile coins 🪙' : (coins > 0 ? "Today's game limit reached" : 'No coins this time'),
              style: const TextStyle(fontSize: 18, fontFamily: AppThemeData.bold, color: Color(0xFF7A4B00)),
            ),
          ),
          if (mile == 0 && coins > 0)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Order food to earn more coins!', style: TextStyle(fontSize: 13, color: Colors.black54)),
            ),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).maybePop();
                },
                style: OutlinedButton.styleFrom(shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 12)),
                child: const Text('Done'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  dobara();
                },
                style: FilledButton.styleFrom(backgroundColor: AppThemeData.primary300, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 12)),
                child: const Text('Play again'),
              ),
            ),
          ]),
        ]),
      ),
    ),
  );
}
