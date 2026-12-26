import 'package:driver/app/mission_screen/mission_art.dart';
import 'package:driver/app/mission_screen/mission_controller.dart';
import 'package:driver/app/mission_screen/mission_fx.dart';
import 'package:driver/app/mission_screen/mission_screen.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

// ============================================================================
//  HOME KE MAP PAR MISSION — game jaisi patti + zone ka chip (16 Oct 2026)
//  Sachin: "home screen per dikhna chahiye ... live map, zone, gamification".
// ============================================================================

/// Ek hi MissionController — login badle (dusra driver) to naya
MissionController missionC() {
  if (Get.isRegistered<MissionController>()) {
    final c = Get.find<MissionController>();
    if (c.forUid == FireStoreUtils.getCurrentUid()) return c;
    Get.delete<MissionController>(force: true);
  }
  return Get.put(MissionController(), permanent: true);
}

const _navy1 = Color(0xFF0E1830);
const _navy2 = Color(0xFF1C2E57);

String _baaki(Duration d) {
  if (d.isNegative) return 'ending';
  final h = d.inHours, m = d.inMinutes % 60;
  return h > 0 ? '${h}h ${m}m left' : '${m}m left';
}

/// Mission ki patti. [chhota] = order chal raha hai, sirf ek chhoti goli.
/// [patla] = home ke neeche ek line (Sachin: badi patti se map neeche chala jaata tha).
class MissionHud extends StatelessWidget {
  final bool chhota;
  final bool patla;

  const MissionHud({super.key, this.chhota = false, this.patla = false});

  void _khol() => Get.to(() => const MissionScreen(), transition: Transition.downToUp, duration: const Duration(milliseconds: 380));

