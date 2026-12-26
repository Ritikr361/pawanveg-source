import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/models/payment_model/phonepe_model.dart';

/// PhonePe — Pawanveg par band hai (25 Aug 2026)
///
/// **Kyun hataya:** Play Store ne 24 Aug 2026 ko chetavni di — *"Your app could
/// crash on 16 KB devices"*. Jaanch mein pata chala ki `phonepe_payment_sdk`
/// apne saath chaar purani native library laata hai (`libnatdet`, `libseon`,
/// `libseon2`, `libtoolChecker`) jo naye 16 KB page wale Android phone ke
/// hisaab se bani hi nahi hain.
///
/// **Aur wo kaam bhi nahi kar raha tha:**
/// - Live Firestore par `settings/phonePeSettings` document **hai hi nahi** —
///   yaani grahak ko PhonePe ka vikalp kabhi dikha hi nahi
/// - Purane code mein `appSchema` "poolmate" likha tha — kisi doosri hi app ka
///   naam, jo CodeCanyon ke demo se chala aa raha tha. Isse payment laut kar
///   app mein aata hi nahi
///
/// Pawanveg par paisa **sirf Razorpay** se aata hai (`settings/razorpaySettings`
/// mein wahi ek `isEnabled: true` hai), aur wo Cloud Function se chalta hai.
///
/// Screen ka code jaisa tha waisa hi hai — usme PhonePe ka button `enable`
/// flag par chhupa rehta hai. Ye class sirf isliye zinda hai taaki wo code
/// bina toote chalta rahe. Kabhi sach mein PhonePe chalu karna ho to yahan
/// asli SDK wapas laga dena (git itihaas mein purana code `8942286` se pehle
/// milega).
class PhonePePaymentService {
  static bool isSucess = false;

  static PhonePe phonePe = PhonePe();

  static Future<void> payNow({required int amountInPaise}) async {
    isSucess = false;
    ShowToastDialog.showToast("PhonePe is not available right now");
  }
}
