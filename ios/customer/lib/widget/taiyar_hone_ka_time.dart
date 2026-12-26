// ============================================================================
//  "KHANA KITNI DER MEIN TAIYAR HOGA" — ghatta hua time
// ----------------------------------------------------------------------------
//  Sachin (7 Sep 2026): *"jo time restaurant dalta hai wo ghta hua dikhna
//  chahiye, wo bhi nahi dikhta hai."*
//
//  Pehle grahak ko bas ye likha dikhta tha:
//
//      Your Order has been Preparing and assign to the driver
//      Preparation Time 00:35
//
//  Yaani ek jama hua number, jo order ke poore waqt tak wahi ka wahi pada
//  rehta tha. Grahak ko pata hi nahi chalta ki ab kitna baaki hai.
//
//  🔴 Ghatane ke liye ek cheez kam thi: **dukaan ne wo time KAB daala tha.**
//  Order par aisa koi field tha hi nahi. Isliye dukaan ke app mein ab
//  `estimatedTimeSetAt` bhi likha jaata hai — usi likhne mein jisme status
//  jaata hai, alag write nahi (warna order par lage saare Cloud Function
//  dobara jaag jaate; wahi wajah hai jisse `order_timings` alag collection
//  mein rakha gaya tha).
//
//  ⚠️ **Purane order par `estimatedTimeSetAt` hoga hi nahi**, aur us dukaan ke
//     order par bhi nahi jiski app abhi purani hai. Aise har maamle mein ye
//     widget wahi purana saada text dikhata hai — kuch toota hua nahi lagta.
// ============================================================================

import 'dart:async';

import 'package:customer/models/order_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:flutter/material.dart';

class TaiyarHoneKaTime extends StatefulWidget {
  final OrderModel orderModel;
  final TextStyle? style;

  const TaiyarHoneKaTime({super.key, required this.orderModel, this.style});

  @override
  State<TaiyarHoneKaTime> createState() => _TaiyarHoneKaTimeState();
}

class _TaiyarHoneKaTimeState extends State<TaiyarHoneKaTime> {
  Timer? _ghadi;

  @override
  void initState() {
    super.initState();
    _ghadiChalao();
  }

  @override
  void didUpdateWidget(covariant TaiyarHoneKaTime purana) {
    super.didUpdateWidget(purana);
    _ghadiChalao();
  }

  @override
  void dispose() {
    _ghadi?.cancel();
    super.dispose();
  }

  /// Ghadi sirf tab chalti hai jab sach mein kuch ghatna ho. Warna har order
  /// ki screen par ek bekaar ka timer chalta rehta.
  void _ghadiChalao() {
    _ghadi?.cancel();
    if (_khatamKab() == null) return;
    _ghadi = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  /// Khana kab tak taiyar ho jana chahiye. Kuch bhi adhoora ho to `null`.
  DateTime? _khatamKab() {
    final DateTime? shuru = widget.orderModel.estimatedTimeSetAt?.toDate();
    final Duration? kitna = _samayNikalo(widget.orderModel.estimatedTimeToPrepare);
    if (shuru == null || kitna == null || kitna == Duration.zero) return null;
    return shuru.add(kitna);
  }

  /// Dukaan `"00:35"` (HH:mm) bhejti hai. Kuch purane order par sirf `"35"`
  /// bhi pada hai, isliye dono chalte hain.
  static Duration? _samayNikalo(String? text) {
    if (text == null) return null;
    final String saaf = text.trim();
    if (saaf.isEmpty) return null;

    if (saaf.contains(':')) {
      final List<String> hisse = saaf.split(':');
      final int? ghante = int.tryParse(hisse[0].trim());
      final int? minute = hisse.length > 1 ? int.tryParse(hisse[1].trim()) : 0;
      if (ghante == null || minute == null) return null;
      return Duration(hours: ghante, minutes: minute);
    }

    final int? sirfMinute = int.tryParse(saaf);
    return sirfMinute == null ? null : Duration(minutes: sirfMinute);
  }

  static String _mmss(Duration d) {
    final int m = d.inMinutes;
    final int s = d.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final TextStyle? style = widget.style;
    final DateTime? khatam = _khatamKab();

    // Purana order (ya purani dukaan app) — wahi saada text jo pehle tha.
    if (khatam == null) {
      return TranslatedText(
        "${'Your Order has been Preparing and assign to the driver'}\n${'Preparation Time'} ${widget.orderModel.estimatedTimeToPrepare ?? ''}",
        textAlign: TextAlign.start,
        style: style,
      );
    }

    final Duration baaki = khatam.difference(DateTime.now());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TranslatedText(
          "Your order is being prepared",
          textAlign: TextAlign.start,
          style: style,
        ),
        const SizedBox(height: 2),
        if (baaki.isNegative)
          // Time nikal gaya. "-02:14" dikhana grahak ko chidhata hai, aur
          // dukaan ka andaza thoda idhar-udhar hona aam baat hai.
          TranslatedText(
            "Ready any moment now",
            textAlign: TextAlign.start,
            style: style?.copyWith(fontFamily: AppThemeData.bold),
          )
        else
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              TranslatedText("Ready in", style: style),
              const SizedBox(width: 5),
              // Badalte hue ank alag rakhe hain — inhe tarjuma karne ka koi
              // matlab nahi, aur ye har second badalte hain.
              Text(
                _mmss(baaki),
                style: (style ?? const TextStyle()).copyWith(
                  fontFamily: AppThemeData.bold,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
      ],
    );
  }
}
