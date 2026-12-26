import 'package:flutter/material.dart';
import 'package:driver/guide/guide_core.dart';

// ============================================================================
//  Driver app ke saare guide — ek jagah (7 Oct 2026)
// ----------------------------------------------------------------------------
//  Har kadam: target (GuideTarget ki id), Hindi line (yahi aawaz banti hai),
//  English line (chhoti, neeche), aur aawaz ki file ka naam (`d_` se shuru).
//
//  ⚠️ `hi:` badlo to aawaz dobara banao:  python tool\guide_aawaz_banao.py
//     Ginti shabdon mein likho ("दो", "2" nahi) — TTS ank ulta-seedha bolta hai.
//  Jo target us waqt screen par nahi, wo kadam apne aap chhoot jaata hai.
// ============================================================================

class Guides {
  // ------------------------------------------------------------- login
  static const login = Guide(id: 'd_login', titleHi: 'लॉगिन', titleEn: 'Log in', icon: Icons.login_rounded, steps: [
    GuideStep(hi: 'नमस्ते! पवनवेज राइडर ऐप में आपका स्वागत है। मैं हर कदम पर आपकी मदद करूँगी।', en: 'Welcome! I will help you at every step.', audio: 'd_login_1'),
    GuideStep(target: 'login.mobile', hi: 'सबसे आसान — यहाँ दबाइए और अपने मोबाइल नंबर से लॉगिन कीजिए। ओटीपी आएगा।', en: 'Easiest: log in with your mobile number (OTP).', audio: 'd_login_2'),
    GuideStep(target: 'login.email', hi: 'ईमेल से खाता बना है तो यहाँ ईमेल और नीचे पासवर्ड डालिए, फिर लॉगिन दबाइए।', en: 'Or enter email and password, then Log in.', audio: 'd_login_3'),
    GuideStep(target: 'login.signup', hi: 'नए राइडर हैं? तो यहाँ साइन अप दबाइए।', en: 'New rider? Tap Sign up.', audio: 'd_login_4'),
  ]);

  static const phone = Guide(id: 'd_phone', titleHi: 'मोबाइल से लॉगिन', titleEn: 'Mobile login', icon: Icons.phone_android_rounded, steps: [
    GuideStep(target: 'phone.number', hi: 'अपना मोबाइल नंबर यहाँ लिखिए।', en: 'Enter your mobile number.', audio: 'd_phone_1'),
    GuideStep(target: 'phone.send', hi: 'फिर यह बटन दबाइए। आपके फ़ोन पर छह अंकों का कोड आएगा, वह डालिए।', en: 'Tap to get a 6-digit code, then enter it.', audio: 'd_phone_2'),
  ]);

  static const signup = Guide(id: 'd_signup', titleHi: 'खाता बनाइए', titleEn: 'Sign up', icon: Icons.person_add_alt_rounded, steps: [
    GuideStep(target: 'signup.name', hi: 'यहाँ अपना नाम लिखिए।', en: 'Write your name.', audio: 'd_signup_1'),
    // 25 Oct 2026: mobile se signup par email zaroori nahi
    GuideStep(target: 'signup.email', hi: 'ईमेल हो तो लिखिए। नहीं है तो खाली छोड़ दीजिए।', en: 'Email if you have one — or leave it empty.', audio: 'd_signup_2b'),
    GuideStep(target: 'signup.phone', hi: 'अपना मोबाइल नंबर डालिए — ऑर्डर की खबर इसी पर आएगी।', en: 'Your mobile — order alerts come here.', audio: 'd_signup_3'),
    GuideStep(target: 'signup.button', hi: 'सब भरकर साइन अप दबाइए। फिर अपने कागज़ अपलोड करने होंगे।', en: 'Tap Sign up. Then upload your documents.', audio: 'd_signup_4'),
  ]);

