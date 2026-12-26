import 'package:customer/utils/product_link.dart';
import 'package:customer/guide/guides.dart';
import 'package:customer/guide/guide_core.dart';
import 'package:badges/badges.dart' as badges;
import 'package:customer/app/auth_screen/login_screen.dart';
import 'package:customer/app/cart_screen/cart_screen.dart';
import 'package:customer/app/dine_in_screeen/dine_in_details_screen.dart';
import 'package:customer/app/review_list_screen/review_list_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/controllers/restaurant_details_controller.dart';
import 'package:customer/models/cart_product_model.dart';
import 'package:customer/models/coupon_model.dart';
import 'package:customer/models/favourite_item_model.dart';
import 'package:customer/models/favourite_model.dart';
import 'package:customer/models/product_model.dart';
import 'dart:async';

import 'package:customer/models/vendor_category_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/themes/responsive.dart';
import 'package:customer/themes/round_button_fill.dart';
import 'package:customer/themes/text_field_widget.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/utils/dynamic_traslator.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/network_image_widget.dart';
import 'package:flutter/material.dart';
import 'package:customer/widget/translated_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';

class RestaurantDetailsScreen extends StatelessWidget {
  const RestaurantDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
        init: RestaurantDetailsController(),
        autoRemove: false,
        builder: (controller) {
          return Scaffold(
            bottomNavigationBar: cartItem.isEmpty
                ? null
                : GuideTarget(id: 'menu.cart', child: InkWell(
                    onTap: () {
                      Get.to(const CartScreen());
                    },
                    child: Container(
                      height: 60,
                      decoration: BoxDecoration(
                        color: AppThemeData.primary300,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          TranslatedText(
                            '${cartItem.length} ${'items'}',
                            style: TextStyle(
                              fontFamily: AppThemeData.medium,
                              color: AppThemeData.grey50,
                              fontSize: 16,
                            ),
                          ),
                          TranslatedText(
                            'View Cart',
                            style: TextStyle(
                              fontFamily: AppThemeData.semiBold,
                              color: AppThemeData.grey50,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )),
            body: NotificationListener<ScrollNotification>(
              // Scroll karte waqt patti mein wahi category chamke jo screen par hai
              onNotification: (n) {
                controller.scrollParCategoryDekho(MediaQuery.of(context).size.height * 0.15 + 160 + 60);
                return false;
              },
              child: NestedScrollView(
              headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
                return <Widget>[
                  SliverAppBar(
                    actions: [GuideHelpButton(guide: Guides.dukaan)],
                    expandedHeight: Responsive.height(30, context),
                    floating: true,
                    pinned: true,
                    automaticallyImplyLeading: false,
                    backgroundColor: AppThemeData.primary300,
                    title: Row(
                      children: [
                        InkWell(
                          onTap: () {
                            Get.back();
                          },
                          child: Icon(
                            Icons.arrow_back,
                            color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey50,
                          ),
                        ),
                        const Expanded(child: SizedBox()),
                        Visibility(
                          visible: (controller.vendorModel.value.isSelfDelivery == true && Constant.isSelfDeliveryFeature == true),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: AppThemeData.lightGreen,
                                  borderRadius: BorderRadius.circular(120), // Optional
                                ),
                                child: Row(
                                  children: [
                                    SvgPicture.asset(
                                      "assets/icons/ic_free_delivery.svg",
                                    ),
                                    const SizedBox(
                                      width: 5,
                                    ),
                                    TranslatedText(
                                      "Free Delivery",
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: AppThemeData.darkGreen,
                                        fontFamily: AppThemeData.semiBold,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () async {
                            if (controller.favouriteList.where((p0) => p0.restaurantId == controller.vendorModel.value.id).isNotEmpty) {
                              FavouriteModel favouriteModel = FavouriteModel(restaurantId: controller.vendorModel.value.id, userId: FireStoreUtils.getCurrentUid());
                              controller.favouriteList.removeWhere((item) => item.restaurantId == controller.vendorModel.value.id);
                              await FireStoreUtils.removeFavouriteRestaurant(favouriteModel);
                            } else {
                              FavouriteModel favouriteModel = FavouriteModel(restaurantId: controller.vendorModel.value.id, userId: FireStoreUtils.getCurrentUid());
                              controller.favouriteList.add(favouriteModel);
                              await FireStoreUtils.setFavouriteRestaurant(favouriteModel);
                            }
                          },
                          child: Obx(
                            () => controller.favouriteList.where((p0) => p0.restaurantId == controller.vendorModel.value.id).isNotEmpty
                                ? SvgPicture.asset(
                                    "assets/icons/ic_like_fill.svg",
                                    colorFilter: const ColorFilter.mode(AppThemeData.grey50, BlendMode.srcIn),
                                  )
                                : SvgPicture.asset(
                                    "assets/icons/ic_like.svg",
                                  ),
                          ),
                        ),
                        const SizedBox(
                          width: 10,
                        ),
                        Obx(
                          () => badges.Badge(
                            showBadge: cartItem.isEmpty ? false : true,
                            badgeContent: Text(
                              "${cartItem.length}",
                              style: TextStyle(
                                fontSize: 14,
                                overflow: TextOverflow.ellipsis,
                                fontFamily: AppThemeData.semiBold,
                                fontWeight: FontWeight.w600,
                                color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey50,
                              ),
                            ),
                            badgeStyle: const badges.BadgeStyle(
                              shape: badges.BadgeShape.circle,
                              badgeColor: AppThemeData.secondary300,
                            ),
                            child: InkWell(
                              onTap: () {
                                Get.to(const CartScreen());
                              },
                              child: ClipOval(
                                child: SvgPicture.asset(
                                  "assets/icons/ic_shoping_cart.svg",
                                  width: 24,
                                  height: 24,
                                  colorFilter: const ColorFilter.mode(AppThemeData.grey50, BlendMode.srcIn),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        children: [
                          controller.vendorModel.value.photos == null || controller.vendorModel.value.photos!.isEmpty
                              ? Stack(
                                  children: [
                                    NetworkImageWidget(
                                      imageUrl: controller.vendorModel.value.photo.toString(),
                                      fit: BoxFit.cover,
                                      width: Responsive.width(100, context),
                                      height: Responsive.height(40, context),
                                    ),
                                    Container(
                                      width: Responsive.width(100, context),
                                      height: Responsive.height(40, context),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: const Alignment(0.00, -1.00),
                                          end: const Alignment(0, 1),
                                          colors: [Colors.black.withOpacity(0), Colors.black],
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              : PageView.builder(
                                  physics: const BouncingScrollPhysics(),
                                  controller: controller.pageController.value,
                                  scrollDirection: Axis.horizontal,
                                  itemCount: controller.vendorModel.value.photos!.length,
                                  padEnds: false,
                                  pageSnapping: true,
                                  allowImplicitScrolling: true,
                                  itemBuilder: (BuildContext context, int index) {
                                    String image = controller.vendorModel.value.photos![index];
                                    return Stack(
                                      children: [
                                        NetworkImageWidget(
                                          imageUrl: image.toString(),
                                          fit: BoxFit.cover,
                                          width: Responsive.width(100, context),
                                          height: Responsive.height(40, context),
                                        ),
                                        Container(
                                          width: Responsive.width(100, context),
                                          height: Responsive.height(40, context),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              begin: const Alignment(0.00, -1.00),
                                              end: const Alignment(0, 1),
                                              colors: [Colors.black.withOpacity(0), Colors.black],
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                          Positioned(
                            bottom: 10,
                            right: 0,
                            left: 0,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: List.generate(
                                controller.vendorModel.value.photos!.length,
                                (index) {
                                  return Obx(
                                    () => Container(
                                      margin: const EdgeInsets.only(right: 5),
                                      alignment: Alignment.centerLeft,
                                      height: 9,
                                      width: 9,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: controller.currentPage.value == index ? AppThemeData.primary300 : AppThemeData.grey300,
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // 16 Oct 2026 (Sachin): store ke andar category sirf naam mein thi —
                  // ab gol photo wali patti, upar atki rehti hai, dabao to wahi category.
                  if (!controller.isLoading.value && controller.vendorCategoryList.isNotEmpty)
                    SliverPersistentHeader(pinned: true, delegate: _MenuPattiAtak(controller)),
                ];
              },
              body: controller.isLoading.value
                  ? Constant.loader()
                  : Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: SingleChildScrollView(
                        physics: const NeverScrollableScrollPhysics(),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.start,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.start,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment: MainAxisAlignment.start,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            TranslatedText(
                                              controller.vendorModel.value.title.toString(),
                                              textAlign: TextAlign.start,
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 22,
                                                overflow: TextOverflow.ellipsis,
                                                fontFamily: AppThemeData.semiBold,
                                                fontWeight: FontWeight.w600,
                                                color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                              ),
                                            ),
                                            SizedBox(
                                              width: Responsive.width(78, context),
                                              child: TranslatedText(
                                                controller.vendorModel.value.location.toString(),
                                                textAlign: TextAlign.start,
                                                style: TextStyle(
                                                  fontFamily: AppThemeData.medium,
                                                  fontWeight: FontWeight.w500,
                                                  color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey400,
                                                ),
                                              ),
                                            )
                                          ],
                                        ),
                                      ),
                                      Column(
                                        children: [
                                          Container(
                                            decoration: ShapeDecoration(
                                              color: themeChange.getThem() ? AppThemeData.primary600 : AppThemeData.primary50,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(120)),
                                            ),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                              child: Row(
                                                children: [
                                                  SvgPicture.asset(
                                                    "assets/icons/ic_star.svg",
                                                    colorFilter: ColorFilter.mode(AppThemeData.primary300, BlendMode.srcIn),
                                                  ),
                                                  const SizedBox(
                                                    width: 5,
                                                  ),
                                                  Text(
                                                    Constant.calculateReview(
                                                        reviewCount: controller.vendorModel.value.reviewsCount!.toStringAsFixed(0), reviewSum: controller.vendorModel.value.reviewsSum.toString()),
                                                    style: TextStyle(
                                                      color: themeChange.getThem() ? AppThemeData.primary300 : AppThemeData.primary300,
                                                      fontFamily: AppThemeData.semiBold,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            onTap: () {
                                              Get.to(const ReviewListScreen(), arguments: {"vendorModel": controller.vendorModel.value});
                                            },
                                            child: TranslatedText(
                                              "${controller.vendorModel.value.reviewsCount} ${'Ratings'}",
                                              style: TextStyle(
                                                decoration: TextDecoration.underline,
                                                color: themeChange.getThem() ? AppThemeData.grey200 : AppThemeData.grey700,
                                                fontFamily: AppThemeData.regular,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  Row(
                                    children: [
                                      TranslatedText(
                                        controller.isOpen.value ? "Open" : "Close",
                                        textAlign: TextAlign.start,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 14,
                                          overflow: TextOverflow.ellipsis,
                                          fontFamily: AppThemeData.semiBold,
                                          fontWeight: FontWeight.w600,
                                          color: controller.isOpen.value ? AppThemeData.success400 : AppThemeData.danger300,
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                        child: Icon(
                                          Icons.circle,
                                          size: 5,
                                          color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                        ),
                                      ),
                                      InkWell(
                                        onTap: () {
                                          if (controller.vendorModel.value.workingHours!.isEmpty) {
                                            ShowToastDialog.showToast("Timing is not added by restaurant");
                                          } else {
                                            timeShowBottomSheet(context, controller);
                                          }
                                        },
                                        child: TranslatedText(
                                          "View Timings",
                                          textAlign: TextAlign.start,
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 14,
                                            decoration: TextDecoration.underline,
                                            decorationColor: AppThemeData.secondary300,
                                            overflow: TextOverflow.ellipsis,
                                            fontFamily: AppThemeData.semiBold,
                                            fontWeight: FontWeight.w600,
                                            color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  (Constant.isDineInEnable == true &&
                                          controller.vendorModel.value.enabledDiveInFuture == true &&
                                          controller.vendorModel.value.openDineTime != null &&
                                          controller.vendorModel.value.openDineTime?.isNotEmpty == true)
                                      ? Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const SizedBox(
                                              height: 20,
                                            ),
                                            TranslatedText(
                                              "Also applicable on table booking",
                                              textAlign: TextAlign.start,
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 16,
                                                overflow: TextOverflow.ellipsis,
                                                fontFamily: AppThemeData.semiBold,
                                                fontWeight: FontWeight.w600,
                                                color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                              ),
                                            ),
                                            const SizedBox(
                                              height: 10,
                                            ),
                                            InkWell(
                                              onTap: () {
                                                Get.to(const DineInDetailsScreen(), arguments: {"vendorModel": controller.vendorModel.value});
                                              },
                                              child: Container(
                                                height: 80,
                                                clipBehavior: Clip.antiAlias,
                                                decoration: ShapeDecoration(
                                                  color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                                  shape: RoundedRectangleBorder(
                                                    side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50),
                                                    borderRadius: BorderRadius.circular(16),
                                                  ),
                                                ),
                                                child: Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                                  child: Row(
                                                    crossAxisAlignment: CrossAxisAlignment.center,
                                                    children: [
                                                      Image.asset(themeChange.getThem() ? "assets/images/ic_table_dark.gif" : "assets/images/ic_table.gif"),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child: Column(
                                                          mainAxisAlignment: MainAxisAlignment.center,
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            TranslatedText(
                                                              "Table Booking",
                                                              style: TextStyle(
                                                                fontSize: 16,
                                                                color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                                                fontFamily: AppThemeData.semiBold,
                                                                fontWeight: FontWeight.w600,
                                                              ),
                                                            ),
                                                            TranslatedText(
                                                              "Quick Confirmation",
                                                              style: TextStyle(
                                                                fontSize: 12,
                                                                color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                                                fontFamily: AppThemeData.medium,
                                                                fontWeight: FontWeight.w500,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            )
                                          ],
                                        )
                                      : const SizedBox(),
                                  controller.couponList.isEmpty
                                      ? const SizedBox()
                                      : Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            const SizedBox(
                                              height: 20,
                                            ),
                                            TranslatedText(
                                              "Additional Offers",
                                              textAlign: TextAlign.start,
                                              maxLines: 1,
                                              style: TextStyle(
                                                fontSize: 16,
                                                overflow: TextOverflow.ellipsis,
                                                fontFamily: AppThemeData.semiBold,
                                                fontWeight: FontWeight.w600,
                                                color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                              ),
                                            ),
                                            const SizedBox(
                                              height: 10,
                                            ),
                                            CouponListView(
                                              controller: controller,
                                            ),
                                          ],
                                        ),
                                  const SizedBox(
                                    height: 20,
                                  ),
                                  TranslatedText(
                                    "Menu",
                                    textAlign: TextAlign.start,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 16,
                                      overflow: TextOverflow.ellipsis,
                                      fontFamily: AppThemeData.semiBold,
                                      fontWeight: FontWeight.w600,
                                      color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                    ),
                                  ),
                                  const SizedBox(
                                    height: 10,
                                  ),
                                  GuideTarget(id: 'menu.search', child: TextFieldWidget(
                                    controller: controller.searchEditingController.value,
                                    hintText: 'Search the dish, food, meals and more...',
                                    onchange: (value) {
                                      controller.searchProduct(value);
                                    },
                                    prefix: Padding(
                                      padding: const EdgeInsets.all(12),
                                      child: SvgPicture.asset(
                                        "assets/icons/ic_search.svg",
                                        width: 25,
                                        height: 25,
                                      ),
                                    ),
                                  )),
                                  Row(
                                    children: [
                                      InkWell(
                                        onTap: () {
                                          if (controller.isVag.value == true) {
                                            controller.isVag.value = false;
                                          } else {
                                            controller.isVag.value = true;
                                          }
                                          controller.filterRecord();
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          decoration: controller.isVag.value
                                              ? ShapeDecoration(
                                                  color: themeChange.getThem() ? AppThemeData.primary600 : AppThemeData.primary50,
                                                  shape: RoundedRectangleBorder(
                                                    side: BorderSide(width: 1, color: AppThemeData.primary300),
                                                    borderRadius: BorderRadius.circular(120),
                                                  ),
                                                )
                                              : ShapeDecoration(
                                                  color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                                                  shape: RoundedRectangleBorder(
                                                    side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                    borderRadius: BorderRadius.circular(120),
                                                  ),
                                                ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment: MainAxisAlignment.start,
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              SvgPicture.asset(
                                                "assets/icons/ic_veg.svg",
                                                height: 20,
                                                width: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              TranslatedText(
                                                'Veg',
                                                style: TextStyle(
                                                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                                  fontFamily: AppThemeData.semiBold,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(
                                        width: 10,
                                      ),
                                      InkWell(
                                        onTap: () {
                                          if (controller.isNonVag.value == true) {
                                            controller.isNonVag.value = false;
                                          } else {
                                            controller.isNonVag.value = true;
                                          }
                                          controller.filterRecord();
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                          decoration: controller.isNonVag.value
                                              ? ShapeDecoration(
                                                  color: themeChange.getThem() ? AppThemeData.primary600 : AppThemeData.primary50,
                                                  shape: RoundedRectangleBorder(
                                                    side: BorderSide(width: 1, color: AppThemeData.primary300),
                                                    borderRadius: BorderRadius.circular(120),
                                                  ),
                                                )
                                              : ShapeDecoration(
                                                  color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
                                                  shape: RoundedRectangleBorder(
                                                    side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200),
                                                    borderRadius: BorderRadius.circular(120),
                                                  ),
                                                ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            mainAxisAlignment: MainAxisAlignment.start,
                                            crossAxisAlignment: CrossAxisAlignment.center,
                                            children: [
                                              SvgPicture.asset(
                                                "assets/icons/ic_nonveg.svg",
                                                height: 20,
                                                width: 20,
                                              ),
                                              const SizedBox(width: 8),
                                              TranslatedText(
                                                'Non Veg',
                                                style: TextStyle(
                                                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                                  fontFamily: AppThemeData.semiBold,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(
                              height: 20,
                            ),
                            ProductListView(controller: controller),
                          ],
                        ),
                      ),
                    ),
            ),
            ),
            // floatingActionButton: PopupMenuButton(
            //   offset: const Offset(0, -260),
            //   onOpened: () {
            //     controller.isMenuOpen.value = true;
            //   },
            //   onCanceled: () {
            //     controller.isMenuOpen.value = false;
            //   },
            //   onSelected: (value) {
            //     controller.isMenuOpen.value = false;
            //   },
            //   color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
            //   shape: const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16.0))),
            //   itemBuilder: (context) {
            //     return List.generate(controller.vendorCategoryList.length, (index) {
            //       VendorCategoryModel vendorCategoryModel = controller.vendorCategoryList[index];
            //       return PopupMenuItem(
            //         value: index,
            //         onTap: () {},
            //         child: SizedBox(
            //           width: 230,
            //           child: TranslatedText(
            //             vendorCategoryModel.title.toString(),
            //             textAlign: TextAlign.start,
            //             maxLines: 1,
            //             style: TextStyle(
            //               fontSize: 14,
            //               overflow: TextOverflow.ellipsis,
            //               fontFamily: AppThemeData.semiBold,
            //               fontWeight: FontWeight.w600,
            //               color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
            //             ),
            //           ),
            //         ),
            //       );
            //     });
            //   },
            //   child: Container(
            //     width: 60,
            //     height: 60,
            //     padding: const EdgeInsets.all(10),
            //     decoration: ShapeDecoration(
            //       color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
            //       shape: RoundedRectangleBorder(
            //         borderRadius: BorderRadius.circular(120),
            //       ),
            //     ),
            //     child: controller.isMenuOpen.value
            //         ? Icon(
            //             Icons.close,
            //             color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
            //           )
            //         : Column(
            //             mainAxisSize: MainAxisSize.min,
            //             mainAxisAlignment: MainAxisAlignment.center,
            //             crossAxisAlignment: CrossAxisAlignment.center,
            //             children: [
            //               SvgPicture.asset("assets/icons/ic_book.svg"),
            //               TranslatedText(
            //                 "Menu",
            //                 textAlign: TextAlign.start,
            //                 maxLines: 1,
            //                 style: TextStyle(
            //                   fontSize: 12,
            //                   overflow: TextOverflow.ellipsis,
            //                   fontFamily: AppThemeData.medium,
            //                   fontWeight: FontWeight.w500,
            //                   color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
            //                 ),
            //               ),
            //             ],
            //           ),
            //   ),
            // ),
          );
        });
  }

  Future timeShowBottomSheet(BuildContext context, RestaurantDetailsController productModel) {
    return showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        isDismissible: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(30),
          ),
        ),
        clipBehavior: Clip.antiAliasWithSaveLayer,
        builder: (context) => FractionallySizedBox(
              heightFactor: 0.70,
              child: StatefulBuilder(builder: (context1, setState) {
                final themeChange = Provider.of<DarkThemeProvider>(context1);
                return Scaffold(
                  backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
                  body: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Center(
                            child: Container(
                              width: 134,
                              height: 5,
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: ShapeDecoration(
                                color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey800,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: ListView.builder(
                            shrinkWrap: true,
                            physics: const BouncingScrollPhysics(),
                            itemCount: productModel.vendorModel.value.workingHours!.length,
                            itemBuilder: (context, dayIndex) {
                              WorkingHours workingHours = productModel.vendorModel.value.workingHours![dayIndex];
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TranslatedText(
                                      "${workingHours.day}",
                                      textAlign: TextAlign.start,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 16,
                                        overflow: TextOverflow.ellipsis,
                                        fontFamily: AppThemeData.semiBold,
                                        fontWeight: FontWeight.w600,
                                        color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                      ),
                                    ),
                                    const SizedBox(
                                      height: 10,
                                    ),
                                    workingHours.timeslot == null || workingHours.timeslot!.isEmpty
                                        ? const SizedBox()
                                        : ListView.builder(
                                            shrinkWrap: true,
                                            physics: const NeverScrollableScrollPhysics(),
                                            itemCount: workingHours.timeslot!.length,
                                            itemBuilder: (context, timeIndex) {
                                              Timeslot timeSlotModel = workingHours.timeslot![timeIndex];
                                              return Padding(
                                                padding: const EdgeInsets.all(8.0),
                                                child: Row(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Expanded(
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                                        decoration: BoxDecoration(
                                                            borderRadius: const BorderRadius.all(Radius.circular(12)),
                                                            border: Border.all(color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey200)),
                                                        child: Center(
                                                          child: TranslatedText(
                                                            timeSlotModel.from.toString(),
                                                            style: TextStyle(
                                                              fontFamily: AppThemeData.medium,
                                                              fontSize: 14,
                                                              color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                    const SizedBox(
                                                      width: 10,
                                                    ),
                                                    Expanded(
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(vertical: 10),
                                                        decoration: BoxDecoration(
                                                            borderRadius: const BorderRadius.all(Radius.circular(12)),
                                                            border: Border.all(color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey200)),
                                                        child: Center(
                                                          child: TranslatedText(
                                                            timeSlotModel.to.toString(),
                                                            style: TextStyle(
                                                              fontFamily: AppThemeData.medium,
                                                              fontSize: 14,
                                                              color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    )
                                                  ],
                                                ),
                                              );
                                            },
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
                );
              }),
            ));
  }
}

class CouponListView extends StatelessWidget {
  final RestaurantDetailsController controller;

  const CouponListView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return SizedBox(
      height: Responsive.height(9, context),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: controller.couponList.length,
        itemBuilder: (BuildContext context, int index) {
          CouponModel offerModel = controller.couponList[index];
          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: ShapeDecoration(
                color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                shape: RoundedRectangleBorder(
                  side: BorderSide(width: 1, color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100),
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: SizedBox(
                  width: Responsive.width(80, context),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 60,
                        decoration: const BoxDecoration(image: DecorationImage(image: AssetImage("assets/images/offer_gif.gif"), fit: BoxFit.fill)),
                        child: Center(
                            child: TranslatedText(
                          offerModel.discountType == "Fix Price" ? Constant.amountShow(amount: offerModel.discount) : "${offerModel.discount}%",
                          style: TextStyle(color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey50, fontFamily: AppThemeData.semiBold, fontWeight: FontWeight.w600, fontSize: 12),
                        )),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TranslatedText(
                            offerModel.description.toString(),
                            style: TextStyle(
                              fontSize: 16,
                              color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                              fontFamily: AppThemeData.semiBold,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: offerModel.code.toString())).then(
                                (value) {
                                  ShowToastDialog.showToast("Copied");
                                },
                              );
                            },
                            child: Row(
                              children: [
                                TranslatedText(
                                  offerModel.code.toString(),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    fontFamily: AppThemeData.semiBold,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(
                                  width: 5,
                                ),
                                SvgPicture.asset("assets/icons/ic_copy.svg"),
                                const SizedBox(height: 10, child: VerticalDivider()),
                                const SizedBox(
                                  width: 5,
                                ),
                                TranslatedText(
                                  Constant.timestampToDateTime(offerModel.expiresAt!),
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                    fontFamily: AppThemeData.semiBold,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class ProductListView extends StatelessWidget {
  final RestaurantDetailsController controller;

  const ProductListView({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return Container(
      color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: ListView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: controller.vendorCategoryList.length,
        physics: const NeverScrollableScrollPhysics(),
        itemBuilder: (context, index) {
          VendorCategoryModel vendorCategoryModel = controller.vendorCategoryList[index];
          // Grahak "Fried Rice" jaisi category se aaya ho to menu seedha isi
          // category tak scroll ho jaati hai. Highlight yahan band hai — poori
          // category par rang chadhane se bada dhabba ban jaata hai.
          return ItemParLeJao(
            key: controller.categoryKey(vendorCategoryModel.id.toString()),
            dhoondhaGaya: controller.dhoondhiGayiCategoryId,
            meraId: vendorCategoryModel.id.toString(),
            highlightKaro: false,
            uparChhodo: 160,
            child: ExpansionTile(
            childrenPadding: EdgeInsets.zero,
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            initiallyExpanded: true,
            leading: _CategoryGola(model: vendorCategoryModel, size: 40),
            title: Text(
              "${vendorCategoryModel.title.toString().tr} (${controller.productList.where((p0) => p0.categoryID == vendorCategoryModel.id).toList().length})",
              style: TextStyle(
                fontSize: 18,
                fontFamily: AppThemeData.semiBold,
                fontWeight: FontWeight.w600,
                color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
              ),
            ),
            children: [
              Obx(
                () => ListView.builder(
                  itemCount: controller.productList.where((p0) => p0.categoryID == vendorCategoryModel.id).toList().length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemBuilder: (context, index) {
                    ProductModel productModel = controller.productList.where((p0) => p0.categoryID == vendorCategoryModel.id).toList()[index];

                    String price = "0.0";
                    String disPrice = "0.0";
                    List<String> selectedVariants = [];
                    List<String> selectedIndexVariants = [];
                    List<String> selectedIndexArray = [];
                    if (productModel.itemAttribute != null) {
                      if (productModel.itemAttribute!.attributes!.isNotEmpty) {
                        for (var element in productModel.itemAttribute!.attributes!) {
                          if (element.attributeOptions!.isNotEmpty) {
                            selectedVariants.add(productModel.itemAttribute!.attributes![productModel.itemAttribute!.attributes!.indexOf(element)].attributeOptions![0].toString());
                            selectedIndexVariants.add('${productModel.itemAttribute!.attributes!.indexOf(element)} _${productModel.itemAttribute!.attributes![0].attributeOptions![0].toString()}');
                            selectedIndexArray.add('${productModel.itemAttribute!.attributes!.indexOf(element)}_0');
                          }
                        }
                      }
                      if (productModel.itemAttribute!.variants!.where((element) => element.variantSku == selectedVariants.join('-')).isNotEmpty) {
                        price = Constant.productCommissionPrice(
                            controller.vendorModel.value, productModel.itemAttribute!.variants!.where((element) => element.variantSku == selectedVariants.join('-')).first.variantPrice ?? '0');
                        disPrice = "0";
                      }
                    } else {
                      price = Constant.productCommissionPrice(controller.vendorModel.value, productModel.price.toString());
                      disPrice = double.parse(productModel.disPrice.toString()) <= 0 ? "0" : Constant.productCommissionPrice(controller.vendorModel.value, productModel.disPrice.toString());
                    }
                    return ItemParLeJao(
                      dhoondhaGaya: controller.dhoondhaGayaItemId,
                      meraId: productModel.id.toString(),
                      child: Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.start,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    productModel.nonveg == true ? SvgPicture.asset("assets/icons/ic_nonveg.svg") : SvgPicture.asset("assets/icons/ic_veg.svg"),
                                    const SizedBox(
                                      width: 5,
                                    ),
                                    TranslatedText(
                                      productModel.nonveg == true ? "Non Veg." : "Pure veg.",
                                      style: TextStyle(
                                        color: productModel.nonveg == true ? AppThemeData.danger300 : AppThemeData.success400,
                                        fontFamily: AppThemeData.semiBold,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(
                                  height: 5,
                                ),
                                TranslatedText(
                                  productModel.name.toString(),
                                  style: TextStyle(
                                    fontSize: 18,
                                    color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                    fontFamily: AppThemeData.semiBold,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                double.parse(disPrice) <= 0
                                    ? Text(
                                        Constant.amountShow(amount: price),
                                        style: TextStyle(
                                          fontSize: 16,
                                          color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                          fontFamily: AppThemeData.semiBold,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      )
                                    : Row(
                                        children: [
                                          Text(
                                            Constant.amountShow(amount: disPrice),
                                            style: TextStyle(
                                              fontSize: 16,
                                              color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                              fontFamily: AppThemeData.semiBold,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          const SizedBox(
                                            width: 5,
                                          ),
                                          Text(
                                            Constant.amountShow(amount: price),
                                            style: TextStyle(
                                              fontSize: 14,
                                              decoration: TextDecoration.lineThrough,
                                              decorationColor: themeChange.getThem() ? AppThemeData.grey500 : AppThemeData.grey400,
                                              color: themeChange.getThem() ? AppThemeData.grey500 : AppThemeData.grey400,
                                              fontFamily: AppThemeData.semiBold,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                Row(
                                  children: [
                                    SvgPicture.asset(
                                      "assets/icons/ic_star.svg",
                                      colorFilter: const ColorFilter.mode(AppThemeData.warning300, BlendMode.srcIn),
                                    ),
                                    const SizedBox(
                                      width: 5,
                                    ),
                                    Text(
                                      "${Constant.calculateReview(reviewCount: productModel.reviewsCount!.toStringAsFixed(0), reviewSum: productModel.reviewsSum.toString())} (${productModel.reviewsCount!.toStringAsFixed(0)})",
                                      style: TextStyle(
                                        color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                        fontFamily: AppThemeData.regular,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                TranslatedText(
                                  "${productModel.description}",
                                  maxLines: 2,
                                  style: TextStyle(
                                    overflow: TextOverflow.ellipsis,
                                    color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                    fontFamily: AppThemeData.regular,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                                const SizedBox(
                                  height: 5,
                                ),
                                InkWell(
                                  onTap: () {
                                    showDialog(
                                      context: context,
                                      builder: (BuildContext context) {
                                        return infoDialog(controller, themeChange, productModel);
                                      },
                                    );
                                  },
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.info,
                                        color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                                        size: 18,
                                      ),
                                      const SizedBox(
                                        width: 8,
                                      ),
                                      TranslatedText(
                                        "Info",
                                        maxLines: 2,
                                        style: TextStyle(
                                          overflow: TextOverflow.ellipsis,
                                          fontSize: 16,
                                          color: themeChange.getThem() ? AppThemeData.secondary300 : AppThemeData.secondary300,
                                          fontFamily: AppThemeData.regular,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ClipRRect(
                            borderRadius: const BorderRadius.all(Radius.circular(16)),
                            child: Stack(
                              children: [
                                NetworkImageWidget(
                                  imageUrl: productModel.photo.toString(),
                                  fit: BoxFit.cover,
                                  height: Responsive.height(16, context),
                                  width: Responsive.width(34, context),
                                ),
                                Container(
                                  height: Responsive.height(16, context),
                                  width: Responsive.width(34, context),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: const Alignment(-0.00, -1.00),
                                      end: const Alignment(0, 1),
                                      colors: [Colors.black.withOpacity(0), const Color(0xFF111827)],
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 10,
                                  top: 10,
                                  child: InkWell(
                                    onTap: () async {
                                      if (controller.favouriteItemList.where((p0) => p0.productId == productModel.id).isNotEmpty) {
                                        FavouriteItemModel favouriteModel =
                                            FavouriteItemModel(productId: productModel.id, storeId: controller.vendorModel.value.id, userId: FireStoreUtils.getCurrentUid());
                                        controller.favouriteItemList.removeWhere((item) => item.productId == productModel.id);
                                        await FireStoreUtils.removeFavouriteItem(favouriteModel);
                                      } else {
                                        FavouriteItemModel favouriteModel =
                                            FavouriteItemModel(productId: productModel.id, storeId: controller.vendorModel.value.id, userId: FireStoreUtils.getCurrentUid());
                                        controller.favouriteItemList.add(favouriteModel);

                                        await FireStoreUtils.setFavouriteItem(favouriteModel);
                                      }
                                    },
                                    child: Obx(
                                      () => controller.favouriteItemList.where((p0) => p0.productId == productModel.id).isNotEmpty
                                          ? SvgPicture.asset(
                                              "assets/icons/ic_like_fill.svg",
                                            )
                                          : SvgPicture.asset(
                                              "assets/icons/ic_like.svg",
                                            ),
                                    ),
                                  ),
                                ),
                                // Product ka link share (utils/product_link.dart)
                                Positioned(
                                  left: 8,
                                  top: 8,
                                  child: InkWell(
                                    onTap: () => ProductLink.share(productModel),
                                    child: Container(
                                      padding: const EdgeInsets.all(5),
                                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                      child: Icon(Icons.share_rounded, size: 18, color: AppThemeData.primary300),
                                    ),
                                  ),
                                ),
                                controller.isOpen.value == false
                                    ? const SizedBox()
                                    : Positioned(
                                        bottom: 10,
                                        left: 20,
                                        right: 20,
                                        child: selectedVariants.isNotEmpty || (productModel.addOnsTitle != null && productModel.addOnsTitle!.isNotEmpty)
                                            ? GuideTarget(id: 'menu.add0', child: RoundedButtonFill(
                                                title: "Add",
                                                width: 10,
                                                height: 4,
                                                color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                                textColor: AppThemeData.primary300,
                                                onPress: () async {
                                                  if (Constant.userModel?.id == null) {
                                                    ShowToastDialog.showToast("Please login first to add items to your cart.");
                                                    Get.offAll(LoginScreen());
                                                  } else {
                                                    controller.selectedVariants.clear();
                                                    controller.selectedIndexVariants.clear();
                                                    controller.selectedIndexArray.clear();
                                                    controller.selectedAddOns.clear();
                                                    controller.quantity.value = 1;
                                                    if (productModel.itemAttribute != null) {
                                                      if (productModel.itemAttribute!.attributes!.isNotEmpty) {
                                                        for (var element in productModel.itemAttribute!.attributes!) {
                                                          if (element.attributeOptions!.isNotEmpty) {
                                                            controller.selectedVariants
                                                                .add(productModel.itemAttribute!.attributes![productModel.itemAttribute!.attributes!.indexOf(element)].attributeOptions![0].toString());
                                                            controller.selectedIndexVariants.add(
                                                                '${productModel.itemAttribute!.attributes!.indexOf(element)} _${productModel.itemAttribute!.attributes![0].attributeOptions![0].toString()}');
                                                            controller.selectedIndexArray.add('${productModel.itemAttribute!.attributes!.indexOf(element)}_0');
                                                          }
                                                        }
                                                      }
                                                      final bool productIsInList = cartItem.any((product) =>
                                                          product.id ==
                                                          "${productModel.id}~${productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).isNotEmpty ? productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantId.toString() : ""}");

                                                      if (productIsInList) {
                                                        CartProductModel element = cartItem.firstWhere((product) =>
                                                            product.id ==
                                                            "${productModel.id}~${productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).isNotEmpty ? productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantId.toString() : ""}");
                                                        controller.quantity.value = element.quantity!;
                                                        if (element.extras != null) {
                                                          for (var element in element.extras!) {
                                                            controller.selectedAddOns.add(element);
                                                          }
                                                        }
                                                      }
                                                    } else {
                                                      if (cartItem.where((product) => product.id == "${productModel.id}").isNotEmpty) {
                                                        CartProductModel element = cartItem.firstWhere((product) => product.id == "${productModel.id}");
                                                        controller.quantity.value = element.quantity!;
                                                        if (element.extras != null) {
                                                          for (var element in element.extras!) {
                                                            controller.selectedAddOns.add(element);
                                                          }
                                                        }
                                                      }
                                                    }
                                                    controller.update();
                                                    controller.calculatePrice(productModel);
                                                    productDetailsBottomSheet(context, productModel);
                                                  }
                                                },
                                              ))
                                            : Obx(
                                                () => cartItem.where((p0) => p0.id == productModel.id).isNotEmpty
                                                    ? Container(
                                                        width: Responsive.width(100, context),
                                                        height: Responsive.height(4, context),
                                                        decoration: ShapeDecoration(
                                                          color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                                          shape: RoundedRectangleBorder(
                                                            borderRadius: BorderRadius.circular(200),
                                                          ),
                                                        ),
                                                        child: Row(
                                                          mainAxisAlignment: MainAxisAlignment.center,
                                                          crossAxisAlignment: CrossAxisAlignment.center,
                                                          children: [
                                                            InkWell(
                                                                onTap: () {
                                                                  controller.addToCart(
                                                                      productModel: productModel,
                                                                      price: price,
                                                                      discountPrice: disPrice,
                                                                      isIncrement: false,
                                                                      quantity: cartItem.where((p0) => p0.id == productModel.id).first.quantity! - 1);
                                                                },
                                                                child: const Icon(Icons.remove)),
                                                            Padding(
                                                              padding: const EdgeInsets.symmetric(horizontal: 10),
                                                              child: Text(
                                                                cartItem.where((p0) => p0.id == productModel.id).first.quantity.toString(),
                                                                textAlign: TextAlign.start,
                                                                maxLines: 1,
                                                                style: TextStyle(
                                                                  fontSize: 16,
                                                                  overflow: TextOverflow.ellipsis,
                                                                  fontFamily: AppThemeData.medium,
                                                                  fontWeight: FontWeight.w500,
                                                                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                                                ),
                                                              ),
                                                            ),
                                                            InkWell(
                                                                onTap: () {
                                                                  if ((cartItem.where((p0) => p0.id == productModel.id).first.quantity ?? 0) < (productModel.quantity ?? 0) ||
                                                                      (productModel.quantity ?? 0) == -1) {
                                                                    controller.addToCart(
                                                                        productModel: productModel,
                                                                        price: price,
                                                                        discountPrice: disPrice,
                                                                        isIncrement: true,
                                                                        quantity: cartItem.where((p0) => p0.id == productModel.id).first.quantity! + 1);
                                                                  } else {
                                                                    ShowToastDialog.showToast("Out of stock");
                                                                  }
                                                                },
                                                                child: const Icon(Icons.add)),
                                                          ],
                                                        ),
                                                      )
                                                    : GuideTarget(id: 'menu.add0', child: RoundedButtonFill(
                                                        title: "Add",
                                                        width: 10,
                                                        height: 4,
                                                        color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                                        textColor: AppThemeData.primary300,
                                                        onPress: () async {
                                                          if (Constant.userModel?.id == null) {
                                                            ShowToastDialog.showToast("Please login first to add items to your cart.");
                                                            Get.offAll(LoginScreen());
                                                          } else {
                                                            if (1 <= (productModel.quantity ?? 0) || (productModel.quantity ?? 0) == -1) {
                                                              controller.addToCart(productModel: productModel, price: price, discountPrice: disPrice, isIncrement: true, quantity: 1);
                                                            } else {
                                                              ShowToastDialog.showToast("Out of stock");
                                                            }
                                                          }
                                                        },
                                                      )),
                                              ),
                                      )
                              ],
                            ),
                          )
                        ],
                      ),
                      ),
                    );
                  },
                ),
              )
            ],
            ),
          );
        },
      ),
    );
  }

  productDetailsBottomSheet(BuildContext context, ProductModel productModel) {
    return showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        isDismissible: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(30),
          ),
        ),
        clipBehavior: Clip.antiAliasWithSaveLayer,
        builder: (context) => FractionallySizedBox(
              heightFactor: 0.85,
              child: StatefulBuilder(builder: (context1, setState) {
                return ProductDetailsView(
                  productModel: productModel,
                );
              }),
            ));
  }

  infoDialog(RestaurantDetailsController controller, themeChange, ProductModel productModel) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.all(10),
      clipBehavior: Clip.antiAliasWithSaveLayer,
      backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
      child: Padding(
        padding: const EdgeInsets.all(30),
        child: SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: TranslatedText(
                    "Food Information's",
                    textAlign: TextAlign.start,
                    style: TextStyle(
                      fontFamily: AppThemeData.semiBold,
                      color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(
                  height: 5,
                ),
                TranslatedText(
                  productModel.description.toString(),
                  textAlign: TextAlign.start,
                  style: TextStyle(
                    fontFamily: AppThemeData.regular,
                    fontWeight: FontWeight.w400,
                    color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                  ),
                ),
                const SizedBox(
                  height: 14,
                ),
                productModel.productSpecification != null && productModel.productSpecification!.isNotEmpty
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: TranslatedText(
                              "Specification",
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontFamily: AppThemeData.semiBold,
                                color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                fontSize: 16,
                              ),
                            ),
                          ),
                          ListView.builder(
                            itemCount: productModel.productSpecification!.length,
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            physics: const NeverScrollableScrollPhysics(),
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    TranslatedText(
                                      productModel.productSpecification!.keys.elementAt(index),
                                      textAlign: TextAlign.start,
                                      style: TextStyle(
                                        fontFamily: AppThemeData.regular,
                                        color: themeChange.getThem() ? AppThemeData.grey300 : AppThemeData.grey600,
                                        fontSize: 16,
                                      ),
                                    ),
                                    TranslatedText(
                                      productModel.productSpecification!.values.elementAt(index),
                                      textAlign: TextAlign.start,
                                      style: TextStyle(
                                        fontFamily: AppThemeData.bold,
                                        color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      )
                    : const SizedBox(),
                const SizedBox(
                  height: 20,
                ),
                RoundedButtonFill(
                  title: "Back",
                  color: AppThemeData.primary300,
                  textColor: AppThemeData.grey50,
                  onPress: () async {
                    Get.back();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ProductDetailsView extends StatelessWidget {
  final ProductModel productModel;

  const ProductDetailsView({super.key, required this.productModel});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    return GetX(
        init: RestaurantDetailsController(),
        builder: (controller) {
          return Scaffold(
            backgroundColor: themeChange.getThem() ? AppThemeData.surfaceDark : AppThemeData.surface,
            body: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.start,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: const BorderRadius.all(Radius.circular(16)),
                            child: Stack(
                              children: [
                                NetworkImageWidget(
                                  imageUrl: productModel.photo.toString(),
                                  height: Responsive.height(11, context),
                                  width: Responsive.width(22, context),
                                  fit: BoxFit.cover,
                                ),
                                Container(
                                  height: Responsive.height(11, context),
                                  width: Responsive.width(22, context),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: const Alignment(-0.00, -1.00),
                                      end: const Alignment(0, 1),
                                      colors: [Colors.black.withOpacity(0), const Color(0xFF111827)],
                                    ),
                                  ),
                                ),
                              ],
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
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.start,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: TranslatedText(
                                        productModel.name.toString(),
                                        textAlign: TextAlign.start,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 16,
                                          overflow: TextOverflow.ellipsis,
                                          fontFamily: AppThemeData.semiBold,
                                          fontWeight: FontWeight.w600,
                                          color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                        ),
                                      ),
                                    ),
                                    InkWell(
                                      onTap: () async {
                                        if (controller.favouriteItemList.where((p0) => p0.productId == productModel.id).isNotEmpty) {
                                          FavouriteItemModel favouriteModel =
                                              FavouriteItemModel(productId: productModel.id, storeId: controller.vendorModel.value.id, userId: FireStoreUtils.getCurrentUid());
                                          controller.favouriteItemList.removeWhere((item) => item.productId == productModel.id);
                                          await FireStoreUtils.removeFavouriteItem(favouriteModel);
                                        } else {
                                          FavouriteItemModel favouriteModel =
                                              FavouriteItemModel(productId: productModel.id, storeId: controller.vendorModel.value.id, userId: FireStoreUtils.getCurrentUid());
                                          controller.favouriteItemList.add(favouriteModel);

                                          await FireStoreUtils.setFavouriteItem(favouriteModel);
                                        }
                                      },
                                      child: Obx(
                                        () => controller.favouriteItemList.where((p0) => p0.productId == productModel.id).isNotEmpty
                                            ? SvgPicture.asset(
                                                "assets/icons/ic_like_fill.svg",
                                              )
                                            : SvgPicture.asset(
                                                "assets/icons/ic_like.svg",
                                                colorFilter: const ColorFilter.mode(AppThemeData.grey500, BlendMode.srcIn),
                                              ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    InkWell(
                                      onTap: () => ProductLink.share(productModel),
                                      child: const Icon(Icons.share_rounded, size: 22, color: AppThemeData.grey500),
                                    )
                                  ],
                                ),
                                TranslatedText(
                                  productModel.description.toString(),
                                  textAlign: TextAlign.start,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontFamily: AppThemeData.regular,
                                    fontWeight: FontWeight.w400,
                                    color: themeChange.getThem() ? AppThemeData.grey50 : AppThemeData.grey900,
                                  ),
                                ),
                              ],
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(
                    height: 10,
                  ),
                  productModel.itemAttribute == null || productModel.itemAttribute!.attributes!.isEmpty
                      ? const SizedBox()
                      : ListView.builder(
                          itemCount: productModel.itemAttribute!.attributes!.length,
                          shrinkWrap: true,
                          padding: EdgeInsets.zero,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (context, index) {
                            String title = "";
                            for (var element in controller.attributesList) {
                              if (productModel.itemAttribute!.attributes![index].attributeId == element.id) {
                                title = element.title.toString();
                              }
                            }
                            return Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                              child: Container(
                                decoration: ShapeDecoration(
                                  color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    children: [
                                      productModel.itemAttribute!.attributes![index].attributeOptions!.isNotEmpty
                                          ? Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                                  child: TranslatedText(
                                                    title,
                                                    style: TextStyle(
                                                      fontSize: 16,
                                                      overflow: TextOverflow.ellipsis,
                                                      fontFamily: AppThemeData.semiBold,
                                                      fontWeight: FontWeight.w600,
                                                      color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                                    ),
                                                  ),
                                                ),
                                                Padding(
                                                  padding: const EdgeInsets.symmetric(horizontal: 10),
                                                  child: TranslatedText(
                                                    "Required • Select any 1 option",
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      overflow: TextOverflow.ellipsis,
                                                      fontFamily: AppThemeData.medium,
                                                      fontWeight: FontWeight.w500,
                                                      color: themeChange.getThem() ? AppThemeData.grey400 : AppThemeData.grey500,
                                                    ),
                                                  ),
                                                ),
                                                const Padding(
                                                  padding: EdgeInsets.symmetric(vertical: 10),
                                                  child: Divider(),
                                                ),
                                              ],
                                            )
                                          : Offstage(),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 10),
                                        child: Wrap(
                                          spacing: 6.0,
                                          runSpacing: 6.0,
                                          children: List.generate(
                                            productModel.itemAttribute!.attributes![index].attributeOptions!.length,
                                            (i) {
                                              return InkWell(
                                                onTap: () async {
                                                  if (controller.selectedIndexVariants.where((element) => element.contains('$index _')).isEmpty) {
                                                    controller.selectedVariants.insert(index, productModel.itemAttribute!.attributes![index].attributeOptions![i].toString());
                                                    controller.selectedIndexVariants.add('$index _${productModel.itemAttribute!.attributes![index].attributeOptions![i].toString()}');
                                                    controller.selectedIndexArray.add('${index}_$i');
                                                  } else {
                                                    controller.selectedIndexArray.remove(
                                                        '${index}_${productModel.itemAttribute!.attributes![index].attributeOptions?.indexOf(controller.selectedIndexVariants.where((element) => element.contains('$index _')).first.replaceAll('$index _', ''))}');
                                                    controller.selectedVariants.removeAt(index);
                                                    controller.selectedIndexVariants.remove(controller.selectedIndexVariants.where((element) => element.contains('$index _')).first);
                                                    controller.selectedVariants.insert(index, productModel.itemAttribute!.attributes![index].attributeOptions![i].toString());
                                                    controller.selectedIndexVariants.add('$index _${productModel.itemAttribute!.attributes![index].attributeOptions![i].toString()}');
                                                    controller.selectedIndexArray.add('${index}_$i');
                                                  }

                                                  final bool productIsInList = cartItem.any((product) =>
                                                      product.id ==
                                                      "${productModel.id}~${productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).isNotEmpty ? productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantId.toString() : ""}");
                                                  if (productIsInList) {
                                                    CartProductModel element = cartItem.firstWhere((product) =>
                                                        product.id ==
                                                        "${productModel.id}~${productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).isNotEmpty ? productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantId.toString() : ""}");
                                                    controller.quantity.value = element.quantity!;
                                                  } else {
                                                    controller.quantity.value = 1;
                                                  }

                                                  controller.update();
                                                  controller.calculatePrice(productModel);
                                                },
                                                child: Chip(
                                                  shape: const RoundedRectangleBorder(side: BorderSide(color: Colors.transparent), borderRadius: BorderRadius.all(Radius.circular(20))),
                                                  label: Row(
                                                    mainAxisSize: MainAxisSize.min,
                                                    children: [
                                                      TranslatedText(
                                                        productModel.itemAttribute!.attributes![index].attributeOptions![i].toString(),
                                                        style: TextStyle(
                                                          overflow: TextOverflow.ellipsis,
                                                          fontFamily: AppThemeData.medium,
                                                          fontWeight: FontWeight.w500,
                                                          color: controller.selectedVariants.contains(productModel.itemAttribute!.attributes![index].attributeOptions![i].toString())
                                                              ? Colors.white
                                                              : themeChange.getThem()
                                                                  ? AppThemeData.grey600
                                                                  : AppThemeData.grey300,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  backgroundColor: controller.selectedVariants.contains(productModel.itemAttribute!.attributes![index].attributeOptions![i].toString())
                                                      ? AppThemeData.primary300
                                                      : themeChange.getThem()
                                                          ? AppThemeData.grey800
                                                          : AppThemeData.grey100,
                                                  elevation: 6.0,
                                                  padding: const EdgeInsets.all(8.0),
                                                ),
                                              );
                                            },
                                          ).toList(),
                                        ),
                                      )
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                  productModel.addOnsTitle == null || productModel.addOnsTitle!.isEmpty
                      ? const SizedBox()
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
                          child: Container(
                            decoration: ShapeDecoration(
                              color: themeChange.getThem() ? AppThemeData.grey900 : AppThemeData.grey50,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    child: TranslatedText(
                                      "Addons",
                                      style: TextStyle(
                                        fontSize: 16,
                                        overflow: TextOverflow.ellipsis,
                                        fontFamily: AppThemeData.semiBold,
                                        fontWeight: FontWeight.w600,
                                        color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                      ),
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 10),
                                    child: Divider(),
                                  ),
                                  ListView.builder(
                                      itemCount: productModel.addOnsTitle!.length,
                                      physics: const NeverScrollableScrollPhysics(),
                                      shrinkWrap: true,
                                      padding: EdgeInsets.zero,
                                      itemBuilder: (context, index) {
                                        String title = productModel.addOnsTitle![index];
                                        String price = productModel.addOnsPrice![index];
                                        return Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: TranslatedText(
                                                  title,
                                                  textAlign: TextAlign.start,
                                                  maxLines: 1,
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    overflow: TextOverflow.ellipsis,
                                                    fontFamily: AppThemeData.medium,
                                                    fontWeight: FontWeight.w500,
                                                    color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                Constant.amountShow(amount: Constant.productCommissionPrice(controller.vendorModel.value, price)),
                                                textAlign: TextAlign.start,
                                                maxLines: 1,
                                                style: TextStyle(
                                                  fontSize: 16,
                                                  overflow: TextOverflow.ellipsis,
                                                  fontFamily: AppThemeData.medium,
                                                  fontWeight: FontWeight.w500,
                                                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                                ),
                                              ),
                                              const SizedBox(
                                                width: 10,
                                              ),
                                              Obx(
                                                () => SizedBox(
                                                  height: 24.0,
                                                  width: 24.0,
                                                  child: Checkbox(
                                                    value: controller.selectedAddOns.contains(title),
                                                    activeColor: AppThemeData.primary300,
                                                    onChanged: (value) {
                                                      if (value != null) {
                                                        if (value == true) {
                                                          controller.selectedAddOns.add(title);
                                                        } else {
                                                          controller.selectedAddOns.remove(title);
                                                        }
                                                        controller.update();
                                                      }
                                                    },
                                                  ),
                                                ),
                                              )
                                            ],
                                          ),
                                        );
                                      }),
                                ],
                              ),
                            ),
                          ),
                        )
                ],
              ),
            ),
            bottomNavigationBar: Container(
              color: themeChange.getThem() ? AppThemeData.grey800 : AppThemeData.grey100,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        width: Responsive.width(100, context),
                        height: Responsive.height(5.5, context),
                        decoration: ShapeDecoration(
                          color: themeChange.getThem() ? AppThemeData.grey700 : AppThemeData.grey200,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(200),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            InkWell(
                              onTap: () {
                                if (controller.quantity.value > 1) {
                                  controller.quantity.value -= 1;
                                  controller.update();
                                }
                              },
                              child: const Icon(Icons.remove),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                controller.quantity.value.toString(),
                                textAlign: TextAlign.start,
                                maxLines: 1,
                                style: TextStyle(
                                  fontSize: 16,
                                  overflow: TextOverflow.ellipsis,
                                  fontFamily: AppThemeData.medium,
                                  fontWeight: FontWeight.w500,
                                  color: themeChange.getThem() ? AppThemeData.grey100 : AppThemeData.grey800,
                                ),
                              ),
                            ),
                            InkWell(
                                onTap: () {
                                  if (productModel.itemAttribute == null) {
                                    if (controller.quantity.value < (productModel.quantity ?? 0) || (productModel.quantity ?? 0) == -1) {
                                      controller.quantity.value += 1;
                                      controller.update();
                                    } else {
                                      ShowToastDialog.showToast("Out of stock");
                                    }
                                  } else {
                                    int totalQuantity = int.parse(
                                        productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantQuantity.toString());
                                    if (controller.quantity.value < totalQuantity || totalQuantity == -1) {
                                      controller.quantity.value += 1;
                                      controller.update();
                                    } else {
                                      ShowToastDialog.showToast("Out of stock");
                                    }
                                  }
                                },
                                child: const Icon(Icons.add)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(
                      width: 10,
                    ),
                    Expanded(
                      flex: 2,
                      child: RoundedButtonFill(
                        title: "${'Add item'} ${Constant.amountShow(amount: controller.calculatePrice(productModel))}",
                        height: 5.5,
                        color: AppThemeData.primary300,
                        textColor: AppThemeData.grey50,
                        fontSizes: 16,
                        onPress: () async {
                          if (productModel.itemAttribute == null) {
                            controller.addToCart(
                                productModel: productModel,
                                price: Constant.productCommissionPrice(controller.vendorModel.value, productModel.price.toString()),
                                discountPrice:
                                    double.parse(productModel.disPrice.toString()) <= 0 ? "0" : Constant.productCommissionPrice(controller.vendorModel.value, productModel.disPrice.toString()),
                                isIncrement: true,
                                quantity: controller.quantity.value);
                          } else {
                            String variantPrice = "0";
                            if (productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).isNotEmpty) {
                              variantPrice = Constant.productCommissionPrice(controller.vendorModel.value,
                                  productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantPrice ?? '0');
                            }
                            Map<String, String> mapData = {};
                            for (var element in productModel.itemAttribute!.attributes!) {
                              mapData.addEntries([
                                MapEntry(controller.attributesList.where((element1) => element.attributeId == element1.id).first.title.toString(),
                                    controller.selectedVariants[productModel.itemAttribute!.attributes!.indexOf(element)])
                              ]);
                            }

                            VariantInfo variantInfo = VariantInfo(
                                variantPrice: productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantPrice ?? '0',
                                variantSku: controller.selectedVariants.join('-'),
                                variantOptions: mapData,
                                variantImage: productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantImage ?? '',
                                variantId: productModel.itemAttribute!.variants!.where((element) => element.variantSku == controller.selectedVariants.join('-')).first.variantId ?? '0');

                            controller.addToCart(productModel: productModel, price: variantPrice, discountPrice: "0", isIncrement: true, variantInfo: variantInfo, quantity: controller.quantity.value);
                          }

                          Get.back();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        });
  }
}

// ============================================================================
//  ITEM PAR LE JAO — search se aaye item tak list apne aap scroll ho jaati hai
// ----------------------------------------------------------------------------
//  31 Aug 2026. Sachin: "search mein item par tap karo to uska restaurant to
//  khul jaata hai, par phir us item ko poori menu mein SCROLL karke dhoondhna
//  padta hai."
//
//  Ab search screen restaurant ke saath `productId` bhi bhejti hai. Ye widget
//  har item ke ird-gird lipta hota hai. Jiska id mel khata hai, sirf wahi:
//
//    1. pehla frame bante hi apne aap screen par aa jaata hai
//    2. do second ke liye halka sa rang mein highlight hota hai, taaki grahak
//       ki aankh turant us par jaye
//
//  Baaki har item ke liye ye widget kuch karta hi nahi — seedha `child`
//  lauta deta hai. Home/category se restaurant kholne ka raasta bilkul waisa
//  hi rehta hai jaisa pehle tha.
//
//  ⚠️ YE ISLIYE CHALTA HAI KI SAARE ITEM PEHLE SE BAN CHUKE HOTE HAIN.
//  Menu ki dono `ListView.builder` `shrinkWrap: true` +
//  `NeverScrollableScrollPhysics` par hain aur `ExpansionTile` bhi
//  `initiallyExpanded: true` hai — yaani poori list ek saath ban jaati hai.
//  Agar kabhi menu ko asli scrolling list (lazy) bana diya gaya, to door wala
//  item bana hi nahi hoga aur ye code chup-chaap kuch nahi karega. Us din
//  index se scroll karne wala tarika lagana padega.
//
// ----------------------------------------------------------------------------
//  🔴 1 Sep 2026 — `Scrollable.ensureVisible` YAHAN CHALTA HI NAHI. Mat lagana.
//
//  Pehle isi mein `Scrollable.ensureVisible(context)` tha. Phone par jaanch
//  karne par (Gupshup Corner Cafe, "Tikke Burger") page sirf itna sa khisakta
//  tha ki upar wala header sikud jaye — aur wahin ruk jaata tha. Item tak
//  kabhi pahunchta hi nahi tha.
//
//  Wajah: `ensureVisible` beech ki har scroll-list se ek-ek karke guzarta hai,
//  aur pehli list ke baad wo NISHAANA badal deta hai — aage wali list ko item
//  ka nahi, pichhli POORI LIST ka pata deta hai. Hamari beech wali dono list
//  `shrinkWrap` hain, unka apna scroll sifar hai, isliye wo item ko hila hi
//  nahi sakti. Nateeja: sabse bahar wale scroll ko sirf "poori menu ki list"
//  dikhani hoti hai — aur wo uski PEHLI line par ruk jaata hai. Screen par
//  bilkul yahi dikha tha.
//
//  Isliye ab hum wo zanjeer chhod kar seedha NAAP se kaam karte hain: item
//  screen par kahan hai, wo sabse bahar wale scroll se kitna neeche hai, utna
//  scroll kar do. Aur ek baar mein nahi — `_leJao()` naap-kar-khisko ko kuch
//  baar dohraata hai, kyunki (a) bahar ka header sikudte hi neeche ka saara
//  saamaan upar khisak jaata hai, aur (b) menu ki tasveerein baad mein load
//  hoti hain aur tab item ki jagah phir badal jaati hai.
// ============================================================================
//
// ----------------------------------------------------------------------------
//  1 Sep 2026 — AB YE CATEGORY KE LIYE BHI CHALTA HAI
//
//  Sachin: "Fried Rice par click karo to dukaanein dikhti hain, dukaan par
//           click karo to saare item aa jaate hain — par jis category se aaye
//           hain, seedha uske item dikhne chahiye."
//
//  Kaam bilkul wahi hai, sirf nishaana badal jaata hai. Isliye widget ko aam
//  bana diya: use bataya jaata hai ki KAUNSI Rx dekhni hai (`dhoondhaGaya`)
//  aur uska apna id kya hai (`meraId`). Ek hi jagah, ek hi scroll ka hisaab —
//  do nakal banate to kal ek theek hoti aur doosri toot jaati.
// ============================================================================
class ItemParLeJao extends StatefulWidget {
  /// Controller ki wo Rx jisme "kis par jaana hai" likha hota hai —
  /// item ke liye `dhoondhaGayaItemId`, category ke liye `dhoondhiGayiCategoryId`.
  final RxString dhoondhaGaya;

  /// Is widget ka apna id. Isse mel khate hi ye khud ko screen par le aata hai.
  final String meraId;

  /// Category ke liye highlight band rehta hai — poori category par rang
  /// chadhane se 26-item ka bada dhabba ban jaata hai. Item ke liye chahiye,
  /// wahan aankh ko ek line par le jaana hota hai.
  final bool highlightKaro;

  /// Upar atki cheezon (menu ki gol patti) ke liye extra jagah — warna heading
  /// unke peeche chhup jaati hai (16 Oct 2026)
  final double uparChhodo;

  final Widget child;

  const ItemParLeJao({
    super.key,
    required this.dhoondhaGaya,
    required this.meraId,
    required this.child,
    this.highlightKaro = true,
    this.uparChhodo = 0,
  });

  @override
  State<ItemParLeJao> createState() => _ItemParLeJaoState();
}

class _ItemParLeJaoState extends State<ItemParLeJao> {
  bool _highlight = false;

  StreamSubscription<String>? _sun;

  @override
  void initState() {
    super.initState();
    // 16 Oct 2026: menu ki category patti se tap — id baad mein badalti hai
    _sun = widget.dhoondhaGaya.listen((id) {
      if (id.isNotEmpty && id == widget.meraId) _chalo();
    });
    _chalo();
  }

  @override
  void dispose() {
    _sun?.cancel();
    super.dispose();
  }

  void _chalo() {
    if (widget.meraId.isEmpty || widget.dhoondhaGaya.value != widget.meraId) {
      return;
    }

    // Id turant khaali kar dete hain — warna list dobara banne par (cart mein
    // kuch jodne par bhi banti hai) har baar wapas isi item par kood jaati.
    widget.dhoondhaGaya.value = '';

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;

      await _leJao(pehliBaar: true);

      if (!mounted) return;
      if (widget.highlightKaro) setState(() => _highlight = true);

      // Tasveerein aane par item ki jagah khisak jaati hai — isliye ek baar
      // aur naap kar theek kar dete hain. Highlight tab tak dikh raha hota
      // hai, isliye grahak ko ye jhatka nahi lagta.
      await Future.delayed(const Duration(milliseconds: 700));
      await _leJao(pehliBaar: false);

      if (!widget.highlightKaro) return;
      await Future.delayed(const Duration(milliseconds: 1300));
      if (!mounted) return;
      setState(() => _highlight = false);
    });
  }

  /// Item ko screen par le aata hai — naap kar, khisak kar, phir dobara naap kar.
  ///
  /// Ek hi baar mein sahi jagah nahi milti: jaise hi scroll shuru hota hai,
  /// upar wala header sikudta hai aur neeche ka saara saamaan apne aap upar
  /// khisak jaata hai. Isliye har chakkar mein dobara naapte hain aur bacha
  /// hua farak poora karte hain. 4 px se kam farak reh jaye — bas, ho gaya.
  Future<void> _leJao({required bool pehliBaar}) async {
    for (int chakkar = 0; chakkar < 6; chakkar++) {
      if (!mounted) return;

      final ScrollableState? patti = _khisakneWaliPatti();
      if (patti == null) return;

      final RenderObject? itemKa = context.findRenderObject();
      final RenderObject? pattiKa = patti.context.findRenderObject();
      if (itemKa is! RenderBox || pattiKa is! RenderBox) return;
      if (!itemKa.attached || !pattiKa.attached || !itemKa.hasSize || !pattiKa.hasSize) return;

      // Item is waqt patti ke andar kitna neeche hai.
      final double itemKahanHai = itemKa.localToGlobal(Offset.zero, ancestor: pattiKa).dy;
      // Thoda upar se jagah chhodte hain, warna item chipke hue header ke
      // bilkul neeche sat jaata hai.
      final double kahanChahiye = pattiKa.size.height * 0.15 + widget.uparChhodo;
      final double farq = itemKahanHai - kahanChahiye;
      if (farq.abs() < 4) return; // pahunch gaye

      final ScrollPosition jagah = patti.position;
      if (!jagah.hasContentDimensions) return;

      final double nayiJagah = (jagah.pixels + farq).clamp(jagah.minScrollExtent, jagah.maxScrollExtent);
      if ((nayiJagah - jagah.pixels).abs() < 1) return; // isse aage ja hi nahi sakte

      try {
        await jagah.animateTo(
          nayiJagah,
          // Pehla kadam grahak ko dikhna chahiye (warna list achanak kood
          // jaati hai); baaki sirf sudhaar hain, isliye lagbhag turant.
          duration: Duration(milliseconds: pehliBaar && chakkar == 0 ? 600 : 120),
          curve: Curves.easeInOut,
        );
      } catch (_) {
        // Scroll na ho paye to bhi highlight se item dikh jaata hai.
        return;
      }
      // Agla naap tabhi sahi aayega jab ye frame poora ban chuka ho.
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  /// Sabse paas wali aisi scroll-list jo sach mein khisak sakti hai.
  ///
  /// Menu ki dono list `shrinkWrap` hain — unka scroll sifar hai, isliye unhe
  /// chhod kar aage badhna padta hai.
  ScrollableState? _khisakneWaliPatti() {
    ScrollableState? patti = Scrollable.maybeOf(context);
    while (patti != null) {
      final ScrollPosition jagah = patti.position;
      if (jagah.hasContentDimensions && jagah.maxScrollExtent > 0) return patti;
      patti = Scrollable.maybeOf(patti.context);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      decoration: BoxDecoration(
        color: _highlight ? AppThemeData.primary300.withValues(alpha: 0.10) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
      ),
      child: widget.child,
    );
  }
}


// ============================================================================
//  STORE KE MENU KI GOL PHOTO WALI PATTI — 16 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin: "store ke andar category naam mein dikhti hai, searching mein theek
//  nahi lagta — yahan bhi photo round icon accha dikhna chahiye taaki item
//  dhoondhna aasan rahe." Patti upar atki rehti hai (pinned); kisi gole ko
//  dabao to menu wahi category par (ItemParLeJao — dhoondhiGayiCategoryId).
// ============================================================================
class _MenuPattiAtak extends SliverPersistentHeaderDelegate {
  _MenuPattiAtak(this.controller);
  final RestaurantDetailsController controller;

  static const double _oonchai = 152;

  @override
  double get maxExtent => _oonchai;
  @override
  double get minExtent => _oonchai;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    return Container(
      decoration: BoxDecoration(
        color: dark ? AppThemeData.surfaceDark : Colors.white,
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 3))],
      ),
      child: Obx(() {
        final list = controller.vendorCategoryList;
        // Shuru mein kuch chuna na ho to pehli category chamke
        final chuni = controller.chuniMenuCategory.value.isEmpty && list.isNotEmpty ? list.first.id.toString() : controller.chuniMenuCategory.value;
        return ListView.separated(
          controller: controller.pattiScroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(width: 10),
          itemBuilder: (context, i) {
            final c = list[i];
            final id = c.id.toString();
            final ginti = controller.productList.where((p) => p.categoryID == c.id).length;
            final yahi = chuni == id;
            return GestureDetector(
              onTap: () {
                controller.tapKiya();
                controller.chuniMenuCategory.value = id;
                // Rx wahi value dobara na de to listen nahi chalta — pehle khaali
                controller.dhoondhiGayiCategoryId.value = '';
                controller.dhoondhiGayiCategoryId.value = id;
              },
              // Bada photo card (Sachin ne chuna, Zomato/Swiggy jaisa) — naam poora, katega nahi
              child: SizedBox(
                width: 92,
                child: Column(children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 92,
                    height: 84,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: yahi ? AppThemeData.primary300 : (dark ? AppThemeData.grey800 : AppThemeData.grey200), width: yahi ? 2.5 : 1),
                      boxShadow: yahi ? [BoxShadow(color: AppThemeData.primary300.withValues(alpha: 0.25), blurRadius: 10, offset: const Offset(0, 4))] : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Stack(fit: StackFit.expand, children: [
                        _CategoryPhoto(model: c),
                        Positioned(
                          right: 5,
                          top: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(8)),
                            child: Text('$ginti', style: const TextStyle(color: Colors.white, fontSize: 10, fontFamily: AppThemeData.bold)),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 30,
                    child: Text(
                      c.title.toString().trim(),
                      maxLines: 2,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        fontFamily: yahi ? AppThemeData.bold : AppThemeData.semiBold,
                        color: yahi ? AppThemeData.primary300 : (dark ? AppThemeData.grey50 : AppThemeData.grey900),
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: yahi ? 36 : 0,
                    height: 3,
                    decoration: BoxDecoration(color: AppThemeData.primary300, borderRadius: BorderRadius.circular(2)),
                  ),
                ]),
              ),
            );
          },
        );
      }),
    );
  }

  @override
  bool shouldRebuild(covariant _MenuPattiAtak old) => old.controller != controller;
}

/// Category ki gol photo — photo na ho to brand rang ka gola + pehla akshar
class _CategoryGola extends StatelessWidget {
  const _CategoryGola({required this.model, required this.size});
  final VendorCategoryModel model;
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final photo = (model.photo ?? '').toString().trim();
    final naam = (model.title ?? '').toString().trim();
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: photo.isEmpty
            ? Container(
                color: dark ? AppThemeData.grey800 : AppThemeData.primary50,
                alignment: Alignment.center,
                child: Text(naam.isEmpty ? '?' : naam[0].toUpperCase(),
                    style: TextStyle(fontSize: size * 0.4, fontFamily: AppThemeData.semiBold, color: AppThemeData.primary300)),
              )
            : NetworkImageWidget(imageUrl: photo, fit: BoxFit.cover, width: size, height: size),
      ),
    );
  }
}

/// Category ki photo poore dabbe mein (cover) — na ho to brand rang + pehla akshar
class _CategoryPhoto extends StatelessWidget {
  const _CategoryPhoto({required this.model});
  final VendorCategoryModel model;

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    final photo = (model.photo ?? '').toString().trim();
    final naam = (model.title ?? '').toString().trim();
    if (photo.isEmpty) {
      return Container(
        color: dark ? AppThemeData.grey800 : AppThemeData.primary50,
        alignment: Alignment.center,
        child: Text(naam.isEmpty ? '?' : naam[0].toUpperCase(), style: TextStyle(fontSize: 30, fontFamily: AppThemeData.bold, color: AppThemeData.primary300)),
      );
    }
    return NetworkImageWidget(imageUrl: photo, fit: BoxFit.cover, width: 92, height: 84);
  }
}
