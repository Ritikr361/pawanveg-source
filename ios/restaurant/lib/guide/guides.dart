import 'package:flutter/material.dart';
import 'package:restaurant/guide/guide_core.dart';

// ============================================================================
//  Saare guide — ek jagah (7 Oct 2026)
// ----------------------------------------------------------------------------
//  Har kadam: target (GuideTarget ki id), Hindi line (yahi aawaz banti hai),
//  English line (chhoti, neeche), aur aawaz ki file ka naam.
//
//  ⚠️ `hi:` badlo to aawaz dobara banao:
//       python tool\guide_aawaz_banao.py
//     (sirf badli hui line banti hai). `hi` mein ginti shabdon mein likho —
//     "पाँच", "5" nahi — TTS ank ulta-seedha bolta hai.
//  ⚠️ `audio:` naam sirf a-z, 0-9, _ — aur har kadam ka alag.
//
//  Jo target us waqt screen par nahi (permission, khaali list, band feature),
//  wo kadam apne aap chhoot jaata hai.
// ============================================================================

class Guides {
  // ------------------------------------------------------------- login / signup
  static const login = Guide(id: 'login', titleHi: 'लॉगिन', titleEn: 'Log in', icon: Icons.login_rounded, steps: [
    GuideStep(hi: 'नमस्ते! पवनवेज दुकान ऐप में आपका स्वागत है। मैं आपको हर कदम पर मदद करूँगी।', en: 'Welcome! I will help you at every step.', audio: 'login_1'),
    GuideStep(target: 'login.mobile', hi: 'सबसे आसान तरीका — यहाँ दबाइए और अपने मोबाइल नंबर से लॉगिन कीजिए। ओटीपी आएगा।', en: 'Easiest: tap here and log in with your mobile number (OTP).', audio: 'login_2'),
    GuideStep(target: 'login.email', hi: 'अगर ईमेल से खाता बनाया है, तो यहाँ ईमेल और नीचे पासवर्ड डालिए।', en: 'Or enter your email and password here.', audio: 'login_3'),
    GuideStep(target: 'login.button', hi: 'फिर लॉगिन बटन दबाइए।', en: 'Then tap Login.', audio: 'login_4'),
    GuideStep(target: 'login.signup', hi: 'नई दुकान है और खाता नहीं बना? तो यहाँ साइन अप दबाइए।', en: 'New shop? Tap Sign up here.', audio: 'login_5'),
  ]);

  static const signup = Guide(id: 'signup', titleHi: 'खाता बनाइए', titleEn: 'Sign up', icon: Icons.person_add_alt_rounded, steps: [
    GuideStep(target: 'signup.name', hi: 'यहाँ अपना नाम लिखिए — पहला नाम और नीचे उपनाम।', en: 'Write your first and last name.', audio: 'signup_1'),
    GuideStep(target: 'signup.email', hi: 'अपना ईमेल लिखिए। ईमेल न हो तो किसी घरवाले का भी चलेगा।', en: 'Your email address.', audio: 'signup_2'),
    GuideStep(target: 'signup.phone', hi: 'अपना मोबाइल नंबर डालिए — ऑर्डर की खबर इसी पर आएगी।', en: 'Your mobile number — order alerts come here.', audio: 'signup_3'),
    GuideStep(target: 'signup.button', hi: 'सब भरने के बाद साइन अप दबाइए। उसके बाद अपनी दुकान की जानकारी जोड़नी होगी।', en: 'Tap Sign up. Next you will add your shop details.', audio: 'signup_4'),
  ]);

  // ------------------------------------------------------------- naya partner (8 Oct 2026)
  static const welcome = Guide(id: 'welcome', titleHi: 'स्वागत', titleEn: 'Welcome', icon: Icons.waving_hand_rounded, steps: [
    GuideStep(hi: 'नमस्ते! पवनवेज पार्टनर ऐप में आपका स्वागत है। इस ऐप से आपकी दुकान को आस-पास के ग्राहकों से ऑर्डर मिलेंगे।', en: 'Welcome! Get orders from customers near you.', audio: 'wel_1'),
    GuideStep(target: 'welcome.naya', hi: 'आप पहली बार आए हैं और अपनी दुकान जोड़नी है? तो यह हरा बटन दबाइए।', en: 'New here? Tap this green button to register your store.', audio: 'wel_2'),
    GuideStep(target: 'welcome.purana', hi: 'आपकी दुकान पहले से पवनवेज पर है? तो यह बटन दबाकर लॉगिन कीजिए।', en: 'Already a partner? Log in here.', audio: 'wel_3'),
  ]);

