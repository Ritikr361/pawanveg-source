import 'dart:developer';
import 'dart:io';

import 'package:driver/utils/preferences.dart';
import 'package:in_app_update/in_app_update.dart';

/// # Naram update — neeche se aane wala banner
///
/// Sachin ne screenshot bhej kar poocha tha ki *"update par ek flash banner
/// aana chahiye"* — bilkul waisa hi jaisa Snapmint jaise app mein aata hai (grahak app mein bhi yahi laga hai):
///
/// > **Update available**
/// > To use this app, download the latest version. You can keep using this
/// > app while downloading the update.        [ Learn more ]  [ Update ]
///
/// ## Wo banner hum banate NAHI hain
///
/// Ye parda **Google Play ka apna** hai. Uska design, bhasha, button — sab
/// Google ka hai aur hum usmein kuch badal nahi sakte. Hamara kaam sirf itna
/// hai ki Play ko bol dein "dikha do".
///
/// ## Do kism ka update — aur inka farak bada hai
///
/// | | Immediate | **Flexible (ye file)** |
/// |---|---|---|
/// | Dikhta kaise | poori screen ka parda | neeche se banner, ✕ se band |
/// | Driver app chala sakti hai? | **nahi** | **haan**, peeche download chalta hai |
/// | Kaunsa function | `performImmediateUpdate()` | `startFlexibleUpdate()` |
/// | Kab thik hai | app itni purani ki chalne layak hi nahi | naya version aaya hai, bas |
///
/// **Driver app mein abhi sirf FLEXIBLE hai (27 Aug 2026).**
///
/// Grahak aur dukaan app mein `ForceUpdateScreen` (immediate) bhi hai — jab
/// `settings/Version` ka min versionCode phone wali app se bada ho. Driver app
/// mein wo pehra abhi laga nahi hai; yahan sirf ye naram banner hai. Zaroorat
/// pade to restaurant app ka `app/update_screen/force_update_screen.dart` aur
/// `FireStoreUtils.zarooriUpdateChahiye()` dekh kar copy kar lena.
///
/// ## 🔴 SABSE ZAROORI — ye TEST mein kabhi nahi dikhega
///
/// Play Core Google se poochta hai *"is app ka naya version hai kya"*, aur
/// Google sirf usi app ka jawab deta hai jo **Play Store se lagi ho**.
///
/// `adb install` se lagayi hui APK Play ke record mein hai hi nahi. Hamari
/// saari testing abhi adb se hoti hai — isliye ye banner ek baar bhi nahi
/// aayega, aur `checkForUpdate()` chup-chaap `updateNotAvailable` lauta dega.
/// **Ye bug nahi hai.**
///
/// Jaanchne ka ek hi tarika hai:
///   1. Play ke **internal testing** track par purana versionCode chadhao
///   2. Phone par wahi **Play se** lagao (adb se nahi)
///   3. Naya versionCode chadhao
///   4. App kholo — banner aayega
///
/// ## Teen baatein jo bhoolne par bug ban jaati hain
///
/// 1. **`completeFlexibleUpdate()` chalana ZAROORI hai.** Flexible mein Play
///    sirf file download karta hai — lagata nahi. Ye line na ho to grahak
///    "Update" dabata hai, download poora hota hai, aur **app phir bhi purani
///    hi rehti hai**. Use lagta hai update ho gaya. Ye sabse aam galti hai.
///
/// 2. **Pichhli baar ka download pada reh sakta hai.** Driver ne Update dabaya,
///    download chal raha tha, usne app band kar di — file phone par padi hai
///    par lagi nahi. Isliye har baar sabse pehle `installStatus` dekhte hain;
///    `downloaded` mile to seedha install kar dete hain, banner dobara nahi
///    dikhate.
///
/// 3. **Baar-baar dikhana driver ko chidhata hai.** Ek hi version ka banner
///    3 din tak dobara nahi dikhta. Ginti `SharedPreferences` mein rehti hai.
///
/// ## Android hi
///
/// `in_app_update` sirf Android par chalta hai. iPhone par ye plugin hai hi
/// nahi, isliye pehli line par hi lautna zaroori hai — warna
/// `MissingPluginException` aata hai.
class NaramUpdate {
  /// Kaunsa version aakhri baar dikhaya tha
  static const String _keyVersion = 'naramUpdateDikhayaVersion';

