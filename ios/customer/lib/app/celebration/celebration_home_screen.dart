import 'package:customer/app/celebration/celebration_data.dart';
import 'package:customer/app/celebration/my_bookings_screen.dart';
import 'package:customer/app/celebration/plan_screen.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

// ============================================================================
//  PAWANVEG CELEBRATIONS — pehla panna (16 Oct 2026, DEMO)
//  Hero → mauka chuno → package → saari sevayein → kaise hota hai → bharosa.
//  Neeche "Plan my party" hamesha tika rehta hai.
// ============================================================================

const _heroRang = [Color(0xFFFF4E8A), Color(0xFFF00000), Color(0xFFFF8A00)];

class CelebrationHomeScreen extends StatelessWidget {
  const CelebrationHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final card = dark ? AppThemeData.grey900 : Colors.white;
    final parda = dark ? AppThemeData.surfaceDark : AppThemeData.surface;

    return Scaffold(
      backgroundColor: parda,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const _Hero(),
          const SizedBox(height: 22),
          _Sirlekh('What are you celebrating?', 'Pick the occasion, we plan the rest', heading, halka),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: kMauke.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 0.92),
              itemBuilder: (_, i) => _MaukaTile(m: kMauke[i]),
            ),
          ),
          const SizedBox(height: 26),
          _Sirlekh('Popular packages', 'Ready-made, you can change anything later', heading, halka),
          const SizedBox(height: 12),
          SizedBox(
            height: 248,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: kPackages.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => _PackageCard(p: kPackages[i], card: card, heading: heading, halka: halka),
            ),
          ),
          const SizedBox(height: 26),
          _Sirlekh('Everything you need', 'Choose only what you want', heading, halka),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: kSevayein.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.5),
              itemBuilder: (_, i) => _SevaTile(s: kSevayein[i], card: card, heading: heading, halka: halka),
            ),
          ),
          const SizedBox(height: 26),
          _Sirlekh('How it works', '', heading, halka),
          const SizedBox(height: 12),
          _KaiseHota(card: card, heading: heading, halka: halka),
          const SizedBox(height: 20),
          _Bharosa(dark: dark),
          const SizedBox(height: 110),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(color: card, boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, -3))]),
          child: _BadaButton(text: 'Plan my party', onTap: () => Get.to(() => const PlanCelebrationScreen())),
        ),
      ),
    );
  }
}

// ---------------- hero ----------------
class _Hero extends StatelessWidget {
  const _Hero();

  @override
  Widget build(BuildContext context) {
    final upar = MediaQuery.of(context).viewPadding.top;
    Widget confetti(String e, double l, double t, double size, double ghoom) => Positioned(
          left: l,
          top: t,
          child: Transform.rotate(angle: ghoom, child: Opacity(opacity: 0.55, child: Text(e, style: TextStyle(fontSize: size)))),
        );
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: _heroRang, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Stack(children: [
        Positioned.fill(child: CelPhoto(celPhoto('hero'))),
        // Photo par brand rang ka parda — text saaf padhe
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [const Color(0x99000000), const Color(0x55C2185B), _heroRang.last.withValues(alpha: 0.93)],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(8, upar + 4, 8, 26),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              IconButton(onPressed: () => Get.back(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
              const Spacer(),
              Material(
                color: const Color(0x33FFFFFF),
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => Get.to(() => const MyBookingsScreen()),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.event_note_rounded, color: Colors.white, size: 18),
                      SizedBox(width: 6),
                      Text('My bookings', style: TextStyle(color: Colors.white, fontSize: 13, fontFamily: AppThemeData.semiBold)),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                  child: const Text('NEW', style: TextStyle(color: Color(0xFFF00000), fontSize: 11, letterSpacing: 1.2, fontFamily: AppThemeData.bold)),
                ),
                const SizedBox(height: 12),
                const Text('PawanVeg\nCelebrations', style: TextStyle(color: Colors.white, fontSize: 32, height: 1.1, fontFamily: AppThemeData.bold)),
                const SizedBox(height: 10),
                const Text(
                  'Birthday, anniversary & every small party — hall, decoration, food, sound, all in one place',
                  style: TextStyle(color: Color(0xEBFFFFFF), fontSize: 15, height: 1.4, fontFamily: AppThemeData.medium),
                ),
                const SizedBox(height: 20),
                Material(
                  color: Colors.white,
                  shape: const StadiumBorder(),
                  elevation: 4,
                  shadowColor: const Color(0x55000000),
                  child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: () => Get.to(() => const PlanCelebrationScreen()),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 22, vertical: 13),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.celebration_rounded, color: Color(0xFFF00000), size: 20),
                        SizedBox(width: 8),
                        Text('Plan my party', style: TextStyle(color: Color(0xFFF00000), fontSize: 16, fontFamily: AppThemeData.bold)),
                        SizedBox(width: 6),
                        Icon(Icons.arrow_forward_rounded, color: Color(0xFFF00000), size: 18),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Sirlekh extends StatelessWidget {
  const _Sirlekh(this.t, this.sub, this.heading, this.halka);
  final String t;
  final String sub;
  final Color heading;
  final Color halka;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t, style: TextStyle(color: heading, fontSize: 20, fontFamily: AppThemeData.bold)),
        if (sub.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(sub, style: TextStyle(color: halka, fontSize: 13)),
        ],
      ]),
    );
  }
}