  // ------------------------------------------------------------- home
  // ------------------------------------------------------------- naya rider (8 Oct 2026)
  static const welcome = Guide(id: 'd_welcome', titleHi: 'स्वागत', titleEn: 'Welcome', icon: Icons.waving_hand_rounded, steps: [
    GuideStep(hi: 'नमस्ते! पवनवेज राइडर ऐप में आपका स्वागत है। अपने शहर में खाना पहुँचाइए और पैसे कमाइए।', en: 'Welcome! Deliver food in your city and earn.', audio: 'd_wel_1'),
    // 25 Oct 2026: kamai ka niyam (earnings.js AFFILIATE_HISSA)
    GuideStep(target: 'welcome.kamai', hi: 'हर ऑर्डर पर डिलीवरी चार्ज का नब्बे प्रतिशत और पूरी टिप आपकी। कैश वाले ऑर्डर में अपनी कमाई रखिए, बाकी पैसा ऐप के वॉलेट में पे बटन दबाकर ऑनलाइन जमा कीजिए।', en: '90% of delivery charge + full tip is yours. Pay the cash online from Wallet → Pay.', audio: 'd_wel_kamai2'),
    GuideStep(target: 'welcome.naya', hi: 'आप पहली बार आए हैं और राइडर बनना है? तो यह हरा बटन दबाइए।', en: 'New here? Tap this green button to become a rider.', audio: 'd_wel_2'),
    GuideStep(target: 'welcome.purana', hi: 'आप पहले से पवनवेज के राइडर हैं? तो यह बटन दबाकर लॉगिन कीजिए।', en: 'Already a rider? Log in here.', audio: 'd_wel_3'),
  ]);

  static const registration = Guide(id: 'd_registration', titleHi: 'रजिस्ट्रेशन', titleEn: 'Registration', icon: Icons.checklist_rounded, steps: [
    GuideStep(hi: 'बधाई हो, आपका खाता बन गया! अब ये कुछ कदम पूरे कीजिए। हर कदम पूरा होने पर हरा निशान लग जाएगा।', en: 'Your account is ready. Complete these steps — each gets a green tick.', audio: 'd_reg_1'),
    GuideStep(target: 'reg.shop', hi: 'सबसे पहले यहाँ दबाइए और बताइए कि आपकी गाड़ी कौन सी है और उसका नंबर क्या है। यह ज़रूरी है।', en: 'First, add your vehicle and its number. Required.', audio: 'd_reg_2'),
    GuideStep(target: 'reg.docs', hi: 'यहाँ ड्राइविंग लाइसेंस और आर सी की फोटो डालिए। अभी नहीं हैं तो बाद में भी डाल सकते हैं।', en: 'Upload your driving licence and RC — or do it later.', audio: 'd_reg_3'),
    GuideStep(target: 'reg.bank', hi: 'कमाई पाने के लिए बैंक खाता यहाँ जोड़िए। यह भी बाद में हो सकता है।', en: 'Add your bank account to get paid — can be done later.', audio: 'd_reg_4'),
    GuideStep(target: 'reg.submit', hi: 'सब हो जाए तो यह बटन दबाइए। हमारी टीम जाँच करके आपको फ़ोन करेगी।', en: 'Then tap Submit. Our team will check and call you.', audio: 'd_reg_5'),
  ]);

