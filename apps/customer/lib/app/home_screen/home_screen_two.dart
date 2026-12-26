import 'package:customer/widget/chef_overlay.dart';
import 'package:customer/guide/guides.dart';
import 'package:customer/guide/guide_core.dart';
import 'package:customer/utils/auto_location.dart';
import 'dart:math';
import 'package:customer/app/advertisement_screens/all_advertisement_screen.dart';
import 'package:customer/app/auth_screen/login_screen.dart';
import 'package:customer/app/cart_screen/cart_screen.dart';
import 'package:customer/app/home_screen/category_restaurant_screen.dart';
import 'package:customer/app/home_screen/home_screen.dart';
import 'package:customer/app/home_screen/restaurant_list_screen.dart';
import 'package:customer/app/home_screen/story_view.dart';
import 'package:customer/app/home_screen/view_all_category_screen.dart';
import 'package:customer/app/location_permission_screen/location_permission_screen.dart';
import 'package:customer/app/restaurant_details_screen/restaurant_details_screen.dart';
import 'package:customer/app/search_screen/search_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/dash_board_controller.dart';
import 'package:customer/controllers/home_controller.dart';
import 'package:customer/models/coupon_model.dart';
import 'package:customer/models/story_model.dart';
import 'package:customer/models/vendor_category_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/themes/responsive.dart';
import 'package:customer/themes/round_button_fill.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/network_image_widget.dart';
import 'package:customer/utils/translation_notifier.dart';
import 'package:customer/widget/banner_patti.dart';
import 'package:customer/widget/bahar_ad.dart';
import 'package:customer/widget/hero_banner.dart';
import 'package:customer/app/celebration/celebration_home_card.dart';
import 'package:customer/widget/home_search_bar.dart';
import 'package:flutter/material.dart';
import 'package:customer/models/BannerModel.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

import 'discount_restaurant_list_screen.dart';
import 'package:customer/widget/dusre_app_ke_button.dart';