  static const registration = Guide(id: 'registration', titleHi: 'रजिस्ट्रेशन', titleEn: 'Registration', icon: Icons.checklist_rounded, steps: [
    GuideStep(hi: 'बधाई हो, आपका खाता बन गया! अब ये कुछ कदम पूरे कीजिए। हर कदम पूरा होने पर हरा निशान लग जाएगा।', en: 'Your account is ready. Complete these steps — each gets a green tick.', audio: 'reg_1'),
    GuideStep(target: 'reg.shop', hi: 'सबसे पहले यहाँ दबाइए और अपनी दुकान का नाम, फोटो, पता और खाने का प्रकार भरिए। यह ज़रूरी है।', en: 'First, add your store name, photo, address and food type. Required.', audio: 'reg_2'),
    GuideStep(target: 'reg.hours', hi: 'यहाँ दुकान खुलने और बंद होने का समय डालिए।', en: 'Set your opening hours here.', audio: 'reg_3'),
    GuideStep(target: 'reg.docs', hi: 'यहाँ एफ़ एस एस ए आई और पहचान पत्र की फोटो डालिए। अभी नहीं हैं तो बाद में भी डाल सकते हैं।', en: 'Upload FSSAI and ID proof — or do it later.', audio: 'reg_4'),
    GuideStep(target: 'reg.bank', hi: 'कमाई पाने के लिए बैंक खाता यहाँ जोड़िए। यह भी बाद में हो सकता है।', en: 'Add your bank account to get paid — can be done later.', audio: 'reg_5'),
    GuideStep(target: 'reg.submit', hi: 'सब हो जाए तो यह बटन दबाइए। हमारी टीम जाँच करके आपको फ़ोन करेगी और दुकान चालू कर देगी।', en: 'Then tap Submit. Our team will call you and start your store.', audio: 'reg_6'),
  ]);

  static const avedanJaanch = Guide(id: 'avedan_jaanch', titleHi: 'जाँच चल रही है', titleEn: 'Under review', icon: Icons.hourglass_top_rounded, steps: [
    GuideStep(hi: 'आपका आवेदन हमें मिल गया है। हमारी टीम चौबीस घंटे में आपको फ़ोन करेगी। मंज़ूरी मिलते ही ऐप अपने आप खुल जाएगा।', en: 'Application received. We will call you within 24 hours.', audio: 'jaanch_1'),
    GuideStep(target: 'jaanch.call', hi: 'कोई भी सवाल हो तो यह बटन दबाकर हमें सीधे फ़ोन कीजिए।', en: 'Any question? Call us directly.', audio: 'jaanch_2'),
    GuideStep(target: 'jaanch.edit', hi: 'कुछ बदलना या कागज़ जोड़ना हो तो यहाँ दबाइए।', en: 'Change details or add documents here.', audio: 'jaanch_3'),
  ]);

