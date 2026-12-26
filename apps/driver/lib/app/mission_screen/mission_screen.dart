import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:driver/app/mission_screen/mission_art.dart';
import 'package:driver/app/mission_screen/mission_controller.dart';
import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/app/mission_screen/mission_hud.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

// ============================================================================
//  MISSIONS & REWARDS — rider ka task/inaam (16 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: "itne order karo to bonus, itne karo to gift (earphone, helmet,
//  phone) — taki riders ko kaam mein mazaa aaye ... UI/UX mein koi compromise
//  nahi, emoji nahi, animation smooth".
//
//  App sirf DIKHATA hai. Ginti aur inaam server (functions/products/
//  driverMission.js) banata hai. Bonus office (panel) ke Approve par hi
//  wallet mein jata hai. Number panel → Drivers → Missions & Rewards.
//  Tasveerein mission_art.dart, animation mission_fx.dart.
// ============================================================================

const _navy1 = Color(0xFF0E1830);
const _navy2 = Color(0xFF1C2E57);
const _gehra = Color(0xFF14213A);
const _halka = Color(0xFF5A6578);
const _bg = Color(0xFFF3F5FA);
const _hara = Color(0xFF10B271);

TextStyle _t(double size, String font, [Color color = _gehra]) => TextStyle(fontSize: size, fontFamily: font, color: color);

