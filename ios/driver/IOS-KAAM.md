# PawanVeg Driver — iPhone (iOS) ka kaam

21 Dec 2026. Ye `D:/iOS-Apps/pawanveg-driver` copy hai, asli folder nahi chhua.
Windows PC par Xcode nahi, isliye **iOS build abhi ek baar bhi nahi chala** — sab haath se likha hai.

## Kya kiya

- **Bundle ID** `com.pawanvegdriver.app` (Android applicationId jaisa). Template wala `com.foodies.driver.ios` hataya. RunnerTests = `com.pawanvegdriver.app.RunnerTests`.
- **Naam** `PawanVeg Driver` (template "Driver" ki jagah).
- **Version** pubspec se (`$(FLUTTER_BUILD_NAME)` / `$(FLUTTER_BUILD_NUMBER)`) = 7.2.2 (33). Pehle 7.0.0 (26) likha tha.
- **Sirf iPhone**, sirf portrait. iOS 15.0 (Podfile + pbxproj teeno jagah).
- Template ka `DEVELOPMENT_TEAM 9J9XV5T2VN` (kisi aur ki Apple team) hataya — Xcode mein apni team chunni hogi.
- Purana `Podfile.lock` (template ka, purane Firebase pods) hataya — Mac par `pod install` naya banayega.
- **Info.plist**: saaf English permission text (location when-in-use + always, camera, photos, mic), `UIBackgroundModes` = `location` + `remote-notification` (bekaar `fetch` hataya), `tel`/`whatsapp`/map apps ke query schemes, Meta (Facebook) App ID `1415983087370350` + client token (Android `strings.xml` wala hi), portrait.
- Template ka **Google Sign-In client id** (`275231286183-...`, kisi aur ke project ka) hataya.
- **AppDelegate**: `UNUserNotificationCenter` delegate (app khuli ho tab bhi notification dikhe). Maps key abhi placeholder.
- **Icon**: Android ke narangi (#E8620C) + safed "P scooter" logo se saari iOS sizes, 1024 bina alpha. Launch screen narangi + safed pawanveg logo.
- **Dart**:
  - `DefaultFirebaseOptions.forInit` — iOS par `firebase_options.dart` mein abhi `YOUR_...` hain, to `null` deta hai aur Firebase `GoogleService-Info.plist` se padhta hai. Android par kuch nahi badla.
  - Account delete ka URL ab `Firebase.app().options.projectId` se (iOS par `YOUR_...` nahi jaayega).
  - Online driver ki location: iOS par `AppleSettings` (background mein bhi chale, neela indicator).
  - OSM map ka user-agent iOS par `com.pawanvegdriver.app`.
  - Baaki Android-only raaste (location seva, overlay, in-app update, battery setting, full-screen alert) pehle se `Platform.isAndroid` ya try/catch se surakshit the — iOS par chup-chaap skip honge, crash nahi.
- `flutter pub get` theek, `flutter analyze`: **0 error**, 2 warning (dono purane, `splash_screen.dart` + `rozorpayConroller.dart`), 109 info. Naya kuch nahi.

## Round 2 (21 Dec 2026) — code ka bacha kaam

### TEST Firebase se juda (pawanveg-test)
- `ios/Runner/GoogleService-Info.plist` = **pawanveg-test** ka iOS app
  (`1:328182915401:ios:4382299c914159eaf0ba98`, bundle `com.pawanvegdriver.app.test`).
  pbxproj Resources mein pehle se tha. Nakli `YOUR_...` plist hat gaya.
- `lib/firebase_options.dart` ka `ios` isi plist se bhara (Android LIVE par hi, chhua nahi).
- Info.plist `CFBundleURLTypes` mein phone OTP ka scheme `app-1-328182915401-ios-4382299c914159eaf0ba98`.
- **pbxproj mein bundle asli `com.pawanvegdriver.app` hi hai.** Test IPA banate waqt
  workflow mein sed se `.test` lagao (jaise `D:/PawanVeg-iOS-Test/.github/workflows/ios-ipa.yml`):
  `sed -i '' 's/com\.pawanvegdriver\.app;/com.pawanvegdriver.app.test;/g' ios/Runner.xcodeproj/project.pbxproj`
  (`;` zaroori — RunnerTests `com.pawanvegdriver.app.RunnerTests` na badle).
  Bina `.test` ke build kiya to Firebase bundle mismatch ki chetavni + push nahi aayega.
- **LIVE (pawanveg-official)** ke liye alag iOS app + plist sirf owner ki ijaazat se; tab
  plist, `firebase_options.dart` ka `ios` aur URL scheme teeno badalne hain.

### A. Order ki ghanti (iPhone)
- `ios/Runner/new_order.caf` — Android ki `new_order.mp3` (3 sec) ko ffmpeg se ~27 sec loop,
  PCM 16-bit mono 44.1k (iOS 30 sec se lambi awaaz nahi bajata). pbxproj Resources mein joda.
- `notification_service.dart`: order notification iOS par `sound: 'new_order.caf'`,
  `interruptionLevel: timeSensitive`, banner/list/alert true. Chup (silence/timeout) wala
  `passive` bina awaaz.
- App khuli ho (iOS): notification bina awaaz + poori screen wala alert khud
  `assets/audio/new_order.mp3` loop mein bajata hai (audioplayers), 60 sec / batan par band.
  (`assets/audio/new_order.mp3` naya asset — Android APK ~98 KB bada, vyavhaar same.)
- iOS background handler: server ne `apns` alert bheja ho to dobara notification nahi banata.
- `Runner.entitlements`: `com.apple.developer.usernotifications.time-sensitive`.
- Server ka namoona: **IOS-SERVER-PUSH.md** (deploy nahi kiya). Iske bina band app par
  iPhone mein order ka push nahi aayega — data-only message iOS nahi dikhata.

### B. Background location
- Pehle se: `AppleSettings` (background true, indicator true, pause false, automotiveNavigation),
  `UIBackgroundModes` location, sirf online hone par stream (offline par band).
- Naya: iOS par "While Using" mila to din mein ek baar dialog "Open Settings" (Always chunne ke liye).
  Rokta nahi — bina Always bhi chalta. (Jaanch 21 Dec: geolocator/location plugin While Using ke baad
  iOS ka "Always" popup NAHI dikhate, isliye pehle wala `requestPermission()` kadam bekaar tha, hataya.
  Asli popup chahiye to AppDelegate mein chhota native `requestAlwaysAuthorization` channel — Mac par test ke saath.)
- Jaanch 21 Dec: app khuli ho aur usi order ka dobara push aaye (alert pehle dikh chuka / orderId khaali)
  to ab chup notification nahi, normal bajne wala notification banta hai (pehle driver ko kuch sunai nahi deta).

### C. App Review
- `ios/Runner/PrivacyInfo.xcprivacy` (pbxproj Resources mein): tracking false; UserDefaults CA92.1,
  FileTimestamp C617.1, SystemBootTime 35F9.1, DiskSpace E174.1; data: location, phone, naam,
  email, photo/video (app functionality, linked, tracking nahi).
- `ITSAppUsesNonExemptEncryption` false (pehle se).
- Facebook: `FacebookAdvertiserIDCollectionEnabled` false, AutoLog true (Android jaisa) — IDFA
  nahi, isliye ATT popup ki zaroorat nahi.
- `NSAllowsArbitraryLoads` nahi hai (ATS chalu). Sirf `Constant.globalUrl` ka default
  `http://192.168.1.10:8010/` LAN wala hai — release mein `--dart-define=PANEL_URL=https://...`
  dena hi hai (Android jaisa), warna iPhone par panel wale payment nahi chalenge.
- Account delete: drawer mein "Delete account" pehle se (dono platform), `FireStoreUtils.deleteUser`.
- Apple login: login screen par iOS mein "with Apple" pehle se, `OAuthProvider('apple.com')`,
  entitlement pehle se.
- Payment: Razorpay checkout ka iOS pod hai; UPI app dikhane ke liye `LSApplicationQueriesSchemes`
  mein tez/phonepe/paytmmp/credpay/bhim/amazonpay/mobikwik/freecharge/in.fampay.app/upi joda.
  App mein koi Android UPI intent nahi mila. PayPal pure Dart (webview) hai.

### D. Plugins
- Koi upgrade nahi kiya: `flutter_paypal` pure Dart, `video_compress` 3.1.4 / `razorpay_flutter` /
  `facebook_app_events` 0.30.5 (FBSDK 18) ke iOS pod theek dikhte hain. Podfile 15.0 =
  pbxproj = AppFrameworkInfo.
- `flutter pub get` theek. `flutter analyze`: **0 error**, wahi 2 purani warning, 111 issue (naya 0).

## Kya baaki (sirf owner kar sakta hai)

1. **Apple Developer account** + team chunna (Xcode), App ID `com.pawanvegdriver.app` (aur test ke
   liye `.test`) par capabilities: Push, Sign in with Apple, Time Sensitive Notifications, Background Modes.
2. **APNs key (.p8)** banao → Firebase `pawanveg-test` (abhi) → Cloud Messaging → Apple app config.
3. **Firebase pawanveg-test**: Authentication mein Apple provider chalu; Phone auth chalu;
   App Check enforce ho to iOS app (App Attest) register.
4. **Google login iPhone par**: test plist mein `CLIENT_ID`/`REVERSED_CLIENT_ID` nahi hai (Firebase
   mein Google provider chalu karke plist dobara download karo, phir `REVERSED_CLIENT_ID` URL scheme
   jodna). Tab tak Google button dabane par error toast/kuch nahi hoga (try/catch hai, crash nahi).
5. **Server push**: IOS-SERVER-PUSH.md wala `apns` hissa order bhejne wale function mein (ijaazat se deploy).
6. **Google Maps iOS key** → `AppDelegate.swift` (abhi placeholder).
7. **Meta**: Facebook developer console mein iOS platform (bundle id).
8. **LIVE iOS app** (pawanveg-official) — owner ki ijaazat se alag plist.
9. **Mac/GitHub Actions build**: `pod install` + IPA; App Store listing, privacy policy URL,
   review note mein background location ka kaaran.

## iOS par jo abhi nahi chalega (Android native, MainActivity/Kotlin)

- `pawanveg/order_alert`: lock screen par call jaisa poori screen ka order alert, unlock maangna, full-screen intent ki ijaazat. iPhone par sirf normal notification + app khuli ho to Flutter wala alert.
- Insistent (baar-baar bajne wali) order ghanti, notification channels. (iPhone par ab ~27 sec wali .caf + app khuli ho to loop — round 2.)
- `pawanveg/location_seva` (`LocationSeva.kt`): foreground service se location. iPhone par geolocator ka background mode.
- `OrderUparReceiver` / overlay ("doosre app ke upar") — iOS mein hota hi nahi.
- `pawanveg/battery`: Oppo/Vivo/Xiaomi battery/auto-start setting — iOS par zaroorat nahi.
- `in_app_update` (Play ka) — iOS par band; App Store update ke liye alag force-update chahiye ho to baad mein.
- Payment screens (`WillPopScope`) mein swipe-back band rahega — purane gateway hain, chhue nahi.

## Kitna taiyar (round 1): ~40%

Code aur Xcode project ka dhaancha taiyar. Firebase iOS app + plist, APNs, Maps key, Apple team ke bina app chalegi nahi.

## Risk (pehle Mac build par)

- Kabhi build hua hi nahi — `pod install` par Firebase/Stripe/Google Maps pods ka iOS min version 15 se upar maang sakte hain (tab Podfile + pbxproj dono badhao).
- `flutter_paypal`, `flutter_stripe`, `razorpay_flutter`, `video_compress`, `facebook_app_events` jaise plugin iOS par pod error de sakte hain.
- ~~Nakli plist~~ — round 2 mein test plist lag gaya.
- Icon chhote (720px) logo se bada kiya hai, 1024 par thoda naram dikh sakta hai — asli bade logo se dobara banana behtar.

## Jaanch (21 Dec, doosra agent)

- Info.plist, GoogleService-Info.plist, AppFrameworkInfo.plist: plistlib se parse theek. pbxproj ke braces/brackets barabar, bundle id teeno config mein sahi, RunnerTests alag, iOS 15.0 Podfile se mel khata hai.
- Icon: Contents.json ki saari 18 file maujood, size sahi, 1024 bina alpha.
- Android-only native channel sab `Platform.isAndroid` ya try/catch ke peeche hain (jaanch kiya).
- `flutter analyze`: 111 issue (0 error, wahi 2 purani warning).
- Theek kiya: `AppFrameworkInfo.plist` ka `MinimumOSVersion` 13.0 se 15.0 (baaki project se mel), `AppDelegate.swift` mein `import UserNotifications` joda.

## Kitna taiyar (round 2, 21 Dec): ~70%

Code ki taraf jo Windows par ho sakta tha wo poora (~100% code hissa). Baaki ~30% = Apple account,
APNs, Firebase console, server push deploy, Mac build aur asli iPhone par jaanch.