  static const kharcha = Guide(id: 'd_kharcha', titleHi: 'कंपनी का खर्चा', titleEn: 'Company expense', icon: Icons.receipt_long_rounded, steps: [
    GuideStep(target: 'kharcha.rakam', hi: 'यहाँ लिखिए कि कंपनी के काम में कितने रुपये दिए।', en: 'Write the amount you paid.', audio: 'd_kh_1'),
    GuideStep(target: 'kharcha.note', hi: 'यहाँ लिखिए कि पैसे किसको और किस काम के लिए दिए — जैसे दुकान का नाम और ऑर्डर नंबर।', en: 'Write who you paid and why.', audio: 'd_kh_2'),
    GuideStep(target: 'kharcha.photo', hi: 'पर्ची या बिल हो तो उसकी फोटो भी डाल दीजिए। इससे मंज़ूरी जल्दी मिलती है।', en: 'Add a bill photo if you have one — approval is faster.', audio: 'd_kh_3'),
    GuideStep(target: 'kharcha.bhejo', hi: 'फिर यह बटन दबाइए। ऑफ़िस मंज़ूर करेगा तो रकम वॉलेट में जुड़ेगी। मना करेगा तो वॉलेट जैसा है वैसा रहेगा।', en: 'Send. Approved = added to wallet. Rejected = no change.', audio: 'd_kh_4'),
    GuideStep(target: 'kharcha.list', hi: 'आपकी सारी रिक्वेस्ट यहाँ दिखेंगी — पेंडिंग, मंज़ूर या मना।', en: 'All your requests and their status.', audio: 'd_kh_5'),
  ]);

  static const vehicle = Guide(id: 'd_vehicle', titleHi: 'गाड़ी', titleEn: 'Vehicle', icon: Icons.two_wheeler_rounded, steps: [
    GuideStep(target: 'veh.prakar', hi: 'आप कौन सी गाड़ी से डिलीवरी करेंगे — बाइक, स्कूटर या साइकिल — उस पर दबाइए।', en: 'Tap the vehicle you will use.', audio: 'd_veh_1'),
    GuideStep(target: 'veh.number', hi: 'यहाँ गाड़ी का नंबर लिखिए, जैसा नंबर प्लेट पर लिखा है। साइकिल हो तो खाली छोड़ दीजिए।', en: 'Write the number from your number plate. Leave empty for a cycle.', audio: 'd_veh_2'),
    GuideStep(target: 'veh.save', hi: 'फिर सेव दबाइए।', en: 'Then tap Save.', audio: 'd_veh_3'),
  ]);

  static const avedanJaanch = Guide(id: 'd_avedan_jaanch', titleHi: 'जाँच चल रही है', titleEn: 'Under review', icon: Icons.hourglass_top_rounded, steps: [
    GuideStep(hi: 'आपका आवेदन हमें मिल गया है। हमारी टीम चौबीस घंटे में आपको फ़ोन करेगी। मंज़ूरी मिलते ही ऐप अपने आप खुल जाएगा।', en: 'Application received. We will call you within 24 hours.', audio: 'd_jaanch_1'),
    GuideStep(target: 'jaanch.call', hi: 'कोई भी सवाल हो तो यह बटन दबाकर हमें सीधे फ़ोन कीजिए।', en: 'Any question? Call us directly.', audio: 'd_jaanch_2'),
    GuideStep(target: 'jaanch.edit', hi: 'कुछ बदलना या कागज़ जोड़ना हो तो यहाँ दबाइए।', en: 'Change details or add documents here.', audio: 'd_jaanch_3'),
  ]);

