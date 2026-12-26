import 'package:customer/app/celebration/celebration_data.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

// ============================================================================
//  Booking ho gayi — 🎉, booking id, haal ki timeline, poora hisaab (DEMO)
//  `nayi` = abhi bani hai (upar jashn wala parda); false = "My celebrations" se khuli
// ============================================================================

/// WhatsApp par PawanVeg ka expert — booking/sawaal ke saath
Future<void> expertSeBaat({String sandesh = 'Hi PawanVeg, I want to plan a celebration.'}) async {
  final uri = Uri.parse('https://wa.me/918959384509?text=${Uri.encodeComponent(sandesh)}');
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

class BookingDoneScreen extends StatelessWidget {
  const BookingDoneScreen({super.key, required this.booking, this.nayi = true});
  final Booking booking;
  final bool nayi;

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final card = dark ? AppThemeData.grey900 : Colors.white;
    final mauka = maukaDhundho(booking.mauka);
    final naam = booking.naam.trim().isEmpty ? mauka.naam : booking.naam.trim();

    Widget dabba(Widget child) => Container(
          margin: const EdgeInsets.only(bottom: 16),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
          ),
          child: child,
        );

    return Scaffold(
      backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _upar(context, mauka, naam)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              dabba(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Booking status', style: TextStyle(color: heading, fontSize: 18, fontFamily: AppThemeData.bold)),
                const SizedBox(height: 14),
                ..._timeline(heading, halka),
              ])),
              dabba(BookingHisaab(booking: booking)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(14)),
                child: const Row(children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: Color(0xFF7A4B00)),
                  SizedBox(width: 8),
                  Expanded(child: Text('Demo — payment coming soon. Our expert will call you to confirm.', style: TextStyle(color: Color(0xFF7A4B00), fontSize: 12.5))),
                ]),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => expertSeBaat(sandesh: 'Hi PawanVeg, about my booking ${booking.id} ($naam, ${tareekhLikho(booking.tareekh)}).'),
                  icon: const Icon(Icons.chat_rounded, size: 20),
                  label: const Text('Talk to expert', style: TextStyle(fontSize: 16, fontFamily: AppThemeData.bold)),
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1BA672),
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: const StadiumBorder(),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    shape: const StadiumBorder(),
                    side: BorderSide(color: AppThemeData.primary300),
                  ),
                  child: Text('Done', style: TextStyle(fontSize: 16, fontFamily: AppThemeData.bold, color: AppThemeData.primary300)),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _upar(BuildContext context, Mauka mauka, String naam) {
    final upar = MediaQuery.of(context).viewPadding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(20, upar + 8, 20, 26),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: mauka.rang, begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        IconButton(
          padding: EdgeInsets.zero,
          alignment: Alignment.centerLeft,
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        ),
        if (nayi) ...[
          const Center(child: Text('🎉', style: TextStyle(fontSize: 64))),
          const SizedBox(height: 6),
          const Center(
            child: Text('Booking request received!', textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 24, fontFamily: AppThemeData.bold)),
          ),
          const SizedBox(height: 4),
          const Center(
            child: Text('Sit back — we will take care of everything', textAlign: TextAlign.center, style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 14)),
          ),
          const SizedBox(height: 16),
        ] else
          const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0x33FFFFFF),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0x55FFFFFF)),
          ),
          child: Row(children: [
            CelPhoto(maukaPhoto(mauka), radius: 14, width: 58, height: 58),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontFamily: AppThemeData.bold)),
                const SizedBox(height: 2),
                Text('${tareekhLikho(booking.tareekh)} · ${booking.mehmaan} guests',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 13)),
              ]),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
              child: Text(booking.id, style: TextStyle(color: mauka.rang.last, fontSize: 11.5, fontFamily: AppThemeData.bold)),
            ),
          ]),
        ),
      ]),
    );
  }

  List<Widget> _timeline(Color heading, Color halka) {
    // DEMO: sirf pehla kadam pura — baaki asli version mein server se
    final kadam = <(String, String, IconData)>[
      ('Request received', 'We have your plan', Icons.receipt_long_rounded),
      ('Expert call within 30 min', 'We confirm details & venue', Icons.call_rounded),
      ('Advance paid', '${rupaye(booking.advance)} to lock your date', Icons.account_balance_wallet_rounded),
      ('Vendors confirmed', 'Hall, decoration, food & more', Icons.verified_rounded),
      ('Decoration team arrives', 'On party day, before guests', Icons.local_shipping_rounded),
      ('Party time!', 'Enjoy — we handle the rest', Icons.celebration_rounded),
    ];
    return List.generate(kadam.length, (i) {
      final hua = i == 0;
      final aakhri = i == kadam.length - 1;
      return IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 34,
            child: Column(children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hua ? const Color(0xFF1BA672) : const Color(0xFFF1F1F1),
                ),
                child: hua ? const Icon(Icons.check_rounded, color: Colors.white, size: 18) : Icon(kadam[i].$3, size: 16, color: const Color(0xFF6B7280)),
              ),
              if (!aakhri)
                Expanded(
                  child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 2), color: hua ? const Color(0xFF1BA672) : const Color(0xFFE5E7EB)),
                ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: aakhri ? 0 : 16, top: 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kadam[i].$1, style: TextStyle(color: hua ? heading : heading.withValues(alpha: 0.75), fontSize: 15, fontFamily: hua ? AppThemeData.bold : AppThemeData.semiBold)),
                const SizedBox(height: 2),
                Text(kadam[i].$2, style: TextStyle(color: halka, fontSize: 12.5)),
              ]),
            ),
          ),
          if (hua)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Done', style: TextStyle(color: Color(0xFF1BA672), fontSize: 12, fontFamily: AppThemeData.bold)),
            ),
        ]),
      );
    });
  }
}