class MissionScreen extends StatelessWidget {
  const MissionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = missionC();
    final upar = MediaQuery.paddingOf(context).top;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: _bg,
          body: Obx(() {
            c.abhi.value;
            if (!c.chalu) return _band(context);
            // status bar ke peechhe hamesha navy patti — scroll par safed icon chhupte nahi
            return Column(children: [
              Container(height: upar, color: _navy1),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: true,
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(child: _Hero(c: c)),
                      SliverToBoxAdapter(
                        child: Transform.translate(
                          offset: const Offset(0, -22),
                          child: Container(
                            decoration: const BoxDecoration(color: _bg, borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
                            padding: const EdgeInsets.fromLTRB(16, 22, 16, 24),
                            child: _body(c),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }

  Widget _band(BuildContext context) => SafeArea(
        child: Column(children: [
          Align(alignment: Alignment.centerLeft, child: BackButton(onPressed: () => Get.back())),
          const Spacer(),
          const Art(MissionArt.lock, size: 90),
          const SizedBox(height: 16),
          Text('Missions are paused', style: _t(20, AppThemeData.extraBold)),
          const SizedBox(height: 6),
          Text('New missions are coming soon. Keep delivering!', style: _t(14, AppThemeData.medium, _halka)),
          const Spacer(flex: 2),
        ]),
      );

  Widget _body(MissionController c) {
    var i = 0;
    final rozList = c.roz..sort((a, b) => mInt(a['orders']).compareTo(mInt(b['orders'])));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const _Heading('Today\'s quests', 'Resets at midnight'),
      ...rozList.map((r) => Entrance(
            index: i++,
            child: _Quest(
              art: MissionArt.target,
              title: 'Deliver ${mInt(r['orders'])} orders',
              sub: 'Daily target',
              abhi: c.aaj,
              target: mInt(r['orders']),
              rupaye: mInt(r['rupaye']),
            ),
          )),
      ...c.rushList.map((r) {
        final h = istAbhi().hour, s = mInt(r['shuru']), e = mInt(r['khatam']);
        final live = h >= s && h < e, gaya = h >= e;
        return Entrance(
          index: i++,
          child: _Quest(
            art: MissionArt.bolt,
            title: '${r['naam'] ?? 'Rush hour'}: ${mInt(r['orders'])} orders',
            sub: '${ghantaText(s)} – ${ghantaText(e)}',
            abhi: c.rush('${r['id']}'),
            target: mInt(r['orders']),
            rupaye: mInt(r['rupaye']),
            live: live,
            liveText: live ? _baaki(c.rushBaaki(r)) : null,
            band: !live ? (gaya ? 'Ended for today' : 'Starts at ${ghantaText(s)}') : null,
          ),
        );
      }),
      const SizedBox(height: 14),
      _Heading('Weekly challenge', _hafteKeDin()),
      ...c.haftaList.map((r) => Entrance(
            index: i++,
            child: _Quest(
              art: MissionArt.trophy,
              title: 'Deliver ${mInt(r['orders'])} orders this week',
              sub: 'Monday to Sunday',
              abhi: c.hafta,
              target: mInt(r['orders']),
              rupaye: mInt(r['rupaye']),
              bada: true,
            ),
          )),
      const SizedBox(height: 14),
      const _Heading('Gift road', 'Total orders since missions started'),
      Entrance(index: i++, child: _GiftRoad(c: c)),
      const SizedBox(height: 18),
      const _Heading('Top riders this week', null),
      Entrance(index: i++, child: _Podium(c: c)),
      const SizedBox(height: 18),
      const _Heading('My rewards', 'Bonus is added to your wallet after the office approves'),
      if (c.inaam.isEmpty) _khaali('Complete a quest to win your first reward!') else ...c.inaam.take(30).map((d) => _RewardRow(d: d)),
      const SizedBox(height: 14),
      Text(
        'Only delivered orders count. Cancelled orders, your own orders and more than ${c.grahakHadd} orders a day from the same customer do not count.',
        textAlign: TextAlign.center,
        style: _t(12, AppThemeData.medium, const Color(0xFF8A94A6)),
      ),
      const SizedBox(height: 6),
      // asli photo Wikimedia Commons se — license ki shart (CREDITS.txt)
      Text(
        'Gift photos are for illustration. Photos: Wikimedia Commons — Shixart1985 (CC BY 2.0), WrS.tm.pl (public domain), Ashley Pomeroy & Acabashi (CC BY-SA 4.0).',
        textAlign: TextAlign.center,
        style: _t(10, AppThemeData.medium, const Color(0xFFA7AFC0)),
      ),
    ]);
  }

  static String _hafteKeDin() {
    final baaki = 7 - istAbhi().weekday;
    return baaki == 0 ? 'Last day of the week!' : '$baaki days left';
  }

  static String _baaki(Duration d) {
    final h = d.inHours, m = d.inMinutes % 60;
    return h > 0 ? '${h}h ${m}m left' : '${m}m left';
  }

  Widget _khaali(String s) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          const Bob(child: Art(MissionArt.giftBox, size: 42)),
          const SizedBox(width: 14),
          Expanded(child: Text(s, style: _t(14, AppThemeData.semiBold, _halka))),
        ]),
      );
}

// ---------------------------------------------------------------------------
//  Upar ka hissa — level ki badi dhaal, XP, teen ginti
// ---------------------------------------------------------------------------
class _Hero extends StatelessWidget {
  final MissionController c;

  const _Hero({required this.c});

  @override
  Widget build(BuildContext context) {
    final lv = c.level, agla = c.aglaLevel;
    final xp = agla == null ? 1.0 : (c.kul - lv.from) / (agla.from - lv.from);
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_navy1, _navy2, Color(0xFF2B2160)]),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 44),
          child: Column(children: [
            Row(children: [
              IconButton(onPressed: () => Get.back(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
              Text('Missions & Rewards', style: _t(18, AppThemeData.extraBold, Colors.white)),
            ]),
            const SizedBox(height: 4),
            SizedBox(
              height: 150,
              child: Stack(alignment: Alignment.center, children: [
                Opacity(opacity: 0.55, child: Rays(size: 210, color: lv.a)),
                Bob(dy: 6, child: Shine(child: Art(MissionArt.shield(lv.a, lv.b), size: 112))),
                Positioned(
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [lv.a, lv.b]),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: lv.b.withValues(alpha: 0.6), blurRadius: 12)],
                    ),
                    child: Text('LEVEL ${lv.n}', style: _t(12, AppThemeData.black, Colors.white).copyWith(letterSpacing: 1.6)),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 8),
            Text('${lv.naam} Rider', style: _t(24, AppThemeData.black, Colors.white)),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(children: [
                XpBar(value: xp, height: 12, colors: [lv.a, lv.b]),
                const SizedBox(height: 6),
                Text(
                  agla == null ? 'Highest level reached!' : '${agla.from - c.kul} orders to Level ${agla.n} · ${agla.naam}',
                  style: _t(12.5, AppThemeData.semiBold, Colors.white.withValues(alpha: 0.75)),
                ),
              ]),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(children: [
                _stat(c.aaj, 'Today'),
                const SizedBox(width: 10),
                _stat(c.hafta, 'This week'),
                const SizedBox(width: 10),
                _stat(c.kul, 'Total'),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _stat(int n, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.07),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Column(children: [
            CountUp(n, style: _t(24, AppThemeData.black, Colors.white)),
            Text(label, style: _t(12, AppThemeData.semiBold, Colors.white.withValues(alpha: 0.6))),
          ]),
        ),
      );
}

class _Heading extends StatelessWidget {
  final String t;
  final String? sub;

  const _Heading(this.t, this.sub);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10, left: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(t, style: _t(18, AppThemeData.extraBold)),
          const SizedBox(width: 8),
          if (sub != null) Expanded(child: Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(12, AppThemeData.medium, _halka))),
        ]),
      );
}

