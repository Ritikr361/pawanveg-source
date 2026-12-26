# PawanVeg Store (dukaan app) — iPhone ka kaam

21 Dec 2026. Ye copy (`D:/iOS-Apps/pawanveg-dukaan`) par hua, asli folder ko nahi chhua.
Windows par Xcode nahi hai, isliye iOS build yahan **nahi** chala — Mac par pehli baar chalana hai.

## Kya kiya

- **Bundle ID** `com.pawanveg.partner` (Android jaisa). Pehle template wala `com.foodies.restaurant.ios` tha.
- **Naam** "PawanVeg Store" (pehle "Restaurant"). Version pubspec se (`FLUTTER_BUILD_NAME` / `FLUTTER_BUILD_NUMBER`, abhi 7.2.1 / 35).
- Sirf **iPhone**, sirf **portrait**. iOS **15.0** har jagah (pbxproj, Podfile, AppFrameworkInfo).
- Template vendor ki Apple Team ID (`9J9XV5T2VN`) hatayi — Xcode mein apni team chunni hai.
- **Icon**: Android launcher wala (neela + P scooter + dukaan) 1024 se saari size, bina transparency. Launch screen neela + logo.
- **Info.plist**: saaf English permission text (camera, gallery, gallery mein save, location, mic, speech, Bluetooth printer), UPI/WhatsApp/tel ke query scheme, background mein sirf `remote-notification`.
  Template ke **doosre Firebase project (275231286183)** ka Google client id hataya.
  Location "Always" wale do text bhi rakhe hain: `location` package ke andar `requestAlwaysAuthorization`
  hai, inke bina App Store upload par ITMS-90683 aata hai. Geolocator pehle "While Using" hi maangta hai.
- **AppDelegate**: Maps key Info.plist (`GMSApiKey`) se, notification delegate, `image_saver` channel safe.
- **Podfile**: `PERMISSION_NOTIFICATIONS=1` (warna iPhone par notification permission hamesha "denied" dikhta aur laal patti lagi rehti).
- **Dart (sirf iPhone ke raaste, Android waisa hi)**:
  - Naye order ki **ghanti** iPhone par `audioplayers` se (`assets/new_order.mp3`, loop) — `audio_player_service.dart`.
  - Order bolne wala TTS: Android ka `getEngines` iPhone par setup rok deta tha — ab sirf Android par; iPhone par silent switch par bhi bole.
  - **Zaroori update**: iPhone alag field `settings/Version.min_version_code_partner_ios` padhta hai (field nahi = rok nahi). Button App Store kholta hai (Play nahi).
  - **Google login** iPhone par jab tak iOS client id na ho, crash ki jagah sandesh dikhata hai.
- `flutter pub get` + `flutter analyze`: **0 error**, 23 warning + baaki info — sab pehle se the, naya kuch nahi.

## Round 2 (21 Dec 2026) — bacha hua code ka kaam

- **Test Firebase se juda**: `ios/Runner/GoogleService-Info.plist` = `pawanveg-test` ka iOS app
  (`1:328182915401:ios:c22561af7fe4242af0ba98`, bundle `com.pawanveg.partner.test`).
  `lib/firebase_options.dart` ka `ios` isi se bhara. Phone OTP URL scheme
  `app-1-328182915401-ios-c22561af7fe4242af0ba98` Info.plist mein. Android abhi bhi `pawanveg-official` par — usko nahi chhua.
- **Lambi ghanti (A)**: `new_order.mp3` ko ffmpeg se 9 baar jod kar `ios/Runner/new_order.caf` (~27 sec, PCM) banaya,
  pbxproj Resources mein joda. Order notification iPhone par `sound: new_order.caf` +
  `InterruptionLevel.timeSensitive` (Focus/DND mein bhi). Entitlement `com.apple.developer.usernotifications.time-sensitive` joda.
  App khuli ho to ghanti pehle se `audioplayers` se loop mein bajti hai.
- **Do baar ghanti ka bachaav**: iPhone par push mein `notification` ho to background handler dobara notification nahi banata.
  iPhone background mein 8 minute wala "bol kar batao" chakkar nahi (iOS ~30 sec deta hai) — seedha ghanti wala notification.
- **App band tha, notification par tap**: iPhone par seedha order alert screen khulti hai (Android jaisa).
- **Server ka namoona**: `IOS-SERVER-PUSH.md` (apns payload, sound, time-sensitive). Deploy NAHI kiya.
- **PrivacyInfo.xcprivacy** banaya (tracking nahi; UserDefaults CA92.1, FileTimestamp C617.1, SystemBootTime 35F9.1,
  DiskSpace E174.1; data: naam, email, phone, location, photo, user id, bank/payout jaankari — sab app ke kaam ke liye) aur pbxproj mein joda.
- Pehle se theek mila (kuch nahi badla): `ITSAppUsesNonExemptEncryption=false`, NSAllowsArbitraryLoads hai hi nahi
  (sirf local panel `http://192.168...` — IP address par ATS lagta nahi, asli build `--dart-define=PANEL_URL=https://...` se),
  Facebook/ads SDK nahi (ATT ki zaroorat nahi), **Delete Account** profile mein hai (Cloud Function `deleteUser`),
  **Sign in with Apple** iPhone par login screen par hai (entitlement bhi), Razorpay checkout iOS par chalta hai + UPI app ke query scheme.
