import 'dart:async';
import 'dart:developer';

import 'package:customer/app/search_screen/voice_search_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/controllers/voice_search_controller.dart';
import 'package:customer/models/product_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/khoj_engine.dart';
import 'package:customer/utils/preferences.dart';
import 'package:flutter/cupertino.dart';
import 'package:get/get.dart';

class _KhojItem {
  final ProductModel product;
  final KhojText naam;
  final KhojText? category;
  _KhojItem(this.product, this.naam, this.category);
}

class SearchScreenController extends GetxController {
  static const _recentKey = 'khojRecent';
  static const popular = ['Paneer', 'Pizza', 'Thali', 'Burger', 'Noodles', 'Sandwich', 'Dosa', 'Cake'];

  @override
  void onInit() {
    recent.value = Preferences.pref.getStringList(_recentKey) ?? [];
    getArgument();
    super.onInit();
  }

  RxBool isLoading = true.obs;

  /// Menu peeche load ho raha hai. Isi beech grahak likh de to "Not Found" nahi
  /// dikhana, aur load poora hote hi search dobara chalana hai.
  RxBool menuLoadHoRaha = true.obs;

  /// Sirf andaaze wale mel mile — screen par saaf likhna hai ki ye milte-julte hain.
  RxBool andaazaHai = false.obs;

  RxString likha = ''.obs;
  RxList<String> recent = <String>[].obs;
  RxList<String> sujhav = <String>[].obs;

  RxList<VendorModel> vendorList = <VendorModel>[].obs;
  RxList<VendorModel> vendorSearchList = <VendorModel>[].obs;

  RxList<ProductModel> productList = <ProductModel>[].obs;
  RxList<ProductModel> productSearchList = <ProductModel>[].obs;

  var searchTextController = TextEditingController().obs;

  final Map<String, VendorModel> dukaanById = {};
  final Map<String, bool> _khula = {};
  final Map<String, String> _categoryNaam = {};
  final Map<String, KhojText> _dukaanKhoj = {};
  List<_KhojItem> _khojItems = [];

  bool dukaanKhuli(String? id) => _khula[id ?? ''] ?? false;

  Future<void> getArgument() async {
    dynamic argumentData = Get.arguments;
    if (argumentData != null) {
      vendorList.value = argumentData['vendorList'];
      productList.clear();
    }
    for (final v in vendorList) {
      final id = v.id ?? '';
      dukaanById[id] = v;
      // Khula/band ek baar nikaalo; sort aur card mein bar-bar nahi.
      _khula[id] = Constant.statusCheckOpenORClose(vendorModel: v);
      _dukaanKhoj[id] = KhojText(v.title ?? '');
    }
    isLoading.value = false;

    // Har dukaan ki query EK SAATH (20 Aug 2026 ka susti ka ilaaj).
    final natije = await Future.wait(
      vendorList.map((element) => FireStoreUtils.getProductByVendorId(element.id.toString())),
    );
    final categories = await FireStoreUtils.getVendorCategory();
    for (final c in categories) {
      _categoryNaam[c.id ?? ''] = c.title ?? '';
    }

    final List<ProductModel> sab = [];
    for (int i = 0; i < vendorList.length; i++) {
      final element = vendorList[i];
      final value = natije[i];

      if ((Constant.isSubscriptionModelApplied == true || Constant.adminCommission?.isEnabled == true) && element.subscriptionPlan != null) {
        if (element.subscriptionPlan?.itemLimit == '-1') {
          sab.addAll(value);
        } else {
          // `tryParse` — itemLimit mein kuch ulta-seedha likha ho to app girni
          // nahi chahiye, bas 0 maan lo.
          final int limit = int.tryParse(element.subscriptionPlan?.itemLimit ?? '0') ?? 0;
          final int selectedProduct = value.length < limit ? value.length : limit;
          sab.addAll(value.sublist(0, selectedProduct));
        }
      } else {
        sab.addAll(value);
      }
    }
    productList.value = sab;

    // Har item ek baar saaf karke rakh lo, taaki har akshar par 3000 dobara na hon.
    final Map<String, KhojText> categoryKhoj = {};
    _khojItems = sab.map((p) {
      final naam = _categoryNaam[p.categoryID ?? ''];
      final cat = (naam == null || naam.isEmpty) ? null : categoryKhoj.putIfAbsent(naam, () => KhojText(naam));
      return _KhojItem(p, KhojText(p.name ?? ''), cat);
    }).toList();

    menuLoadHoRaha.value = false;

    // Pehle ka bug: menu aane se pehle likha to dish kabhi nahi milti thi, kyunki
    // load ke baad search dobara chalta hi nahi tha.
    if (searchTextController.value.text.trim().isNotEmpty) {
      _runSearch(searchTextController.value.text);
    }
  }

  // Typing ke beech ka intezaar: har akshar par poora kaam nahi.
  Timer? _searchDebounce;

