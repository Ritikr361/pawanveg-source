import 'package:driver/controllers/dash_board_controller.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

// ============================================================================
//  "सीखिए" — driver ke saare guide ek jagah (Menu -> सीखिए)
// ----------------------------------------------------------------------------
//  Dashboard ke andar wale guide (home, ऑर्डर, कमाई, बैंक, कागज़, मदद) ke liye
//  wahi hissa khol kar guide chalate hain. Baaki (pickup, deliver, QR) order ke
//  beech khulte hain — unke liye bata dete hain ki kab apne aap chalega.
// ============================================================================

class SeekhiyeScreen extends StatelessWidget {
  const SeekhiyeScreen({super.key});

  static const Map<String, String> _kab = {
    'd_drawer': 'ऊपर बाएँ कोने में मेन्यू बटन दबाइए — गाइड वहीं चलेगा।\nTap the menu button (top-left) — the guide plays there.',
    'd_pickup': 'ऑर्डर लेकर दुकान पहुँचने पर पिकअप वाले पन्ने पर अपने आप चलेगा।\nPlays on the pickup page during an order.',
    'd_deliver': 'खाना देने वाले पन्ने पर अपने आप चलेगा।\nPlays on the delivery page.',
    'd_door_qr': 'खाना देते समय क्यूआर वाला बटन दबाने पर चलेगा।\nPlays when you open the QR payment.',
    'd_login': 'लॉगिन वाले पन्ने पर चलता है।\nPlays on the login page.',
    'd_phone': 'मोबाइल से लॉगिन वाले पन्ने पर चलता है।\nPlays on the mobile login page.',
    'd_signup': 'साइन अप वाले पन्ने पर चलता है।\nPlays on the sign-up page.',
  };

  /// Dashboard ka kaunsa hissa (drawerIndex). Kagaz baaki ho to documents = 4, help = 7.
  int? _hissa(String id, bool kagazBaaki) {
    switch (id) {
      case 'd_home':
        return 0;
      case 'd_orders':
        return 1;
      case 'd_wallet':
        return 2;
      case 'd_withdraw':
        return 3;
      case 'd_documents':
        return kagazBaaki ? 4 : null;
      case 'd_help':
        return kagazBaaki ? 7 : 6;
    }
    return null;
  }

  Future<void> _chalao(BuildContext context, Guide g) async {
    DashBoardController? c;
    try {
      c = Get.find<DashBoardController>();
    } catch (_) {}
    final kagazBaaki = c?.userModel.value.isAutoVerify == false;
    final hissa = c == null ? null : _hissa(g.id, kagazBaaki);
    if (hissa == null) {
      await showDialog(
        context: context,
        builder: (d) => AlertDialog(
          title: Text('${g.titleHi} / ${g.titleEn}'),
          content: Text(_kab[g.id] ?? 'यह गाइड उस पन्ने पर अपने आप चलेगा।\nThis guide plays on its page.',
              style: const TextStyle(fontSize: 16, height: 1.4)),
          actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('ठीक है / OK'))],
        ),
      );
      return;
    }
    await GuideRunner.dekhaHuaMaano(g.id);
    c!.drawerIndex.value = hissa;
    Get.back(); // seekhiye band, dashboard dikhe
    await Future.delayed(const Duration(milliseconds: 900));
    final ctx = Get.overlayContext ?? Get.context;
    if (ctx != null && ctx.mounted) await GuideRunner.start(ctx, g);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFFE8620C),
        foregroundColor: Colors.white,
        title: const Text('सीखिए / Learn the app', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFE6EDF7), borderRadius: BorderRadius.circular(12)),
            child: const Text('किसी भी गाइड पर दबाइए — हिंदी आवाज़ में हर कदम समझाया जाएगा।\nTap any guide to hear step-by-step help in Hindi.',
                style: TextStyle(fontSize: 15, height: 1.4, color: Color(0xFF123A6B), fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 12),
          for (final g in Guides.sab)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE3E8F0))),
              child: ListTile(
                minVerticalPadding: 12,
                leading: CircleAvatar(backgroundColor: const Color(0xFFFFF1E8), child: Icon(g.icon, color: const Color(0xFFE8620C))),
                title: Text(g.titleHi, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                subtitle: Text('${g.titleEn} · ${g.steps.length} steps'),
                trailing: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFF123A6B), size: 34),
                onTap: () => _chalao(context, g),
              ),
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              await GuideRunner.sabRiset(Guides.sab.map((g) => g.id));
              Get.snackbar('ठीक है', 'हर पन्ने पर गाइड फिर से अपने आप चलेगा / Guides will play again on every page',
                  snackPosition: SnackPosition.BOTTOM);
            },
            icon: const Icon(Icons.replay_rounded),
            label: const Text('सब गाइड फिर से अपने आप चलाइए / Replay all automatically'),
          ),
        ],
      ),
    );
  }
}