- **Background location (B)**: dukaan app ko zaroorat nahi (sirf dukaan ka pata) — nahi lagaya.
- **Dukaan time button** (15/30/45/60 min) aur Khuli/Band switch sirf Dart + Firestore hain — iPhone par waise hi chalenge.
- **Plugins (D)**: sab apne latest par; purane podspec (iOS 8/12) ko Podfile ka post_install 15.0 kar deta hai. Kuch upgrade ki zaroorat nahi.
  `in_app_update` ka use iPhone par Platform check ke peeche hai.
- `flutter pub get` + `flutter analyze`: **0 error**, 23 warning (sab purane, naya kuch nahi). Android folder nahi chhua.

### Test IPA (test Firebase ke saath)

pbxproj mein bundle asli `com.pawanveg.partner` hai. Test Firebase ka iOS app `.test` bundle par bana hai, isliye test build se pehle Mac par:

```sh
sed -i '' 's/PRODUCT_BUNDLE_IDENTIFIER = com.pawanveg.partner;/PRODUCT_BUNDLE_IDENTIFIER = com.pawanveg.partner.test;/g' ios/Runner.xcodeproj/project.pbxproj
flutter build ipa --dart-define=PANEL_URL=https://<panel>/
```

(Apple Developer par `com.pawanveg.partner.test` ka App ID + push + time-sensitive capability chahiye.) Live ke liye wapas `.test` hatao aur `pawanveg-official` ki plist/options daalo.

## Kya baaki (owner ko karna hai)

1. **Firebase (test)**: ho gaya (pawanveg-test). Test project mein Apple provider (Authentication → Sign-in method → Apple) chalu karna owner ka kaam.
   Google login iPhone par tab chalega jab iOS app ka CLIENT_ID mile (abhi plist mein nahi) — tab `iosClientId` + `REVERSED_CLIENT_ID` URL scheme bharo.
   **Live ke liye**: `pawanveg-official` mein iOS app (`com.pawanveg.partner`) jodo, nayi plist + `firebase_options.dart` ios + OTP URL scheme badlo (Sachin se poochh kar).
2. **Info.plist** ka `REVERSED_CLIENT_ID` URL scheme abhi placeholder hai (Google login ke liye).
3. **APNs key** (.p8) Apple Developer se banakar Firebase (pehle pawanveg-test, baad mein official) → Cloud Messaging mein daalo, warna iPhone par order ka push nahi aayega.
   App ID par **Push Notifications**, **Sign in with Apple**, **Time Sensitive Notifications** capability chalu karo.
4. **Maps iOS key** → Info.plist `GMSApiKey` (iOS apps ki rok + bundle id).
5. Apple Developer account, Xcode mein Team, Sign in with Apple + Push capability.
6. Push ki awaaz: `new_order.caf` app mein jud gayi. Server (Cloud Function) mein iOS ke liye `apns` hissa jodna — namoona `IOS-SERVER-PUSH.md`. Deploy owner ke kehne par.
7. `ForceUpdateScreen.appStoreLink` mein App Store link, App Store par aane ke baad.

## Android-only cheezein jo iPhone par NAHI chalengi

| Android mein | iPhone par |
|---|---|
| Ghanti alarm awaaz mein, app band par bhi (MainActivity) | App khuli: loop. Band/background: ~27 sec ki `new_order.caf` ek baar (server apns payload ke baad), Time Sensitive |
| Volume apne aap full (`pawanveg/awaaz` full/wapas) | Nahi |
| Lock screen par poori screen order alert (FullScreenIntent, OrderAlertReceiver) | Nahi; app ke andar alert screen chalti hai |
| Naya order aate hi app khud saamne (OrderUparReceiver, overlay) | iOS mein mumkin hi nahi |
| "Dukaan khuli hai" foreground service, phone restart ke baad (BootReceiver) | Nahi |
| Notification settings seedha kholna | Phone Settings khulti hai |
| Play ka naram/zaroori update parda | Nahi; App Store link |
| Statement PDF Download folder mein | Files app → PawanVeg Store folder |

**Bada risk**: dukaan ka kaam order ki ghanti par tika hai. iPhone par app band/background ho to ghanti loop nahi bajegi — sirf ~27 sec ki ek ghanti (server apns payload ke baad). iPhone wali dukaan ko ye saaf batana hoga.

## Kitna taiyar: ~65%

Code ka hissa poora (jitna code se ho sakta tha). Baaki sab owner ka: Apple Developer account + Team, APNs .p8,
test Firebase mein Apple provider, Maps iOS key, server ka apns payload deploy, Mac par pehla build/test,
live ke liye pawanveg-official ka iOS app.

## iOS build ke risk

- Pehli baar `pod install` par `pod 'nanopb', '3.30910.0'` (Podfile mein pinned) Firebase ke naye version se takra sakta hai — takraaye to wo line hatao.
- `print_bluetooth_thermal`, `flutter_paypal`, `flutter_stripe` ke iOS pod pehli baar jaanchne hain.
- Bahut si screen ke neeche wale button `SafeArea` ke bina hain — iPhone ke home bar se chipak sakte hain; Simulator par dekh kar theek karna.
- Purane payment screen (Midtrans, PayFast waghairah) `WillPopScope` use karte hain — un par swipe-back band rahega (ye gateway India mein chalu nahi).