  void onSearchTextChanged(String text) {
    _searchDebounce?.cancel();
    likha.value = text.trim();
    if (likha.value.isEmpty) {
      // Pehle yahan purane result pade rehte the.
      vendorSearchList.clear();
      productSearchList.clear();
      sujhav.clear();
      andaazaHai.value = false;
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 200), () => _runSearch(text));
  }

  void _runSearch(String text) {
    final query = KhojText(text);

    final List<MapEntry<VendorModel, int>> dukaanMel = [];
    for (final v in vendorList) {
      final khoj = _dukaanKhoj[v.id ?? ''];
      if (khoj == null) continue;
      final ank = khojAnk(query, khoj);
      if (ank > 0) dukaanMel.add(MapEntry(v, ank));
    }

    final List<MapEntry<ProductModel, int>> dishMel = [];
    for (final item in _khojItems) {
      final ank = khojAnk(query, item.naam, category: item.category);
      if (ank > 0) dishMel.add(MapEntry(item.product, ank));
    }

    // Pakka mel mila to andaaze wale hatao ("pasta" par "pista" nahi aana chahiye).
    final pakkaMila = dukaanMel.any((e) => e.value >= pakkaHadd) || dishMel.any((e) => e.value >= pakkaHadd);
    if (pakkaMila) {
      dukaanMel.removeWhere((e) => e.value < pakkaHadd);
      dishMel.removeWhere((e) => e.value < pakkaHadd);
    }
    andaazaHai.value = !pakkaMila && (dukaanMel.isNotEmpty || dishMel.isNotEmpty);

    dukaanMel.sort((a, b) {
      final khula = (dukaanKhuli(b.key.id) ? 1 : 0) - (dukaanKhuli(a.key.id) ? 1 : 0);
      if (khula != 0) return khula;
      return b.value - a.value;
    });

    // Kram: khuli dukaan -> behtar mel -> zyada review -> chhota naam.
    dishMel.sort((a, b) {
      final khula = (dukaanKhuli(b.key.vendorID) ? 1 : 0) - (dukaanKhuli(a.key.vendorID) ? 1 : 0);
      if (khula != 0) return khula;
      if (a.value != b.value) return b.value - a.value;
      final review = ((b.key.reviewsCount ?? 0) - (a.key.reviewsCount ?? 0)).toInt();
      if (review != 0) return review;
      return (a.key.name ?? '').length - (b.key.name ?? '').length;
    });

    vendorSearchList.value = dukaanMel.map((e) => e.key).toList();
    productSearchList.value = dishMel.map((e) => e.key).toList();
    sujhav.value = _sujhavBanao(dishMel.map((e) => e.key), query);
  }

  /// Sabse zyada dukaanon mein milne wale dish ke naam (dohre nahi).
  List<String> _sujhavBanao(Iterable<ProductModel> dish, KhojText query) {
    final Map<String, int> ginti = {};
    final Map<String, String> asliNaam = {};
    for (final p in dish) {
      final naam = (p.name ?? '').trim();
      final saaf = khojSaaf(naam);
      if (saaf.isEmpty || saaf == query.saaf) continue;
      ginti[saaf] = (ginti[saaf] ?? 0) + 1;
      asliNaam.putIfAbsent(saaf, () => naam);
    }
    final chabi = ginti.keys.toList()..sort((a, b) => ginti[b]! - ginti[a]!);
    return chabi.take(6).map((k) => asliNaam[k]!).toList();
  }

  /// Chip dabane par (recent / popular / sujhav).
  void yeDhoondho(String text) {
    searchTextController.value.text = text;
    searchTextController.value.selection = TextSelection.collapsed(offset: text.length);
    _searchDebounce?.cancel();
    likha.value = text.trim();
    _runSearch(text);
    recentMeinDalo(text);
  }

  void saafKaro() {
    searchTextController.value.clear();
    onSearchTextChanged('');
  }

  void recentMeinDalo(String text) {
    final t = text.trim();
    if (t.length < 2) return;
    final list = [t, ...recent.where((e) => e.toLowerCase() != t.toLowerCase())].take(8).toList();
    recent.value = list;
    Preferences.pref.setStringList(_recentKey, list);
  }

  void recentSaafKaro() {
    recent.clear();
    Preferences.pref.remove(_recentKey);
  }

  /// Daam bina network ke: dukaan pehle se yaad hai. (Pehle har dish par alag se
  /// getVendorById chalta tha — 391 paneer = 391 Firestore read.)
  ({String price, String disPrice}) daam(ProductModel p) {
    final dukaan = dukaanById[p.vendorID ?? ''];
    if (dukaan == null) return (price: p.price ?? '0', disPrice: p.disPrice ?? '0');

    final attr = p.itemAttribute;
    if (attr != null && attr.attributes != null && attr.variants != null) {
      final chune = <String>[];
      for (final a in attr.attributes!) {
        if (a.attributeOptions != null && a.attributeOptions!.isNotEmpty) {
          chune.add(a.attributeOptions![0].toString());
        }
      }
      final variant = attr.variants!.where((v) => v.variantSku == chune.join('-'));
      if (variant.isNotEmpty) {
        return (
          price: Constant.productCommissionPrice(dukaan, variant.first.variantPrice ?? '0'),
          disPrice: Constant.productCommissionPrice(dukaan, '0'),
        );
      }
    }
    return (
      price: Constant.productCommissionPrice(dukaan, p.price.toString()),
      disPrice: Constant.productCommissionPrice(dukaan, p.disPrice.toString()),
    );
  }

  @override
  void onClose() {
    _searchDebounce?.cancel();
    super.onClose();
  }

  Future<void> voiceSearch() async {
    final result = await Get.to(() => const VoiceSearchScreen());
    Get.delete<VoiceSearchController>();
    if (result != null) {
      log("voiceSearch :::: $result");
      yeDhoondho(result.toString());
    }
  }
}