  static const home = Guide(id: 'd_home', titleHi: 'होम', titleEn: 'Home', icon: Icons.home_rounded, steps: [
    GuideStep(hi: 'यह आपका मुख्य पन्ना है। नया ऑर्डर आने पर यहीं दिखेगा और घंटी बजेगी।', en: 'Your main page. New orders appear here with a ring.', audio: 'd_home_1'),
    // 16 Oct 2026: online ka switch ab home par upar hai (pehle menu mein tha)
    GuideStep(target: 'home.online', hi: 'ऊपर यह हरा बटन दबाकर ऑनलाइन होइए — तभी आपको ऑर्डर मिलेंगे।', en: 'Tap this to go online — only then you get orders.', audio: 'd_home_online'),
    GuideStep(target: 'dash.menu', hi: 'बाकी सब — ऑर्डर, कमाई, पैसा निकालना — यहाँ मेन्यू में है।', en: 'Everything else — orders, earnings, payouts — is in this menu.', audio: 'd_home_2'),
    GuideStep(target: 'home.viewStatus', hi: 'अभी आपके कागज़ जाँच में हैं। यहाँ दबाकर देखिए क्या बाकी है।', en: 'Documents pending — tap to see what is left.', audio: 'd_home_3'),
    // Naqli order ka poora safar (8 Oct 2026) — asli order na ho to bhi driver
    // ek baar mein samajh le: order aana -> dukaan -> uthana -> dena.
    GuideStep(target: 'demo.card', demo: 'naya', ghanti: true, hi: 'सुनिए, नया ऑर्डर आने पर ऐसे घंटी बजती है! ऊपर दुकान, नीचे ग्राहक का पता। यह सिर्फ़ नमूना है।', en: 'This is how a new order arrives (demo only).', audio: 'dd_1'),
    GuideStep(target: 'demo.kamai', demo: 'naya', hi: 'यहाँ दिखता है कि कितनी दूर जाना है और इस ऑर्डर में आपकी कितनी कमाई होगी।', en: 'Distance and your earning for this order.', audio: 'dd_2'),
    GuideStep(target: 'demo.accept', demo: 'naya', hi: 'ऑर्डर आए तो हरा एक्सेप्ट दबाइए। जल्दी दबाइए — वरना ऑर्डर दूसरे राइडर को चला जाएगा।', en: 'Tap Accept quickly, or the order goes to another rider.', audio: 'd_home_4'),
    GuideStep(target: 'demo.reject', demo: 'naya', hi: 'नहीं जा सकते तो रिजेक्ट दबाइए।', en: 'Can\'t go? Tap Reject.', audio: 'd_home_5'),
    GuideStep(target: 'demo.raasta', demo: 'dukaan', hi: 'एक्सेप्ट के बाद पहले दुकान जाइए। रास्ता देखने के लिए यहाँ दबाइए — नक्शा खुल जाएगा।', en: 'After Accept, go to the shop. Tap for directions.', audio: 'dd_3'),
    GuideStep(target: 'demo.callDukaan', demo: 'dukaan', hi: 'दुकान वाले से बात करनी हो तो यहाँ फ़ोन दबाइए।', en: 'Call the shop here.', audio: 'd_home_6'),
    GuideStep(target: 'demo.callGrahak', demo: 'dukaan', hi: 'ग्राहक को फ़ोन करना हो — जैसे पता पूछना हो — तो यहाँ दबाइए।', en: 'Call the customer here, e.g. to ask the address.', audio: 'd_home_7'),
    GuideStep(target: 'demo.aage', demo: 'dukaan', hi: 'दुकान पहुँचकर यह बटन दबाइए।', en: 'At the shop, tap this button.', audio: 'dd_4'),
    GuideStep(target: 'demo.items', demo: 'pickup', hi: 'दुकान से खाना लेते समय यह लिस्ट मिलाइए — हर चीज़ गिन लीजिए।', en: 'Check every item against this list.', audio: 'dd_5'),
    GuideStep(target: 'demo.pickupTick', demo: 'pickup', hi: 'सब सही है तो यहाँ टिक लगाइए।', en: 'All correct? Tick here.', audio: 'd_pickup_2'),
    GuideStep(target: 'demo.pickedUp', demo: 'pickup', hi: 'फिर यह बटन दबाइए। ग्राहक को खबर जाएगी कि खाना रास्ते में है।', en: 'Then tap this. The customer is told the food is on the way.', audio: 'd_pickup_3'),
    GuideStep(target: 'demo.cash', demo: 'deliver', hi: 'ग्राहक के घर पहुँचकर देखिए — कैश वाले ऑर्डर में यहाँ लिखा होता है कि कितने पैसे लेने हैं।', en: 'For cash orders, this is the amount to collect.', audio: 'dd_6'),
    GuideStep(target: 'demo.qr', demo: 'deliver', hi: 'ग्राहक ऑनलाइन देना चाहे तो यहाँ दबाइए — क्यूआर कोड खुलेगा, ग्राहक स्कैन करके पैसे देगा।', en: 'Customer wants to pay online? Show the QR code.', audio: 'dd_7'),
    GuideStep(target: 'demo.deliverTick', demo: 'deliver', hi: 'खाना दे दिया और पैसे ले लिए, तो यहाँ टिक लगाइए।', en: 'Food given and cash collected? Tick here.', audio: 'd_deliver_3'),
    GuideStep(target: 'demo.delivered', demo: 'deliver', hi: 'आख़िर में यह बटन दबाइए। ऑर्डर पूरा — और आपकी कमाई वॉलेट में जुड़ जाएगी।', en: 'Tap to complete the order. Your earning is added to the wallet.', audio: 'dd_8'),
    GuideStep(target: 'dash.help', hi: 'किसी भी पन्ने पर यह सवाल वाला बटन दबाइए — मैं फिर से समझाऊँगी।', en: 'Tap ? on any page to hear the help again.', audio: 'd_home_10'),
  ]);

