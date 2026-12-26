import 'package:restaurant/guide/guides.dart';
import 'package:restaurant/guide/guide_core.dart';
import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:speech_to_text/speech_to_text.dart';

// ============================================================================
//  DUKAAN KHUD ORDER BANAYE — 7 Oct 2026
// ----------------------------------------------------------------------------
//  Teen kadam: grahak -> item (haath se ya 🎤 bol kar) -> bill -> order.
//
//  App sirf jaankari bhejti hai. Daam, delivery charge aur total SERVER banata
//  hai (`dukaanOrderBanao`, firebase/functions/products/dukaanOrder.js) — app
//  ka joda hua kuch nahi maana jaata. Bill bhi server se aata hai, isliye jo
//  dukaan dekhti hai wahi rider grahak se leta hai.
//
//  Grahak ka sirf mobile number (Sachin, 7 Oct). Purana grahak ho to server
//  uska saved pata lagata hai; naya ho to rider grahak ko call karke poochta hai.
// ============================================================================

class DukaanOrderScreen extends StatefulWidget {
  const DukaanOrderScreen({super.key});

  @override
  State<DukaanOrderScreen> createState() => _DukaanOrderScreenState();
}

class _MenuItem {
  _MenuItem(this.id, this.name, this.price);
  final String id;
  final String name;
  final double price;
}

class _NahiMila {
  _NahiMila(this.suna, this.qty, this.shayad);
  final String suna;
  final int qty;
  final List<Map<String, dynamic>> shayad;
}

class _DukaanOrderScreenState extends State<DukaanOrderScreen> {
  final _fn = FirebaseFunctions.instanceFor(region: 'asia-south1');
  final _phone = TextEditingController();
  final _khoj = TextEditingController();
  final _speech = SpeechToText();

  int _kadam = 0; // 0 grahak, 1 item, 2 bill
  bool _busy = false;

  // grahak
  bool? _puranaGrahak; // null = abhi dhoondha nahi
  String _grahakNaam = '';
  String _grahakPata = '';

  // item
  List<_MenuItem> _menu = [];
  bool _menuLoading = true;
  final Map<String, int> _qty = {};
  final Set<String> _boleGaye = {};
  List<_NahiMila> _nahiMile = [];

  // aawaz
  bool _sun = false;
  String _suna = '';

  // bill
  Map<String, dynamic>? _bill;
  int _minute = 20;

  Color get _brand => AppThemeData.secondary300;

  @override
  void initState() {
    super.initState();
    _menuLao();
    // Server ko abhi se jagao — bolne tak cold start nikal chuka hoga.
    unawaited(_fn.httpsCallable('dukaanAawazSeItem').call({'jaago': true}).then((_) {}, onError: (_) {}));
  }