// ---------------------------------------------------------------------------
//  Quest card — roz / rush / hafta
// ---------------------------------------------------------------------------
class _Quest extends StatelessWidget {
  final String art, title, sub;
  final int abhi, target, rupaye;
  final bool live, bada;
  final String? liveText, band;

  const _Quest({
    required this.art,
    required this.title,
    required this.sub,
    required this.abhi,
    required this.target,
    required this.rupaye,
    this.live = false,
    this.bada = false,
    this.liveText,
    this.band,
  });

  @override
  Widget build(BuildContext context) {
    final hua = abhi >= target && target > 0;
    final fika = band != null && !hua;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: hua ? _hara : (live ? const Color(0xFFFF8A00) : const Color(0xFFE7EAF2)),
          width: hua || live ? 1.6 : 1,
        ),
        boxShadow: [BoxShadow(color: (hua ? _hara : const Color(0xFF1C2E57)).withValues(alpha: 0.07), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Row(children: [
        Container(
          width: 62,
          height: 62,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: hua ? const [Color(0xFFE6FBF2), Color(0xFFC9F4E2)] : const [Color(0xFFFFF4EA), Color(0xFFFFE2CC)],
            ),
          ),
          child: Center(
            child: live && !hua ? Pulse(scale: 1.1, glow: const Color(0xFFFFC400), child: Art(art, size: 40)) : Art(art, size: 40, fika: fika),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(title, style: _t(15, AppThemeData.extraBold, fika ? _halka : _gehra))),
              _RewardPill(rupaye: rupaye, fika: fika),
            ]),
            const SizedBox(height: 3),
            Row(children: [
              if (live && !hua) ...[const LiveDot(), const SizedBox(width: 4)],
              Text(
                live && !hua ? 'LIVE · ${liveText ?? ''}' : (band ?? sub),
                style: _t(12, AppThemeData.bold, live && !hua ? const Color(0xFFFF3B47) : _halka),
              ),
            ]),
            const SizedBox(height: 9),
            XpBar(
              value: target == 0 ? 0 : abhi / target,
              height: bada ? 12 : 10,
              colors:
                  hua ? const [Color(0xFF7CF5C4), _hara] : (fika ? const [Color(0xFFC5CBD8), Color(0xFFA7AFC0)] : const [Color(0xFFFFB347), Color(0xFFE8460C)]),
              track: const Color(0xFFEEF0F5),
            ),
            const SizedBox(height: 6),
            Row(children: [
              Text('${abhi > target ? target : abhi} / $target', style: _t(13, AppThemeData.extraBold)),
              const Spacer(),
              if (hua) const _Stamp() else Text('${target - abhi} more', style: _t(12.5, AppThemeData.semiBold, _halka)),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _RewardPill extends StatelessWidget {
  final int rupaye;
  final bool fika;

  const _RewardPill({required this.rupaye, required this.fika});

  @override
  Widget build(BuildContext context) {
    final pill = Container(
      padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
      decoration: BoxDecoration(
        gradient:
            fika ? const LinearGradient(colors: [Color(0xFFE7EAF2), Color(0xFFDDE1EA)]) : const LinearGradient(colors: [Color(0xFFFFF2B8), Color(0xFFFFD45C)]),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Art(MissionArt.coin, size: 20, fika: fika),
        const SizedBox(width: 4),
        Text('₹$rupaye', style: _t(13.5, AppThemeData.black, fika ? _halka : const Color(0xFF7A4A00))),
      ]),
    );
    return fika ? pill : Shine(child: pill);
  }
}

/// "COMPLETED" ki mohar — uchhal kar lagti hai
class _Stamp extends StatelessWidget {
  const _Stamp();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 650),
        curve: Curves.elasticOut,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: _hara, borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.check_rounded, color: Colors.white, size: 14),
            const SizedBox(width: 3),
            Text('COMPLETED', style: _t(11, AppThemeData.black, Colors.white).copyWith(letterSpacing: 0.8)),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
//  Gift road — game ke naqshe jaisa raasta, har padaav par ek gift
// ---------------------------------------------------------------------------
class _GiftRoad extends StatelessWidget {
  final MissionController c;

  const _GiftRoad({required this.c});

  @override
  Widget build(BuildContext context) {
    final gifts = c.gifts;
    if (gifts.isEmpty) return const SizedBox.shrink();
    final kul = c.kul;
    final agla = c.aglaGift;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: const Color(0xFF1C2E57).withValues(alpha: 0.07), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        children: List.generate(gifts.length, (i) {
          final g = gifts[i];
          final need = mInt(g['orders']);
          final pehle = i == 0 ? 0 : mInt(gifts[i - 1]['orders']);
          final khula = kul >= need, abhiWala = agla != null && agla['id'] == g['id'];
          final hissa = khula ? 1.0 : (kul <= pehle ? 0.0 : (kul - pehle) / (need - pehle));
          final aakhri = i == gifts.length - 1;
          return IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: 84,
                child: Column(children: [
                  _node(g, khula, abhiWala, hissa),
                  if (!aakhri)
                    Expanded(
                      child: Container(
                        width: 6,
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(3),
                          color: khula ? _hara : const Color(0xFFE7EAF2),
                        ),
                      ),
                    ),
                ]),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 14, bottom: aakhri ? 10 : 26),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${g['naam'] ?? 'Gift'}', style: _t(17, AppThemeData.extraBold, khula || abhiWala ? _gehra : _halka)),
                    const SizedBox(height: 2),
                    Text('$need orders', style: _t(12.5, AppThemeData.semiBold, _halka)),
                    const SizedBox(height: 6),
                    if (khula)
                      _chip('UNLOCKED', _hara)
                    else if (abhiWala) ...[
                      XpBar(value: hissa, height: 8, track: const Color(0xFFEEF0F5)),
                      const SizedBox(height: 4),
                      Text('$kul / $need · ${need - kul} to go', style: _t(12, AppThemeData.bold, const Color(0xFFE8620C))),
                    ] else
                      _chip('LOCKED', const Color(0xFF8A94A6)),
                  ]),
                ),
              ),
            ]),
          );
        }),
      ),
    );
  }

  Widget _node(Map<String, dynamic> g, bool khula, bool abhiWala, double hissa) {
    final art = GiftArt(g, size: giftPhoto("${g['id']}") != null || "${g['photo'] ?? ''}".isNotEmpty ? 60 : 46, fika: !khula && !abhiWala);
    Widget gola = Container(
      width: 74,
      height: 74,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: khula
              ? const [Color(0xFFE6FBF2), Color(0xFFBDF1DB)]
              : abhiWala
                  ? const [Color(0xFFFFF4EA), Color(0xFFFFDDC2)]
                  : const [Color(0xFFF3F5FA), Color(0xFFE7EAF2)],
        ),
      ),
      child: Center(
        child: abhiWala ? ProgressRing(value: hissa, size: 74, stroke: 5, track: const Color(0x22E8620C), center: Bob(child: art)) : art,
      ),
    );
    if (khula) gola = Shine(child: gola);
    if (abhiWala) gola = Pulse(scale: 1.04, child: gola);
    return Stack(clipBehavior: Clip.none, children: [
      gola,
      if (!khula && !abhiWala) const Positioned(right: -2, bottom: -2, child: Art(MissionArt.lock, size: 26)),
      if (khula)
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(color: _hara, shape: BoxShape.circle),
            child: const Icon(Icons.check_rounded, size: 16, color: Colors.white),
          ),
        ),
    ]);
  }

  Widget _chip(String s, Color c) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: c.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
        child: Text(s, style: _t(11, AppThemeData.black, c).copyWith(letterSpacing: 0.8)),
      );
}