class HomeScreenTwo extends StatelessWidget {
  const HomeScreenTwo({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
      init: HomeController(),
      builder: (controller) {
        // 15 Oct 2026: top banner ho to Zomato jaisa bada banner — location/search
        // usi ke upar safed text mein (widget/hero_banner.dart)
        final bool hero = controller.bannerModel.isNotEmpty || const String.fromEnvironment('HERO_TEST').isNotEmpty;
        final Color sirText = hero ? Colors.white : (themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900);
        return ChefOverlay(child: Scaffold(
          backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
          body: controller.isLoading.value
              ? Constant.loader()
              : Constant.isZoneAvailable == false
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Image.asset(
                            "assets/images/location.gif",
                            height: 120,
                          ),
                          const SizedBox(
                            height: 12,
                          ),
                          TranslatedText(
                            "No Restaurants Found in Your Area",
                            style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800, fontSize: 22, fontFamily: AppThemeData.semiBold),
                          ),
                          const SizedBox(
                            height: 5,
                          ),
                          TranslatedText(
                            "Currently, there are no available restaurants in your zone. Try changing your location to find nearby options.",
                            textAlign: TextAlign.center,
                            style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey500, fontSize: 16, fontFamily: AppThemeData.bold),
                          ),
                          const SizedBox(
                            height: 20,
                          ),
                          RoundedButtonFill(
                            title: "Change Zone",
                            width: 55,
                            height: 5.5,
                            color: AppThemeData.primary300,
                            textColor: AppThemeData.grey50,
                            onPress: () async {
                              Get.offAll(const LocationPermissionScreen());
                            },
                          ),
                        ],
                      ),
                    )
                  : controller.isListView.value == false
                      ? Padding(padding: EdgeInsets.only(top: MediaQuery.of(context).viewPadding.top), child: const MapView())
                      : _homeDhaancha(
                          context,
                          banners: controller.bannerModel,
                          header: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          InkWell(
                                            onTap: () {
                                              DashBoardController dashBoardController = Get.put(DashBoardController());
                                              if (Constant.walletSetting == false) {
                                                dashBoardController.selectedIndex.value = 3;
                                              } else {
                                                dashBoardController.selectedIndex.value = 4;
                                              }
                                            },
                                            child: ClipOval(
                                              child: NetworkImageWidget(
                                                imageUrl: Constant.userModel == null ? "" : Constant.userModel!.profilePictureURL.toString(),
                                                height: 40,
                                                width: 40,
                                                errorWidget: Image.asset(
                                                  Constant.userPlaceHolder,
                                                  fit: BoxFit.cover,
                                                  height: 40,
                                                  width: 40,
                                                ),
                                              ),
                                            ),
                                          ),
                                          const SizedBox(
                                            width: 10,
                                          ),
                                          Expanded(
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.start,
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Constant.userModel == null
                                                    ? InkWell(
                                                        onTap: () {
                                                          Get.offAll(const LoginScreen());
                                                        },
                                                        child: TranslatedText(
                                                          "Login",
                                                          textAlign: TextAlign.center,
                                                          style: TextStyle(
                                                            fontFamily: AppThemeData.medium,
                                                            color: sirText,
                                                            fontSize: 12,
                                                          ),
                                                        ),
                                                      )
                                                    : TranslatedText(
                                                        "${Constant.userModel!.fullName()}",
                                                        textAlign: TextAlign.center,
                                                        style: TextStyle(
                                                          fontFamily: AppThemeData.medium,
                                                          color: sirText,
                                                          fontSize: 12,
                                                        ),
                                                      ),
                                                GuideTarget(id: 'home.address', child: InkWell(
                                                  // 13 Oct 2026: pata chunne ka option hataya — tap par GPS dobara (Sachin)
                                                  onTap: () => AutoLocation.dobaraLo(),
                                                  child: ValueListenableBuilder(
                                                      valueListenable: TranslationNotifier.refresh,
                                                      builder: (_, __, ___) {
                                                        return Text.rich(
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          TextSpan(
                                                            children: [
                                                              TextSpan(
                                                                text: Constant.selectedLocation.getFullAddress(),
                                                                style: TextStyle(
                                                                  fontFamily: AppThemeData.medium,
                                                                  overflow: TextOverflow.ellipsis,
                                                                  color: sirText,
                                                                  fontSize: 14,
                                                                ),
                                                              ),
                                                              WidgetSpan(
                                                                child: Padding(padding: const EdgeInsets.only(left: 4), child: Icon(Icons.my_location, size: 14, color: AppThemeData.primary300)),
                                                              ),
                                                            ],
                                                          ),
                                                        );
                                                      }),
                                                )),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(
                                            width: 5,
                                          ),
                                          GuideHelpButton(guide: Guides.home, color: hero ? Colors.white : AppThemeData.primary300),
                                          InkWell(
                                            onTap: () async {
                                              (await Get.to(const CartScreen()));
                                              controller.getCartData();
                                            },
                                            child: ClipOval(
                                              child: Container(
                                                  padding: const EdgeInsets.all(8.0),
                                                  color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                                  child: SvgPicture.asset(
                                                    "assets/icons/ic_shoping_cart.svg",
                                                    colorFilter: ColorFilter.mode(themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900, BlendMode.srcIn),
                                                  )),
                                            ),
                                          )
                                        ],
                                      ),
                                      const SizedBox(
                                        height: 10,
                                      ),
                                      GuideTarget(id: 'home.search', child: HomeSearchBar(
                                        onTap: () => Get.to(const SearchScreen(), arguments: {"vendorList": controller.allNearestRestaurant}),
                                      )),
                                      const SizedBox(
                                        height: 5,
                                      ),
                                    ],
                                  ),
                                ),
                          controller: controller,
                          body: Column(
                                children: [
                                        // 16 Oct 2026: party / event booking ka darwaza (app/celebration)
                                        const Padding(
                                          padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                                          child: CelebrationHomeCard(),
                                        ),
                                        controller.couponRestaurantList.isEmpty
                                            ? const SizedBox()
                                            : Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                                child: Column(
                                                  children: [
                                                    const SizedBox(
                                                      height: 20,
                                                    ),
                                                    OfferView(controller: controller),
                                                  ],
                                                ),
                                              ),
                                        controller.storyList.isEmpty || Constant.storyEnable == false
                                            ? const SizedBox()
                                            : Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                                child: Column(
                                                  children: [
                                                    const SizedBox(
                                                      height: 20,
                                                    ),
                                                    StoryView(controller: controller),
                                                  ],
                                                ),
                                              ),
                                        Visibility(
                                          visible: Constant.isEnableAdsFeature == true,
                                          child: controller.advertisementList.isEmpty
                                              ? const SizedBox()
                                              : Column(
                                                  children: [
                                                    const SizedBox(
                                                      height: 20,
                                                    ),
                                                    Container(
                                                      margin: const EdgeInsets.symmetric(horizontal: 16),
                                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                                      decoration: BoxDecoration(
                                                        borderRadius: BorderRadius.circular(20),
                                                        color: AppThemeData.primary300.withAlpha(40),
                                                      ),
                                                      child: Column(
                                                        mainAxisAlignment: MainAxisAlignment.start,
                                                        crossAxisAlignment: CrossAxisAlignment.start,
                                                        children: [
                                                          Row(
                                                            children: [
                                                              Expanded(
                                                                child: TranslatedText(
                                                                  "Highlights for you",
                                                                  textAlign: TextAlign.start,
                                                                  style: TextStyle(
                                                                    fontFamily: AppThemeData.semiBold,
                                                                    fontSize: 16,
                                                                    color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                                                  ),
                                                                ),
                                                              ),
                                                              InkWell(
                                                                onTap: () {
                                                                  Get.to(AllAdvertisementScreen())?.then((value) {
                                                                    controller.getFavouriteRestaurant();
                                                                  });
                                                                },
                                                                child: TranslatedText(
                                                                  "See all",
                                                                  textAlign: TextAlign.center,
                                                                  style: TextStyle(
                                                                    fontFamily: AppThemeData.regular,
                                                                    color: themeChange.getThem() ? AppThemeData.primary300 : AppThemeData.primary300,
                                                                  ),
                                                                ),
                                                              )
                                                            ],
                                                          ),
                                                          const SizedBox(
                                                            height: 16,
                                                          ),
                                                          SizedBox(
                                                            height: 220,
                                                            child: ListView.builder(
                                                              physics: const BouncingScrollPhysics(),
                                                              scrollDirection: Axis.horizontal,
                                                              itemCount: controller.advertisementList.length >= 10 ? 10 : controller.advertisementList.length,
                                                              padding: EdgeInsets.all(0),
                                                              itemBuilder: (BuildContext context, int index) {
                                                                return AdvertisementHomeCard(controller: controller, model: controller.advertisementList[index]);
                                                              },
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                        controller.allNearestRestaurant.isEmpty
                                            ? const SizedBox()
                                            : Column(
                                                children: [
                                                  const SizedBox(
                                                    height: 20,
                                                  ),
                                                  RestaurantView(
                                                    controller: controller,
                                                  ),
                                                ],
                                              ),
                                      ],
                                    ),
                        ),
          floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
          // ====================================================================
          //  1 Sep 2026 — YAHAN PEHLE TEEN CHEEZEIN THI, TEENON HATA DI
          //
          //  list/map ka toggle, QR code scan, aur Delivery/TakeAway ka
          //  dropdown. Sachin: "ye sab hata diye, kyunki ye hamare consumer ke
          //  kisi bhi kaam ke nahi the."
          //
          //  Unki jagah ab do button — grahak ko Kukdukoo (non-veg khana) aur
          //  Papto (ride) app par le jaane wale. Poori wajah aur design ka
          //  hisaab `widget/dusre_app_ke_button.dart` ke upar likha hai.
          //
          //  ⚠️ Dropdown hatne ka matlab: ab TakeAway chunne ka koi raasta
          //  nahi bacha. Isliye `HomeController` mein delivery type hamesha
          //  "Delivery" par set kiya jaata hai — warna jis grahak ke phone par
          //  purana "TakeAway" save pada tha wo usi mein HAMESHA ke liye
          //  atak jaata, aur badalne ka koi tarika hi nahi hota.
          // ====================================================================
          floatingActionButton: const DusreAppKeButton(),
        ));
      },
    );
  }
}