  @override
  void dispose() {
    _speech.cancel();
    _phone.dispose();
    _khoj.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- server

  Future<Map<String, dynamic>> _bulao(String naam, Map<String, dynamic> data) async {
    final r = await _fn.httpsCallable(naam).call<dynamic>(data);
    // Callable ka jawab andar se Map<Object?, Object?> hota hai — seedha karo.
    return _seedha(r.data) as Map<String, dynamic>;
  }

  static dynamic _seedha(dynamic v) {
    if (v is Map) return v.map((k, x) => MapEntry(k.toString(), _seedha(x)));
    if (v is List) return v.map(_seedha).toList();
    return v;
  }

  String _galti(Object e) {
    if (e is FirebaseFunctionsException) return e.message ?? 'Something went wrong.';
    return 'Something went wrong. Check the internet and try again.';
  }

  Future<void> _menuLao() async {
    try {
      final q = await FirebaseFirestore.instance
          .collection('vendor_products')
          .where('vendorID', isEqualTo: Constant.userModel?.vendorID)
          .where('publish', isEqualTo: true)
          .get();
      final list = q.docs.map((d) {
        final x = d.data();
        final dis = double.tryParse('${x['disPrice'] ?? 0}') ?? 0;
        final daam = dis > 0 ? dis : (double.tryParse('${x['price'] ?? 0}') ?? 0);
        return _MenuItem(d.id, '${x['name'] ?? ''}', daam);
      }).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (mounted) {
        setState(() {
          _menu = list;
          _menuLoading = false;
        });
      }
    } catch (e) {
      debugPrint('[dukaan-order] menu nahi aaya: $e');
      if (mounted) setState(() => _menuLoading = false);
    }
  }

  Future<void> _grahakDhundho() async {
    final p = _phone.text.replaceAll(RegExp(r'\D'), '');
    if (p.length < 10) {
      ShowToastDialog.showToast('Enter a 10-digit mobile number.');
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await _bulao('dukaanGrahakDhundho', {'phone': p});
      setState(() {
        _puranaGrahak = r['mila'] == true;
        _grahakNaam = '${r['naam'] ?? ''}';
        final pata = r['pata'];
        _grahakPata = pata is Map ? '${pata['locality'] ?? ''}' : '';
      });
    } catch (e) {
      ShowToastDialog.showToast(_galti(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------- aawaz

  Future<void> _mic() async {
    if (_sun) {
      await _speech.stop();
      return;
    }
    final ok = await _speech.initialize(
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') && _sun) {
          setState(() => _sun = false);
          if (_suna.trim().isNotEmpty) _aawazBhejo(_suna);
        }
      },
      onError: (e) {
        debugPrint('[dukaan-order] mic galti: ${e.errorMsg}');
        if (mounted) setState(() => _sun = false);
        if (e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout') {
          ShowToastDialog.showToast('Did not hear anything. Tap the mic and speak.');
        }
      },
    );
    if (!ok) {
      ShowToastDialog.showToast('Microphone is not available. Allow mic permission in settings.');
      return;
    }
    setState(() {
      _sun = true;
      _suna = '';
    });
    await _speech.listen(
      localeId: 'hi_IN', // Hindi + Hinglish dono; ginti "teen"/"3" dono aati hai
      listenFor: const Duration(seconds: 30),
      // 1.2 sec rakha tha to mic dabate hi band ho jaata tha — shuru ki chuppi bhi
      // isi mein ginti hai (logcat: NO_SPEECH_DETECTED). 2.5 sec bolne ka mauka deta hai.
      pauseFor: const Duration(milliseconds: 2500),
      listenOptions: SpeechListenOptions(partialResults: true, cancelOnError: true),
      onResult: (r) => setState(() => _suna = r.recognizedWords),
    );
  }

  Future<void> _aawazBhejo(String text) async {
    setState(() => _busy = true);
    try {
      final r = await _bulao('dukaanAawazSeItem', {'text': text});
      final items = (r['items'] as List? ?? []);
      setState(() {
        for (final it in items) {
          final id = '${it['productId']}';
          _qty[id] = ((_qty[id] ?? 0) + ((it['qty'] as num?)?.toInt() ?? 1)).clamp(0, 50);
          _boleGaye.add(id);
        }
        _nahiMile = (r['nahiMile'] as List? ?? [])
            .map((x) => _NahiMila('${x['suna']}', (x['qty'] as num?)?.toInt() ?? 1,
                List<Map<String, dynamic>>.from((x['shayad'] as List? ?? []).map((s) => Map<String, dynamic>.from(s)))))
            .toList();
      });
      if (items.isEmpty && _nahiMile.isEmpty) ShowToastDialog.showToast('No item understood. Please speak again.');
    } catch (e) {
      ShowToastDialog.showToast(_galti(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------- bill / order

  Map<String, dynamic> _maang({required bool sirfBill}) => {
        'phone': _phone.text.replaceAll(RegExp(r'\D'), ''),
        'items': _qty.entries.where((e) => e.value > 0).map((e) => {'productId': e.key, 'qty': e.value}).toList(),
        'minute': _minute,
        'sirfBill': sirfBill,
      };

  Future<void> _billLao() async {
    setState(() => _busy = true);
    try {
      final r = await _bulao('dukaanOrderBanao', _maang(sirfBill: true));
      setState(() {
        _bill = Map<String, dynamic>.from(r['bill']);
        _kadam = 2;
      });
    } catch (e) {
      ShowToastDialog.showToast(_galti(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _orderBanao() async {
    setState(() => _busy = true);
    try {
      final r = await _bulao('dukaanOrderBanao', _maang(sirfBill: false));
      if (!mounted) return;
      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (d) => AlertDialog(
          icon: const Icon(Icons.check_circle, color: Color(0xFF1B7A43), size: 56),
          title: const Text('Order placed'),
          content: Text('Order #${'${r['orderId']}'.substring(0, 8).toUpperCase()} · ₹${_rs(r['bill']?['total'])} cash on delivery.\n\n'
              'It is already accepted by your shop. A rider is being found now.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(d), child: const Text('OK'))],
        ),
      );
      if (mounted) Get.back();
    } catch (e) {
      ShowToastDialog.showToast(_galti(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _rs(dynamic v) {
    final n = (v is num) ? v.toDouble() : double.tryParse('$v') ?? 0;
    return n == n.roundToDouble() ? n.toStringAsFixed(0) : n.toStringAsFixed(2);
  }

  int get _ginti => _qty.values.fold(0, (a, b) => a + b);
  double get _jod => _menu.fold(0.0, (s, m) => s + (_qty[m.id] ?? 0) * m.price);

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final titles = ['New Order', 'Choose items', 'Bill'];
    return PopScope(
      canPop: _kadam == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _kadam -= 1);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F6FA),
        appBar: AppBar(
          backgroundColor: _brand,
          foregroundColor: Colors.white,
          title: Text(titles[_kadam], style: const TextStyle(fontWeight: FontWeight.w800)),
          actions: [
            // Har kadam ka apna guide; key badalne se naye kadam par pehli baar apne aap chalta hai
            if (_kadam < 2)
              GuideHelpButton(key: ValueKey('guide-$_kadam'), guide: _kadam == 0 ? Guides.newOrder : Guides.newOrderItems),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: List.generate(
                    3,
                    (i) => Expanded(
                          child: Container(
                            height: 4,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                                color: i <= _kadam ? Colors.white : Colors.white30, borderRadius: BorderRadius.circular(2)),
                          ),
                        )),
              ),
            ),
          ),
        ),
        body: AbsorbPointer(
          absorbing: _busy,
          child: Stack(
            children: [
              [_grahakKadam, _itemKadam, _billKadam][_kadam](),
              if (_busy) const LinearProgressIndicator(minHeight: 3),
            ],
          ),
        ),
        bottomNavigationBar: SafeArea(child: _neecheButton()),
      ),
    );
  }

  Widget _card({required List<Widget> children}) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE3E8F0))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
      );

  InputDecoration _box(String label, {Widget? suffix}) => InputDecoration(
        labelText: label,
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      );

  Widget _grahakKadam() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(children: [
          GuideTarget(id: 'new.phone', child: TextField(
            controller: _phone,
            autofocus: true,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 1),
            decoration: _box('Customer mobile number',
                suffix: IconButton(icon: const Icon(Icons.search), tooltip: 'Find customer', onPressed: _grahakDhundho)),
            onChanged: (v) {
              final d = v.replaceAll(RegExp(r'\D'), '');
              if (d.length == 10) {
                _grahakDhundho();
              } else if (_puranaGrahak != null) {
                setState(() => _puranaGrahak = null);
              }
            },
          )),
          if (_puranaGrahak == true)
            _patti(
                [
                  'Existing customer${_grahakNaam.isEmpty ? '' : ': $_grahakNaam'}',
                  _grahakPata.isEmpty ? 'No saved address — rider will call for it' : _grahakPata,
                ].join('\n'),
                const Color(0xFFE9F6EE),
                const Color(0xFF145C33)),
          if (_puranaGrahak == false)
            _patti('New customer — the rider will call this number for the address', const Color(0xFFFFF1E8),
                const Color(0xFF7A3204)),
        ]),
      ],
    );
  }

  Widget _patti(String text, Color bg, Color fg) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: 13)),
      );

  Widget _itemKadam() {
    final khoj = _khoj.text.trim().toLowerCase();
    final dikhao = _menu.where((m) => khoj.isEmpty || m.name.toLowerCase().contains(khoj)).toList();
    return Column(
      children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Material(
              color: _sun ? const Color(0xFFE8620C) : _brand,
              shape: const CircleBorder(),
              child: GuideTarget(id: 'new.mic', child: InkWell(
                customBorder: const CircleBorder(),
                onTap: _busy ? null : _mic,
                child: SizedBox(
                    width: 60,
                    height: 60,
                    child: Icon(_sun ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 30)),
              )),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_sun ? 'Listening…' : (_suna.isEmpty ? 'Tap and speak the order' : 'Heard'),
                    style: TextStyle(fontWeight: FontWeight.w800, color: _sun ? const Color(0xFFB44A06) : null)),
                const SizedBox(height: 2),
                Text(_suna.isEmpty ? 'e.g. “3 tawa roti, ek paneer, 2 chaanch”' : '“$_suna”',
                    style: const TextStyle(fontSize: 13, color: Color(0xFF5A6578))),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            children: [
              for (final n in _nahiMile) _nahiMilaCard(n),
              GuideTarget(id: 'new.search', child: TextField(
                controller: _khoj,
                onChanged: (_) => setState(() {}),
                decoration: _box('Search your menu', suffix: const Icon(Icons.search)),
              )),
              const SizedBox(height: 10),
              if (_menuLoading) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator())),
              if (!_menuLoading && _menu.isEmpty) const Text('No items are switched on in your menu.'),
              for (final m in dikhao) _itemRow(m),
            ],
          ),
        ),
      ],
    );
  }

  Widget _nahiMilaCard(_NahiMila n) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: const Color(0xFFFFF1E8), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE8620C), width: 2)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('“${n.suna}” is not on your menu.${n.shayad.isEmpty ? '' : ' Did you mean:'}',
            style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF7A3204))),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in n.shayad)
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE8620C)),
              onPressed: () => setState(() {
                final id = '${s['productId']}';
                _qty[id] = ((_qty[id] ?? 0) + n.qty).clamp(0, 50);
                _boleGaye.add(id);
                _nahiMile.remove(n);
              }),
              child: Text('${s['name']} × ${n.qty}'),
            ),
          OutlinedButton(onPressed: () => setState(() => _nahiMile.remove(n)), child: const Text('Skip')),
        ]),
      ]),
    );
  }

  Widget _itemRow(_MenuItem m) {
    final q = _qty[m.id] ?? 0;
    final bola = _boleGaye.contains(m.id) && q > 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bola ? const Color(0xFFEEF3FA) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: bola ? _brand : const Color(0xFFE3E8F0), width: bola ? 2 : 1),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(m.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            Text('₹${_rs(m.price)}', style: const TextStyle(color: Color(0xFF5A6578))),
          ]),
        ),
        if (q == 0)
          OutlinedButton(onPressed: () => setState(() => _qty[m.id] = 1), child: const Text('ADD'))
        else
          Container(
            decoration: BoxDecoration(color: _brand, borderRadius: BorderRadius.circular(10)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                  tooltip: 'Remove one',
                  color: Colors.white,
                  icon: const Icon(Icons.remove),
                  onPressed: () => setState(() => _qty[m.id] = q - 1)),
              Text('$q', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
              IconButton(
                  tooltip: 'Add one',
                  color: Colors.white,
                  icon: const Icon(Icons.add),
                  onPressed: () => setState(() => _qty[m.id] = (q + 1).clamp(0, 50))),
            ]),
          ),
      ]),
    );
  }

  Widget _billKadam() {
    final b = _bill ?? {};
    final items = (b['items'] as List? ?? []);
    Widget line(String a, String r, {bool bada = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Expanded(child: Text(a, style: TextStyle(fontSize: bada ? 18 : 14, fontWeight: bada ? FontWeight.w800 : null))),
            Text(r, style: TextStyle(fontSize: bada ? 18 : 14, fontWeight: bada ? FontWeight.w800 : FontWeight.w600)),
          ]),
        );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _card(children: [
          Text('${'${b['naam'] ?? ''}'.isEmpty ? 'Customer' : b['naam']} · ${_phone.text}',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text('${b['pata'] ?? ''}'.isEmpty ? 'Rider will call the customer for the address' : '${b['pata']} · ${_rs(b['km'])} km',
              style: const TextStyle(color: Color(0xFF5A6578), fontSize: 13)),
        ]),
        _card(children: [
          for (final it in items) line('${it['name']} × ${it['qty']}', '₹${_rs((it['price'] as num) * (it['qty'] as num))}'),
          const Divider(),
          line('Item total', '₹${_rs(b['subTotal'])}'),
          line('Delivery fee', '₹${_rs(b['deliveryCharge'])}'),
          if ((b['tax'] as num? ?? 0) > 0) line('Taxes', '₹${_rs(b['tax'])}'),
          const Divider(),
          line('Customer pays (cash)', '₹${_rs(b['total'])}', bada: true),
          const SizedBox(height: 4),
          const Text('Worked out by PawanVeg, same as the customer app. The rider collects this in cash.',
              style: TextStyle(fontSize: 12, color: Color(0xFF5A6578))),
        ]),
        _card(children: [
          const Text('Ready in', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final m in [10, 15, 20, 30, 45])
              ChoiceChip(label: Text('$m min'), selected: _minute == m, onSelected: (_) => setState(() => _minute = m)),
          ]),
        ]),
      ],
    );
  }

  Widget _neecheButton() {
    String label;
    VoidCallback? onTap;
    Color rang = _brand;
    if (_kadam == 0) {
      label = 'Next: choose items';
      onTap = () {
        if (_phone.text.replaceAll(RegExp(r'\D'), '').length < 10) {
          ShowToastDialog.showToast('Enter a 10-digit mobile number.');
          return;
        }
        setState(() => _kadam = 1);
      };
    } else if (_kadam == 1) {
      label = _ginti == 0 ? 'Add items' : '$_ginti items · ₹${_rs(_jod)} · See bill';
      onTap = _ginti == 0 ? null : _billLao;
    } else {
      label = 'Place order · find rider';
      rang = const Color(0xFF1B7A43);
      onTap = _orderBanao;
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: SizedBox(
        height: 54,
        child: GuideTarget(id: 'new.next', child: FilledButton(
          style: FilledButton.styleFrom(backgroundColor: rang, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
          onPressed: _busy ? null : onTap,
          child: Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        )),
      ),
    );
  }
}