// ---------------------------------------------------------------------------
//  Podium — hafte ke top 3
// ---------------------------------------------------------------------------
class _Podium extends StatelessWidget {
  final MissionController c;

  const _Podium({required this.c});

  @override
  Widget build(BuildContext context) {
    final top = c.top;
    if (top.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          const Bob(child: Art(MissionArt.trophy, size: 44)),
          const SizedBox(width: 14),
          Expanded(child: Text('No orders yet this week — be the first on the podium!', style: _t(14, AppThemeData.semiBold, _halka))),
        ]),
      );
    }
    final meraRank = top.indexWhere((d) => d['uid'] == c.forUid);
    // beech mein pehla, baayein dusra, daayein teesra
    const order = [1, 0, 2];
    const unchai = [112.0, 84.0, 66.0];
    const rang = [
      [Color(0xFFFFD45C), Color(0xFFE08A00)],
      [Color(0xFFD9DEE8), Color(0xFF8892A4)],
      [Color(0xFFF2B98A), Color(0xFF9C5221)],
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 16, 10, 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_navy1, _navy2]),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: order.map((p) {
            if (p >= top.length) return const Expanded(child: SizedBox());
            final d = top[p], main = d['uid'] == c.forUid;
            return Expanded(
              child: Column(children: [
                p == 0 ? Bob(child: Art(MissionArt.medal(1), size: 46)) : Art(MissionArt.medal(p + 1), size: 38),
                const SizedBox(height: 4),
                Text(main ? 'You' : _chhotaNaam('${d['naam'] ?? ''}'),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(13.5, AppThemeData.extraBold, main ? const Color(0xFFFFC21A) : Colors.white)),
                Text('${mInt(d['haftaCount'])} orders', style: _t(11.5, AppThemeData.semiBold, Colors.white.withValues(alpha: 0.65))),
                const SizedBox(height: 6),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: unchai[p]),
                  duration: Duration(milliseconds: 700 + 150 * p),
                  curve: Curves.easeOutBack,
                  builder: (_, h, __) => Container(
                    height: h < 0 ? 0 : h,
                    margin: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: rang[p]),
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                    ),
                    child: Align(
                      alignment: const Alignment(0, -0.6),
                      child: Text('${p + 1}', style: _t(26, AppThemeData.black, Colors.white.withValues(alpha: 0.9))),
                    ),
                  ),
                ),
              ]),
            );
          }).toList(),
        ),
        if (meraRank < 0 || meraRank > 2) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Text(meraRank < 0 ? 'You' : '#${meraRank + 1}  You', style: _t(14, AppThemeData.extraBold, const Color(0xFFFFC21A))),
              const Spacer(),
              Text(
                meraRank < 0 || top.length < 3 ? 'Deliver an order to join the race' : '${mInt(top[2]['haftaCount']) - c.hafta + 1} orders to reach top 3',
                style: _t(12.5, AppThemeData.semiBold, Colors.white.withValues(alpha: 0.75)),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  static String _chhotaNaam(String s) {
    final p = s.trim().split(RegExp(r'\s+'));
    return p.isEmpty ? '' : p.first;
  }
}