  @override
  Widget build(BuildContext context) {
    final c = missionC();
    return Obx(() {
      c.abhi.value; // har 30 sec — countdown
      if (!c.chalu) return const SizedBox.shrink();
      final t = c.aajKaTarget;
      final target = mInt(t?['orders']);
      final aaj = c.aaj;
      if (chhota) return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.15, child: _goli(c, aaj, target));

      final lv = c.level, agla = c.aglaGift;
      final rush = c.rushAbhi;
      final khule = c.gifts.where((g) => c.kul >= mInt(g['orders']));
      final giftPehle = khule.isEmpty ? null : khule.last;
      final se = mInt(giftPehle?['orders']), tak = mInt(agla?['orders']);
      final xp = agla == null ? 1.0 : (c.kul - se) / (tak - se);
      if (patla) return MediaQuery.withClampedTextScaling(maxScaleFactor: 1.1, child: _line(c, lv, xp, aaj, target, rush));

      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Entrance(
          child: Press(
            onTap: _khol,
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_navy1, _navy2]),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 18, offset: Offset(0, 8))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  // level ki dhaal
                  SizedBox(
                    width: 52,
                    child: Column(children: [
                      Bob(child: Shine(child: Art(MissionArt.shield(lv.a, lv.b), size: 44))),
                      const SizedBox(height: 2),
                      Text('LV ${lv.n}', style: TextStyle(color: lv.a, fontSize: 11, fontFamily: AppThemeData.black, letterSpacing: 1)),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text('${lv.naam} Rider', style: const TextStyle(color: Colors.white, fontSize: 16, fontFamily: AppThemeData.extraBold)),
                        const Spacer(),
                        if (c.pendingInaam > 0)
                          Pulse(
                            glow: const Color(0xFFFFC21A),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: const Color(0xFFFFC21A), borderRadius: BorderRadius.circular(20)),
                              child: Text('${c.pendingInaam} reward${c.pendingInaam > 1 ? 's' : ''}',
                                  style: const TextStyle(color: _navy1, fontSize: 11, fontFamily: AppThemeData.extraBold)),
                            ),
                          ),
                      ]),
                      const SizedBox(height: 7),
                      XpBar(value: xp, height: 9),
                      const SizedBox(height: 5),
                      Row(children: [
                        if (agla != null) ...[
                          GiftArt(agla, size: 16),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text('${tak - c.kul} orders to ${agla['naam'] ?? 'gift'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12, fontFamily: AppThemeData.semiBold)),
                          ),
                        ] else
                          Text('All gifts unlocked!',
                              style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12, fontFamily: AppThemeData.semiBold)),
                      ]),
                    ]),
                  ),
                  const SizedBox(width: 10),
                  // aaj ka ring
                  ProgressRing(
                    value: target == 0 ? 0 : aaj / target,
                    size: 62,
                    stroke: 6.5,
                    colors: aaj >= target && target > 0 ? const [Color(0xFF7CF5C4), Color(0xFF10B271)] : const [Color(0xFFFFB347), Color(0xFFE8460C)],
                    center: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('$aaj/$target', style: const TextStyle(color: Colors.white, fontSize: 15, fontFamily: AppThemeData.black)),
                      Text(t == null ? 'today' : '₹${mInt(t['rupaye'])}',
                          style: const TextStyle(color: Color(0xFFFFC21A), fontSize: 10.5, fontFamily: AppThemeData.extraBold)),
                    ]),
                  ),
                ]),
                if (rush != null) ...[
                  const SizedBox(height: 10),
                  _rushPatti(c, rush),
                ],
              ]),
            ),
          ),
        ),
      );
    });
  }

  /// Ek line: dhaal · level + XP (ya rush LIVE) · aaj ka ring. Tap = Missions.
  Widget _line(MissionController c, Level lv, double xp, int aaj, int target, Map<String, dynamic>? rush) {
    final rushHua = rush != null && c.rush('${rush['id']}') >= mInt(rush['orders']);
    return Press(
      onTap: _khol,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [_navy1, _navy2]),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 12, offset: Offset(0, 4))],
        ),
        child: Row(children: [
          Shine(child: Art(MissionArt.shield(lv.a, lv.b), size: 34)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Row(children: [
                Flexible(
                  child: Text('LV ${lv.n} · ${lv.naam} Rider',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontFamily: AppThemeData.extraBold)),
                ),
                if (c.pendingInaam > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(color: const Color(0xFFFFC21A), borderRadius: BorderRadius.circular(10)),
                    child: Text('${c.pendingInaam}', style: const TextStyle(color: _navy1, fontSize: 11, fontFamily: AppThemeData.black)),
                  ),
                ],
              ]),
              const SizedBox(height: 5),
              if (rush != null && !rushHua)
                Row(children: [
                  const LiveDot(),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text('${rush['naam'] ?? 'Rush'} ${c.rush('${rush['id']}')}/${mInt(rush['orders'])} · ₹${mInt(rush['rupaye'])}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Color(0xFFFFC21A), fontSize: 12, fontFamily: AppThemeData.bold)),
                  ),
                ])
              else
                XpBar(value: xp, height: 6),
            ]),
          ),
          const SizedBox(width: 10),
          ProgressRing(
            value: target == 0 ? 0 : aaj / target,
            size: 44,
            stroke: 4.5,
            colors: aaj >= target && target > 0 ? const [Color(0xFF7CF5C4), Color(0xFF10B271)] : const [Color(0xFFFFB347), Color(0xFFE8460C)],
            center: Text('$aaj/$target', style: const TextStyle(color: Colors.white, fontSize: 12, fontFamily: AppThemeData.black)),
          ),
          const Icon(Icons.chevron_right_rounded, color: Colors.white54, size: 20),
        ]),
      ),
    );
  }

  Widget _rushPatti(MissionController c, Map<String, dynamic> r) {
    final n = c.rush('${r['id']}'), t = mInt(r['orders']);
    final hua = n >= t;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: hua ? const [Color(0x3310B271), Color(0x1110B271)] : const [Color(0x40FF8A00), Color(0x14FF3B47)]),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: (hua ? const Color(0xFF10B271) : const Color(0xFFFF8A00)).withValues(alpha: 0.6)),
      ),
      child: Row(children: [
        if (!hua) const LiveDot(),
        const SizedBox(width: 4),
        Pulse(scale: 1.12, glow: const Color(0xFFFFC400), child: const Art(MissionArt.bolt, size: 20)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            hua ? '${r['naam'] ?? 'Rush hour'} done!' : '${r['naam'] ?? 'Rush hour'} LIVE · $n/$t',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 13, fontFamily: AppThemeData.extraBold),
          ),
        ),
        Text(hua ? '+₹${mInt(r['rupaye'])}' : '₹${mInt(r['rupaye'])} · ${_baaki(c.rushBaaki(r))}',
            style: const TextStyle(color: Color(0xFFFFC21A), fontSize: 12, fontFamily: AppThemeData.bold)),
      ]),
    );
  }

  Widget _goli(MissionController c, int aaj, int target) => Align(
        alignment: Alignment.topLeft,
        child: Press(
          onTap: _khol,
          child: Container(
            margin: const EdgeInsets.all(10),
            padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [_navy1, _navy2]),
              borderRadius: BorderRadius.circular(30),
              boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 10, offset: Offset(0, 4))],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ProgressRing(value: target == 0 ? 0 : aaj / target, size: 30, stroke: 3.5),
              const SizedBox(width: 8),
              Text('$aaj/$target today', style: const TextStyle(color: Colors.white, fontSize: 13, fontFamily: AppThemeData.extraBold)),
            ]),
          ),
        ),
      );
}

/// Map ke neeche baayein — zone ka naam. Tap = poora zone dikhao.
class ZoneChip extends StatelessWidget {
  final String? zoneId;
  final void Function(MissionController c, Map<String, dynamic>? zone) onTap;

  const ZoneChip({super.key, required this.zoneId, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = missionC();
    return Obx(() {
      final z = c.zoneFor(zoneId);
      if (z == null) return const SizedBox.shrink();
      return MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.15,
          child: Entrance(
            index: 2,
            child: Press(
              onTap: () => onTap(c, z),
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 7, 14, 7),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 12, offset: Offset(0, 4))],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFFFF1E6)),
                    child: const Center(child: Icon(Icons.map_rounded, size: 18, color: Color(0xFFE8620C))),
                  ),
                  const SizedBox(width: 8),
                  Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('${z['name'] ?? 'Zone'}', style: const TextStyle(color: Color(0xFF14213A), fontSize: 13.5, fontFamily: AppThemeData.extraBold)),
                    const Row(mainAxisSize: MainAxisSize.min, children: [
                      LiveDot(color: Color(0xFF10B271)),
                      SizedBox(width: 3),
                      Text('Your live location', style: TextStyle(color: Color(0xFF5A6578), fontSize: 11.5, fontFamily: AppThemeData.semiBold)),
                    ]),
                  ]),
                ]),
              ),
            ),
          ));
    });
  }
}
