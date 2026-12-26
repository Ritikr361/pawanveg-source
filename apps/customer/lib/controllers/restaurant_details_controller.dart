import 'dart:async';
import 'dart:developer';
import 'package:customer/constant/constant.dart';
import 'package:customer/models/AttributesModel.dart';
import 'package:customer/models/cart_product_model.dart';
import 'package:customer/models/coupon_model.dart';
import 'package:customer/models/favourite_item_model.dart';
import 'package:customer/models/favourite_model.dart';
import 'package:customer/models/product_model.dart';
import 'package:customer/models/vendor_category_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/services/cart_provider.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';

class RestaurantDetailsController extends GetxController {
  Rx<TextEditingController> searchEditingController = TextEditingController().obs;

  RxBool isLoading = true.obs;
  Rx<PageController> pageController = PageController().obs;
  RxInt currentPage = 0.obs;

  RxBool isVag = false.obs;
  RxBool isNonVag = false.obs;
  RxBool isMenuOpen = false.obs;

  RxList<FavouriteModel> favouriteList = <FavouriteModel>[].obs;
  RxList<FavouriteItemModel> favouriteItemList = <FavouriteItemModel>[].obs;
  RxList<ProductModel> allProductList = <ProductModel>[].obs;
  RxList<ProductModel> productList = <ProductModel>[].obs;
  RxList<VendorCategoryModel> vendorCategoryList = <VendorCategoryModel>[].obs;

  RxList<CouponModel> couponList = <CouponModel>[].obs;

  // ==========================================================================
  //  31 Aug 2026 — SEARCH SE AAYE ITEM PAR SEEDHA POHONCHNA
  //
  //  Sachin: "search mein item par tap karo to uska restaurant to khul jaata
  //           hai, par phir us item ko poori list mein SCROLL karke dhoondhna
  //           padta hai."
  //
  //  Ab search screen `productId` bhi bhejti hai. Restaurant khulte hi list
  //  apne aap us item tak scroll ho jaati hai aur wo item 2 second ke liye
  //  halka sa highlight ho jaata hai, taaki aankh ko turant dikh jaye.
  //
  //  Khaali rehne par kuch nahi hota — home/category se khulne wala raasta
  //  bilkul pehle jaisa hi rehta hai.
  // ==========================================================================
  RxString dhoondhaGayaItemId = ''.obs;

  // ==========================================================================
  //  1 Sep 2026 — CATEGORY SE AAYE GRAHAK KO USI CATEGORY PAR POHONCHANA
  //
  //  Sachin: "Fried Rice par click karo to dukaanein dikhti hain, dukaan par
  //           click karo to saare item aa jaate hain — par jis category se
  //           aaye hain, seedha uske item dikhne chahiye."
  //
  //  Yahi wala kaam upar `dhoondhaGayaItemId` search ke liye karta hai. Ab
  //  `CategoryRestaurantScreen` dukaan ke saath `categoryId` bhi bhejti hai
  //  aur menu apne aap usi category tak scroll ho jaati hai.
  //
  //  Ye kaam isliye seedha ho jaata hai ki dono jagah category ki id EK HI
  //  collection se aati hai — home wali list bhi `vendor_categories` se, aur
  //  menu ka `vendorCategoryList` bhi (`getVendorCategoryById`).
  //
  //  Khaali rehne par kuch nahi hota — baaki har raasta pehle jaisa hi.
  // ==========================================================================
  RxString dhoondhiGayiCategoryId = ''.obs;

  /// Menu ki gol patti mein abhi kaunsi category chuni hai (16 Oct 2026)
  RxString chuniMenuCategory = ''.obs;

  /// Patti ka apna scroll — chuni category hamesha dikhti rahe
  final ScrollController pattiScroll = ScrollController();
  final Map<String, GlobalKey> _categoryKeys = {};
  GlobalKey categoryKey(String id) => _categoryKeys.putIfAbsent(id, () => GlobalKey());
  DateTime _pichhlaSpy = DateTime(2000);

  /// Patti par tap — scroll ke beech wali category na chamke, chuni hui hi rahe
  void tapKiya() => _pichhlaSpy = DateTime.now().add(const Duration(milliseconds: 1500));