// ---------------------------------------------------------------------------
//  Mile hue inaam
// ---------------------------------------------------------------------------
class _RewardRow extends StatelessWidget {
  final Map<String, dynamic> d;

  const _RewardRow({required this.d});

  @override
  Widget build(BuildContext context) {
    final gift = d['type'] == 'gift';
    final (label, rang) = switch ('${d['status']}') {
      'paid' => ('Added to wallet', _hara),
      'given' => ('Received', _hara),
      'approved' => (gift ? 'Collect from office' : 'Approved', _hara),
      'rejected' => ('Not approved', AppThemeData.danger300),
      _ => ('Waiting for approval', const Color(0xFFB8730B)),
    };
    final t = (d['createdAt'] as Timestamp?)?.toDate();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      // status naam ke neeche — daayein rakhne se "₹20 bonus" toot jaata tha (bada font)
      child: Row(children: [
        gift
            ? GiftArt({'id': d['missionId'], 'photo': d['photo']}, size: 52)
            : Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: const Color(0xFFFFF6E0), borderRadius: BorderRadius.circular(16)),
                child: const Center(child: Art(MissionArt.coin, size: 34)),
              ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(gift ? '${d['giftNaam'] ?? 'Gift'}' : '₹${mInt(d['rupaye'])} bonus',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: _t(15.5, AppThemeData.extraBold)),
              ),
              if (t != null) Text('${t.day}/${t.month}', style: _t(11.5, AppThemeData.medium, const Color(0xFF8A94A6))),
            ]),
            Text('${d['title'] ?? ''}', style: _t(12.5, AppThemeData.medium, _halka)),
            if (d['status'] == 'rejected' && '${d['reason'] ?? ''}'.isNotEmpty)
              Text('Reason: ${d['reason']}', style: _t(12, AppThemeData.semiBold, AppThemeData.danger300)),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(color: rang.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(9)),
              child: Text(label, style: _t(11.5, AppThemeData.extraBold, rang)),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
