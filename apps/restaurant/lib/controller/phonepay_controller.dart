import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/models/payment_model/phonepe_model.dart';

/// PhonePe — Pawanveg par band hai (25 Aug 2026)
///
/// **Kyun hataya:** Play Store ne chetavni di — *"Your app could crash on 16 KB
/// devices"*. `phonepe_payment_sdk` apne saath chaar purani native library
/// laata hai (`libnatdet`, `libseon`, `libseon2`, `libtoolChecker`) jo naye
/// 16 KB page wale Android phone ke hisaab se bani hi nahi hain.
///
/// **Aur wo kaam bhi nahi kar raha tha:** live Firestore par
/// `settings/phonePeSettings` document **hai hi nahi**, aur purane code mein
/// `appSchema` "poolmate" likha tha — kisi doosri hi app ka naam, jo CodeCanyon
/// ke demo se chala aa raha tha.
///
/// Pawanveg par paisa **sirf Razorpay** se aata hai.
///
/// Screen ka code jaisa tha waisa hi hai — usme PhonePe ka button `enable` flag
/// par chhupa rehta hai. Ye class sirf isliye zinda hai taaki wo code bina toote
/// chalta rahe. Wahi safai grahak app mein bhi ho chuki hai.
class PhonePePaymentService {
  static bool isSucess = false;

  static PhonePe phonePe = PhonePe();

  static Future<void> payNow({required int amountInPaise}) async {
    isSucess = false;
    ShowToastDialog.showToast("PhonePe is not available right now");
  }
}
