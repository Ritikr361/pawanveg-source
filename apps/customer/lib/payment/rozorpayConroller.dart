import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';

import 'package:customer/models/payment_model/razorpay_model.dart';
import 'package:customer/payment/createRazorPayOrderModel.dart';

class RazorPayController {
  /// Razorpay ka order banwao — **Cloud Function se**.
  ///
  /// =========================================================================
  ///  PEHLE YE PANEL SE HOTA THA — aur wahi sabse badi rukawat thi
  ///
  ///  Pehle yahan se panel ko bulaya jaata tha:
  ///      POST ${Constant.globalUrl}payments/razorpay/createorder
  ///
  ///  App ka saara data Firestore mein hai — dukaan, menu, order, wallet, sab.
  ///  Panel ki zaroorat sirf isi EK kaam ke liye padti thi. Uska nateeja:
  ///
  ///    - Panel band ho (ya us PC ki bijli chali jaye) to payment BILKUL band
  ///    - Kisi ko APK dene se pehle chalta hua panel + domain + SSL chahiye
  ///    - Har mahine hosting ka kharcha
  ///
  ///  Ab wo kaam Cloud Function karta hai
  ///  (`firebase/functions/products/razorpayOrder.js`). App panel ko bulata hi
  ///  nahi — isliye `PANEL_URL` ka payment se ab koi lena-dena nahi.
  ///
  /// =========================================================================
  ///  SECRET PHONE TAK NAHI JAATA (ye pehle se tha, waisa hi hai)
  ///
  ///  Ek zamane mein yahan se "razorPaySecret" bhi bheja jaata tha, jo app
  ///  Firestore se padhta tha — yaani Razorpay ka SECRET har grahak ke phone
  ///  mein. Ab sirf rakam aur receipt jaate hain; key aur secret server ke
  ///  `.env` mein rehte hain.
  ///
  ///  (`razorpayKey` yaani key_id alag baat hai — wo public hoti hai aur
  ///   checkout ki screen par waise bhi dikhti hai.)
  ///
  /// =========================================================================
  ///  Pehchan ki jaanch ab apne aap hoti hai
  ///
  ///  Pehle app ko khud Firebase ka token nikaal kar `Authorization` header
  ///  mein bhejna padta tha, aur panel use PHP mein haath se kholta tha.
  ///  Callable function mein Firebase ye khud kar deta hai — token bhejna aur
  ///  jaanchna dono. Isliye wo saara code yahan se hat gaya.
  ///
  ///  `razorpayModel` ab is function ke andar istemaal nahi hota. Parameter
  ///  isliye rakha hai taaki bulane wali screen ka code waisa ka waisa chale
  ///  (checkout ko `razorpayKey` waise bhi chahiye hoti hai).
  Future<CreateRazorPayOrderModel?> createOrderRazorPay({required double amount, required RazorPayModel? razorpayModel}) async {
    final String orderId = DateTime.now().millisecondsSinceEpoch.toString();

    try {
      // Region wahi hona chahiye jahan function deploy hua hai (asia-south1),
      // warna call us-central1 par jaayegi aur "not found" milega.
      final callable = FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('razorpayCreateOrder');

      final result = await callable.call<Map<String, dynamic>>({
        // Razorpay rakam PAISON mein leta hai, isliye 100 se guna.
        //
        // Pehle yahan `amount.round() * 100` tha — pehle rupaye ko poora kiya
        // jaata tha, phir paison mein badla. Yaani ₹99.50 ka ₹99 ban jaata
        // tha aur 50 paise gir jaate the.
        'amount': (amount * 100).round(),
        'receipt_id': orderId,
        'currency': 'INR',
      });

      final data = result.data;
      if (data == null) return null;

      // ====================================================================
      //  JAWAB KO POORI TARAH SEEDHA KARO — 24 Aug 2026
      // --------------------------------------------------------------------
      //  Wahi sudhaar jo 23 Aug ko driver app mein laga tha.
      //
      //  `Map<String, dynamic>.from(data)` sirf UPAR ki parat badalta hai.
      //  Andar ka har map phir bhi `Map<Object?, Object?>` rehta hai, kyunki
      //  Cloud Function (callable) ka jawab aisa hi aata hai — `json.decode`
      //  jaisa `Map<String, dynamic>` NAHI.
      //
      //  Isi wajah se driver ka top-up do din toota raha:
      //      type '_Map<Object?, Object?>' is not a subtype of
      //      type 'Map<String, dynamic>'
      //  Error `catch` mein chala jaata tha, `null` lautta tha, aur user ko
      //  sirf "Something went wrong, please contact admin." dikhta tha.
      //
      //  encode + decode karne se har parat `json.decode` wale saaf type mein
      //  badal jaati hai. Ye tab shuru hua tha jab payment panel se hatakar
      //  Cloud Function par aaya — panel ka jawab `json.decode` se aata tha
      //  isliye ye dikkat kabhi dikhi hi nahi.
      // ====================================================================
      final saaf = jsonDecode(jsonEncode(data)) as Map<String, dynamic>;

      return CreateRazorPayOrderModel.fromJson(saaf);
    } on FirebaseFunctionsException catch (e) {
      // Server saaf wajah bhejta hai (login nahi hai, rakam galat hai,
      // Razorpay set nahi hai). Use nigalna nahi chahiye — warna grahak ko
      // sirf ghoomta hua loader dikhta hai aur kisi ko pata nahi chalta ki
      // hua kya.
      // ignore: avoid_print
      print('Razorpay order nahi bana: ${e.code} - ${e.message}');
      return null;
    } catch (e) {
      // ignore: avoid_print
      print('Razorpay order nahi bana: $e');
      return null;
    }
  }
}