//  Jashn — naya inaam mila (confetti + ghoomti kirnein + uchhalti tasveer)
// ---------------------------------------------------------------------------
class MissionKhushi extends StatelessWidget {
  final List<Map<String, dynamic>> inaam;

  const MissionKhushi({super.key, required this.inaam});

  @override
  Widget build(BuildContext context) {
    final d = inaam.firstWhereOrNull((x) => x['type'] == 'gift') ?? inaam.first;
    final gift = d['type'] == 'gift';
    final rupaye = inaam.where((x) => x['type'] != 'gift').fold<int>(0, (s, x) => s + mInt(x['rupaye']));
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Material(
        color: Colors.transparent,
        child: Stack(children: [
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 310,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_navy1, _navy2]),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 30)],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    height: 190,
                    child: Stack(alignment: Alignment.center, children: [
                      const Rays(size: 230),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.elasticOut,
                        builder: (_, v, child) => Transform.scale(scale: v, child: Transform.rotate(angle: (1 - v) * 0.6, child: child)),
                        child: Bob(
                          dy: 6,
                          child: gift ? GiftArt({'id': d['missionId'], 'photo': d['photo']}, size: 110) : const Art(MissionArt.coin, size: 104),
                        ),
                      ),
                    ]),
                  ),
                  Text(gift ? 'Gift unlocked!' : 'Quest complete!', textAlign: TextAlign.center, style: _t(26, AppThemeData.black, Colors.white)),
                  const SizedBox(height: 6),
                  if (gift)
                    Text('${d['giftNaam'] ?? 'Gift'}', style: _t(20, AppThemeData.extraBold, const Color(0xFFFFC21A)))
                  else
                    CountUp(rupaye, prefix: '+₹', style: _t(34, AppThemeData.black, const Color(0xFFFFC21A))),
                  const SizedBox(height: 6),
                  ...inaam.take(3).map((x) =>
                      Text('${x['title'] ?? ''}', textAlign: TextAlign.center, style: _t(13, AppThemeData.semiBold, Colors.white.withValues(alpha: 0.75)))),
                  const SizedBox(height: 4),
                  Text(gift ? 'Collect it from the office after approval.' : 'Goes to your wallet after the office approves.',
                      textAlign: TextAlign.center, style: _t(12, AppThemeData.medium, Colors.white.withValues(alpha: 0.55))),
                  const SizedBox(height: 18),
                  Press(
                    onTap: () => Get.back(),
                    child: Shine(
                      child: Container(
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFFFFB347), Color(0xFFE8460C)]),
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: const [BoxShadow(color: Color(0x66E8460C), blurRadius: 16, offset: Offset(0, 6))],
                        ),
                        child: Text('Awesome!', style: _t(17, AppThemeData.black, Colors.white)),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          const Positioned.fill(child: Confetti()),
        ]),
      ),
    );
  }
}