class _MaukaTile extends StatelessWidget {
  const _MaukaTile({required this.m});
  final Mauka m;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => Get.to(() => PlanCelebrationScreen(maukaId: m.id)),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [BoxShadow(color: m.rang.last.withValues(alpha: 0.28), blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: Stack(fit: StackFit.expand, children: [
          CelPhoto(maukaPhoto(m)),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.35, 1], colors: [Color(0x00000000), Color(0xD9000000)]),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 9,
            child: Text(
              m.naam,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.15, fontFamily: AppThemeData.bold, shadows: [Shadow(color: Color(0x99000000), blurRadius: 6)]),
            ),
          ),
        ]),
      ),
    );
  }
}

class _PackageCard extends StatelessWidget {
  const _PackageCard({required this.p, required this.card, required this.heading, required this.halka});
  final Package p;
  final Color card;
  final Color heading;
  final Color halka;

  @override
  Widget build(BuildContext context) {
    final sevaNaam = kSevayein.where((s) => p.chune.containsKey(s.id)).map((s) => s.naam.split(' ').first).toList();
    return Container(
      width: 220,
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 6))]),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          height: 118,
          width: double.infinity,
          child: Stack(fit: StackFit.expand, children: [
            CelPhoto(packagePhoto(p)),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0x11000000), p.rang.last.withValues(alpha: 0.95)]),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.naam, style: const TextStyle(color: Colors.white, fontSize: 21, fontFamily: AppThemeData.bold)),
                Text(p.tag, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xF2FFFFFF), fontSize: 12, fontFamily: AppThemeData.medium)),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(Icons.groups_rounded, size: 16, color: halka),
              const SizedBox(width: 6),
              Text('${p.mehmaan} guests', style: TextStyle(color: halka, fontSize: 13, fontFamily: AppThemeData.medium)),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: sevaNaam.map((e) => _EmojiGoli(e)).toList()),
            const SizedBox(height: 12),
            Text('Starting', style: TextStyle(color: halka, fontSize: 11)),
            Row(children: [
              Expanded(
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text(rupaye(packageDaam(p)), style: TextStyle(color: heading, fontSize: 20, fontFamily: AppThemeData.bold)),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: AppThemeData.primary300,
                shape: const StadiumBorder(),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: () => Get.to(() => PlanCelebrationScreen(package: p)),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text('Choose', style: TextStyle(color: Colors.white, fontSize: 13, fontFamily: AppThemeData.bold)),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _EmojiGoli extends StatelessWidget {
  const _EmojiGoli(this.e);
  final String e;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: const Color(0xFFFFF1EC), borderRadius: BorderRadius.circular(10)),
      child: Text(e, style: const TextStyle(fontSize: 11, color: Color(0xFFB0281A), fontFamily: AppThemeData.semiBold)),
    );
  }
}