  // ------------------------------------------------------------- home / orders
  static const home = Guide(id: 'home', titleHi: 'होम — ऑर्डर', titleEn: 'Home — orders', icon: Icons.home_rounded, steps: [
    GuideStep(hi: 'यह आपकी दुकान का मुख्य पन्ना है। नए ऑर्डर यहीं आते हैं।', en: 'This is your main page. New orders arrive here.', audio: 'home_1'),
    GuideStep(target: 'home.khuli', hi: 'यह दुकान खुली या बंद करने का बटन है। हरा मतलब खुली — ग्राहक ऑर्डर कर सकते हैं। लाल मतलब बंद।', en: 'Shop open/closed switch. Green = open, red = closed.', audio: 'home_2'),
    GuideStep(hi: 'यहाँ ऑर्डर अलग-अलग हिस्सों में दिखते हैं — नए, माने हुए, पूरे हुए, और रद्द।', en: 'Orders by status: New, Accepted, Completed, Rejected, Cancelled.', audio: 'home_3'),
    // Naqli order (8 Oct 2026) — dukaan par asli order na ho to bhi dikhe ki
    // order kaisa aata hai aur kahan dabana hai. Card guide khud banata hai.
    GuideStep(target: 'demo.card', demo: true, ghanti: true, hi: 'सुनिए, ऐसे घंटी बजती है! नया ऑर्डर ऐसा दिखता है — ग्राहक का नाम, क्या-क्या मँगाया, और कुल पैसे। यह सिर्फ़ नमूना है।', en: 'This is how a new order looks (demo only).', audio: 'demo_1'),
    GuideStep(target: 'demo.items', demo: true, hi: 'यहाँ ऑर्डर की हर चीज़ है — कितनी, और कितने की। ध्यान से पढ़िए, फिर बनाइए।', en: 'Every item with quantity and price.', audio: 'demo_2'),
    GuideStep(target: 'demo.accept', demo: true, hi: 'खाना बना सकते हैं तो हरा एक्सेप्ट बटन दबाइए।', en: 'Can make it? Tap the green Accept.', audio: 'home_4'),
    GuideStep(target: 'demo.accept', demo: true, hi: 'एक्सेप्ट दबाते ही पूछा जाएगा कि खाना कितने मिनट में बनेगा। मिनट लिखिए और ठीक दबाइए — फिर राइडर आ जाएगा।', en: 'After Accept, enter the preparation minutes and confirm. A rider is assigned.', audio: 'demo_3'),
    GuideStep(target: 'demo.reject', demo: true, hi: 'नहीं बना सकते तो रिजेक्ट दबाइए। ध्यान रखिए — बार-बार रिजेक्ट करने से ग्राहक नाराज़ होते हैं।', en: 'Can\'t make it? Tap Reject — but avoid rejecting often.', audio: 'home_5'),
    GuideStep(target: 'demo.itemHatao', demo: true, hi: 'कोई एक चीज़ आज नहीं है? पूरा ऑर्डर रद्द मत कीजिए — यहाँ दबाकर सिर्फ वह चीज़ हटाइए।', en: 'One item missing? Remove only that item here.', audio: 'home_6'),
    GuideStep(target: 'home.newOrder', hi: 'फ़ोन पर या दुकान पर ग्राहक आया? यहाँ से आप खुद ऑर्डर बना सकते हैं, बोलकर भी।', en: 'Customer called or walked in? Create the order yourself here — even by voice.', audio: 'home_7'),
    GuideStep(target: 'nav.Products', hi: 'यहाँ आपका मेन्यू है — चीज़ें जोड़िए, दाम बदलिए।', en: 'Your menu — add items, change prices.', audio: 'home_8'),
    GuideStep(target: 'nav.Wallet', hi: 'यहाँ आपकी कमाई और पैसे का हिसाब है।', en: 'Your earnings and payments.', audio: 'home_9'),
    GuideStep(target: 'nav.Profile', hi: 'और यहाँ दुकान की सारी सेटिंग है — समय, बैंक, दस्तावेज़, सब कुछ।', en: 'All shop settings: timings, bank, documents.', audio: 'home_10'),
    GuideStep(hi: 'किसी भी पन्ने पर ऊपर सवाल के निशान वाला बटन दबाइए — मैं वहाँ फिर से समझाऊँगी।', en: 'Tap the ? button on any page to hear the help again.', audio: 'home_11'),
  ]);

  static const prepTime = Guide(id: 'prep_time', titleHi: 'खाना बनने का समय', titleEn: 'Preparation time', icon: Icons.timer_outlined, steps: [
    GuideStep(target: 'prep.field', hi: 'खाना कितने मिनट में तैयार होगा, यहाँ चुनिए। तीस मिनट पहले से चुना हुआ है। ग्राहक को यही समय दिखेगा।', en: 'Choose the preparation time. 30 min is already selected. The customer sees this.', audio: 'prep_1'),
    GuideStep(target: 'prep.ok', hi: 'फिर यह बटन दबाइए। ऑर्डर पक्का हो जाएगा और राइडर ढूँढा जाएगा।', en: 'Tap this to confirm. A rider will be found.', audio: 'prep_2'),
  ]);