  /// Scroll par: jo category heading [rekha] (screen ke upar se px) ke upar
  /// pahunch chuki, unme aakhri wali = abhi ki category
  void scrollParCategoryDekho(double rekha) {
    final ab = DateTime.now();
    if (ab.isBefore(_pichhlaSpy) || ab.difference(_pichhlaSpy).inMilliseconds < 80) return;
    _pichhlaSpy = ab;
    String? mili;
    for (final c in vendorCategoryList) {
      final ctx = _categoryKeys[c.id.toString()]?.currentContext;
      final box = ctx?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      if (box.localToGlobal(Offset.zero).dy <= rekha) {
        mili = c.id.toString();
      } else {
        break;
      }
    }
    mili ??= vendorCategoryList.isNotEmpty ? vendorCategoryList.first.id.toString() : null;
    if (mili != null && mili != chuniMenuCategory.value) {
      chuniMenuCategory.value = mili;
      final i = vendorCategoryList.indexWhere((c) => c.id.toString() == mili);
      if (i >= 0 && pattiScroll.hasClients) {
        final jagah = (i * 78.0 - 120).clamp(0.0, pattiScroll.position.maxScrollExtent);
        pattiScroll.animateTo(jagah, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    }
  }

  @override
  void onInit() {
    // TODO: implement onInit
    getArgument();

    super.onInit();
  }

  void animateSlider() {
    if (vendorModel.value.photos != null && vendorModel.value.photos!.isNotEmpty) {
      Timer.periodic(const Duration(seconds: 2), (Timer timer) {
        if (currentPage < vendorModel.value.photos!.length - 1) {
          currentPage++;
        } else {
          currentPage.value = 0;
        }

        if (pageController.value.hasClients) {
          pageController.value.animateToPage(
            currentPage.value,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeIn,
          );
        }
      });
    }
  }

  Rx<VendorModel> vendorModel = VendorModel().obs;

  final CartProvider cartProvider = CartProvider();

  Future<void> getArgument() async {
    cartProvider.cartStream.listen(
      (event) async {
        cartItem.clear();
        cartItem.addAll(event);
      },
    );
    dynamic argumentData = Get.arguments;
    if (argumentData != null) {
      vendorModel.value = argumentData['vendorModel'];
      // Search se aaya ho to hi milta hai; baaki har jagah se khaali rehta hai.
      dhoondhaGayaItemId.value = (argumentData['productId'] ?? '').toString();
      // Category ki list se aaya ho to hi milta hai.
      dhoondhiGayiCategoryId.value = (argumentData['categoryId'] ?? '').toString();
    }
    animateSlider();
    statusCheck();

    await getProduct();

    isLoading.value = false;
    await getFavouriteList();

    update();
  }

  Future<void> getProduct() async {
    await FireStoreUtils.getProductByVendorId(vendorModel.value.id.toString()).then((value) {
      if ((Constant.isSubscriptionModelApplied == true || Constant.adminCommission?.isEnabled == true) && vendorModel.value.subscriptionPlan != null) {
        if (vendorModel.value.subscriptionPlan?.itemLimit == '-1') {
          allProductList.value = value;
          productList.value = value;
        } else {
          int selectedProduct =
              value.length < int.parse(vendorModel.value.subscriptionPlan?.itemLimit ?? '0') ? (value.isEmpty ? 0 : (value.length)) : int.parse(vendorModel.value.subscriptionPlan?.itemLimit ?? '0');
          allProductList.value = value.sublist(0, selectedProduct);
          productList.value = value.sublist(0, selectedProduct);
        }
      } else {
        allProductList.value = value;
        productList.value = value;
      }
    });

    // ========================================================================
    //  21 Aug 2026 — DUKAAN KHULNE MEIN BAHUT DER LAGTI THI
    //
    //  Sachin: "jis restaurant mein item zyada hain wo bahut der leta hai —
    //           The Grand 90's, Momo Street khol kar dekho"
    //
    //  PEHLE yahan ye tha:
    //      for (var element in productList) {
    //        await FireStoreUtils.getVendorCategoryById(element.categoryID...)
    //      }
    //
    //  Yaani HAR ITEM ke liye ek alag query — aur `await` loop ke ANDAR, to ek
    //  khatam hone par hi doosri shuru hoti thi.
    //
    //  The Grand 90's mein 320 item hain. Matlab 320 query, KATAAR MEIN.
    //  Mobile net par har query 50-100ms = poore 16 se 32 SECOND, sirf category
    //  pata karne ke liye. Neeche wali line phir un 320 mein se duplicate hata
    //  deti thi aur bachte the sirf 8-10 — yaani 310 query ka koi matlab hi nahi tha.
    //
    //  AB:
    //    1. Pehle alag-alag (unique) category id nikaal lete hain — 320 ki jagah 8-10
    //    2. Phir wo saari EK SAATH mangwate hain (`Future.wait`), kataar mein nahi
    //    3. Aur `getVendorCategoryById` ab jawab yaad rakhta hai — doosri dukaan
    //       mein wahi category aaye to internet par jaana hi nahi padta
    //
    //  320 kataar wali query  ->  8-10 ek saath  ->  aur doosri baar to zero.
    // ========================================================================
    final Set<String> alagCategoryId = {};
    for (var element in productList) {
      final id = element.categoryID?.toString();
      if (id != null && id.isNotEmpty && id != 'null') {
        alagCategoryId.add(id);
      }
    }

    final natije = await Future.wait(
      alagCategoryId.map((id) => FireStoreUtils.getVendorCategoryById(id)),
    );

    final List<VendorCategoryModel> mili = [];
    for (final c in natije) {
      if (c != null) mili.add(c);
    }

    var seen = <String>{};
    vendorCategoryList.value = mili.where((element) => seen.add(element.id.toString())).toList();
  }

  void searchProduct(String name) {
    if (name.isEmpty) {
      productList.clear();
      productList.addAll(allProductList);
    } else {
      isVag.value = false;
      isNonVag.value = false;
      productList.value = allProductList.where((p0) => p0.name!.toLowerCase().contains(name.toLowerCase())).toList();
    }
    update();
  }

  void filterRecord() {
    if (isVag.value == true && isNonVag.value == true) {
      productList.value = allProductList.where((p0) => p0.nonveg == true || p0.nonveg == false).toList();
    } else if (isVag.value == true && isNonVag.value == false) {
      productList.value = allProductList.where((p0) => p0.nonveg == false).toList();
    } else if (isVag.value == false && isNonVag.value == true) {
      productList.value = allProductList.where((p0) => p0.nonveg == true).toList();
    } else if (isVag.value == false && isNonVag.value == false) {
      productList.value = allProductList.where((p0) => p0.nonveg == true || p0.nonveg == false).toList();
    }
  }

  Future<List<ProductModel>> getProductByCategory(VendorCategoryModel vendorCategoryModel) async {
    return productList.where((p0) => p0.categoryID == vendorCategoryModel.id).toList();
  }

  Future<void> getFavouriteList() async {
    if (Constant.userModel != null) {
      await FireStoreUtils.getFavouriteRestaurant().then(
        (value) {
          favouriteList.value = value;
        },
      );

      await FireStoreUtils.getFavouriteItem().then(
        (value) {
          favouriteItemList.value = value;
        },
      );

      await FireStoreUtils.getOfferByVendorId(vendorModel.value.id.toString()).then(
        (value) {
          couponList.value = value;
        },
      );
    }
    await getAttributeData();
    update();
  }

  RxBool isOpen = false.obs;

  /// Dukaan khuli hai ya nahi
  ///
  /// Pehle yahan working hours ka POORA hisaab dobara likha hua tha, jabki
  /// wahi hisaab `Constant.statusCheckOpenORClose()` mein pehle se tha. Do
  /// jagah ek hi cheez hone se do dikkatein thi:
  ///
  /// 1. Dukaan ka apna "Khuli/Band" switch (`reststatus`) sirf ek jagah joda
  ///    jaata, to is screen par dukaan band hone ke baad bhi "Open" dikhti.
  /// 2. Yahan `isOpen` kabhi WAPAS false nahi hota tha — ek baar true ho gaya
  ///    to screen par hamesha "Open" hi dikhta rehta.
  ///
  /// Ab ek hi jagah hisaab hota hai.
  void statusCheck() {
    isOpen.value = Constant.statusCheckOpenORClose(vendorModel: vendorModel.value);
  }

  // isCurrentDateInRange() yahan se hata diya gaya - ab sirf statusCheck() use
  // hota tha aur wo Constant wale hisaab par chala gaya hai.
  // (Ismein teen print() bhi the jo har baar log bhar dete the.)

  RxList<AttributesModel> attributesList = <AttributesModel>[].obs;
  RxList selectedVariants = [].obs;
  RxList selectedIndexVariants = [].obs;
  RxList selectedIndexArray = [].obs;

  RxList selectedAddOns = [].obs;

  RxInt quantity = 1.obs;

  String calculatePrice(ProductModel productModel) {
    String mainPrice = "0";
    String variantPrice = "0";
    String adOnsPrice = "0";

    if (productModel.itemAttribute != null) {
      if (productModel.itemAttribute!.variants!.where((element) => element.variantSku == selectedVariants.join('-')).isNotEmpty) {
        variantPrice =
            Constant.productCommissionPrice(vendorModel.value, productModel.itemAttribute!.variants!.where((element) => element.variantSku == selectedVariants.join('-')).first.variantPrice ?? '0');
      }
    } else {
      String price = Constant.productCommissionPrice(vendorModel.value, productModel.price.toString());
      String disPrice = double.parse(productModel.disPrice.toString()) <= 0 ? "0" : Constant.productCommissionPrice(vendorModel.value, productModel.disPrice.toString());
      if (double.parse(disPrice) <= 0) {
        variantPrice = price;
      } else {
        variantPrice = disPrice;
      }
    }

    for (int i = 0; i < productModel.addOnsPrice!.length; i++) {
      if (selectedAddOns.contains(productModel.addOnsTitle![i]) == true) {
        adOnsPrice = (double.parse(adOnsPrice.toString()) + double.parse(Constant.productCommissionPrice(vendorModel.value, productModel.addOnsPrice![i].toString()))).toString();
      }
    }
    adOnsPrice = (quantity.value * double.parse(adOnsPrice)).toString();
    mainPrice = ((double.parse(variantPrice.toString()) * double.parse(quantity.value.toString())) + double.parse(adOnsPrice.toString())).toString();
    return mainPrice;
  }

  Future<void> getAttributeData() async {
    await FireStoreUtils.getAttributes().then((value) {
      if (value != null) {
        attributesList.value = value;
      }
    });
  }

  Future<void> addToCart({
    required ProductModel productModel,
    required String price,
    required String discountPrice,
    required bool isIncrement,
    required int quantity,
    VariantInfo? variantInfo,
  }) async {
    CartProductModel cartProductModel = CartProductModel();

    String adOnsPrice = "0";
    for (int i = 0; i < productModel.addOnsPrice!.length; i++) {
      if (selectedAddOns.contains(productModel.addOnsTitle![i]) == true && productModel.addOnsPrice![i] != '0') {
        adOnsPrice = (double.parse(adOnsPrice.toString()) + double.parse(Constant.productCommissionPrice(vendorModel.value, productModel.addOnsPrice![i].toString()))).toString();
      }
    }

    if (variantInfo != null) {
      cartProductModel.id = "${productModel.id!}~${variantInfo.variantId.toString()}";
      cartProductModel.name = productModel.name!;
      cartProductModel.photo = productModel.photo!;
      cartProductModel.categoryId = productModel.categoryID!;
      cartProductModel.price = price;
      cartProductModel.discountPrice = discountPrice;
      cartProductModel.vendorID = vendorModel.value.id;
      cartProductModel.quantity = quantity;
      cartProductModel.variantInfo = variantInfo;
      cartProductModel.extrasPrice = adOnsPrice;
      cartProductModel.extras = selectedAddOns.isEmpty ? [] : selectedAddOns;
      cartProductModel.taxSetting =
          Constant.taxScope == "order" ? [] : Constant.taxProductList?.where((activeTax) => productModel.taxSetting?.any((productTax) => productTax.id == activeTax.id) ?? false).toList();
    } else {
      cartProductModel.id = productModel.id!;
      cartProductModel.name = productModel.name!;
      cartProductModel.photo = productModel.photo!;
      cartProductModel.categoryId = productModel.categoryID!;
      cartProductModel.price = price;
      cartProductModel.discountPrice = discountPrice;
      cartProductModel.vendorID = vendorModel.value.id;
      cartProductModel.quantity = quantity;
      cartProductModel.variantInfo = VariantInfo();
      cartProductModel.extrasPrice = adOnsPrice;
      cartProductModel.extras = selectedAddOns.isEmpty ? [] : selectedAddOns;
      cartProductModel.taxSetting =
          Constant.taxScope == "order" ? [] : Constant.taxProductList?.where((activeTax) => productModel.taxSetting?.any((productTax) => productTax.id == activeTax.id) ?? false).toList();
    }

    if (isIncrement) {
      await cartProvider.addToCart(Get.context!, cartProductModel, quantity);
    } else {
      await cartProvider.removeFromCart(cartProductModel, quantity);
    }
    log("===> new ${cartItem.length}");
    update();
  }
}
