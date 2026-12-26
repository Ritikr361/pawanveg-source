import 'package:customer/app/celebration/booking_done_screen.dart';
import 'package:customer/app/celebration/celebration_data.dart';
import 'package:customer/app/celebration/plan_screen.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

// Meri party bookings — DEMO: BookingStore (phone mein). Asli version mein Firestore se.

class MyBookingsScreen extends StatefulWidget {
  const MyBookingsScreen({super.key});

  @override
  State<MyBookingsScreen> createState() => _MyBookingsScreenState();
}

class _MyBookingsScreenState extends State<MyBookingsScreen> {
  List<Booking> _list = [];

  @override
  void initState() {
    super.initState();
    _list = BookingStore.sab();
  }

  Future<void> _kholo(Widget page) async {
    await Get.to(() => page);
    if (mounted) setState(() => _list = BookingStore.sab()); // nayi booking aayi ho to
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
        backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
        elevation: 0,
        iconTheme: IconThemeData(color: heading),
        title: Text('My celebrations', style: TextStyle(color: heading, fontFamily: AppThemeData.bold)),
      ),
      body: _list.isEmpty
          ? _Khaali(heading: heading, halka: halka, onPlan: () => _kholo(const PlanCelebrationScreen()))
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              itemCount: _list.length,
              separatorBuilder: (_, __) => const SizedBox(height: 14),
              itemBuilder: (_, i) {
                final b = _list[i];
                final m = maukaDhundho(b.mauka);
                return GestureDetector(
                  onTap: () => _kholo(BookingDoneScreen(booking: b, nayi: false)),
                  child: Container(
                    decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 6))]),
                    clipBehavior: Clip.antiAlias,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Container(
                        width: 86,
                        child: CelPhoto(maukaPhoto(m)),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(
                              b.naam.trim().isEmpty ? m.naam : b.naam,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: heading, fontSize: 16, fontFamily: AppThemeData.bold),
                            ),
                            const SizedBox(height: 6),
                            Row(children: [
                              Icon(Icons.calendar_month_rounded, size: 15, color: halka),
                              const SizedBox(width: 4),
                              Flexible(child: Text(tareekhLikho(b.tareekh), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: halka, fontSize: 12.5))),
                              const SizedBox(width: 10),
                              Icon(Icons.groups_rounded, size: 15, color: halka),
                              const SizedBox(width: 4),
                              Text('${b.mehmaan}', style: TextStyle(color: halka, fontSize: 12.5)),
                            ]),
                            const SizedBox(height: 10),
                            Row(children: [
                              Expanded(
                                child: FittedBox(
                                  alignment: Alignment.centerLeft,
                                  fit: BoxFit.scaleDown,
                                  child: Text(rupaye(b.kul), style: TextStyle(color: heading, fontSize: 17, fontFamily: AppThemeData.bold)),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(12)),
                                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                                  Icon(Icons.phone_in_talk_rounded, size: 13, color: Color(0xFF7A4B00)),
                                  SizedBox(width: 4),
                                  Text('Expert will call', style: TextStyle(color: Color(0xFF7A4B00), fontSize: 11, fontFamily: AppThemeData.semiBold)),
                                ]),
                              ),
                            ]),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                );
              },
            ),
    );
  }
}

class _Khaali extends StatelessWidget {
  const _Khaali({required this.heading, required this.halka, required this.onPlan});
  final Color heading;
  final Color halka;
  final VoidCallback onPlan;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 130,
            height: 130,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: Color(0xFFFFF1EC), shape: BoxShape.circle),
            child: const Text('🎈', style: TextStyle(fontSize: 64)),
          ),
          const SizedBox(height: 20),
          Text('No celebrations yet', style: TextStyle(color: heading, fontSize: 20, fontFamily: AppThemeData.bold)),
          const SizedBox(height: 6),
          Text('Birthday, anniversary or a small get-together — let us plan it for you.',
              textAlign: TextAlign.center, style: TextStyle(color: halka, fontSize: 14, height: 1.4)),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onPlan,
            style: FilledButton.styleFrom(
              backgroundColor: AppThemeData.primary300,
              shape: const StadiumBorder(),
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 14),
            ),
            icon: const Icon(Icons.celebration_rounded, size: 18),
            label: const Text('Plan your first party', style: TextStyle(fontSize: 15, fontFamily: AppThemeData.bold)),
          ),
        ]),
      ),
    );
  }
}
