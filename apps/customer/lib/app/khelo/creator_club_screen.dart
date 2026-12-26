import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/utils/preferences.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ============================================================================
//  CREATOR CLUB — reel banao, ₹500 se ₹5000 tak ka free dinner coupon
//  (16 Oct 2026, Sachin ka idea, DEMO)
// ----------------------------------------------------------------------------
//  Grahak reel/post daal kar link bhejta hai → 7 din baad views dekh kar panel
//  se Approve → wallet mein coupon (har order par max ₹300, 90 din).
//  DEMO: link abhi sirf phone mein save hota hai, "Under review" dikhta hai.
//  Asli version: Firestore `creator_reels` + panel ka approve page.
//  ⚠️ ASCI: inaam milta hai to reel ad hai — creator ko #ad likhna zaroori
//     (niyam mein likha hai).
// ============================================================================

const _kReels = 'creator_reels_demo';

class CreatorClubScreen extends StatefulWidget {
  const CreatorClubScreen({super.key});

  @override
  State<CreatorClubScreen> createState() => _CreatorClubScreenState();
}

class _CreatorClubScreenState extends State<CreatorClubScreen> {
  final _link = TextEditingController();
  String _jagah = 'Instagram';
  List<Map<String, dynamic>> _mere = [];

  bool _bhej = false;

  @override
  void initState() {
    super.initState();
    _laao();
  }

