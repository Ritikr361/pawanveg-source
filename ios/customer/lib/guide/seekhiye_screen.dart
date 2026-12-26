import 'package:customer/app/cart_screen/cart_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/dash_board_controller.dart';
import 'package:customer/guide/guide_core.dart';
import 'package:customer/guide/guides.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

// ============================================================================
//  "सीखिए" — grahak ke saare guide ek jagah (Profile -> सीखिए)
// ============================================================================

class SeekhiyeScreen extends StatelessWidget {
  const SeekhiyeScreen({super.key});

  // Neeche ke tab: wallet chalu ho to Home, Favourites, Wallet, Orders, Profile;
  // warna Home, Favourites, Orders, Profile.
  static int _tabIndex(String label) {
    final wallet = Constant.walletSetting != false;
    final labels = wallet ? ['Home', 'Favourites', 'Wallet', 'Orders', 'Profile'] : ['Home', 'Favourites', 'Orders', 'Profile'];
    return labels.indexOf(label);
  }

  static Future<void> _tab(String label) async {
    final i = _tabIndex(label);
    try {
      if (i >= 0) Get.find<DashBoardController>().selectedIndex.value = i;
    } catch (_) {}
    Get.back();
  }

  static final Map<String, Future<void> Function()> _kholo = {
    'home': () => _tab('Home'),
    'orders': () => _tab('Orders'),
    'profile': () => _tab('Profile'),
    'wallet': () => _tab('Wallet'),
    'cart': () async => Get.to(() => const CartScreen()),
  };

  static const Map<String, String> _kab = {
    'dukaan': 'किसी भी दुकान पर दबाइए — यह गाइड वहीं चलेगा।\nOpen any shop — this guide plays there.',
    'order_details': 'किसी ऑर्डर पर दबाइए — ऊपर ? से यह गाइड सुनिए।\nOpen any order and tap ?.',
    'location': 'ऐप पहली बार खोलने पर जगह चुनते समय चलता है।\nPlays when you first pick your location.',
    'login': 'लॉगिन के पन्ने पर चलता है।\nPlays on the login page.',
    'phone': 'मोबाइल नंबर से लॉगिन करते समय चलता है।\nPlays on mobile login.',
    'otp': 'ओटीपी डालते समय चलता है।\nPlays on the OTP page.',
    'signup': 'नया खाता बनाते समय चलता है।\nPlays on sign up.',
    'help_support': 'प्रोफ़ाइल में मदद खोलिए — ऊपर ? दबाइए।\nOpen Help & Support and tap ?.',
  };

  Future<void> _chalao(BuildContext context, Guide g) async {
    final kholo = _kholo[g.id];
    if (kholo == null) {
      await showDialog(
        context: context,
        builder: (d) => AlertDialog(
          title: Text('${g.titleHi} / ${g.titleEn}'),
          content: Text(_kab[g.id] ?? '', style: const TextStyle(fontSize: 16, height: 1.4)),
          actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('ठीक है / OK'))],
        ),
      );
      return;
    }
    await GuideRunner.dekhaHuaMaano(g.id);
    await kholo();
    await Future.delayed(const Duration(milliseconds: 900));
    final ctx = Get.overlayContext ?? Get.context;
    if (ctx != null && ctx.mounted) await GuideRunner.start(ctx, g);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F7),
      appBar: AppBar(
        backgroundColor: AppThemeData.primary300,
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
            if (g.id != 'wallet' || Constant.walletSetting != false)
              Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: Color(0xFFE6E6E6))),
                child: ListTile(
                  minVerticalPadding: 12,
                  leading: CircleAvatar(backgroundColor: const Color(0xFFFFE5E5), child: Icon(g.icon, color: AppThemeData.primary300)),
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
