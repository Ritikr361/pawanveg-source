import 'dart:developer';

import 'package:customer/constant/constant.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/preferences.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

class MyProfileController extends GetxController {
  RxBool isLoading = true.obs;

  @override
  void onInit() {
    // TODO: implement onInit
    super.onInit();
    getThem();
    versionPadho();
  }

  /// Profile ke neeche dikhne wala "V : ..."
  ///
  /// Pehle ye Firestore ke `settings/Version` ke `app_version` se aata tha. Wo
  /// ek hi field TEENO app (grahak, dukaan, driver) padhte hain, isliye kisi
  /// ek ka number sahi rakho to baaki do galat dikhte the — aur live par to
  /// CodeCanyon ka demo "8.5" hi pada tha.
  ///
  /// Ab number phone par lagi app se hi uthate hain, yaani hamesha sach.
  RxString appVersion = "".obs;

  Future<void> versionPadho() async {
    try {
      final info = await PackageInfo.fromPlatform();
      appVersion.value = info.version;
    } catch (_) {
      appVersion.value = Constant.appVersion;
    }
  }

  RxString isDarkMode = "Light".obs;
  RxBool isDarkModeSwitch = false.obs;

  void getThem() {
    isDarkMode.value = Preferences.getString(Preferences.themKey);
    if (isDarkMode.value == "Dark") {
      isDarkModeSwitch.value = true;
    } else if (isDarkMode.value == "Light") {
      isDarkModeSwitch.value = false;
    } else {
      isDarkModeSwitch.value = false;
    }
    isLoading.value = false;
  }

  Future<bool> deleteUserFromServer() async {
    var url = '${Constant.websiteUrl}/api/delete-user';
    try {
      var response = await http.post(
        Uri.parse(url),
        body: {
          'uuid': FireStoreUtils.getCurrentUid(),
        },
      );
      log("deleteUserFromServer :: ${response.body}");
      if (response.statusCode == 200) {
        return true;
      } else {
        return false;
      }
    } catch (e) {
      return false;
    }
  }
}