class CategoryView extends StatelessWidget {
  final HomeController controller;

  const CategoryView({super.key, required this.controller});

  /// Category ka naam saaf kar ke dikhata hai.
  ///
  /// Panel mein naam haath se likhe gaye hain, isliye kai mein aage-peeche
  /// khaali jagah hai ("Tea ", " Mithai") aur kai chhote akshar se shuru hote
  /// hain ("vegetable", "fast food"). App mein sab ek jaise dikhne chahiye.
  static String _saafNaam(String? kachcha) {
    final String naam = (kachcha ?? "").trim().replaceAll(RegExp(r"\s+"), " ");
    if (naam.isEmpty) return "";
    return naam
        .split(" ")
        .map((shabd) => shabd.isEmpty ? shabd : "${shabd[0].toUpperCase()}${shabd.substring(1).toLowerCase()}")
        .join(" ");
  }

  Widget _categoryItem(BuildContext context, DarkThemeProvider themeChange, VendorCategoryModel vendorCategoryModel) {
    final String naam = _saafNaam(vendorCategoryModel.title);
    final String photo = (vendorCategoryModel.photo ?? "").toString().trim();

    return InkWell(
      onTap: () {
        Get.to(const CategoryRestaurantScreen(), arguments: {"vendorCategoryModel": vendorCategoryModel, "dineIn": false});
      },
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipOval(
              child: SizedBox(
                width: 68,
                height: 68,
                child: photo.isEmpty
                    // Photo nahi hai — khaali grey gola bura lagta hai, isliye
                    // brand ke halke rang ka gola aur usme pehla akshar.
                    ? Container(
                        color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.primary50,
                        alignment: Alignment.center,
                        child: Text(
                          naam.isEmpty ? "?" : naam[0],
                          style: TextStyle(
                            fontSize: 24,
                            fontFamily: AppThemeData.semiBold,
                            color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.primary300,
                          ),
                        ),
                      )
                    : NetworkImageWidget(imageUrl: photo, fit: BoxFit.cover),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 20,
              child: TranslatedText(
                naam,
                textAlign: TextAlign.center,
                maxLines: 1,
                style: TextStyle(
                  overflow: TextOverflow.ellipsis,
                  fontFamily: AppThemeData.medium,
                  color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return Container(
      decoration: ShapeDecoration(
        color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              height: 10,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TranslatedText(
                          "Our Categories",
                          style: TextStyle(
                            fontFamily: AppThemeData.extraBold,
                            color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          Get.to(const ViewAllCategoryScreen());
                        },
                        child: TranslatedText(
                          "See all",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppThemeData.medium,
                            color: themeChange.getThem() ? AppThemeData.primary300 : AppThemeData.primary300,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(
              height: 10,
            ),
            // Pehle ye 4 ke khaanche (grid) mein tha. 5 category hone par
            // paanchvi akeli doosri line mein chali jaati thi aur uske bagal
            // mein poora khaali safed dabba dikhta tha.
            //
            // 23 Aug 2026 — do sudhaar aur:
            //   1. DO LINE ki rail. Asli data mein 59 category hain; ek hi
            //      line mein grahak ko bahut door tak sarkana padta tha.
            //   2. Jinki photo nahi hai (11 category) unke liye khaali grey
            //      gola nahi, balki brand ke rang ka gola with pehla akshar.
            SizedBox(
              height: 208,
              child: Builder(
                builder: (context) {
                  // Kram: `pv_order` ke hisaab se (jo category zyada dukaanon
                  // mein hai wo pehle). Jinme ye nahi hai wo aakhir mein.
                  final sabhi = [...controller.vendorCategoryModel]
                    ..sort((a, b) => (a.pvOrder ?? 9999).compareTo(b.pvOrder ?? 9999));
                  // Saari category dikhti hain — bagal mein sarka kar (right
                  // to left) dekhi ja sakti hain, jaise Zomato/Swiggy mein.
                  final list = sabhi;
                  // Do-do ka joda bana lete hain: har khambhe mein upar-neeche
                  // do category. Isse rail aadhi lambi ho jaati hai.
                  final int columns = (list.length / 2).ceil();
                  return ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    itemCount: columns,
                    separatorBuilder: (context, index) => const SizedBox(width: 14),
                    itemBuilder: (context, column) {
                      final int upar = column * 2;
                      final int neeche = upar + 1;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _categoryItem(context, themeChange, list[upar]),
                          const SizedBox(height: 14),
                          if (neeche < list.length)
                            _categoryItem(context, themeChange, list[neeche])
                          else
                            const SizedBox(width: 72, height: 94),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OfferView extends StatelessWidget {
  final HomeController controller;

  const OfferView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return Container(
      decoration: ShapeDecoration(
        color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              height: 10,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TranslatedText(
                          "Large Discounts",
                          style: TextStyle(
                            fontFamily: AppThemeData.extraBold,
                            color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () {
                          Get.to(const DiscountRestaurantListScreen(),
                              arguments: {"vendorList": controller.couponRestaurantList, "couponList": controller.couponList, "title": "Discounts Restaurants"});
                        },
                        child: TranslatedText(
                          "See all",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: AppThemeData.medium,
                            color: themeChange.getThem() ? AppThemeData.primary300 : AppThemeData.primary300,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(
              height: 10,
            ),
            SizedBox(
                width: MediaQuery.of(context).size.width,
                height: MediaQuery.of(context).size.width * 0.32,
                child: ListView.builder(
                    shrinkWrap: true,
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: controller.couponRestaurantList.length >= 15 ? 15 : controller.couponRestaurantList.length,
                    itemBuilder: (context, index) {
                      VendorModel vendorModel = controller.couponRestaurantList[index];
                      CouponModel offerModel = controller.couponList[index];
                      return InkWell(
                        onTap: () {
                          Get.to(const RestaurantDetailsScreen(), arguments: {"vendorModel": vendorModel});
                        },
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: SizedBox(
                            width: Responsive.width(34, context),
                            child: ClipRRect(
                              borderRadius: const BorderRadius.all(Radius.circular(10)),
                              child: Stack(
                                children: [
                                  NetworkImageWidget(
                                    imageUrl: vendorModel.photo.toString(),
                                    fit: BoxFit.cover,
                                    height: Responsive.height(100, context),
                                    width: Responsive.width(100, context),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: const Alignment(-0.00, -1.00),
                                        end: const Alignment(0, 1),
                                        colors: [Colors.black.withOpacity(0), AppThemeData.grey900],
                                      ),
                                    ),
                                  ),
                                  Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        children: [
                                          TranslatedText(
                                            vendorModel.title.toString(),
                                            textAlign: TextAlign.start,
                                            maxLines: 1,
                                            style: TextStyle(
                                              fontSize: 18,
                                              overflow: TextOverflow.ellipsis,
                                              fontFamily: AppThemeData.semiBold,
                                              color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey50,
                                            ),
                                          ),
                                          const SizedBox(
                                            height: 5,
                                          ),
                                          RoundedButtonFill(
                                            title:
                                                "${offerModel.discountType == "Fix Price" ? "${Constant.currencyModel!.symbol}" : ""}${offerModel.discount}${offerModel.discountType == "Percentage" ? "% off" : "off"}",
                                            color: Colors.primaries[Random().nextInt(Colors.primaries.length)],
                                            textColor: AppThemeData.grey50,
                                            width: 20,
                                            height: 3.5,
                                            onPress: () async {},
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    })),
            const SizedBox(
              height: 20,
            ),
          ],
        ),
      ),
    );
  }
}

/// Home ki upar wali banner patti.
///
/// Poora kaam ab `widget/banner_patti.dart` mein hai — chaaron jagah ek hi code
/// chalta hai. (7 Sep 2026: pehle ye code chaar jagah copy tha aur banner ka
/// sudhaar har baar kisi ek jagah chhoot jaata tha.)
/// Home ka dhaancha. Top banner na ho to pehle jaisa: header upar tika, neeche
/// list sarakti hai. Banner ho to header banner ke upar, aur dono list ke saath
/// upar sarak jaate hain (Zomato jaisa) — 15 Oct 2026.
Widget _homeDhaancha(BuildContext context, {required List<BannerModel> banners, required Widget header, required HomeController controller, required Widget body}) {
  // Sirf jaanch ki build ke liye: `--dart-define=HERO_TEST=<link>` se nakli banner
  // (live Firestore mein banner daale bina). Asli build mein ye khaali rehta hai.
  const jaanch = String.fromEnvironment('HERO_TEST');
  if (banners.isEmpty && jaanch.isNotEmpty) {
    // "link~redirect" — redirect Play Store ka link ho to banner dabane par wahi
    banners = jaanch.split('|').map((u) {
      final t = u.split('~');
      return BannerModel(photo: t[0], title: 'test', redirect_type: t.length > 1 ? 'external_link' : null, redirect_id: t.length > 1 ? t[1] : null);
    }).toList();
  }
  // 16 Oct 2026 (Sachin): scroll karne par sab upar jaaye, par CATEGORY upar
  // ATAK jaaye taaki hamesha dikhti rahe. Isliye CustomScrollView + pinned
  // header: pehle do line ka poora khaana, sarakne par ek line ki patti.
  final upar = MediaQuery.of(context).viewPadding.top;
  Widget sarakna({required bool heroHai}) => CustomScrollView(
        slivers: [
          if (heroHai) SliverToBoxAdapter(child: HeroBanner(banners: banners, header: header)),
          SliverPersistentHeader(
            pinned: true,
            // Bada banner ho to patti screen ke bilkul upar atakti hai — status
            // bar ki jagah chhodni padti hai. Bina banner ke header upar tika hai.
            delegate: _CategoryAtak(controller: controller, uparJagah: heroHai ? upar : 0),
          ),
          SliverPadding(
            // Neeche tairti hui patti warna aakhri restaurant ko dhak leti hai.
            padding: const EdgeInsets.only(bottom: 80),
            sliver: SliverToBoxAdapter(child: body),
          ),
        ],
      );
  if (banners.isEmpty) {
    return Padding(
      padding: EdgeInsets.only(top: upar),
      child: Column(children: [header, Expanded(child: sarakna(heroHai: false))]),
    );
  }
  return sarakna(heroHai: true);
}

/// Category jo scroll par upar atak jaati hai.
/// Khula: "Our Categories" ka poora do line wala khaana. Simta: ek line ki patti.
class _CategoryAtak extends SliverPersistentHeaderDelegate {
  _CategoryAtak({required this.controller, required this.uparJagah});

  final HomeController controller;
  final double uparJagah;

  static const double _khulaKhaana = 300; // 20 upar ki jagah + poora card
  static const double _patti = 96;

  @override
  double get maxExtent => uparJagah + _khulaKhaana;
  @override
  double get minExtent => uparJagah + _patti;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final t = (shrinkOffset / (maxExtent - minExtent)).clamp(0.0, 1.0);
    final khulaDikhe = (1 - t * 1.6).clamp(0.0, 1.0);
    final pattiDikhe = ((t - 0.45) / 0.55).clamp(0.0, 1.0);
    return Container(
      decoration: BoxDecoration(
        color: dark ? AppThemeData.surfaceDark : AppThemeData.surface,
        boxShadow: t >= 1 ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 8, offset: Offset(0, 3))] : null,
      ),
      padding: EdgeInsets.only(top: uparJagah),
      child: Stack(
        children: [
          if (khulaDikhe > 0)
            Opacity(
              opacity: khulaDikhe,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.topCenter,
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                    child: GuideTarget(id: 'home.category', child: CategoryView(controller: controller)),
                  ),
                ),
              ),
            ),
          if (pattiDikhe > 0)
            Opacity(
              opacity: pattiDikhe,
              child: IgnorePointer(ignoring: pattiDikhe < 0.5, child: _CategoryPatti(controller: controller)),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _CategoryAtak old) => true; // category ki list badal sakti hai
}

/// Ek line ki chhoti category patti — upar atki hui
class _CategoryPatti extends StatelessWidget {
  const _CategoryPatti({required this.controller});
  final HomeController controller;

  Widget _gola(bool dark, Widget andar) => ClipOval(
        child: Container(width: 52, height: 52, color: dark ? AppThemeData.grey800 : AppThemeData.primary50, alignment: Alignment.center, child: andar),
      );

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final sabhi = [...controller.vendorCategoryModel]..sort((a, b) => (a.pvOrder ?? 9999).compareTo(b.pvOrder ?? 9999));
    final naamRang = dark ? AppThemeData.grey50 : AppThemeData.grey900;
    return SizedBox(
      height: _CategoryAtak._patti,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
        itemCount: sabhi.length + 1,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (context, i) {
          final aakhri = i == sabhi.length;
          final c = aakhri ? null : sabhi[i];
          final naam = aakhri ? "See all" : CategoryView._saafNaam(c!.title);
          final photo = aakhri ? "" : (c!.photo ?? "").toString().trim();
          return InkWell(
            onTap: () => aakhri
                ? Get.to(const ViewAllCategoryScreen())
                : Get.to(const CategoryRestaurantScreen(), arguments: {"vendorCategoryModel": c, "dineIn": false}),
            child: SizedBox(
              width: 56,
              child: Column(children: [
                aakhri
                    ? _gola(dark, Icon(Icons.arrow_forward_rounded, color: AppThemeData.primary300))
                    : photo.isEmpty
                        ? _gola(dark,
                            Text(naam.isEmpty ? "?" : naam[0], style: TextStyle(fontSize: 20, fontFamily: AppThemeData.semiBold, color: AppThemeData.primary300)))
                        : ClipOval(child: SizedBox(width: 52, height: 52, child: NetworkImageWidget(imageUrl: photo, fit: BoxFit.cover))),
                const SizedBox(height: 4),
                Text(naam,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, fontFamily: AppThemeData.medium, color: aakhri ? AppThemeData.primary300 : naamRang)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class BannerView extends StatelessWidget {
  final HomeController controller;

  const BannerView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return BannerPatti(
      banners: controller.bannerModel,
      pageController: controller.pageController.value,
      currentPage: controller.currentPage,
    );
  }
}

class StoryView extends StatelessWidget {
  final HomeController controller;

  const StoryView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return Container(
      height: Responsive.height(32, context),
      decoration: const BoxDecoration(borderRadius: BorderRadius.all(Radius.circular(20)), image: DecorationImage(image: AssetImage("assets/images/story_bg.png"), fit: BoxFit.cover)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TranslatedText(
                        "Stories",
                        style: TextStyle(
                          fontFamily: AppThemeData.extraBold,
                          color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey50,
                          fontSize: 18,
                        ),
                      ),
                    )
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: controller.storyList.length,
                scrollDirection: Axis.horizontal,
                itemBuilder: (context, index) {
                  StoryModel storyModel = controller.storyList[index];
                  return Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                            builder: (context) => MoreStories(
                                  storyList: controller.storyList,
                                  index: index,
                                )));
                      },
                      child: SizedBox(
                        width: 134,
                        child: ClipRRect(
                          borderRadius: const BorderRadius.all(Radius.circular(10)),
                          child: Stack(
                            children: [
                              NetworkImageWidget(
                                imageUrl: storyModel.videoThumbnail.toString(),
                                fit: BoxFit.cover,
                                height: Responsive.height(100, context),
                                width: Responsive.width(100, context),
                              ),
                              Container(
                                color: Colors.black.withOpacity(0.30),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
                                child: FutureBuilder(
                                    future: FireStoreUtils.getVendorById(storyModel.vendorID.toString()),
                                    builder: (context, snapshot) {
                                      if (snapshot.connectionState == ConnectionState.waiting) {
                                        return Constant.loader();
                                      } else {
                                        if (snapshot.hasError) {
                                          return Center(child: TranslatedText('Error: ${snapshot.error}'));
                                        } else if (snapshot.data == null) {
                                          return const SizedBox();
                                        } else {
                                          VendorModel vendorModel = snapshot.data!;
                                          return Row(
                                            mainAxisAlignment: MainAxisAlignment.start,
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              ClipOval(
                                                child: NetworkImageWidget(
                                                  imageUrl: vendorModel.photo.toString(),
                                                  width: 30,
                                                  height: 30,
                                                  fit: BoxFit.cover,
                                                ),
                                              ),
                                              const SizedBox(
                                                width: 4,
                                              ),
                                              Expanded(
                                                child: Column(
                                                  mainAxisAlignment: MainAxisAlignment.start,
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    TranslatedText(
                                                      vendorModel.title.toString(),
                                                      textAlign: TextAlign.center,
                                                      maxLines: 1,
                                                      style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                        overflow: TextOverflow.ellipsis,
                                                        fontWeight: FontWeight.w700,
                                                      ),
                                                    ),
                                                    Row(
                                                      children: [
                                                        SvgPicture.asset("assets/icons/ic_star.svg"),
                                                        const SizedBox(
                                                          width: 5,
                                                        ),
                                                        Text(
                                                          "${Constant.calculateReview(reviewCount: vendorModel.reviewsCount.toString(), reviewSum: vendorModel.reviewsSum!.toStringAsFixed(0))} ${'reviews'}",
                                                          textAlign: TextAlign.center,
                                                          maxLines: 1,
                                                          style: const TextStyle(
                                                            color: AppThemeData.warning300,
                                                            fontSize: 10,
                                                            overflow: TextOverflow.ellipsis,
                                                            fontWeight: FontWeight.w700,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          );
                                        }
                                      }
                                    }),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(
            height: 10,
          ),
        ],
      ),
    );
  }
}

class RestaurantView extends StatelessWidget {
  final HomeController controller;

  const RestaurantView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return Container(
      color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              height: 10,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: TranslatedText(
                      "Best Restaurants",
                      style: TextStyle(
                        fontFamily: AppThemeData.semiBold,
                        color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () {
                      Get.to(const RestaurantListScreen(), arguments: {"vendorList": controller.allNearestRestaurant, "title": "Best Restaurants"});
                    },
                    child: TranslatedText(
                      "See all",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: AppThemeData.medium,
                        color: themeChange.getThem() ? AppThemeData.primary300 : AppThemeData.primary300,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(
              height: 10,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ListView.builder(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                scrollDirection: Axis.vertical,
                itemCount: controller.allNearestRestaurant.length,
                itemBuilder: (BuildContext context, int index) {
                  VendorModel vendorModel = controller.allNearestRestaurant[index];

                  List<CouponModel> tempList = [];
                  List<double> discountAmountTempList = [];
                  for (var element in controller.couponList) {
                    if (vendorModel.id == element.resturantId && element.expiresAt!.toDate().isAfter(DateTime.now())) {
                      tempList.add(element);
                      discountAmountTempList.add(double.parse(element.discount.toString()));
                    }
                  }
                  final Widget dukaanCard = GuideTarget(id: 'home.dukaan0', child: InkWell(
                    onTap: () {
                      Get.to(const RestaurantDetailsScreen(), arguments: {"vendorModel": vendorModel});
                    },
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Container(
                        decoration: ShapeDecoration(
                          color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // ── PHOTO (poori chaudai) aur uske upar ki cheezein ──
                            //
                            // 23 Aug 2026 — card ka dhaancha badla. Pehle photo
                            // baayen thi aur rating + doori + samay + "Pure Veg"
                            // sab EK hi horizontal scroll wali line mein the.
                            // Chhoti jagah mein wo line tooti dikhti thi (rating
                            // bahar chali jaati thi, aur "14 km" ke bilkul saath
                            // "15-25 min" likha aata tha jo mel nahi khata).
                            //
                            // Ab teeno alag jagah par hain: samay PHOTO par,
                            // rating naam ke BAGAL mein, doori naam ke NEECHE.
                            // Isliye ye kabhi aapas mein nahi bhidte.
                            ClipRRect(
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
                              child: Stack(
                                children: [
                                  NetworkImageWidget(
                                    height: Responsive.height(20, context),
                                    width: Responsive.width(100, context),
                                    imageUrl: vendorModel.photo.toString(),
                                    fit: BoxFit.cover,
                                  ),
                                  // Photo ke neeche halka andhera, taaki upar
                                  // rakhi cheezein har photo par padhi ja sakein.
                                  Positioned.fill(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topCenter,
                                          end: Alignment.bottomCenter,
                                          colors: [
                                            Colors.black.withOpacity(0.35),
                                            Colors.black.withOpacity(0.0),
                                          ],
                                          stops: const [0.0, 0.45],
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 10,
                                    left: 10,
                                    child: Builder(
                                      builder: (context) {
                                        final String eta = Constant.deliveryEtaBetween(
                                          lat1: vendorModel.latitude.toString(),
                                          lng1: vendorModel.longitude.toString(),
                                          lat2: Constant.selectedLocation.location!.latitude.toString(),
                                          lng2: Constant.selectedLocation.location!.longitude.toString(),
                                        );
                                        final bool freeDelivery =
                                            vendorModel.isSelfDelivery == true && Constant.isSelfDeliveryFeature == true;
                                        if (eta.isEmpty && freeDelivery == false) {
                                          return const SizedBox();
                                        }
                                        return Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: Colors.black.withOpacity(0.65),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (eta.isNotEmpty)
                                                Text(
                                                  eta,
                                                  maxLines: 1,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    overflow: TextOverflow.ellipsis,
                                                    fontFamily: AppThemeData.semiBold,
                                                    color: AppThemeData.grey50,
                                                  ),
                                                ),
                                              if (eta.isNotEmpty && freeDelivery)
                                                const Padding(
                                                  padding: EdgeInsets.symmetric(horizontal: 6),
                                                  child: Icon(Icons.circle, size: 4, color: AppThemeData.grey50),
                                                ),
                                              if (freeDelivery)
                                                const TranslatedText(
                                                  "Free Delivery",
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    overflow: TextOverflow.ellipsis,
                                                    fontFamily: AppThemeData.semiBold,
                                                    color: AppThemeData.grey50,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // ── Naam + rating ka hara badge ──────────────
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: TranslatedText(
                                          vendorModel.title.toString(),
                                          textAlign: TextAlign.start,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 18,
                                            overflow: TextOverflow.ellipsis,
                                            fontFamily: AppThemeData.semiBold,
                                            color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                          ),
                                        ),
                                      ),
                                      // Rating tabhi dikhate hain jab kisi ne di ho.
                                      // Warna har dukaan par "0.0" likha aata tha,
                                      // jo bharosa ghatata hai.
                                      if ((vendorModel.reviewsCount ?? 0) > 0)
                                        Padding(
                                          padding: const EdgeInsets.only(left: 8),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: AppThemeData.success400,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                SvgPicture.asset(
                                                  "assets/icons/ic_star.svg",
                                                  width: 12,
                                                  height: 12,
                                                  colorFilter: const ColorFilter.mode(AppThemeData.grey50, BlendMode.srcIn),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  Constant.calculateReview(
                                                    reviewCount: vendorModel.reviewsCount.toString(),
                                                    reviewSum: vendorModel.reviewsSum.toString(),
                                                  ),
                                                  maxLines: 1,
                                                  style: const TextStyle(
                                                    fontSize: 12,
                                                    fontFamily: AppThemeData.semiBold,
                                                    color: AppThemeData.grey50,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  // ── Mohalla • doori (ek saaf line) ───────────
                                  TranslatedText(
                                    "${vendorModel.location} • ${Constant.getDistance(
                                      lat1: vendorModel.latitude.toString(),
                                      lng1: vendorModel.longitude.toString(),
                                      lat2: Constant.selectedLocation.location!.latitude.toString(),
                                      lng2: Constant.selectedLocation.location!.longitude.toString(),
                                    )} ${Constant.distanceType}",
                                    textAlign: TextAlign.start,
                                    maxLines: 1,
                                    style: TextStyle(
                                      overflow: TextOverflow.ellipsis,
                                      fontFamily: AppThemeData.medium,
                                      fontWeight: FontWeight.w500,
                                      color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  // ── "Pure Veg" — Pawanveg ki sabse badi baat ──
                                  Container(
                                    decoration: BoxDecoration(
                                      color: themeChange.getThem() ? AppThemeData.success500 : AppThemeData.lightGreen,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SvgPicture.asset("assets/icons/ic_veg.svg", width: 12, height: 12),
                                        const SizedBox(width: 6),
                                        TranslatedText(
                                          "Pure Veg",
                                          style: TextStyle(
                                            fontFamily: AppThemeData.semiBold,
                                            fontSize: 11,
                                            color: themeChange.getThem() ? AppThemeData.success100 : AppThemeData.success400,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // ── Offer ki patti (sabse neeche, poori chaudai) ──
                            if (discountAmountTempList.isEmpty)
                              const SizedBox(height: 12)
                            else
                              Padding(
                                padding: const EdgeInsets.only(top: 10),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: themeChange.getThem() ? AppThemeData.warning600 : AppThemeData.warning100,
                                    borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.local_offer_outlined,
                                        size: 14,
                                        color: themeChange.getThem() ? AppThemeData.warning100 : AppThemeData.warning600,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          "${"Upto".tr} ${discountAmountTempList.reduce(min)}${"% OFF".tr}",
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 12,
                                            overflow: TextOverflow.ellipsis,
                                            fontFamily: AppThemeData.semiBold,
                                            color: themeChange.getThem() ? AppThemeData.warning100 : AppThemeData.warning600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ));

                  // 27 Nov 2026: har 4 dukaan ke baad ek bahar ka ad (widget/bahar_ad.dart).
                  // Har ad list mein ek hi baar aata hai — 1 ad ho to 20 dukaan mein 5 baar
                  // wahi dikhna grahak ko chidhata. 4 se kam dukaan hon to aakhri ke baad.
                  final int kul = controller.allNearestRestaurant.length;
                  final bool adKiJagah = (index + 1) % 4 == 0 || (kul < 4 && index == kul - 1);
                  final int adKram = kul < 4 ? 0 : (index + 1) ~/ 4 - 1;
                  if (adKiJagah && adKram < controller.baharListAds.length) {
                    return Column(children: [dukaanCard, BaharAdBadaCard(ad: controller.baharListAds[adKram])]);
                  }
                  return dukaanCard;
                },
              ),
            )
          ],
        ),
      ),
    );
  }
}