  static const itemHatao = Guide(id: 'item_hatao', titleHi: 'चीज़ हटाइए', titleEn: 'Remove an item', icon: Icons.remove_shopping_cart_outlined, steps: [
    GuideStep(target: 'hatao.list', hi: 'जो चीज़ आज नहीं है, उस पर टिक लगाइए।', en: 'Tick the items you don\'t have today.', audio: 'hatao_1'),
    GuideStep(target: 'hatao.ok', hi: 'फिर हटाइए दबाइए। बाकी ऑर्डर चलता रहेगा और ग्राहक का बिल अपने आप कम हो जाएगा।', en: 'Tap Remove. The rest of the order continues; the bill updates.', audio: 'hatao_2'),
  ]);

  static const orderDetails = Guide(id: 'order_details', titleHi: 'ऑर्डर का बिल', titleEn: 'Order bill', icon: Icons.receipt_long_rounded, steps: [
    GuideStep(hi: 'यहाँ ऑर्डर का पूरा बिल है — कौन सी चीज़, कितनी, और कितने पैसे।', en: 'The full bill of this order.', audio: 'odet_1'),
    GuideStep(target: 'odet.print', hi: 'बिल छापना हो तो यहाँ दबाइए।', en: 'Tap here to print the invoice.', audio: 'odet_2'),
  ]);

  static const newOrder = Guide(id: 'new_order', titleHi: 'खुद ऑर्डर बनाइए', titleEn: 'Create an order', icon: Icons.add_shopping_cart_rounded, steps: [
    GuideStep(target: 'new.phone', hi: 'ग्राहक का मोबाइल नंबर डालिए। पुराना ग्राहक होगा तो उसका नाम और पता अपने आप आ जाएगा।', en: 'Enter the customer\'s mobile number. Old customers fill in automatically.', audio: 'new_1'),
    GuideStep(target: 'new.next', hi: 'फिर नीचे वाला बटन दबाइए।', en: 'Then tap the button below.', audio: 'new_2'),
  ]);

  static const newOrderItems = Guide(id: 'new_order_items', titleHi: 'बोलकर ऑर्डर', titleEn: 'Order by voice', icon: Icons.mic_rounded, steps: [
    GuideStep(target: 'new.mic', hi: 'माइक दबाइए और बोलिए — जैसे, तीन तवा रोटी, दो छाछ। चीज़ें अपने आप जुड़ जाएँगी।', en: 'Tap the mic and speak, e.g. "3 tawa roti, 2 chaanch".', audio: 'newi_1'),
    GuideStep(target: 'new.search', hi: 'या यहाँ नाम लिखकर खोजिए और ऐड दबाइए।', en: 'Or search here and tap ADD.', audio: 'newi_2'),
    GuideStep(target: 'new.next', hi: 'सब हो जाए तो बिल देखिए, फिर ऑर्डर बनाइए। राइडर ग्राहक से नकद लेगा।', en: 'See the bill, then place the order. The rider collects cash.', audio: 'newi_3'),
  ]);

  // ------------------------------------------------------------- menu
  static const menu = Guide(id: 'menu', titleHi: 'मेन्यू', titleEn: 'Menu', icon: Icons.restaurant_menu_rounded, steps: [
    GuideStep(hi: 'यह आपका मेन्यू है। ग्राहक को यही चीज़ें ऐप में दिखती हैं।', en: 'This is your menu. Customers see these items.', audio: 'menu_1'),
    GuideStep(target: 'menu.add', hi: 'नई चीज़ जोड़नी हो तो यहाँ ऐड दबाइए।', en: 'Tap Add to add a new item.', audio: 'menu_2'),
    GuideStep(target: 'menu.item0', hi: 'किसी चीज़ का दाम या फोटो बदलना हो तो उस पर दबाइए।', en: 'Tap an item to change its price or photo.', audio: 'menu_3'),
    GuideStep(target: 'menu.publish0', hi: 'यह बटन चीज़ को चालू या बंद करता है। बंद करने पर ग्राहक को वह चीज़ नहीं दिखेगी।', en: 'This switch shows or hides the item for customers.', audio: 'menu_4'),
    GuideStep(target: 'menu.delete0', hi: 'चीज़ हमेशा के लिए हटानी हो तो डिलीट दबाइए। आज के लिए बंद करना हो तो आज ख़त्म वाला पन्ना इस्तेमाल कीजिए।', en: 'Delete removes it forever. For today only, use "Out of Stock Today".', audio: 'menu_5'),
  ]);

