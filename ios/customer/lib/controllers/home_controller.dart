import 'package:customer/widget/bahar_ad.dart';
import 'dart:async';
import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/dash_board_controller.dart';
import 'package:customer/models/BannerModel.dart';
import 'package:customer/models/advertisement_model.dart';
import 'package:customer/models/coupon_model.dart';
import 'package:customer/models/favourite_model.dart';
import 'package:customer/models/story_model.dart';
import 'package:customer/models/tax_model.dart';
import 'package:customer/models/vendor_category_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/services/cart_provider.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/preferences.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import 'package:customer/widget/hero_banner.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class HomeController extends GetxController {
  final DashBoardController dashBoardController = Get.find<DashBoardController>();
  final CartProvider cartProvider = CartProvider();

  RxBool isLoading = true.obs;
  RxBool isListView = true.obs;
  RxBool isPopular = true.obs;
  RxString selectedOrderTypeValue = "Delivery".tr.obs;

  final Rx<PageController> pageController = PageController(viewportFraction: 0.877).obs;
  final Rx<PageController> pageBottomController = PageController(viewportFraction: 0.877).obs;
  final RxInt currentPage = 0.obs;
  final RxInt currentBottomPage = 0.obs;

  late TabController tabController;

  // 🔹 Caching & reactive data
  final RxList<VendorCategoryModel> vendorCategoryModel = <VendorCategoryModel>[].obs;
  final RxList<VendorModel> allNearestRestaurant = <VendorModel>[].obs;
  final RxList<VendorModel> newArrivalRestaurantList = <VendorModel>[].obs;
  final RxList<VendorModel> popularRestaurantList = <VendorModel>[].obs;
  final RxList<VendorModel> couponRestaurantList = <VendorModel>[].obs;
  final RxList<AdvertisementModel> advertisementList = <AdvertisementModel>[].obs;
  // 27 Nov 2026: bahar ke business ke ad jo dukaanon ki list ke beech aate hain
  final RxList<AdvertisementModel> baharListAds = <AdvertisementModel>[].obs;
  final RxList<CouponModel> couponList = <CouponModel>[].obs;
  final RxList<StoryModel> storyList = <StoryModel>[].obs;
  final RxList<BannerModel> bannerModel = <BannerModel>[].obs;
  final RxList<BannerModel> bannerBottomModel = <BannerModel>[].obs;
  final RxList<FavouriteModel> favouriteList = <FavouriteModel>[].obs;

  StreamSubscription? _cartSubscription;
  StreamSubscription? _restaurantSubscription;

  @override
  void onInit() {
    super.onInit();
    BaharAd.homeKhula(); // 28 Nov: app-open ad sirf pehle 30 sec mein
    getData();
  }

  Future<void> getData() async {
    isLoading.value = true;
    // ========================================================================
    //  1 Sep 2026 — DELIVERY TYPE AB HAMESHA "Delivery"
    //
    //  Home ka Delivery/TakeAway wala dropdown hata diya gaya hai (Sachin:
    //  "ye hamare consumer ke kisi bhi kaam ke nahi the"). Par jin grahakon ne
    //  pehle kabhi "TakeAway" chun rakha tha, unke phone par wo
    //  `Preferences` mein SAVE pada hai — aur ab use badalne ka koi raasta hi
    //  nahi bacha. Wo hamesha ke liye TakeAway mein atak jaate: delivery
    //  charge nahi lagta, pata nahi poocha jaata, aur order dukaan par
    //  "khud lene aayenge" jaisa jaata.
    //
    //  Isliye yahan usse zabardasti "Delivery" par laate hain aur save bhi
    //  kar dete hain — taaki `cart_controller` aur `fire_store_utils`, jo
    //  seedha Preferences padhte hain, unhe bhi wahi mile.
    // ========================================================================
    selectedOrderTypeValue.value = "Delivery";
    if (Preferences.getString(Preferences.foodDeliveryType, defaultValue: "Delivery") != "Delivery") {
      await Preferences.setString(Preferences.foodDeliveryType, "Delivery");
    }
    await Future.wait([
      getTaxList(),
      getVendorCategory(),
      getZone(),
      getCartData(),
    ]);
    _listenForRestaurants(); // 🔹 Stream listens in background
  }

  Future<void> getTaxList() async {
    await FireStoreUtils.getTaxList().then(
      (value) {
        if (value != null) {
          Constant.taxProductList = value.where((TaxModel taxModel) => taxModel.scope == "product").toList();
          Constant.orderProductTaxList = value.where((TaxModel taxModel) => taxModel.scope == "order").toList();
          Constant.driverDeliveryTaxList = value.where((TaxModel taxModel) => taxModel.scope == "delivery").toList();

          if (Constant.packagingChargeEnable == true) {
            Constant.packagingTaxList = value.where((TaxModel taxModel) => taxModel.scope == "packaging").toList();
          }
          if (Constant.platformFeeModel?.enable == true) {
            Constant.platformTaxList = value.where((TaxModel taxModel) => taxModel.scope == "platform").toList();
          }
        }
      },
    );
  }

  // ✅ Optimized cart listening
  Future<void> getCartData() async {
    _cartSubscription?.cancel();
    _cartSubscription = cartProvider.cartStream.listen((event) {
      cartItem
        ..clear()
        ..addAll(event);
      update(['cart']); // partial update only for cart widgets
    });
  }

  // ✅ Stream-based restaurant updates
  void _listenForRestaurants() {
    _restaurantSubscription?.cancel();
    _restaurantSubscription = FireStoreUtils.getAllNearestRestaurant().listen((restaurants) async {
      if (restaurants.isEmpty) {
        isLoading.value = false;
        return;
      }

      // Sort by open status and rating
      //
      // TEEN SUDHAR (20 Aug 2026):
      //  1. Khula/band aur rating ab EK BAAR nikaal kar rakh lete hain. Pehle ye
      //     sort ke comparator ke andar the — Dart har tulna par comparator
      //     bulata hai, isliye 46 dukaan par ye kaam ~250 baar ho raha tha.
      //  2. Rating pehle TEXT ki tarah tulti thi (`String.compareTo`). Usse
      //     "9.5" ko "10.0" se BADA maana jaata tha. Ab number se tulti hai.
      //  3. `createdAt!` par force-unwrap tha — jis dukaan mein ye field na ho
      //     wo poori home screen gira deti. Ab gayab wale sabse neeche.
      final Map<String, bool> khulaHai = {};
      final Map<String, double> ratingKa = {};
      for (var v in restaurants) {
        final key = v.id ?? '';
        khulaHai[key] = Constant.statusCheckOpenORClose(vendorModel: v);
        ratingKa[key] = double.tryParse(
              Constant.calculateReview(reviewCount: v.reviewsCount.toString(), reviewSum: v.reviewsSum.toString()),
            ) ??
            0.0;
      }

      restaurants.sort((a, b) {
        final aOpen = khulaHai[a.id ?? ''] ?? false;
        final bOpen = khulaHai[b.id ?? ''] ?? false;
        if (aOpen == bOpen) {
          return (ratingKa[b.id ?? ''] ?? 0.0).compareTo(ratingKa[a.id ?? ''] ?? 0.0);
        }
        return aOpen ? -1 : 1;
      });

      // Batch update data lists (reduces rebuilds)
      allNearestRestaurant.assignAll(restaurants);
      newArrivalRestaurantList.assignAll(restaurants);
      newArrivalRestaurantList.sort((a, b) {
        final aTime = a.createdAt;
        final bTime = b.createdAt;
        if (aTime == null && bTime == null) return 0;
        if (aTime == null) return 1; // jiski tareekh nahi, wo neeche
        if (bTime == null) return -1;
        return bTime.compareTo(aTime);
      });
      //:: ${Constant.timestampToDate(vendorModel.createdAt!)}
      popularRestaurantList.assignAll(restaurants.take(10)); // only top 10
      Constant.restaurantList = allNearestRestaurant;

      // Filter categories used by restaurants
      final usedCategoryIds = restaurants.expand((v) => v.categoryID ?? []).toSet();
      vendorCategoryModel.retainWhere((cat) => usedCategoryIds.contains(cat.id));

      await _loadAdditionalData(restaurants);
      isLoading.value = false;
    });
  }

  // ✅ Parallel fetching of coupons, stories, ads
  Future<void> _loadAdditionalData(List<VendorModel> restaurants) async {
    await Future.wait([
      _fetchCoupons(restaurants),
      _fetchStories(restaurants),
      if (Constant.isEnableAdsFeature) _fetchAds(restaurants),
    ]);
  }

  Future<void> _fetchCoupons(List<VendorModel> restaurants) async {
    final values = await FireStoreUtils.getHomeCoupon();
    final now = DateTime.now();

    couponList.clear();
    couponRestaurantList.clear();
    for (final c in values) {
      if (c.expiresAt!.toDate().isAfter(now)) {
        final match = restaurants.firstWhereOrNull((r) => r.id == c.resturantId);
        if (match != null) {
          couponList.add(c);
          couponRestaurantList.add(match);
        }
      }
    }
  }

  Future<void> _fetchStories(List<VendorModel> restaurants) async {
    final values = await FireStoreUtils.getStory();
    final vendorIds = restaurants.map((r) => r.id).toSet();

    storyList.assignAll(values.where((s) => vendorIds.contains(s.vendorID)).toList());
  }

  Future<void> _fetchAds(List<VendorModel> restaurants) async {
    final values = await FireStoreUtils.getAllAdvertisement();
    final vendorIds = restaurants.map((r) => r.id).toSet();

    // Dukaan ka ad sirf tab jab dukaan grahak ke paas ho. Bahar ke business ka ad
    // (27 Nov 2026) kisi dukaan se juda nahi — wo `jagah` ke hisaab se aata hai.
    advertisementList.assignAll(values.where((a) => a.isBahar ? a.lineMeDikhe : vendorIds.contains(a.vendorId)).toList());
    baharListAds.assignAll(values.where((a) => a.isBahar && a.listMeDikhe).toList());

    // 28 Nov: order screen ke liye saare bahar wale ad, aur app khulte hi poori screen wala
    BaharAd.sab = values.where((a) => a.isBahar).toList();
    BaharAd.appOpenDikhao(BaharAd.sab.where((a) => a.openMeDikhe).toList());
  }

  // ✅ Cached and parallel category + banner + favourite fetch
  Future<void> getVendorCategory() async {
    final results = await Future.wait([
      FireStoreUtils.getHomeVendorCategory(),
      FireStoreUtils.getHomeTopBanner(),
      FireStoreUtils.getHomeBottomBanner(),
    ]);

    vendorCategoryModel.assignAll(results[0] as List<VendorCategoryModel>);
    bannerModel.assignAll(results[1] as List<BannerModel>);
    BannerVideoTaiyar.pehleSeLao(bannerModel); // 15 Oct: bada banner turant chale
    bannerBottomModel.assignAll(results[2] as List<BannerModel>);

    await getFavouriteRestaurant();
  }

  Future<void> getFavouriteRestaurant() async {
    if (Constant.userModel != null) {
      final favs = await FireStoreUtils.getFavouriteRestaurant();
      favouriteList.assignAll(favs);
    }
  }

  // ✅ Optimized zone check
  Future<void> getZone() async {
    final zones = await FireStoreUtils.getZone();
    if (zones == null || zones.isEmpty) return;

    final current = LatLng(
      Constant.selectedLocation.location?.latitude ?? 0.0,
      Constant.selectedLocation.location?.longitude ?? 0.0,
    );

    for (final zone in zones) {
      final inside = Constant.isPointInPolygon(current, zone.area!);
      Constant.selectedZone = zone;
      Constant.isZoneAvailable = inside;
      if (inside) break;
    }
  }

  @override
  void onClose() {
    _cartSubscription?.cancel();
    _restaurantSubscription?.cancel();
    super.onClose();
  }
}
