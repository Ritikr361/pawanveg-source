import 'dart:math' as math;

import 'package:customer/app/celebration/booking_done_screen.dart';
import 'package:customer/app/celebration/celebration_data.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

// ============================================================================
//  PARTY PLAN KARO — 3 kadam: Details → Choose → Review (16 Oct 2026, DEMO)
//  Neeche patti par hamesha kul daam (live) + aage ka button.
//  Booking abhi sirf phone mein (BookingStore) — asli version mein server.
// ============================================================================

class PlanCelebrationScreen extends StatefulWidget {
  const PlanCelebrationScreen({super.key, this.maukaId, this.package});
  final String? maukaId;
  final Package? package;

  @override
  State<PlanCelebrationScreen> createState() => _PlanCelebrationScreenState();
}

class _PlanCelebrationScreenState extends State<PlanCelebrationScreen> {
  int _kadam = 0; // 0 details, 1 choose, 2 review
  late String _mauka = widget.maukaId ?? kMauke.first.id;
  final _naam = TextEditingController();
  DateTime? _tareekh;
  int _mehmaan = 50;
  bool _ghar = false; // true = apne ghar par
  final Map<String, String> _chune = {};
  String? _package;

  static const _mehmaanChips = [25, 50, 100, 150, 200];

  @override
  void initState() {
    super.initState();
    final p = widget.package;
    if (p != null) _packageLagao(p, setStateNahi: true);
  }

  @override
  void dispose() {
    _naam.dispose();
    super.dispose();
  }

  void _packageLagao(Package p, {bool setStateNahi = false}) {
    void karo() {
      _package = p.id;
      _chune
        ..clear()
        ..addAll(p.chune);
      _mehmaan = p.mehmaan;
      _ghar = p.chune['hall'] == 'home';
    }

    if (setStateNahi) {
      karo();
    } else {
      setState(karo);
    }
  }

  void _gharYaHall(bool ghar) {
    setState(() {
      _ghar = ghar;
      _package = null;
      if (ghar) {
        _chune['hall'] = 'home';
      } else if (_chune['hall'] == 'home') {
        _chune.remove('hall');
      }
    });
  }

  int get _kul => kulDaam(_chune, _mehmaan);

  bool get _aageJaSakte {
    if (_kadam == 0) return _tareekh != null;
    if (_kadam == 1) return _chune.containsKey('hall');
    return true;
  }

  String get _rokKaKaaran {
    if (_kadam == 0) return 'Please pick a date';
    if (_kadam == 1) return _ghar ? 'Please choose a venue' : 'Please choose a party hall';
    return '';
  }