  static const addProduct = Guide(id: 'add_product', titleHi: 'चीज़ जोड़िए', titleEn: 'Add an item', icon: Icons.fastfood_rounded, steps: [
    GuideStep(target: 'prod.photo', hi: 'पहले चीज़ की फोटो डालिए — अच्छी फोटो से ज़्यादा ऑर्डर आते हैं।', en: 'First add a photo — good photos get more orders.', audio: 'prod_1'),
    GuideStep(target: 'prod.name', hi: 'यहाँ चीज़ का नाम लिखिए — जैसे, पनीर बटर मसाला।', en: 'Write the item name.', audio: 'prod_2'),
    GuideStep(target: 'prod.category', hi: 'यहाँ चुनिए कि यह किस तरह की चीज़ है — जैसे सब्ज़ी, रोटी, मिठाई।', en: 'Choose the category.', audio: 'prod_3'),
    GuideStep(target: 'prod.price', hi: 'यहाँ दाम लिखिए। छूट देनी हो तो बगल में छूट वाला दाम लिखिए, नहीं तो वही दाम दोबारा।', en: 'Enter the price. Discounted price next to it (or the same price).', audio: 'prod_4'),
    GuideStep(target: 'prod.qty', hi: 'स्टॉक की गिनती। गिनती न रखनी हो तो माइनस एक लिखिए — मतलब कभी ख़त्म नहीं।', en: 'Stock quantity. Write -1 for unlimited.', audio: 'prod_5'),
    GuideStep(target: 'prod.addons', hi: 'एक्स्ट्रा चीज़ें — जैसे एक्स्ट्रा पनीर या चीज़ — यहाँ जोड़ सकते हैं, दाम के साथ।', en: 'Add-ons like extra cheese, with price.', audio: 'prod_7'),
    GuideStep(target: 'prod.save', hi: 'सब भर गया? सेव दबाइए। चीज़ तुरंत मेन्यू में आ जाएगी।', en: 'Tap Save. The item appears in your menu.', audio: 'prod_8'),
  ]);

  static const aajKhatam = Guide(id: 'aaj_khatam', titleHi: 'आज ख़त्म', titleEn: 'Out of stock today', icon: Icons.inventory_2_outlined, steps: [
    GuideStep(hi: 'कोई चीज़ आज ख़त्म हो गई? उसे यहाँ बंद कीजिए। कल सुबह पाँच बजे वह अपने आप चालू हो जाएगी।', en: 'Ran out today? Turn it off here. It comes back at 5 am.', audio: 'khatam_1'),
    GuideStep(target: 'khatam.search', hi: 'यहाँ नाम लिखकर चीज़ जल्दी ढूँढिए।', en: 'Search the item here.', audio: 'khatam_2'),
    GuideStep(target: 'khatam.switch0', hi: 'यह बटन बंद करते ही वह चीज़ ग्राहक को दिखनी बंद हो जाएगी।', en: 'Switch off to hide it from customers.', audio: 'khatam_3'),
    GuideStep(target: 'khatam.sabChalu', hi: 'सब चीज़ें एक साथ वापस चालू करनी हों तो यहाँ दबाइए।', en: 'Turn everything back on here.', audio: 'khatam_4'),
  ]);

