import 'package:flutter/material.dart';
import 'package:customer/guide/guide_core.dart';

// ============================================================================
//  Grahak app ke guide — 7 Oct 2026
// ----------------------------------------------------------------------------
//  Dukaan app jaisa hi dhaancha. Grahak ke guide jaan-boojh kar CHHOTE hain
//  (2-5 kadam) — lambi tour se grahak chidh jaata hai aur order chhod deta hai.
//
//  ⚠️ `hi:` badlo to aawaz dobara banao: python tool\guide_aawaz_banao.py
//     Ginti shabdon mein ("तीन", "3" nahi). `audio:` naam `g_` se shuru, alag-alag.
// ============================================================================

class Guides {
  // ------------------------------------------------------------- login
  static const login = Guide(id: 'login', titleHi: 'लॉगिन', titleEn: 'Log in', icon: Icons.login_rounded, steps: [
    GuideStep(hi: 'नमस्ते! पवनवेज में आपका स्वागत है। मैं आपको खाना मँगाना सिखाऊँगी।', en: 'Welcome to PawanVeg! I will show you how to order.', audio: 'g_login_1'),
    GuideStep(target: 'login.mobile', hi: 'सबसे आसान — यहाँ दबाइए और अपने मोबाइल नंबर से लॉगिन कीजिए।', en: 'Easiest: log in with your mobile number.', audio: 'g_login_2'),
    // 15 Oct 2026: email/password screen se hataya — teesra kadam (g_login_3) bhi hata.
    // Google wale kadam ke liye nayi aawaz banani ho to tool/guide_aawaz_banao.py
  ]);

  static const phone = Guide(id: 'phone', titleHi: 'मोबाइल नंबर', titleEn: 'Mobile number', icon: Icons.phone_iphone_rounded, steps: [
    GuideStep(target: 'phone.field', hi: 'अपना दस अंक का मोबाइल नंबर डालिए।', en: 'Enter your 10-digit mobile number.', audio: 'g_phone_1'),
    GuideStep(target: 'phone.otp', hi: 'फिर यहाँ दबाइए। आपके फ़ोन पर एक ओटीपी नंबर आएगा।', en: 'Tap here — you will get an OTP.', audio: 'g_phone_2'),
  ]);

  static const otp = Guide(id: 'otp', titleHi: 'ओटीपी', titleEn: 'OTP', icon: Icons.sms_outlined, steps: [
    GuideStep(target: 'otp.pin', hi: 'मैसेज में आया छह अंक का नंबर यहाँ डालिए।', en: 'Type the 6-digit code from the SMS.', audio: 'g_otp_1'),
    GuideStep(target: 'otp.ok', hi: 'फिर यह बटन दबाइए।', en: 'Then tap this button.', audio: 'g_otp_2'),
  ]);

  static const signup = Guide(id: 'signup', titleHi: 'खाता बनाइए', titleEn: 'Sign up', icon: Icons.person_add_alt_rounded, steps: [
    GuideStep(target: 'signup.name', hi: 'अपना नाम लिखिए।', en: 'Write your name.', audio: 'g_signup_1'),
    GuideStep(target: 'signup.phone', hi: 'अपना मोबाइल नंबर — ऑर्डर की खबर इसी पर आएगी।', en: 'Your mobile number — order updates come here.', audio: 'g_signup_2'),
    GuideStep(target: 'signup.button', hi: 'फिर यह बटन दबाइए। बस, खाता बन गया।', en: 'Tap this. Your account is ready.', audio: 'g_signup_3'),
  ]);

  static const location = Guide(id: 'location', titleHi: 'आपकी जगह', titleEn: 'Your location', icon: Icons.location_on_outlined, steps: [
    GuideStep(target: 'loc.current', hi: 'यहाँ दबाइए और लोकेशन चालू कीजिए — ऐप आपकी अभी की जगह ले लेगा, ताकि पास की दुकानें दिखें।', en: 'Tap to turn on location and see nearby shops.', audio: 'g_loc_1'),
  ]);