  /// Kab dikhaya tha (milliseconds)
  static const String _keyKab = 'naramUpdateDikhayaKab';

  /// Ek hi version ka banner itne din tak dobara nahi
  static const int _dobaraKitneDinBaad = 3;

  /// Splash se ye der baad chalta hai — taaki banner splash ke upar na aa
  /// jaye. Dukaan wale ko pehle app dikhni chahiye, phir banner.
  static const Duration _pehleRuko = Duration(seconds: 5);

  /// Splash se bina `await` ke bulao — ye kabhi exception nahi phenkta aur
  /// kisi cheez ko rokta nahi.
  static Future<void> dekho() async {
    if (!Platform.isAndroid) return;

    try {
      await Future.delayed(_pehleRuko);

      final info = await InAppUpdate.checkForUpdate();

      // ---- 1. Pichhli baar ka download pada hai? Bas laga do ----
      if (info.installStatus == InstallStatus.downloaded) {
        log('naram update :: pichhla download pada hai, laga rahe hain');
        await InAppUpdate.completeFlexibleUpdate();
        return;
      }

      // ---- 2. Naya version hai hi nahi ----
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        // adb se lagi app par hamesha yahi aata hai — ye normal hai
        log('naram update :: kuch naya nahi (${info.updateAvailability})');
        return;
      }

      // ---- 3. Play flexible ki ijaazat de raha hai? ----
      if (!info.flexibleUpdateAllowed) {
        log('naram update :: Play flexible ki ijaazat nahi de raha');
        return;
      }

      // ---- 4. Isi version ka banner abhi-abhi dikha chuke hain? ----
      final int naya = info.availableVersionCode ?? 0;
      if (_abhiNahiDikhana(naya)) {
        log('naram update :: $naya ka banner abhi-abhi dikhaya tha, chhod rahe hain');
        return;
      }

      // ---- 5. Banner dikhao ----
      //
      // Nishaan PEHLE lagate hain, banner BAAD mein. Ulta karne par: grahak
      // banner band karta hai, app band karta hai, aur nishaan kabhi lagta hi
      // nahi — yaani har baar app kholne par wahi banner. Bhale kabhi ek
      // banner chhoot jaye, par chidhana usse bura hai.
      await _nishaanLagao(naya);

      log('naram update :: banner dikha rahe hain (version $naya)');
      final natija = await InAppUpdate.startFlexibleUpdate();

      if (natija != AppUpdateResult.success) {
        log('naram update :: grahak ne mana kiya ya fail ($natija)');
        return;
      }

      // ---- 6. 🔴 Yahi wo line hai jo log bhool jaate hain ----
      //
      // Upar wala `await` tabhi poora hota hai jab download KHATAM ho chuka
      // ho. Ab file phone par hai, par lagi nahi. Ye line na chale to app
      // purani hi reh jayegi.
      log('naram update :: download poora, ab laga rahe hain');
      await InAppUpdate.completeFlexibleUpdate();
    } catch (e) {
      // Yahan kuch bhi fail ho to driver ko farak nahi padna chahiye — wo
      // app istemaal kar raha hai, update ki baat baad ki hai.
      log('naram update fail :: $e');
    }
  }

  static bool _abhiNahiDikhana(int naya) {
    try {
      final int pichhla = int.tryParse(Preferences.getString(_keyVersion)) ?? 0;
      if (pichhla != naya) return false; // naya version hai — zaroor dikhao

      final int kab = int.tryParse(Preferences.getString(_keyKab)) ?? 0;
      if (kab <= 0) return false;

      final int din = DateTime.now().difference(
        DateTime.fromMillisecondsSinceEpoch(kab),
      ).inDays;

      return din < _dobaraKitneDinBaad;
    } catch (e) {
      // Ginti na padh paye to dikha do — na dikhane se dikhana behtar hai
      return false;
    }
  }

  static Future<void> _nishaanLagao(int naya) async {
    try {
      await Preferences.setString(_keyVersion, '$naya');
      await Preferences.setString(_keyKab, '${DateTime.now().millisecondsSinceEpoch}');
    } catch (e) {
      log('naram update :: nishaan nahi laga paye :: $e');
    }
  }
}
