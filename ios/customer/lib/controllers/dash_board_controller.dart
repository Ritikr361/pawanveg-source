import 'package:customer/utils/product_link.dart';
import 'package:customer/app/home_screen/home_screen.dart';
import 'package:customer/app/home_screen/home_screen_two.dart';
import 'package:customer/app/order_list_screen/order_screen.dart';
import 'package:customer/app/profile_screen/profile_screen.dart';
import 'package:customer/app/wallet_screen/wallet_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/utils/live_track.dart';
import 'package:get/get.dart';
import 'package:customer/app/khelo/khelo_screen.dart';

class DashBoardController extends GetxController {
  RxInt selectedIndex = 0.obs;

  RxList pageList = [].obs;

  @override
  void onInit() {
    // TODO: implement onInit

    super.onInit();
    getInit();
    // Share kiye product ka link aaya ho to ab kholo
    ProductLink.dashboardTaiyar();
    // Neeche ke tab (Home/Orders/Profile) alag route nahi hain — live support ko
    // unka naam yahin se jaata hai (utils/live_track.dart)
    ever(selectedIndex, (int i) {
      if (i < pageList.length) LiveTrack.screen('DashBoard/${pageList[i].runtimeType}');
    });
  }

  Future<void> getInit() async {
    // Test build live jaisa home dikhaye: --dart-define=HOME_THEME=theme_1
    const jaanchTheme = String.fromEnvironment('HOME_THEME');
    if ((jaanchTheme.isNotEmpty ? jaanchTheme : Constant.theme) == "theme_2") {
      if (Constant.walletSetting == false) {
        pageList.value = [
          const HomeScreen(),
          const KheloScreen(), // 16 Oct 2026: Favourites ki jagah Khelo (Favourites ab Profile mein)
          const OrderScreen(),
          const ProfileScreen(),
        ];
      } else {
        pageList.value = [
          const HomeScreen(),
          const KheloScreen(), // 16 Oct 2026: Favourites ki jagah Khelo (Favourites ab Profile mein)
          const WalletScreen(),
          const OrderScreen(),
          const ProfileScreen(),
        ];
      }
    } else {
      if (Constant.walletSetting == false) {
        pageList.value = [
          const HomeScreenTwo(),
          const KheloScreen(), // 16 Oct 2026: Favourites ki jagah Khelo (Favourites ab Profile mein)
          const OrderScreen(),
          const ProfileScreen(),
        ];
      } else {
        pageList.value = [
          const HomeScreenTwo(),
          const KheloScreen(), // 16 Oct 2026: Favourites ki jagah Khelo (Favourites ab Profile mein)
          const WalletScreen(),
          const OrderScreen(),
          const ProfileScreen(),
        ];
      }
    }
  }

  DateTime? currentBackPressTime;
  RxBool canPopNow = false.obs;
}