  Future<void> _tareekhChuno() async {
    final kal = DateTime.now().add(const Duration(days: 1));
    final d = await showDatePicker(
      context: context,
      initialDate: _tareekh ?? kal,
      firstDate: DateTime(kal.year, kal.month, kal.day),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(colorScheme: Theme.of(context).colorScheme.copyWith(primary: AppThemeData.primary300)),
        child: child!,
      ),
    );
    if (d != null) setState(() => _tareekh = d);
  }

  Future<void> _aage() async {
    if (!_aageJaSakte) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_rokKaKaaran)));
      return;
    }
    if (_kadam < 2) {
      if (_kadam == 0 && _ghar) _chune['hall'] = 'home';
      setState(() => _kadam++);
      return;
    }
    // Booking — DEMO
    final b = Booking(
      id: 'PV-CEL-${1000 + math.Random().nextInt(9000)}',
      mauka: _mauka,
      tareekh: _tareekh!,
      mehmaan: _mehmaan,
      chune: Map<String, String>.from(_chune),
      banaya: DateTime.now(),
      naam: _naam.text.trim(),
    );
    await BookingStore.jodo(b);
    Get.off(() => BookingDoneScreen(booking: b));
  }

  Future<bool> _peeche() async {
    if (_kadam > 0) {
      setState(() => _kadam--);
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final mauka = maukaDhundho(_mauka);

    return PopScope(
      canPop: _kadam == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _peeche();
      },
      child: Scaffold(
        backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
        appBar: AppBar(
          backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_rounded, color: heading),
            onPressed: () async {
              if (await _peeche()) Get.back();
            },
          ),
          title: Text('Plan your ${mauka.naam}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: heading, fontSize: 18, fontFamily: AppThemeData.bold)),
          bottom: PreferredSize(preferredSize: const Size.fromHeight(56), child: _Kadam(kadam: _kadam, dark: dark)),
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: KeyedSubtree(
            key: ValueKey(_kadam),
            child: _kadam == 0
                ? _details(dark)
                : _kadam == 1
                    ? _choose(dark)
                    : _review(dark),
          ),
        ),
        bottomNavigationBar: _neecheKiPatti(dark),
      ),
    );
  }

  // ------------------------------------------------------------------ patti
  Widget _neecheKiPatti(bool dark) {
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final advance = (_kul * kAdvance).round();
    final aakhri = _kadam == 2;
    return Container(
      decoration: BoxDecoration(
        color: dark ? AppThemeData.grey900 : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: const [BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, -4))],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text('Estimated total · $_mehmaan guests', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: halka, fontSize: 12)),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: SlideTransition(position: Tween(begin: const Offset(0, 0.4), end: Offset.zero).animate(a), child: c),
                    ),
                    child: FittedBox(
                      key: ValueKey(_kul),
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(rupaye(_kul), style: TextStyle(color: heading, fontSize: 24, fontFamily: AppThemeData.bold)),
                    ),
                  ),
                ]),
              ),
              const SizedBox(width: 12),
              Flexible(
                child: FilledButton(
                  onPressed: _aage,
                  style: FilledButton.styleFrom(
                    backgroundColor: _aageJaSakte ? AppThemeData.primary300 : AppThemeData.grey300,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                    shape: const StadiumBorder(),
                  ),
                  // Aakhri kadam: do line — "Book now" bada, advance chhota (ek line mein
                  // FittedBox se bahut chhota ho jaata tha — 16 Oct)
                  child: aakhri
                      ? Column(mainAxisSize: MainAxisSize.min, children: [
                          const Text('Book now', style: TextStyle(fontSize: 16, fontFamily: AppThemeData.bold, color: Colors.white)),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Pay ${rupaye(advance)} advance', style: const TextStyle(fontSize: 11.5, fontFamily: AppThemeData.medium, color: Color(0xE6FFFFFF))),
                          ),
                        ])
                      : const Text('Next  →', style: TextStyle(fontSize: 15.5, fontFamily: AppThemeData.bold, color: Colors.white)),
                ),
              ),
            ]),
            TextButton.icon(
              onPressed: () => expertSeBaat(sandesh: 'Hi PawanVeg, I want to plan a ${maukaDhundho(_mauka).naam} for $_mehmaan guests.'),
              icon: const Icon(Icons.chat_rounded, size: 16, color: Color(0xFF1BA672)),
              label: const Text('Talk to an expert', style: TextStyle(color: Color(0xFF1BA672), fontFamily: AppThemeData.semiBold, fontSize: 13)),
              style: TextButton.styleFrom(padding: EdgeInsets.zero, visualDensity: VisualDensity.compact),
            ),
          ]),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------ kadam 1
  Widget _details(bool dark) {
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final card = dark ? AppThemeData.grey900 : Colors.white;

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      _Sirlekh('What are you celebrating?', heading),
      GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: kMauke.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.95),
        itemBuilder: (_, i) {
          final m = kMauke[i];
          final yahi = m.id == _mauka;
          return GestureDetector(
            onTap: () => setState(() => _mauka = m.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: yahi ? AppThemeData.primary300 : Colors.transparent, width: 3),
                boxShadow: yahi ? [BoxShadow(color: AppThemeData.primary300.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 6))] : null,
              ),
              child: Stack(fit: StackFit.expand, children: [
                CelPhoto(maukaPhoto(m)),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.3, 1], colors: [Color(0x00000000), Color(0xD9000000)]),
                  ),
                ),
                if (yahi)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(color: AppThemeData.primary300, shape: BoxShape.circle),
                      child: const Icon(Icons.check_rounded, size: 15, color: Colors.white),
                    ),
                  ),
                Positioned(
                  left: 6,
                  right: 6,
                  bottom: 8,
                  child: Text(m.naam,
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12.5, height: 1.15, fontFamily: AppThemeData.bold)),
                ),
              ]),
            ),
          );
        },
      ),
      const SizedBox(height: 22),
      _Sirlekh('Name your celebration', heading, sub: 'Optional'),
      TextField(
        controller: _naam,
        textCapitalization: TextCapitalization.sentences,
        style: TextStyle(color: heading, fontFamily: AppThemeData.medium),
        decoration: InputDecoration(
          hintText: "e.g. Riya's 5th Birthday",
          hintStyle: TextStyle(color: halka),
          prefixIcon: const Icon(Icons.edit_rounded, size: 20),
          filled: true,
          fillColor: card,
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: dark ? AppThemeData.grey800 : AppThemeData.grey200)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: dark ? AppThemeData.grey800 : AppThemeData.grey200)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppThemeData.primary300, width: 1.5)),
        ),
      ),
      const SizedBox(height: 22),
      _Sirlekh('When?', heading),
      GestureDetector(
        onTap: _tareekhChuno,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: _tareekh == null ? (dark ? AppThemeData.grey800 : AppThemeData.grey200) : AppThemeData.primary300, width: _tareekh == null ? 1 : 1.5),
          ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppThemeData.primary300.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(12)),
              child: Icon(Icons.calendar_month_rounded, color: AppThemeData.primary300),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_tareekh == null ? 'Pick a date' : tareekhLikho(_tareekh!),
                    style: TextStyle(color: heading, fontSize: 16, fontFamily: AppThemeData.bold)),
                Text(_tareekh == null ? 'Book at least 1 day before' : 'Tap to change', style: TextStyle(color: halka, fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: halka),
          ]),
        ),
      ),
      const SizedBox(height: 22),
      _Sirlekh('How many guests?', heading),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final n in _mehmaanChips)
          ChoiceChip(
            label: Text('$n'),
            selected: _mehmaan == n,
            showCheckmark: false,
            selectedColor: AppThemeData.primary300,
            backgroundColor: card,
            side: BorderSide(color: _mehmaan == n ? AppThemeData.primary300 : (dark ? AppThemeData.grey800 : AppThemeData.grey200)),
            labelStyle: TextStyle(color: _mehmaan == n ? Colors.white : heading, fontFamily: AppThemeData.semiBold),
            shape: const StadiumBorder(),
            onSelected: (_) => setState(() {
              _mehmaan = n;
              _package = null;
            }),
          ),
      ]),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(16), border: Border.all(color: dark ? AppThemeData.grey800 : AppThemeData.grey200)),
        child: Row(children: [
          const Text('👥', style: TextStyle(fontSize: 20)),
          const SizedBox(width: 10),
          Expanded(child: Text('Exact number', style: TextStyle(color: heading, fontFamily: AppThemeData.medium))),
          _Golabutton(icon: Icons.remove_rounded, onTap: _mehmaan > 10 ? () => setState(() => _mehmaan -= 5) : null),
          SizedBox(
            width: 52,
            child: Text('$_mehmaan', textAlign: TextAlign.center, style: TextStyle(color: heading, fontSize: 18, fontFamily: AppThemeData.bold)),
          ),
          _Golabutton(icon: Icons.add_rounded, onTap: _mehmaan < 1000 ? () => setState(() => _mehmaan += 5) : null),
        ]),
      ),
      const SizedBox(height: 22),
      _Sirlekh('Where?', heading),
      Row(children: [
        Expanded(child: _jagahCard('🏛️', 'Party hall', 'We find & book the hall', !_ghar, () => _gharYaHall(false), dark)),
        const SizedBox(width: 12),
        Expanded(child: _jagahCard('🏠', 'At my home', 'Home or terrace party', _ghar, () => _gharYaHall(true), dark)),
      ]),
    ]);
  }

  Widget _jagahCard(String emoji, String naam, String detail, bool yahi, VoidCallback onTap, bool dark) {
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: yahi ? AppThemeData.primary300.withValues(alpha: 0.08) : (dark ? AppThemeData.grey900 : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: yahi ? AppThemeData.primary300 : (dark ? AppThemeData.grey800 : AppThemeData.grey200), width: yahi ? 2 : 1),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 30)),
            const Spacer(),
            Icon(yahi ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: yahi ? AppThemeData.primary300 : halka, size: 22),
          ]),
          const SizedBox(height: 8),
          Text(naam, style: TextStyle(color: heading, fontSize: 15, fontFamily: AppThemeData.bold)),
          const SizedBox(height: 2),
          Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: halka, fontSize: 12)),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------------ kadam 2
  Widget _choose(bool dark) {
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;

    return ListView(padding: const EdgeInsets.fromLTRB(0, 8, 0, 24), children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _Sirlekh('Quick packages', heading, sub: 'Tap to fill everything at once'),
      ),
      SizedBox(
        height: 128,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: kPackages.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, i) {
            final p = kPackages[i];
            final yahi = _package == p.id;
            return GestureDetector(
              onTap: () => _packageLagao(p),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 188,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: p.rang, begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: yahi ? Colors.white : Colors.transparent, width: 3),
                  boxShadow: [BoxShadow(color: p.rang.last.withValues(alpha: yahi ? 0.5 : 0.25), blurRadius: yahi ? 16 : 10, offset: const Offset(0, 6))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(p.naam, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 17, fontFamily: AppThemeData.bold))),
                    if (yahi) const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
                  ]),
                  Text(p.tag, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 11.5)),
                  const Spacer(),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(rupaye(packageDaam(p)), style: const TextStyle(color: Colors.white, fontSize: 22, fontFamily: AppThemeData.bold)),
                  ),
                  Text('for ${p.mehmaan} guests', style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 11.5)),
                ]),
              ),
            );
          },
        ),
      ),
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Expanded(child: Divider(color: dark ? AppThemeData.grey800 : AppThemeData.grey200)),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('or build your own', style: TextStyle(color: halka, fontSize: 12.5))),
          Expanded(child: Divider(color: dark ? AppThemeData.grey800 : AppThemeData.grey200)),
        ]),
      ),
      for (final s in kSevayein) _sevaSection(s, dark),
    ]);
  }

  Widget _sevaSection(Seva s, bool dark) {
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    // Ghar par ho to hall mein sirf "At my home"; hall chuna ho to "home" chhupa
    final vikalp = s.id == 'hall' ? s.vikalp.where((v) => _ghar ? v.id == 'home' : v.id != 'home').toList() : s.vikalp;
    final chuna = _chune[s.id];
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            Expanded(child: Text(s.naam, style: TextStyle(color: heading, fontSize: 17, fontFamily: AppThemeData.bold))),
            if (s.zaroori)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppThemeData.primary300.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)),
                child: Text('Required', style: TextStyle(color: AppThemeData.primary300, fontSize: 11, fontFamily: AppThemeData.semiBold)),
              )
            else
              Text(chuna == null ? 'Optional' : 'Added ✓',
                  style: TextStyle(color: chuna == null ? halka : const Color(0xFF1BA672), fontSize: 12, fontFamily: AppThemeData.semiBold)),
          ]),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 228,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: vikalp.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (_, i) => _vikalpCard(s, vikalp[i], chuna == vikalp[i].id, dark),
          ),
        ),
      ]),
    );
  }

  Widget _vikalpCard(Seva s, Vikalp v, bool yahi, bool dark) {
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final daamText = v.daam == 0
        ? 'Free'
        : v.perPlate
            ? '${rupaye(v.daam)}/plate'
            : rupaye(v.daam);
    return GestureDetector(
      onTap: () => setState(() {
        _package = null;
        if (yahi) {
          if (!s.zaroori) _chune.remove(s.id);
        } else {
          _chune[s.id] = v.id;
        }
      }),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 160,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: yahi ? AppThemeData.primary300.withValues(alpha: 0.07) : (dark ? AppThemeData.grey900 : Colors.white),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: yahi ? AppThemeData.primary300 : (dark ? AppThemeData.grey800 : AppThemeData.grey200), width: yahi ? 2.5 : 1),
          boxShadow: yahi ? [BoxShadow(color: AppThemeData.primary300.withValues(alpha: 0.22), blurRadius: 14, offset: const Offset(0, 6))] : const [BoxShadow(color: Color(0x0F000000), blurRadius: 10)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Asli photo (16 Oct: emoji ki jagah)
          SizedBox(
            height: 92,
            width: double.infinity,
            child: Stack(fit: StackFit.expand, children: [
              CelPhoto(celPhoto(v.id)),
              Positioned(
                top: 8,
                right: 8,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: yahi ? AppThemeData.primary300 : const Color(0x88000000),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: yahi ? const Icon(Icons.check_rounded, size: 16, color: Colors.white) : null,
                ),
              ),
            ]),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v.naam, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: heading, fontSize: 13.5, height: 1.2, fontFamily: AppThemeData.bold)),
                const SizedBox(height: 2),
                Expanded(child: Text(v.detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: halka, fontSize: 11, height: 1.25))),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(daamText, style: TextStyle(color: v.daam == 0 ? const Color(0xFF1BA672) : AppThemeData.primary300, fontSize: 15, fontFamily: AppThemeData.bold)),
                ),
                if (v.perPlate)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text('${rupaye(v.kul(_mehmaan))} for $_mehmaan', style: TextStyle(color: halka, fontSize: 11)),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  // ------------------------------------------------------------------ kadam 3
  Widget _review(bool dark) {
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey500;
    final mauka = maukaDhundho(_mauka);
    final naam = _naam.text.trim().isEmpty ? mauka.naam : _naam.text.trim();
    final b = Booking(id: '', mauka: _mauka, tareekh: _tareekh ?? DateTime.now(), mehmaan: _mehmaan, chune: _chune, banaya: DateTime.now(), naam: naam);

    return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: mauka.rang, begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: mauka.rang.last.withValues(alpha: 0.35), blurRadius: 16, offset: const Offset(0, 8))],
        ),
        child: Row(children: [
          Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: Colors.white, width: 2)),
            child: CelPhoto(maukaPhoto(mauka), radius: 16, width: 72, height: 72),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(naam, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, height: 1.15, fontFamily: AppThemeData.bold)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                _goli('${_tareekh == null ? '-' : tareekhLikho(_tareekh!)}'),
                _goli('$_mehmaan guests'),
                _goli(_ghar ? 'At home' : 'Party hall'),
              ]),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: dark ? AppThemeData.grey900 : Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [BoxShadow(color: Color(0x12000000), blurRadius: 14, offset: Offset(0, 4))],
        ),
        child: BookingHisaab(booking: b),
      ),
      const SizedBox(height: 14),
      Row(children: [
        Icon(Icons.edit_note_rounded, size: 18, color: halka),
        const SizedBox(width: 6),
        Expanded(child: Text('Want to change something? Go back or talk to our expert.', style: TextStyle(color: halka, fontSize: 12.5))),
      ]),
      const SizedBox(height: 4),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          onPressed: () => setState(() => _kadam = 1),
          child: Text('Edit my plan', style: TextStyle(color: AppThemeData.primary300, fontFamily: AppThemeData.semiBold)),
        ),
      ),
      Text('Prices are estimates. Final price confirmed by our expert.', style: TextStyle(color: heading.withValues(alpha: 0.5), fontSize: 11.5)),
    ]);
  }

  Widget _goli(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(12)),
        child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 11.5, fontFamily: AppThemeData.semiBold)),
      );
}

