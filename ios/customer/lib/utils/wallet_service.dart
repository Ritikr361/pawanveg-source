import 'dart:convert';
import 'dart:developer';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// ===========================================================================
///  WALLET — ab app khud paisa nahi likhta, server se kehta hai
/// ---------------------------------------------------------------------------
///  PEHLE KYA THA (aur kyun badla):
///
///  App seedha `users/{uid}` ke `wallet_amount` par likhta tha. Aur Firestore
///  ke niyam har aadmi ko apna document likhne dete hain (naam/phone/pata
///  badalne ke liye ye zaroori hai). Usi ijaazat se koi bhi grahak apna
///  BALANCE bhi likh sakta tha — 10 lakh rupaye, jitna marzi.
///
///  Ab wo chaaron kaam Cloud Function karta hai
///  (firebase/functions/products/wallet.js), aur niyam mein `wallet_amount`
///  par taala lag chuka hai. Yaani app chahe bhi to ab balance nahi likh sakta.
///
///  ⚠️ Naya code likhte waqt: balance kabhi seedha mat likhna. Jo bhi naya
///     paise wala kaam ho, uske liye Cloud Function mein ek naya function
///     banao aur yahan se bulao.
/// ===========================================================================
class WalletService {
  /// Function usi region mein hain jismein Firestore hai (Mumbai).
  /// Region galat hone par "NOT_FOUND" aata hai — dhoondhne mein waqt lagta hai.
  static final FirebaseFunctions _fn =
      FirebaseFunctions.instanceFor(region: 'asia-south1');

  /// Server se aaya saaf-saaf sandesh nikaalo (warna grahak ko
  /// "[firebase_functions/internal] ..." jaisa kachra dikhta hai)
  static String _sandesh(Object e) {
    if (e is FirebaseFunctionsException) {
      final m = (e.message ?? '').trim();
      if (m.isNotEmpty) return m;
    }
    return "Kuch gadbad ho gayi. Thodi der baad dobara koshish karein.";
  }

  /// Razorpay se wallet mein paisa daalo.
  ///
  /// ⚠️ Yahan RAKAM nahi bhejte — jaan-boojh kar. Server khud Razorpay se
  /// poochta hai ki kitna paisa sach mein mila. Agar app rakam bhejta to
  /// wahi purani khaami rehti (app jhooth bol sakta hai).
  ///
  /// [orderId], [paymentId], [signature] Razorpay ke success wale jawab se
  /// aate hain (`PaymentSuccessResponse`).
  static Future<({bool ok, double amount, String? error})> topUp({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    try {
      final res = await _fn.httpsCallable('walletTopUp').call({
        'razorpay_order_id': orderId,
        'razorpay_payment_id': paymentId,
        'razorpay_signature': signature,
      });
      final data = Map<String, dynamic>.from(res.data as Map);
      return (ok: true, amount: (data['amount'] as num?)?.toDouble() ?? 0.0, error: null);
    } catch (e) {
      log("WalletService.topUp fail: $e");
      return (ok: false, amount: 0.0, error: _sandesh(e));
    }
  }

  /// Order ka paisa wallet se kaato.
  ///
  /// ⚠️ Rakam yahan bhi nahi bhejte — server ORDER par likhi rakam padhta hai.
  static Future<({bool ok, double amount, String? error})> spendForOrder(String orderId) async {
    try {
      final res = await _fn.httpsCallable('walletSpendForOrder').call({'orderId': orderId});
      final data = Map<String, dynamic>.from(res.data as Map);
      return (ok: true, amount: (data['amount'] as num?)?.toDouble() ?? 0.0, error: null);
    } catch (e) {
      log("WalletService.spendForOrder fail: $e");
      return (ok: false, amount: 0.0, error: _sandesh(e));
    }
  }

  /// Gift card bhunao (code + pin).
  static Future<({bool ok, double amount, String? error})> redeemGiftCard({
    required String giftCode,
    required String giftPin,
  }) async {
    try {
      final res = await _fn.httpsCallable('giftCardRedeem').call({
        'giftCode': giftCode,
        'giftPin': giftPin,
      });
      final data = Map<String, dynamic>.from(res.data as Map);
      return (ok: true, amount: (data['amount'] as num?)?.toDouble() ?? 0.0, error: null);
    } catch (e) {
      log("WalletService.redeemGiftCard fail: $e");
      return (ok: false, amount: 0.0, error: _sandesh(e));
    }
  }

  /// Wallet se gift card khareedo.
  ///
  /// Code aur PIN ab SERVER banata hai — pehle app `Random()` se banata tha,
  /// jo andaza lagane layak hota hai.
  static Future<({bool ok, String? giftCode, String? giftPin, String? error})> buyGiftCardWithWallet({
    required String giftCardId,
    required double amount,
  }) async {
    try {
      final res = await _fn.httpsCallable('giftCardBuyWithWallet').call({
        'giftCardId': giftCardId,
        'amount': amount,
      });
      final data = Map<String, dynamic>.from(res.data as Map);
      return (
        ok: true,
        giftCode: data['giftCode']?.toString(),
        giftPin: data['giftPin']?.toString(),
        error: null,
      );
    } catch (e) {
      log("WalletService.buyGiftCardWithWallet fail: $e");
      return (ok: false, giftCode: null, giftPin: null, error: _sandesh(e));
    }
  }

  /// Razorpay se gift card khareedo (12 Dec 2026).
  ///
  /// Pehle app khud `gift_purchases` mein likhta tha — rules use mana karte
  /// hain, isliye paisa katta tha aur card banta hi nahi tha. Ab server
  /// payment jaanch kar (rakam Razorpay se khud poochh kar) card banata hai.
  /// Net gaya aur dobara bulaya to wahi card lautata hai (`pehleHoChuka`).
  ///
  /// ⚠️ Rakam yahan bhi nahi bhejte — server Razorpay se poochhta hai.
  static Future<({bool ok, String? giftCode, String? giftPin, double amount, String? error})> buyGiftCardWithRazorpay({
    required String razorpayOrderId,
    required String razorpayPaymentId,
    required String razorpaySignature,
    required String giftCardId,
    String? message,
  }) async {
    try {
      final res = await _fn.httpsCallable('giftCardBuyWithRazorpay').call({
        'razorpay_order_id': razorpayOrderId,
        'razorpay_payment_id': razorpayPaymentId,
        'razorpay_signature': razorpaySignature,
        'giftCardId': giftCardId,
        if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
      });
      // Callable ka jawab andar se Map<Object?, Object?> hota hai — poora
      // seedha karne ke liye jsonDecode(jsonEncode(...)) (CLAUDE.md ka jaal).
      final Map<String, dynamic> data = Map<String, dynamic>.from(jsonDecode(jsonEncode(res.data)) as Map);
      if (data['success'] != true) {
        return (ok: false, giftCode: null, giftPin: null, amount: 0.0, error: "Gift card nahi ban paya.");
      }
      return (
        ok: true,
        giftCode: data['giftCode']?.toString(),
        giftPin: data['giftPin']?.toString(),
        amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
        error: null,
      );
    } catch (e) {
      debugPrint("WalletService.buyGiftCardWithRazorpay fail: $e");
      return (ok: false, giftCode: null, giftPin: null, amount: 0.0, error: _sandesh(e));
    }
  }
}