  // ------------------------------------------------------------- home
  static const home = Guide(id: 'home', titleHi: 'होम', titleEn: 'Home', icon: Icons.home_rounded, steps: [
    GuideStep(hi: 'यहाँ आपके पास की सारी दुकानें हैं। चलिए खाना मँगाना सीखते हैं।', en: 'All nearby shops are here. Let\'s learn to order.', audio: 'g_home_1'),
    GuideStep(target: 'home.address', hi: 'ऐप आपकी अभी की जगह अपने आप लेता है — खाना यहीं आएगा।', en: 'The app uses your current location — food comes here.', audio: 'g_home_2'),
    GuideStep(target: 'home.search', hi: 'कोई खास चीज़ चाहिए? यहाँ उसका नाम लिखकर खोजिए — जैसे पनीर या पिज़्ज़ा।', en: 'Search any dish or shop here.', audio: 'g_home_3'),
    GuideStep(target: 'home.category', hi: 'या यहाँ से चुनिए — मिठाई, थाली, फ़ास्ट फ़ूड।', en: 'Or choose a category.', audio: 'g_home_4'),
    GuideStep(target: 'home.dukaan0', hi: 'किसी भी दुकान पर दबाइए, उसका मेन्यू खुल जाएगा।', en: 'Tap any shop to open its menu.', audio: 'g_home_5'),
    GuideStep(target: 'nav.Orders', hi: 'आपके ऑर्डर यहाँ दिखेंगे — खाना कहाँ तक पहुँचा, सब।', en: 'Your orders and their status are here.', audio: 'g_home_6'),
    GuideStep(hi: 'कहीं भी अटकें तो ऊपर सवाल के निशान वाला बटन दबाइए — मैं फिर समझाऊँगी।', en: 'Stuck anywhere? Tap the ? button.', audio: 'g_home_7'),
  ]);

  static const dukaan = Guide(id: 'dukaan', titleHi: 'दुकान का मेन्यू', titleEn: 'Shop menu', icon: Icons.restaurant_menu_rounded, steps: [
    GuideStep(target: 'menu.add0', hi: 'जो चीज़ चाहिए, उसके सामने ऐड दबाइए। ज़्यादा चाहिए तो प्लस दबाते जाइए।', en: 'Tap Add on what you want; + for more.', audio: 'g_dukaan_1'),
    GuideStep(target: 'menu.search', hi: 'मेन्यू में कोई चीज़ ढूँढनी हो तो यहाँ लिखिए।', en: 'Search the menu here.', audio: 'g_dukaan_2'),
    GuideStep(target: 'menu.cart', hi: 'सब चुन लिया? नीचे यह बटन दबाकर कार्ट देखिए।', en: 'Done? Tap View Cart below.', audio: 'g_dukaan_3'),
  ]);

  static const cart = Guide(id: 'cart', titleHi: 'कार्ट और पेमेंट', titleEn: 'Cart & payment', icon: Icons.shopping_cart_outlined, steps: [
    GuideStep(target: 'cart.address', hi: 'खाना आपकी अभी की जगह पर आएगा। नीचे मकान नंबर या पास की कोई पहचान लिख दीजिए, ताकि ड्राइवर आसानी से पहुँचे।', en: 'Food comes to your current location. Add your house number or a landmark below.', audio: 'g_cart_1'),
    GuideStep(target: 'cart.coupon', hi: 'कोई छूट वाला कूपन हो तो यहाँ लगाइए।', en: 'Apply a coupon here.', audio: 'g_cart_2'),
    GuideStep(target: 'cart.bill', hi: 'यह आपका पूरा बिल है — इतने पैसे देने होंगे।', en: 'This is your total bill.', audio: 'g_cart_3'),
    GuideStep(target: 'cart.payment', hi: 'पैसे कैसे देंगे, यहाँ चुनिए — नकद यानी कैश ऑन डिलीवरी, या ऑनलाइन।', en: 'Choose how to pay: cash on delivery or online.', audio: 'g_cart_4'),
    GuideStep(target: 'cart.pay', hi: 'आख़िर में यह बटन दबाइए — आपका ऑर्डर दुकान को चला जाएगा।', en: 'Tap this to place your order.', audio: 'g_cart_5'),
  ]);