/// Upar ki 3 kadam wali patti — Details → Choose → Review
class _Kadam extends StatelessWidget {
  const _Kadam({required this.kadam, required this.dark});
  final int kadam;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    const naam = ['Details', 'Choose', 'Review'];
    final halka = dark ? AppThemeData.grey600 : AppThemeData.grey300;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Row(children: [
        for (var i = 0; i < 3; i++) ...[
          Row(mainAxisSize: MainAxisSize.min, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i <= kadam ? AppThemeData.primary300 : Colors.transparent,
                border: Border.all(color: i <= kadam ? AppThemeData.primary300 : halka, width: 1.5),
              ),
              child: i < kadam
                  ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
                  : Text('${i + 1}', style: TextStyle(color: i == kadam ? Colors.white : halka, fontSize: 12, fontFamily: AppThemeData.bold)),
            ),
            const SizedBox(width: 6),
            Text(naam[i],
                style: TextStyle(
                  fontSize: 13,
                  fontFamily: i == kadam ? AppThemeData.bold : AppThemeData.medium,
                  color: i <= kadam ? (dark ? AppThemeData.grey50 : AppThemeData.grey900) : halka,
                )),
          ]),
          if (i < 2)
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: i < kadam ? AppThemeData.primary300 : halka,
              ),
            ),
        ],
      ]),
    );
  }
}

class _Sirlekh extends StatelessWidget {
  const _Sirlekh(this.t, this.rang, {this.sub});
  final String t;
  final Color rang;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Text(t, style: TextStyle(color: rang, fontSize: 18, fontFamily: AppThemeData.bold))),
        if (sub != null) Text(sub!, style: TextStyle(color: rang.withValues(alpha: 0.5), fontSize: 12)),
      ]),
    );
  }
}

class _Golabutton extends StatelessWidget {
  const _Golabutton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onTap == null ? AppThemeData.grey200 : AppThemeData.primary300.withValues(alpha: 0.12),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(icon, size: 20, color: onTap == null ? AppThemeData.grey400 : AppThemeData.primary300),
        ),
      ),
    );
  }
}
