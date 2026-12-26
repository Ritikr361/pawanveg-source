import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';
import 'package:restaurant/app/Home_screen/home_screen.dart';
import 'package:restaurant/app/dine_in_order_screen/dine_in_order_screen.dart';
import 'package:restaurant/app/product_screens/product_list_screen.dart';
import 'package:restaurant/app/profile_screen/profile_screen.dart';
import 'package:restaurant/app/wallet_screen/wallet_screen.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/models/tax_model.dart';
import 'package:restaurant/models/vendor_model.dart';
import 'package:restaurant/utils/fire_store_utils.dart';
import 'package:restaurant/utils/notification_service.dart';

class DashBoardController extends GetxController {
  RxInt selectedIndex = 0.obs;
  RxList<NavigationItem> navigationItems = <NavigationItem>[].obs;

  @override
  void onInit() {
    getVendor();
    setNavigationItems();
    super.onInit();
  }

  @override
  void onReady() {
    super.onReady();
    // Android 14+: poori screen wale order alert ki ijaazat EK BAAR poochho.
    // Rok nahi — "Not now" dabao to app waise hi chalta hai.
    // Full-screen ki ijaazat 8 Oct 2026 ko hatayi — ab poochna nahi (manifest dekho)
    // Future.delayed(const Duration(seconds: 2), NotificationService.fullScreenEkBaarPoocho);

    // 27 Oct 2026: "Display over other apps" — naya order aate hi app khud
    // saamne (driver app jaisa). Din mein ek baar, sirf jab app saamne ho.
    Future.delayed(const Duration(seconds: 3), () {
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        NotificationService.overlayPoocho();
      }
    });
  }

  void setNavigationItems() {
    final baseItems = <NavigationItem>[
      const NavigationItem(
        label: "Home",
        iconPath: "assets/icons/ic_home.svg",
        page: HomeScreen(),
      ),
      if (Constant.isDineInEnable)
        NavigationItem(
          label: "Dine in",
          iconPath: "assets/icons/ic_dinein.svg",
          page: const DineInOrderScreen(),
          permissionModule: "Dine in Request",
        ),
      NavigationItem(
        label: "Products",
        iconPath: "assets/icons/ic_knife_fork.svg",
        page: const ProductListScreen(),
        permissionModule: "Manage Products",
      ),
      NavigationItem(
        label: "Wallet",
        iconPath: "assets/icons/ic_wallet.svg",
        page: const WalletScreen(),
        permissionModule: "Wallet",
      ),
      const NavigationItem(
        label: "Profile",
        iconPath: "assets/icons/ic_profile.svg",
        page: ProfileScreen(),
      ),
    ];

    // filter by permission
    navigationItems.value = baseItems.where((item) {
      if (item.permissionModule == null) return true;
      return Constant.getEmployeeRolePermission(module: item.permissionModule!) == true;
    }).toList();
  }

  Rx<VendorModel?> venderModel = VendorModel().obs;

  Future<void> getVendor() async {
    if (Constant.userModel?.vendorID?.isNotEmpty == true) {
      venderModel.value = await FireStoreUtils.getVendorById(Constant.userModel!.vendorID!);
      if (venderModel.value?.id?.isNotEmpty == true) {
        Constant.vendorAdminCommission = venderModel.value?.adminCommission;
      }
      await FireStoreUtils.getTaxList(double.parse(venderModel.value!.latitude.toString()), double.parse(venderModel.value!.longitude.toString())).then((value) {
        Constant.taxProductList = value!.where((TaxModel taxModel) => taxModel.scope == "product").toList();
      });
    }
  }

  DateTime? currentBackPressTime;
  RxBool canPopNow = false.obs;
}

class NavigationItem {
  final String label;
  final String iconPath;
  final Widget page;
  final String? permissionModule;

  const NavigationItem({
    required this.label,
    required this.iconPath,
    required this.page,
    this.permissionModule,
  });
}