  // ------------------------------------------------------------- shop setup
  static const dukaanInfo = Guide(id: 'dukaan_info', titleHi: 'दुकान की जानकारी', titleEn: 'Shop details', icon: Icons.storefront_rounded, steps: [
    GuideStep(target: 'shop.photo', hi: 'अपनी दुकान या खाने की अच्छी फोटो डालिए।', en: 'Add good photos of your shop or food.', audio: 'shop_1'),
    GuideStep(target: 'shop.name', hi: 'दुकान का नाम लिखिए — जो ग्राहक को ऐप में दिखेगा।', en: 'Shop name shown to customers.', audio: 'shop_2'),
    GuideStep(target: 'shop.phone', hi: 'दुकान का फ़ोन नंबर — राइडर और ग्राहक इसी पर बात करेंगे।', en: 'Shop phone number.', audio: 'shop_3'),
    GuideStep(target: 'shop.location', hi: 'यहाँ दबाकर नक्शे पर अपनी दुकान की सही जगह चुनिए। राइडर इसी से दुकान पहुँचेगा।', en: 'Pick your exact location on the map — riders use it.', audio: 'shop_4'),
    GuideStep(target: 'shop.zone', hi: 'अपना इलाका चुनिए।', en: 'Choose your zone.', audio: 'shop_5'),
    GuideStep(target: 'shop.category', hi: 'आपकी दुकान किस तरह की है — जैसे रेस्टोरेंट, मिठाई, फ़ास्ट फ़ूड — यहाँ चुनिए।', en: 'Choose your shop type.', audio: 'shop_6'),
    GuideStep(target: 'shop.save', hi: 'सब भरने के बाद सेव दबाइए।', en: 'Tap Save.', audio: 'shop_7'),
  ]);

  static const workingHours = Guide(id: 'working_hours', titleHi: 'खुलने का समय', titleEn: 'Working hours', icon: Icons.schedule_rounded, steps: [
    GuideStep(hi: 'यहाँ हर दिन का खुलने और बंद होने का समय डालिए। इसी समय में ग्राहक ऑर्डर कर पाएँगे।', en: 'Set open and close time for each day.', audio: 'hours_1'),
    GuideStep(target: 'hours.add0', hi: 'उस दिन का समय जोड़ने के लिए प्लस दबाइए।', en: 'Tap + to add a time slot.', audio: 'hours_2'),
    GuideStep(target: 'hours.start0', hi: 'यहाँ खुलने का समय चुनिए, और बगल में बंद होने का।', en: 'Choose opening time, and closing time next to it.', audio: 'hours_3'),
    GuideStep(target: 'hours.save', hi: 'आख़िर में सेव ज़रूर दबाइए।', en: 'Always tap Save at the end.', audio: 'hours_4'),
  ]);

  static const verification = Guide(id: 'verification', titleHi: 'दस्तावेज़', titleEn: 'Documents', icon: Icons.verified_user_outlined, steps: [
    GuideStep(hi: 'दुकान चालू होने के लिए कुछ कागज़ों की फोटो चाहिए — जैसे आधार या दुकान का लाइसेंस।', en: 'Upload your documents so the shop gets approved.', audio: 'doc_1'),
    GuideStep(target: 'doc.item0', hi: 'हर कागज़ पर दबाइए, आगे और पीछे की फोटो लीजिए, और अपलोड दबाइए।', en: 'Tap each one, take front and back photos, then Upload.', audio: 'doc_2'),
    GuideStep(hi: 'हमारी टीम जाँच करके दुकान चालू कर देगी। कोई दिक्कत हो तो प्रोफ़ाइल में मदद पर बात कीजिए।', en: 'Our team will check and approve. Need help? Use Help & Support.', audio: 'doc_3'),
  ]);

  // ------------------------------------------------------------- money
  static const wallet = Guide(id: 'wallet', titleHi: 'कमाई', titleEn: 'Wallet', icon: Icons.account_balance_wallet_rounded, steps: [
    GuideStep(hi: 'हर पूरे हुए ऑर्डर की कमाई यहाँ जुड़ती है, कमीशन कटकर।', en: 'Earnings from each completed order (after commission) appear here.', audio: 'wallet_1'),
    GuideStep(target: 'wallet.tabs', hi: 'यहाँ हर ऑर्डर का हिसाब और पैसे निकालने का हिसाब अलग-अलग दिखता है।', en: 'Transaction and withdrawal history.', audio: 'wallet_2'),
    GuideStep(target: 'wallet.withdraw', hi: 'पैसे अपने बैंक में मँगाने हों तो यहाँ दबाइए। पहले प्रोफ़ाइल में बैंक जोड़ना ज़रूरी है।', en: 'Withdraw to your bank. Add your bank in Profile first.', audio: 'wallet_3'),
    GuideStep(target: 'wallet.statement', hi: 'पूरा हिसाब फ़ाइल में चाहिए तो यहाँ से डाउनलोड कीजिए।', en: 'Download your statement here.', audio: 'wallet_4'),
  ]);