  static const drawer = Guide(id: 'd_drawer', titleHi: 'मेन्यू', titleEn: 'Menu', icon: Icons.menu_rounded, steps: [
    GuideStep(target: 'drawer.online', hi: 'यह सबसे ज़रूरी बटन है। चालू करते ही आप ऑनलाइन — ऑर्डर आने लगेंगे। काम ख़त्म हो तो बंद कर दीजिए।', en: 'Most important: switch on to go online and get orders. Off when done.', audio: 'd_drawer_1'),
    GuideStep(target: 'drawer.Orders', hi: 'आपके पुराने और चल रहे ऑर्डर यहाँ हैं।', en: 'Your past and current orders.', audio: 'd_drawer_2'),
    GuideStep(target: 'drawer.Wallet', hi: 'कमाई और नकद का हिसाब यहाँ है।', en: 'Earnings and cash account.', audio: 'd_drawer_3'),
    GuideStep(target: 'drawer.Withdrawal Method', hi: 'पैसे पाने के लिए अपना बैंक खाता यहाँ जोड़िए।', en: 'Add your bank account to get paid.', audio: 'd_drawer_4'),
    GuideStep(target: 'drawer.Document Verification', hi: 'लाइसेंस और आधार जैसे कागज़ यहाँ अपलोड कीजिए।', en: 'Upload licence, ID and other documents.', audio: 'd_drawer_5'),
    GuideStep(target: 'drawer.Help & Support', hi: 'कोई दिक्कत हो तो यहाँ से हमारी टीम से बात कीजिए।', en: 'Any problem? Chat with our team.', audio: 'd_drawer_6'),
    GuideStep(target: 'drawer.seekhiye', hi: 'सारे गाइड फिर से सुनने हों तो यहाँ दबाइए।', en: 'Hear all guides again from here.', audio: 'd_drawer_7'),
  ]);

  // ------------------------------------------------------------- order flow
  static const pickup = Guide(id: 'd_pickup', titleHi: 'खाना उठाइए', titleEn: 'Pick up', icon: Icons.shopping_bag_outlined, steps: [
    GuideStep(hi: 'दुकान से खाना लेते समय सारी चीज़ें गिन लीजिए — ऊपर लिस्ट में देखिए।', en: 'At the shop, check all items against this list.', audio: 'd_pickup_1'),
    GuideStep(target: 'pickup.confirm', hi: 'सब सही है तो यहाँ टिक लगाइए।', en: 'All correct? Tick here.', audio: 'd_pickup_2'),
    GuideStep(target: 'pickup.button', hi: 'फिर यह बटन दबाइए। ग्राहक को खबर जाएगी कि खाना रास्ते में है।', en: 'Then tap this. The customer is told the food is on the way.', audio: 'd_pickup_3'),
  ]);