/// Booking ka poora hisaab — review aur done dono jagah ek jaisa
class BookingHisaab extends StatelessWidget {
  const BookingHisaab({super.key, required this.booking});
  final Booking booking;

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final line = dark ? AppThemeData.grey800 : AppThemeData.grey200;

    final rows = <Widget>[];
    for (final s in kSevayein) {
      final v = vikalpDhundho(s.id, booking.chune[s.id]);
      if (v == null) continue;
      rows.add(Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CelPhoto(celPhoto(v.id), radius: 10, width: 44, height: 44),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: heading, fontSize: 14.5, fontFamily: AppThemeData.semiBold)),
              Text(
                v.perPlate ? '${s.naam} · ${rupaye(v.daam)} × ${booking.mehmaan}' : s.naam,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: halka, fontSize: 12),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Text(v.daam == 0 ? 'Free' : rupaye(v.kul(booking.mehmaan)),
              style: TextStyle(color: v.daam == 0 ? const Color(0xFF1BA672) : heading, fontSize: 14.5, fontFamily: AppThemeData.bold)),
        ]),
      ));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Your plan', style: TextStyle(color: heading, fontSize: 18, fontFamily: AppThemeData.bold)),
      const SizedBox(height: 6),
      ...rows,
      Divider(height: 24, color: line),
      Row(children: [
        Expanded(child: Text('Total', style: TextStyle(color: heading, fontSize: 16, fontFamily: AppThemeData.bold))),
        Text(rupaye(booking.kul), style: TextStyle(color: heading, fontSize: 18, fontFamily: AppThemeData.bold)),
      ]),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [Color(0xFFFFF1F1), Color(0xFFFFE4E4)]),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x33F00000)),
        ),
        child: Row(children: [
          const Text('🔒', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Pay ${(kAdvance * 100).round()}% advance to lock the date',
                  style: TextStyle(color: AppThemeData.primary300, fontSize: 13.5, fontFamily: AppThemeData.bold)),
              const SizedBox(height: 2),
              const Text('Pay rest after the party', style: TextStyle(color: Color(0xFF6B7280), fontSize: 12)),
            ]),
          ),
          FittedBox(child: Text(rupaye(booking.advance), style: TextStyle(color: AppThemeData.primary300, fontSize: 20, fontFamily: AppThemeData.bold))),
        ]),
      ),
      const SizedBox(height: 10),
      Row(children: [
        const Icon(Icons.verified_rounded, size: 16, color: Color(0xFF1BA672)),
        const SizedBox(width: 6),
        Expanded(child: Text('Free cancellation up to 7 days before', style: TextStyle(color: halka, fontSize: 12.5))),
      ]),
    ]);
  }
}
