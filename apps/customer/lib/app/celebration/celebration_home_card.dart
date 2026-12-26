import 'package:customer/app/celebration/celebration_home_screen.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:flutter/material.dart';
import 'package:customer/app/celebration/celebration_data.dart';
import 'package:get/get.dart';

// Home par chhota par chamakdar card → PawanVeg Celebrations (16 Oct 2026)

class CelebrationHomeCard extends StatelessWidget {
  const CelebrationHomeCard({super.key});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      // 16 Oct 2026 (Sachin): Play par abhi "Coming soon" — Celebrations baad mein live.
      // Chalu karna ho to kCelebrationLive = true (celebration_data.dart).
      onTap: () => kCelebrationLive ? Get.to(() => const CelebrationHomeScreen()) : jaldAaRahaHai(context),
      child: Container(
        height: 110,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [Color(0xFFFF4E8A), Color(0xFFF00000), Color(0xFFFF8A00)], begin: Alignment.topLeft, end: Alignment.bottomRight),
          boxShadow: const [BoxShadow(color: Color(0x40F00000), blurRadius: 16, offset: Offset(0, 8))],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(children: [
          // peeche halke confetti
          const Positioned(right: 70, top: -6, child: Opacity(opacity: 0.35, child: Text('🎊', style: TextStyle(fontSize: 34)))),
          const Positioned(right: -8, bottom: -10, child: Opacity(opacity: 0.35, child: Text('🎈', style: TextStyle(fontSize: 54)))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Container(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.white, width: 2)),
                child: CelPhoto(celPhoto('balloon'), radius: 14, width: 58, height: 58),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // FittedBox — bade font wale phone par bhi poora naam (16 Oct: "Plan a Celebrati…" kat raha tha)
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Plan a Celebration', maxLines: 1, style: TextStyle(color: Colors.white, fontSize: 19, fontFamily: AppThemeData.bold))),
                  SizedBox(height: 4),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Birthday · Anniversary · Party', maxLines: 1, style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 13, fontFamily: AppThemeData.medium))),
                  SizedBox(height: 2),
                  FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text('Hall, decoration, food & sound', maxLines: 1, style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 12))),
                ]),
              ),
              Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_forward_rounded, color: Color(0xFFF00000), size: 20),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// "Coming soon" ka parda — card dabane par (jab tak Celebrations live nahi)
void jaldAaRahaHai(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(color: Colors.white, borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            height: 190,
            width: double.infinity,
            child: Stack(fit: StackFit.expand, children: [
              CelPhoto(celPhoto('hero')),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x22000000), Color(0xE6F00000)]),
                ),
              ),
              Positioned(
                top: 14,
                right: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
                  child: const Text('COMING SOON', style: TextStyle(color: Color(0xFFF00000), fontSize: 11, letterSpacing: 1.2, fontFamily: AppThemeData.bold)),
                ),
              ),
              const Positioned(
                left: 20,
                right: 20,
                bottom: 16,
                child: Text('PawanVeg Celebrations', style: TextStyle(color: Colors.white, fontSize: 26, fontFamily: AppThemeData.bold)),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
            child: Column(children: [
              const Text(
                'Birthday, anniversary, kitty party & more — hall, decoration, food and sound, all planned for you in one place.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, height: 1.45, color: Color(0xFF374151), fontFamily: AppThemeData.medium),
              ),
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (final id in const ['birthday', 'anniversary', 'puja', 'office']) ...[
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 5), child: CelPhoto(celPhoto(id), radius: 14, width: 62, height: 62)),
                ],
              ]),
              const SizedBox(height: 14),
              const Text("We're getting it ready. Launching very soon in Jhabua!",
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Color(0xFF6B7280))),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  style: FilledButton.styleFrom(backgroundColor: AppThemeData.primary300, shape: const StadiumBorder(), padding: const EdgeInsets.symmetric(vertical: 14)),
                  child: const Text('Okay, got it', style: TextStyle(fontSize: 16, fontFamily: AppThemeData.bold)),
                ),
              ),
            ]),
          ),
        ]),
      ),
    ),
  );
}