  static const deliver = Guide(id: 'd_deliver', titleHi: 'खाना दीजिए', titleEn: 'Deliver', icon: Icons.delivery_dining_rounded, steps: [
    GuideStep(target: 'deliver.call', hi: 'ग्राहक का घर न मिले तो यहाँ से फ़ोन कीजिए।', en: 'Can\'t find the house? Call the customer here.', audio: 'd_deliver_1'),
    GuideStep(target: 'deliver.qr', hi: 'कैश वाले ऑर्डर में ग्राहक ऑनलाइन देना चाहे, तो यहाँ दबाइए — क्यूआर कोड खुलेगा, ग्राहक स्कैन करके पैसे देगा।', en: 'Customer wants to pay online? Show this QR code.', audio: 'd_deliver_2'),
    GuideStep(target: 'deliver.confirm', hi: 'खाना दे दिया और पैसे ले लिए, तो यहाँ टिक लगाइए।', en: 'Food given and cash collected? Tick here.', audio: 'd_deliver_3'),
    GuideStep(target: 'deliver.button', hi: 'आख़िर में यह बटन दबाइए। ऑर्डर पूरा हो जाएगा।', en: 'Tap this to complete the order.', audio: 'd_deliver_4'),
  ]);

  static const doorQr = Guide(id: 'd_door_qr', titleHi: 'क्यूआर से पैसे', titleEn: 'QR payment', icon: Icons.qr_code_2_rounded, steps: [
    GuideStep(hi: 'ग्राहक को यह क्यूआर कोड दिखाइए। वह किसी भी यूपीआई ऐप से स्कैन करके पैसे देगा।', en: 'Show this QR. The customer pays with any UPI app.', audio: 'd_qr_1'),
    GuideStep(hi: 'पैसे आते ही यहाँ हरा निशान आ जाएगा। तब ग्राहक से नकद मत लीजिए।', en: 'A green tick appears when paid. Then don\'t take cash.', audio: 'd_qr_2'),
  ]);

  static const orders = Guide(id: 'd_orders', titleHi: 'मेरे ऑर्डर', titleEn: 'My orders', icon: Icons.receipt_long_rounded, steps: [
    GuideStep(hi: 'यहाँ आपके सारे ऑर्डर हैं। किसी पर दबाकर पूरा बिल देखिए।', en: 'All your orders. Tap one to see the full bill.', audio: 'd_orders_1'),
  ]);

  // ------------------------------------------------------------- money
  static const wallet = Guide(id: 'd_wallet', titleHi: 'कमाई', titleEn: 'Wallet', icon: Icons.account_balance_wallet_rounded, steps: [
    // Naqli wallet (8 Oct 2026) — hisaab earnings.js jaisa: COD par
    // (kamai - grahak ka total), online/QR par sirf kamai, shaam ko wallet 0.
    GuideStep(target: 'demo.card', demo: 'wallet', hi: 'आइए समझें वॉलेट कैसे चलता है। यह एक नमूना है।', en: 'How the wallet works — an example.', audio: 'dw_1'),
    GuideStep(target: 'demo.wCash', demo: 'wallet', hi: 'कैश वाले ऑर्डर में ग्राहक से लिया पैसा कंपनी का होता है, इसलिए वह वॉलेट में माइनस में लिखा जाता है।', en: 'Cash collected is company money, so it shows as minus.', audio: 'dw_2'),
    GuideStep(target: 'demo.wKamai', demo: 'wallet', hi: 'हर ऑर्डर की आपकी कमाई प्लस में जुड़ती है। क्यूआर या ऑनलाइन वाले ऑर्डर में सिर्फ़ कमाई जुड़ती है, क्योंकि पैसा सीधे कंपनी को गया। तनख्वाह वाले राइडर की कमाई तनख्वाह में मिलती है।', en: 'Your earning is added as plus. Salary riders get it in their salary.', audio: 'dw_3'),
    GuideStep(target: 'demo.wBaki', demo: 'wallet', hi: 'माइनस का मतलब — इतने रुपये आपको कंपनी को देने हैं। प्लस का मतलब — कंपनी आपको देगी।', en: 'Minus = you owe the company. Plus = the company owes you.', audio: 'dw_4'),
    GuideStep(target: 'demo.wHisaab', demo: 'wallet', hi: 'वॉलेट माइनस में हो तो ऊपर पे बटन दबाकर ऑनलाइन जमा कीजिए। ऑफ़िस आने की ज़रूरत नहीं — वॉलेट वापस शून्य हो जाएगा।', en: 'Wallet in minus? Tap Pay and pay online — no need to visit the office.', audio: 'dw_5b'),
    GuideStep(target: 'wallet.tabs', hi: 'यहाँ हर ऑर्डर का हिसाब अलग-अलग दिखता है।', en: 'Every transaction is listed here.', audio: 'd_wallet_2'),
    GuideStep(target: 'wallet.withdraw', hi: 'पैसे अपने बैंक में मँगाने हों तो यहाँ दबाइए। पहले बैंक जोड़ना ज़रूरी है।', en: 'Withdraw to your bank (add bank first).', audio: 'd_wallet_3'),
    GuideStep(target: 'wallet.kharcha', hi: 'कंपनी के काम में अपने पास का कैश दिया — जैसे दुकान को पैसे दिए — तो यहाँ दबाकर बताइए। ऑफ़िस मंज़ूर करेगा तो वह रकम आपके वॉलेट में जुड़ जाएगी।', en: 'Paid cash for company work? Add it here — it is added to your wallet after approval.', audio: 'd_wallet_5'),
  ]);