  // ------------------------------------------------------------- orders
  static const orders = Guide(id: 'orders', titleHi: 'मेरे ऑर्डर', titleEn: 'My orders', icon: Icons.receipt_long_rounded, steps: [
    GuideStep(hi: 'यहाँ आपके सारे ऑर्डर हैं — चल रहे, पूरे हुए और रद्द।', en: 'All your orders are here.', audio: 'g_orders_1'),
    GuideStep(target: 'orders.track0', hi: 'खाना निकल गया हो तो यहाँ दबाइए — नक्शे पर दिखेगा कि राइडर कहाँ है।', en: 'Track the rider on the map here.', audio: 'g_orders_2'),
    GuideStep(target: 'orders.details0', hi: 'ऑर्डर का पूरा बिल देखना हो तो यहाँ दबाइए।', en: 'Tap to see the full order.', audio: 'g_orders_3'),
  ]);

  static const orderDetails = Guide(id: 'order_details', titleHi: 'ऑर्डर की जानकारी', titleEn: 'Order details', icon: Icons.info_outline_rounded, steps: [
    GuideStep(target: 'odet.track', hi: 'राइडर कहाँ है, यहाँ से देखिए।', en: 'See where the rider is.', audio: 'g_odet_1'),
    GuideStep(target: 'odet.cancel', hi: 'ऑर्डर रद्द करना हो तो यहाँ दबाइए — दुकान के मानने से पहले ही रद्द होता है।', en: 'Cancel here, before the shop accepts.', audio: 'g_odet_2'),
  ]);

  // ------------------------------------------------------------- baaki
  static const address = Guide(id: 'address', titleHi: 'पता', titleEn: 'Address', icon: Icons.home_work_outlined, steps: [
    GuideStep(hi: 'यहाँ अपने घर या दफ़्तर का पता जोड़िए। मकान नंबर और पास की कोई पहचान ज़रूर लिखिए, ताकि राइडर आसानी से पहुँचे।', en: 'Add your address with house number and a landmark.', audio: 'g_address_1'),
  ]);

  static const wallet = Guide(id: 'wallet', titleHi: 'वॉलेट', titleEn: 'Wallet', icon: Icons.account_balance_wallet_outlined, steps: [
    GuideStep(hi: 'वॉलेट में पैसे रखिए — फिर हर ऑर्डर पर जल्दी पेमेंट होगा। लौटाए गए पैसे भी यहीं आते हैं।', en: 'Keep money in your wallet; refunds come here too.', audio: 'g_wallet_1'),
    GuideStep(target: 'wallet.topup', hi: 'पैसे डालने हों तो यहाँ दबाइए।', en: 'Tap to add money.', audio: 'g_wallet_2'),
  ]);

  static const profile = Guide(id: 'profile', titleHi: 'प्रोफ़ाइल', titleEn: 'Profile', icon: Icons.person_rounded, steps: [
    GuideStep(target: 'profile.Profile Information', hi: 'अपना नाम और नंबर यहाँ बदलिए।', en: 'Change your name and number.', audio: 'g_prof_1'),
    GuideStep(target: 'profile.Refer a Friend', hi: 'दोस्तों को बुलाइए — उनके पहले ऑर्डर पर आपको इनाम मिलेगा।', en: 'Invite friends and earn a reward.', audio: 'g_prof_2'),
    GuideStep(target: 'profile.Help & Support', hi: 'कोई भी दिक्कत हो तो यहाँ हमसे बात कीजिए।', en: 'Any problem? Talk to us here.', audio: 'g_prof_3'),
    GuideStep(target: 'profile.seekhiye', hi: 'सारे गाइड फिर से सुनने हों तो यहाँ दबाइए।', en: 'Hear all guides again here.', audio: 'g_prof_4'),
  ]);

  static const helpSupport = Guide(id: 'help_support', titleHi: 'मदद', titleEn: 'Help', icon: Icons.support_agent_rounded, steps: [
    GuideStep(target: 'help.msg', hi: 'अपनी बात यहाँ लिखकर भेजिए — हमारी टीम जवाब देगी।', en: 'Type your message and send it.', audio: 'g_help_1'),
  ]);

  /// "सीखिए" list — is kram mein.
  // `address` 13 Oct ko hataya — pata ab sirf GPS se aata hai, grahak chun nahi sakta.
  static const sab = <Guide>[home, dukaan, cart, orders, orderDetails, wallet, profile, helpSupport, location, login, phone, otp, signup];
}