class _SevaTile extends StatelessWidget {
  const _SevaTile({required this.s, required this.card, required this.heading, required this.halka});
  final Seva s;
  final Color card;
  final Color heading;
  final Color halka;

  @override
  Widget build(BuildContext context) {
    // Sabse sasta vikalp (0 wala "ghar par" chhod kar)
    final paise = s.vikalp.where((v) => v.daam > 0).toList()..sort((a, b) => a.daam.compareTo(b.daam));
    final sasta = paise.isEmpty ? null : paise.first;
    final daamText = sasta == null ? 'Included' : 'from ${rupaye(sasta.daam)}${sasta.perPlate ? '/plate' : ''}';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 10, offset: Offset(0, 4))]),
      child: Row(children: [
        CelPhoto(sevaPhoto(s), radius: 12, width: 46, height: 46),
        const SizedBox(width: 10),
        Expanded(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(s.naam, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: heading, fontSize: 13, height: 1.15, fontFamily: AppThemeData.bold)),
            const SizedBox(height: 2),
            FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(daamText, maxLines: 1, style: const TextStyle(color: Color(0xFF1BA672), fontSize: 11.5, fontFamily: AppThemeData.semiBold))),
          ]),
        ),
      ]),
    );
  }
}

class _KaiseHota extends StatelessWidget {
  const _KaiseHota({required this.card, required this.heading, required this.halka});
  final Color card;
  final Color heading;
  final Color halka;

  @override
  Widget build(BuildContext context) {
    const kadam = [
      ('🧩', 'Choose', 'Pick a package or build your own party'),
      ('📞', 'Get a call', 'Our celebration expert calls you to finalise'),
      ('💳', 'Pay 25% advance', 'Your date and hall get locked'),
      ('🥳', 'Enjoy!', 'We handle everything on the day'),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 12)]),
        child: Column(
          children: List.generate(kadam.length, (i) {
            final k = kadam[i];
            final aakhri = i == kadam.length - 1;
            return IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Column(children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(gradient: LinearGradient(colors: _heroRang), shape: BoxShape.circle),
                    child: Text(k.$1, style: const TextStyle(fontSize: 19)),
                  ),
                  if (!aakhri) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 4), color: const Color(0x33F00000))),
                ]),
                const SizedBox(width: 14),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(top: 2, bottom: aakhri ? 12 : 18),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${i + 1}. ${k.$2}', style: TextStyle(color: heading, fontSize: 15, fontFamily: AppThemeData.bold)),
                      const SizedBox(height: 2),
                      Text(k.$3, style: TextStyle(color: halka, fontSize: 13, height: 1.35)),
                    ]),
                  ),
                ),
              ]),
            );
          }),
        ),
      ),
    );
  }
}

class _Bharosa extends StatelessWidget {
  const _Bharosa({required this.dark});
  final bool dark;

  @override
  Widget build(BuildContext context) {
    const baatein = [
      ('🌿', 'Pure veg food from PawanVeg kitchens'),
      ('🤝', 'One contact for everything'),
      ('🛡️', 'Free cancellation up to 7 days'),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: dark ? const Color(0xFF0E2A1F) : const Color(0xFFEAF8F1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0x331BA672)),
        ),
        child: Row(
          children: baatein
              .map((b) => Expanded(
                    child: Column(children: [
                      Text(b.$1, style: const TextStyle(fontSize: 24)),
                      const SizedBox(height: 6),
                      Text(
                        b.$2,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: dark ? AppThemeData.grey100 : const Color(0xFF14593F), fontSize: 11.5, height: 1.3, fontFamily: AppThemeData.semiBold),
                      ),
                    ]),
                  ))
              .toList(),
        ),
      ),
    );
  }
}

class _BadaButton extends StatelessWidget {
  const _BadaButton({required this.text, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(30),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: const BoxDecoration(gradient: LinearGradient(colors: _heroRang)),
        child: InkWell(
          onTap: onTap,
          child: Container(
            height: 54,
            alignment: Alignment.center,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.celebration_rounded, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(text, style: const TextStyle(color: Colors.white, fontSize: 17, fontFamily: AppThemeData.bold)),
            ]),
          ),
        ),
      ),
    );
  }
}