  static const withdrawMethod = Guide(id: 'withdraw_method', titleHi: 'बैंक जोड़िए', titleEn: 'Add bank', icon: Icons.account_balance_rounded, steps: [
    GuideStep(target: 'bank.setup', hi: 'यहाँ दबाकर अपने बैंक खाते की जानकारी भरिए — बैंक का नाम, खाता नंबर और आई एफ़ एस सी।', en: 'Tap to fill your bank account details.', audio: 'bank_1'),
    GuideStep(hi: 'खाता जुड़ने के बाद आपकी कमाई इसी खाते में भेजी जाएगी।', en: 'Your earnings will be sent to this account.', audio: 'bank_2'),
  ]);

  // ------------------------------------------------------------- profile
  static const profile = Guide(id: 'profile', titleHi: 'प्रोफ़ाइल', titleEn: 'Profile', icon: Icons.person_rounded, steps: [
    GuideStep(hi: 'यहाँ आपकी दुकान की सारी सेटिंग है। मैं ज़रूरी चीज़ें दिखाती हूँ।', en: 'All your shop settings. Let me show the important ones.', audio: 'prof_1'),
    GuideStep(target: 'profile.Restaurant Information\'s', hi: 'दुकान का नाम, फोटो, पता और जगह यहाँ से बदलिए।', en: 'Shop name, photos, address and location.', audio: 'prof_2'),
    GuideStep(target: 'profile.Out of Stock Today', hi: 'आज जो चीज़ ख़त्म हो गई, उसे यहाँ से बंद कीजिए।', en: 'Turn off items that ran out today.', audio: 'prof_3'),
    GuideStep(target: 'profile.Working Hours', hi: 'दुकान खुलने और बंद होने का समय यहाँ।', en: 'Opening and closing times.', audio: 'prof_4'),
    GuideStep(target: 'profile.Withdraw Method', hi: 'कमाई पाने के लिए अपना बैंक खाता यहाँ जोड़िए।', en: 'Add your bank account to get paid.', audio: 'prof_5'),
    GuideStep(target: 'profile.Offers', hi: 'ग्राहकों के लिए छूट वाला कूपन यहाँ बनाइए।', en: 'Create discount coupons.', audio: 'prof_6'),
    GuideStep(target: 'profile.Document Verifications', hi: 'दस्तावेज़ यहाँ अपलोड कीजिए।', en: 'Upload your documents.', audio: 'prof_7'),
    GuideStep(target: 'profile.Help & Support', hi: 'कोई भी दिक्कत हो तो यहाँ दबाकर हमारी टीम से बात कीजिए।', en: 'Any problem? Chat with our team here.', audio: 'prof_8'),
    GuideStep(target: 'profile.seekhiye', hi: 'सारे गाइड फिर से सुनने हों तो यहाँ दबाइए।', en: 'Hear all guides again from here.', audio: 'prof_9'),
  ]);

  // ------------------------------------------------------------- offers
  static const offers = Guide(id: 'offers', titleHi: 'कूपन', titleEn: 'Coupons', icon: Icons.local_offer_outlined, steps: [
    GuideStep(hi: 'यहाँ आपके छूट वाले कूपन हैं। ग्राहक कूपन लगाकर कम दाम में ऑर्डर करता है।', en: 'Your discount coupons.', audio: 'offer_1'),
    GuideStep(target: 'offer.add', hi: 'नया कूपन बनाने के लिए प्लस दबाइए — नाम, कोड, कितनी छूट और कब तक, भरिए।', en: 'Tap + to create a coupon: name, code, discount, expiry.', audio: 'offer_2'),
  ]);