  static const withdraw = Guide(id: 'd_withdraw', titleHi: 'बैंक जोड़िए', titleEn: 'Add bank', icon: Icons.account_balance_rounded, steps: [
    GuideStep(target: 'bank.setup', hi: 'यहाँ दबाकर बैंक का नाम, खाता नंबर और आई एफ़ एस सी भरिए।', en: 'Tap to fill bank name, account number and IFSC.', audio: 'd_bank_1'),
  ]);

  static const documents = Guide(id: 'd_documents', titleHi: 'कागज़', titleEn: 'Documents', icon: Icons.verified_user_outlined, steps: [
    GuideStep(hi: 'ऑर्डर पाने से पहले कुछ कागज़ों की फोटो चाहिए — जैसे ड्राइविंग लाइसेंस और आधार।', en: 'Upload documents like driving licence and ID before getting orders.', audio: 'd_doc_1'),
    GuideStep(target: 'doc.item0', hi: 'हर कागज़ पर दबाइए, आगे और पीछे की फोटो लीजिए, और अपलोड दबाइए।', en: 'Tap each, take front and back photos, then Upload.', audio: 'd_doc_2'),
  ]);

  static const help = Guide(id: 'd_help', titleHi: 'मदद', titleEn: 'Help', icon: Icons.support_agent_rounded, steps: [
    GuideStep(target: 'help.msg', hi: 'अपनी बात यहाँ लिखिए और भेजिए — हमारी टीम जवाब देगी।', en: 'Type your message and send — our team will reply.', audio: 'd_help_1'),
  ]);

  /// Dashboard ke body ke hisaab se guide (drawerIndex). Kagaz baaki ho to
  /// 4 = documents aur baaki ek aage khisakte hain (dash_board_screen.dart).
  static Guide dashKa(int i, bool kagazBaaki) {
    if (i == 1) return orders;
    if (i == 2) return wallet;
    if (i == 3) return withdraw;
    if (kagazBaaki && i == 4) return documents;
    if ((kagazBaaki && i == 7) || (!kagazBaaki && i == 6)) return help;
    return home;
  }

  /// "सीखिए" list — is kram mein.
  static const sab = <Guide>[home, drawer, pickup, deliver, doorQr, orders, wallet, withdraw, documents, help, login, phone, signup, welcome, registration, vehicle, avedanJaanch, kharcha];
}
