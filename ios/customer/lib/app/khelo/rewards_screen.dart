import 'dart:math' as math;

import 'package:customer/app/khelo/khelo_coins.dart';
import 'package:customer/app/khelo/khelo_widgets.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// Inaam — coins se free delivery / burger / pizza. Sirf order ke saath kaam aate hain.
// DEMO: Redeem par coins kat-te hain aur ek code dikhta hai. Asli version mein ye
// code checkout par apne aap lagega (server se) — budget tay hone ke baad.

// Inaam ki list ab KheloCoins.inaam se (panel Settings) — khelo_coins.dart
Color _rang(String id) => id == 'delivery' ? const Color(0xFF1BA672) : (id == 'burger' ? const Color(0xFFFF8A00) : const Color(0xFFF00000));

class RewardsScreen extends StatelessWidget {
  const RewardsScreen({super.key});

  Future<void> _lo(BuildContext context, Inaam r) async {
    final haan = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Redeem ${r.naam}?'),
        content: Text('${r.coins} coins will be used. ${r.shart}.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppThemeData.primary300),
            child: const Text('Redeem'),
          ),
        ],
      ),
    );
    if (haan != true || !context.mounted) return;
    final res = await KheloCoins.redeem(r);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(res.ok ? r.emoji : '😕', style: const TextStyle(fontSize: 64)),
            const SizedBox(height: 8),
            Text(res.ok ? '${r.naam} unlocked!' : 'Not redeemed', style: const TextStyle(fontSize: 22, fontFamily: AppThemeData.bold)),
            const SizedBox(height: 8),
            Text(res.sandesh, textAlign: TextAlign.center, style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 20),
            KheloButton(text: res.ok ? 'Great!' : 'OK', safed: false, onTap: () => Navigator.pop(ctx)),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final card = dark ? AppThemeData.grey900 : Colors.white;
    return Scaffold(
      backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('Rewards', style: TextStyle(color: heading, fontFamily: AppThemeData.bold)),
        actions: const [Padding(padding: EdgeInsets.only(right: 16), child: Center(child: CoinGoli()))],
      ),
      body: ValueListenableBuilder<List<Inaam>>(
        valueListenable: KheloCoins.inaam,
        builder: (_, inaamList, __) => ValueListenableBuilder<int>(
        valueListenable: KheloCoins.balance,
        builder: (_, c, __) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            ...inaamList.map((r) {
              final mila = c >= r.coins;
              return Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 12)]),
                child: Row(children: [
                  Container(
                    width: 72,
                    height: 72,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: _rang(r.id).withValues(alpha: 0.12), borderRadius: BorderRadius.circular(18)),
                    child: Text(r.emoji, style: const TextStyle(fontSize: 40)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.naam, style: TextStyle(color: heading, fontSize: 18, fontFamily: AppThemeData.bold)),
                      Text(r.shart, style: TextStyle(color: halka, fontSize: 12)),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(value: (c / r.coins).clamp(0.0, 1.0), minHeight: 7, color: _rang(r.id), backgroundColor: _rang(r.id).withValues(alpha: 0.12)),
                      ),
                      const SizedBox(height: 4),
                      Text('🪙 ${math.min(c, r.coins)} / ${r.coins}', style: const TextStyle(color: Color(0xFFB7791F), fontSize: 12, fontFamily: AppThemeData.bold)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: mila ? () => _lo(context, r) : null,
                    style: FilledButton.styleFrom(backgroundColor: _rang(r.id), shape: const StadiumBorder()),
                    child: Text(mila ? 'Redeem' : 'Locked'),
                  ),
                ]),
              );
            }),
            const SizedBox(height: 6),
            Text('Coins expire 30 days after you earn them. Rewards work only with an order.',
                textAlign: TextAlign.center, style: TextStyle(color: halka, fontSize: 12)),
          ],
        ),
        ),
      ),
    );
  }
}