  /// Mere bheje reel — login ho to server se (creator_reels), warna phone se
  Future<void> _laao() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      try {
        _mere = (jsonDecode(Preferences.getString(_kReels, defaultValue: '[]')) as List).cast<Map<String, dynamic>>();
      } catch (_) {}
      return;
    }
    try {
      final q = await FirebaseFirestore.instance.collection('creator_reels').where('uid', isEqualTo: uid).limit(30).get();
      final l = q.docs.map((d) => d.data()).toList()
        ..sort((a, b) => ((b['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0).compareTo((a['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0));
      if (mounted) setState(() => _mere = l.map((e) => {'link': e['link'], 'jagah': e['platform'], 'haal': _haal(e)}).toList());
    } catch (e) {
      debugPrint('[creator] list nahi aayi: $e');
    }
  }

  String _haal(Map<String, dynamic> e) {
    switch (e['status']) {
      case 'paid':
        return '₹${e['rupaye']} sent ✓';
      case 'approved':
        return 'Approved';
      case 'rejected':
        return 'Not approved';
      default:
        return 'Under review';
    }
  }

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  bool _sahiLink(String u) {
    final x = u.toLowerCase();
    return x.startsWith('http') &&
        (x.contains('instagram.com') || x.contains('facebook.com') || x.contains('fb.watch') || x.contains('youtube.com') || x.contains('youtu.be'));
  }

  Future<void> _bhejo() async {
    final u = _link.text.trim();
    if (!_sahiLink(u)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please paste a valid Instagram, Facebook or YouTube link')));
      return;
    }
    if (_mere.any((e) => e['link'] == u)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('This reel is already submitted')));
      return;
    }
    FocusScope.of(context).unfocus();
    if (FirebaseAuth.instance.currentUser != null) {
      setState(() => _bhej = true);
      try {
        await FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable('creatorReelSubmit').call({'link': u, 'platform': _jagah});
      } on FirebaseFunctionsException catch (e) {
        if (mounted) {
          setState(() => _bhej = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message ?? 'Could not submit. Please try again.')));
        }
        return;
      } catch (_) {
        if (mounted) {
          setState(() => _bhej = false);
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not submit. Please check your internet.')));
        }
        return;
      }
      _link.clear();
      setState(() => _bhej = false);
      await _laao();
    } else {
      setState(() {
        _mere.insert(0, {'link': u, 'jagah': _jagah, 't': DateTime.now().millisecondsSinceEpoch, 'haal': 'Under review'});
        _link.clear();
      });
      await Preferences.setString(_kReels, jsonEncode(_mere));
    }
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Reel submitted! 🎬'),
        content: const Text('We will check the views after 7 days. Keep the reel public. Your coupon will come to your wallet once approved.'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final heading = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    final halka = dark ? AppThemeData.grey400 : AppThemeData.grey600;
    final card = dark ? AppThemeData.grey900 : Colors.white;

    Widget dabba(Widget child) => Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: card, borderRadius: BorderRadius.circular(20), boxShadow: const [BoxShadow(color: Color(0x10000000), blurRadius: 10)]),
          child: child,
        );
    Widget sirlekh(String t) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(t, style: TextStyle(color: heading, fontSize: 18, fontFamily: AppThemeData.bold)));

    return Scaffold(
      backgroundColor: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
      body: CustomScrollView(slivers: [
        SliverAppBar(
          expandedHeight: 270,
          pinned: true,
          backgroundColor: const Color(0xFF833AB4),
          iconTheme: const IconThemeData(color: Colors.white),
          title: const Text('Creator Club', style: TextStyle(color: Colors.white, fontFamily: AppThemeData.bold)),
          flexibleSpace: FlexibleSpaceBar(
            background: Container(
              decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
              padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).viewPadding.top + 60, 20, 20),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
                Text('🎬 📸 ⭐', style: TextStyle(fontSize: 28)),
                SizedBox(height: 8),
                Text('Make a reel about PawanVeg', style: TextStyle(color: Colors.white, fontSize: 24, fontFamily: AppThemeData.bold)),
                Text('Win free dinner coupons from ₹500 to ₹5,000', style: TextStyle(color: Color(0xE6FFFFFF), fontSize: 15)),
              ]),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(16),
          sliver: SliverList(
            delegate: SliverChildListDelegate([
              sirlekh('How it works'),
              dabba(Column(children: [
                _kadam('1', 'Order from PawanVeg and make a reel or post about it', halka, heading),
                _kadam('2', 'Tag @pawanveg and add #PawanVegJhabua and #ad', halka, heading),
                _kadam('3', 'Paste the link below and submit', halka, heading),
                _kadam('4', 'After 7 days we check the views and send your coupon', halka, heading, aakhri: true),
              ])),
              sirlekh('Rewards'),
              dabba(Column(children: [
                _inaam('1,000 – 5,000 views', '₹500', heading),
                _inaam('5,000 – 20,000 views', '₹1,000', heading),
                _inaam('20,000 – 50,000 views', '₹2,500', heading),
                _inaam('50,000+ views', '₹5,000', heading),
                const Divider(height: 22),
                _inaam('Best reel of the month', '+₹1,000', heading),
                _inaam('Only tagged us in a story', '100 coins', heading),
              ])),
              sirlekh('Submit your reel'),
              dabba(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(
                  spacing: 8,
                  children: ['Instagram', 'Facebook', 'YouTube']
                      .map((j) => ChoiceChip(
                            label: Text(j),
                            selected: _jagah == j,
                            selectedColor: const Color(0xFFFDE2E2),
                            onSelected: (_) => setState(() => _jagah = j),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _link,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    hintText: 'Paste your $_jagah link',
                    prefixIcon: const Icon(Icons.link_rounded),
                    filled: true,
                    fillColor: dark ? AppThemeData.grey800 : const Color(0xFFF5F5F5),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _bhej ? null : _bhejo,
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFD1D1D), padding: const EdgeInsets.symmetric(vertical: 14), shape: const StadiumBorder()),
                    child: Text(_bhej ? 'Submitting...' : 'Submit reel', style: const TextStyle(fontSize: 16, fontFamily: AppThemeData.bold)),
                  ),
                ),
              ])),
              if (_mere.isNotEmpty) ...[
                sirlekh('My submissions'),
                ..._mere.map((e) => dabba(Row(children: [
                      Icon(e['jagah'] == 'YouTube' ? Icons.play_circle_fill_rounded : Icons.camera_alt_rounded, color: const Color(0xFF833AB4)),
                      const SizedBox(width: 12),
                      Expanded(child: Text('${e['link']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: heading))),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(10)),
                        child: Text('${e['haal']}', style: const TextStyle(color: Color(0xFF7A4B00), fontSize: 12, fontFamily: AppThemeData.semiBold)),
                      ),
                    ]))),
              ],
              sirlekh('Rules'),
              dabba(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _niyam('Reel must be public for at least 7 days', halka),
                _niyam('One reward per reel, max 2 rewards per month', halka),
                _niyam('Account must be at least 3 months old; bought views are not allowed', halka),
                _niyam('Write #ad or use "Paid partnership" — it is required by ASCI rules', halka),
                _niyam('Coupon works up to ₹300 per order and is valid for 90 days', halka),
                _niyam('PawanVeg team decides the final reward', halka),
              ])),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _kadam(String n, String t, Color halka, Color heading, {bool aakhri = false}) => Padding(
        padding: EdgeInsets.only(bottom: aakhri ? 0 : 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF833AB4), Color(0xFFFD1D1D)]), shape: BoxShape.circle),
            child: Text(n, style: const TextStyle(color: Colors.white, fontFamily: AppThemeData.bold)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Padding(padding: const EdgeInsets.only(top: 4), child: Text(t, style: TextStyle(color: heading, fontSize: 14)))),
        ]),
      );

  Widget _inaam(String kya, String kitna, Color heading) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(kya, style: TextStyle(color: heading, fontSize: 14))),
          Text(kitna, style: const TextStyle(color: Color(0xFF1BA672), fontSize: 16, fontFamily: AppThemeData.bold)),
        ]),
      );

  Widget _niyam(String t, Color halka) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('•  ', style: TextStyle(color: halka)),
          Expanded(child: Text(t, style: TextStyle(color: halka, fontSize: 13))),
        ]),
      );
}
