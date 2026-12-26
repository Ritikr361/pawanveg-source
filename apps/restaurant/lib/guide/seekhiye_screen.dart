import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:restaurant/app/aaj_khatam_screen/aaj_khatam_screen.dart';
import 'package:restaurant/app/add_restaurant_screen/add_restaurant_screen.dart';
import 'package:restaurant/app/dukaan_order_screen/dukaan_order_screen.dart';
import 'package:restaurant/app/offer_screens/offer_screen.dart';
import 'package:restaurant/app/verification_screen/verification_screen.dart';
import 'package:restaurant/app/withdraw_method_setup_screens/withdraw_method_setup_screen.dart';
import 'package:restaurant/app/working_hours_screen/working_hours_screen.dart';
import 'package:restaurant/controller/dash_board_controller.dart';
import 'package:restaurant/guide/guide_core.dart';
import 'package:restaurant/guide/guides.dart';
import 'package:restaurant/themes/app_them_data.dart';

// ============================================================================
//  "सीखिए" — saare guide ek jagah (Profile -> सीखिए)
// ----------------------------------------------------------------------------
//  Guide dabao -> uski screen khulti hai -> guide wahin chalta hai.
//  Jin guide ki screen kisi aur cheez ke andar hai (dialog, order card), unke
//  liye bata dete hain ki kab apne aap chalega.
// ============================================================================

class SeekhiyeScreen extends StatelessWidget {
  const SeekhiyeScreen({super.key});

  /// Guide -> uski screen kholne ka tarika.
  static final Map<String, Future<void> Function()> _kholo = {
    'home': () async => _tab('Home'),
    'menu': () async => _tab('Products'),
    'wallet': () async => _tab('Wallet'),
    'profile': () async => _tab('Profile'),
    'new_order': () async => Get.to(() => const DukaanOrderScreen()),
    'aaj_khatam': () async => Get.to(() => const AajKhatamScreen()),
    'dukaan_info': () async => Get.to(() => const AddRestaurantScreen()),
    'working_hours': () async => Get.to(() => const WorkingHoursScreen()),
    'verification': () async => Get.to(() => const VerificationScreen()),
    'withdraw_method': () async => Get.to(() => const WithdrawMethodSetupScreen()),
    'offers': () async => Get.to(() => const OfferScreen()),
  };

  /// Kis guide ke liye kya karna padta hai, jab seedha khol nahi sakte.
  static const Map<String, String> _kab = {
    'prep_time': 'नया ऑर्डर आने पर एक्सेप्ट दबाइए — यह गाइड वहीं चलेगा।\nTap Accept on a new order — this guide plays there.',
    'item_hatao': 'ऑर्डर पर "कोई चीज़ नहीं है?" दबाइए — गाइड वहीं चलेगा।\nTap "Some item unavailable?" on an order.',
    'order_details': 'किसी भी ऑर्डर पर दबाइए — ऊपर ? से यह गाइड सुनिए।\nOpen any order and tap ?.',
    'new_order_items': 'खुद ऑर्डर बनाते समय दूसरे पन्ने पर चलेगा।\nPlays on the second step of New Order.',
    'add_product': 'मेन्यू में ऐड दबाइए — गाइड वहीं चलेगा।\nTap Add in your menu.',
  };

  static void _tab(String label) {
    try {
      final c = Get.find<DashBoardController>();
      final i = c.navigationItems.indexWhere((e) => e.label == label);
      if (i >= 0) c.selectedIndex.value = i;
    } catch (_) {}
    Get.back();
  }

  Future<void> _chalao(BuildContext context, Guide g) async {
    final kholo = _kholo[g.id];
    if (kholo == null) {
      final kab = _kab[g.id];
      if (kab != null) {
        await showDialog(
          context: context,
          builder: (d) => AlertDialog(
            title: Text('${g.titleHi} / ${g.titleEn}'),
            content: Text(kab, style: const TextStyle(fontSize: 16, height: 1.4)),
            actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('ठीक है / OK'))],
          ),
        );
        return;
      }
      await GuideRunner.start(context, g);
      return;
    }
    await GuideRunner.dekhaHuaMaano(g.id); // screen khulte hi dobara apne aap na chale
    await kholo();
    await Future.delayed(const Duration(milliseconds: 900));
    final ctx = Get.overlayContext ?? Get.context;
    if (ctx != null && ctx.mounted) await GuideRunner.start(ctx, g);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: AppThemeData.secondary300,
        foregroundColor: Colors.white,
        title: const Text('सीखिए / Learn the app', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: const Color(0xFFFFF1E8), borderRadius: BorderRadius.circular(12)),
            child: const Text('किसी भी गाइड पर दबाइए — हिंदी आवाज़ में हर कदम समझाया जाएगा।\nTap any guide to hear step-by-step help in Hindi.',
                style: TextStyle(fontSize: 15, height: 1.4, color: Color(0xFF7A3204), fontWeight: FontWeight.w600)),
          ),
          const SizedBox(height: 12),
          for (final g in Guides.sab)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE3E8F0))),
              child: ListTile(
                minVerticalPadding: 12,
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFE6EDF7),
                  child: Icon(g.icon, color: AppThemeData.secondary300),
                ),
                title: Text(g.titleHi, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                subtitle: Text('${g.titleEn} · ${g.steps.length} steps'),
                trailing: const Icon(Icons.play_circle_fill_rounded, color: Color(0xFFE8620C), size: 34),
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
