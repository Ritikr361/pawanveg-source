import 'package:customer/constant/constant.dart';
import 'package:customer/models/advertisement_model.dart';
import 'package:customer/models/favourite_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:get/get.dart';

class AdvertisementListController extends GetxController {
  RxBool isLoading = true.obs;

  @override
  void onInit() {
    getAdvertisementList();
    getFavouriteRestaurant();
    super.onInit();
  }

  RxList<AdvertisementModel> advertisementList = <AdvertisementModel>[].obs;

  getAdvertisementList() async {
    advertisementList.clear();
    List<VendorModel> allNearestRestaurant = <VendorModel>[];
    FireStoreUtils.getAllNearestRestaurant().listen((event) async {
      allNearestRestaurant.addAll(event);
      await FireStoreUtils.getAllAdvertisement().then((value) {
        List<AdvertisementModel> adsList = value;
        // assignAll, addAll nahi — stream har baar naya event deta hai, addAll se
        // har event par wahi ad dobara jud jaate the (bahar wale har baar).
        advertisementList.assignAll(
          // 27 Nov 2026: bahar ke business ka ad kisi dukaan se juda nahi hota
          adsList.where((ads) => ads.isBahar ? ads.lineMeDikhe : allNearestRestaurant.any((restaurant) => restaurant.id == ads.vendorId)),
        );
      });
      isLoading.value = false;
    });
  }

  RxList<FavouriteModel> favouriteList = <FavouriteModel>[].obs;

  getFavouriteRestaurant() async {
    if (Constant.userModel != null) {
      await FireStoreUtils.getFavouriteRestaurant().then(
        (value) {
          favouriteList.value = value;
        },
      );
    }
  }
}