  static const specialDiscount = Guide(id: 'special_discount', titleHi: 'खास छूट', titleEn: 'Special discount', icon: Icons.discount_outlined, steps: [
    GuideStep(hi: 'किसी खास दिन और समय पर छूट देनी हो — जैसे दोपहर में दस प्रतिशत — तो यहाँ सेट कीजिए।', en: 'Set discounts for a day and time slot.', audio: 'spec_1'),
    GuideStep(target: 'spec.save', hi: 'दिन चुनकर प्लस दबाइए, समय और छूट भरिए, फिर सेव।', en: 'Pick a day, tap +, fill time and discount, then Save.', audio: 'spec_2'),
  ]);

  // ------------------------------------------------------------- people / extras
  static const drivers = Guide(id: 'drivers', titleHi: 'अपने डिलीवरी बॉय', titleEn: 'Your delivery boys', icon: Icons.delivery_dining_rounded, steps: [
    GuideStep(hi: 'अगर आपके अपने डिलीवरी बॉय हैं, तो उन्हें यहाँ जोड़िए।', en: 'Add your own delivery boys here.', audio: 'drv_1'),
    GuideStep(target: 'drv.add', hi: 'ऐड दबाकर उनका नाम, ईमेल और फ़ोन भरिए।', en: 'Tap Add and fill name, email and phone.', audio: 'drv_2'),
  ]);

  static const employees = Guide(id: 'employees', titleHi: 'स्टाफ़', titleEn: 'Staff', icon: Icons.groups_rounded, steps: [
    GuideStep(hi: 'दुकान का स्टाफ़ भी ऐप चला सकता है। पहले रोल बनाइए — जैसे ऑर्डर संभालने वाला — फिर स्टाफ़ जोड़िए।', en: 'Staff can use the app. Create a role first, then add staff.', audio: 'emp_1'),
    GuideStep(target: 'emp.add', hi: 'स्टाफ़ जोड़ने के लिए ऐड दबाइए।', en: 'Tap Add to add a staff member.', audio: 'emp_2'),
  ]);

  static const roles = Guide(id: 'roles', titleHi: 'स्टाफ़ के रोल', titleEn: 'Staff roles', icon: Icons.badge_outlined, steps: [
    GuideStep(target: 'role.add', hi: 'नया रोल बनाइए और चुनिए कि उस स्टाफ़ को क्या-क्या करने की इजाज़त हो।', en: 'Create a role and choose what that staff can do.', audio: 'role_1'),
  ]);

  static const subscription = Guide(id: 'subscription', titleHi: 'प्लान', titleEn: 'Plan', icon: Icons.workspace_premium_outlined, steps: [
    GuideStep(hi: 'यहाँ दुकान के प्लान हैं। किसी प्लान पर दबाकर उसे चुनिए, फिर नीचे वाला बटन।', en: 'Choose a plan, then tap the button.', audio: 'plan_1'),
  ]);

  static const dineIn = Guide(id: 'dine_in', titleHi: 'टेबल बुकिंग', titleEn: 'Dine-in', icon: Icons.table_restaurant_outlined, steps: [
    GuideStep(hi: 'ग्राहक दुकान पर बैठकर खाने के लिए टेबल बुक करते हैं। नई बुकिंग यहाँ आती है — मानिए या मना कीजिए।', en: 'Table bookings arrive here — accept or reject.', audio: 'dine_1'),
  ]);

  static const helpSupport = Guide(id: 'help_support', titleHi: 'मदद', titleEn: 'Help', icon: Icons.support_agent_rounded, steps: [
    GuideStep(target: 'help.msg', hi: 'अपनी बात यहाँ लिखिए और भेजिए — हमारी टीम जवाब देगी। फोटो भी भेज सकते हैं।', en: 'Type your message and send — our team will reply.', audio: 'help_1'),
  ]);

  /// "सीखिए" list — is kram mein.
  static const sab = <Guide>[
    home, prepTime, itemHatao, orderDetails, newOrder, newOrderItems,
    menu, addProduct, aajKhatam,
    dukaanInfo, workingHours, verification,
    wallet, withdrawMethod,
    profile, offers, specialDiscount,
    drivers, employees, roles, subscription, dineIn, helpSupport,
    login, signup, welcome, registration, avedanJaanch,
  ];
}
