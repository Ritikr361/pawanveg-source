// ============================================================================
//  "AAJ KHATAM" — 2 Sep 2026
// ----------------------------------------------------------------------------
//  SACHIN NE KYA KAHA (2 Sep 2026)
//
//  "Grahak ne 10 chapati, 1 matar paneer, 1 raita mangaya — par unme se koi
//   ek-do item available nahi hote, to store ko POORA order cancel karna
//   padta hai."
//
//  Ye screen us masle ka pehla aadha hissa hai: **order aane se PEHLE hi rok
//  do.** Jo item aaj nahi hai use ek tap mein band kar do — grahak ke menu se
//  turant gayab ho jayega, aur us item ka order aayega hi nahi.
//
//  (Doosra aadha hissa alag hai: order aa hi gaya ho to item hata kar aage
//   badhna. Wo `home_screen.dart` ke naye order wale hisse mein hai.)
//
// ----------------------------------------------------------------------------
//  YE SUVIDHA PEHLE SE THI — PAR KISI KO MILTI NAHI THI
//
//  "Manage Products" wali list mein har item ka switch pehle se hai, aur
//  grahak ka app sirf `publish == true` wale item dikhata hai
//  (`customer/lib/utils/fire_store_utils.dart` ki query mein
//  `.where('publish', isEqualTo: true)` hai). Yaani rok-thaam ka rasta maujood
//  tha.
//
//  Do wajah se wo kaam nahi aata tha:
//    1. Bheed ke waqt Manage Products mein item dhoondhna jhanjhat hai —
//       photo, daam, category, sab ek saath dikhta hai.
//    2. **Wapas chalu karna bhool jaate the.** Item hafton menu se gayab
//       rehta aur kisi ko pata bhi nahi chalta.
//
//  Isliye ye alag screen: sirf naam aur ek switch, aur band kiya hua item
//  **agli subah 5 baje apne aap wapas chalu** (Cloud Function `stockReset`).
//
// ----------------------------------------------------------------------------
//  🔴 `publish` KAAFI NAHI THA — `aajKhatamSe` KYUN ZAROORI HAI
//
//  Item do bilkul alag wajah se band ho sakta hai:
//     1. Menu se hamesha ke liye hataya  (purani dish, ab banati hi nahi)
//     2. Sirf aaj khatam hai
//
//  `publish` dono mein false hota hai — usse farak pata hi nahi chalta.
//  Isliye is screen se band karne par `aajKhatamSe` mein waqt bhi likha jaata
//  hai. `stockReset` sirf usi nishaan wale item wapas laata hai. Warna wo
//  hamesha ke liye hataye hue item bhi menu par wapas le aata — aur dukaan ko
//  khabar tak nahi hoti.
// ============================================================================

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/models/product_model.dart';
import 'package:restaurant/utils/fire_store_utils.dart';

class AajKhatamController extends GetxController {
  RxBool isLoading = true.obs;
  RxList<ProductModel> saareItem = <ProductModel>[].obs;
  RxString khoj = ''.obs;

  /// Jin item par abhi kaam chal raha hai (dobara tap na ho jaye)
  RxList<String> chalRahaHai = <String>[].obs;

  @override
  void onInit() {
    laao();
    super.onInit();
  }

  Future<void> laao() async {
    isLoading.value = true;
    final list = await FireStoreUtils.getProduct();
    if (list != null) {
      // Khatam wale sabse upar — dukaan ko pehli nazar mein dikhe ki aaj kya
      // band hai, aur wapas chalu karna aasan ho.
      list.sort((a, b) {
        final aBand = (a.publish ?? true) == false;
        final bBand = (b.publish ?? true) == false;
        if (aBand != bBand) return aBand ? -1 : 1;
        return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
      });
      saareItem.value = list;
    }
    isLoading.value = false;
  }

  /// Khoj ke hisaab se list
  List<ProductModel> get dikhaneWaleItem {
    final k = khoj.value.trim().toLowerCase();
    if (k.isEmpty) return saareItem;
    return saareItem.where((p) => (p.name ?? '').toLowerCase().contains(k)).toList();
  }

  int get kitneKhatamHain =>
      saareItem.where((p) => (p.publish ?? true) == false).length;

  /// Item hai ya khatam — switch dabane par
  ///
  /// `abHai == true`  -> wapas menu par (nishaan mita do)
  /// `abHai == false` -> aaj ke liye khatam (nishaan laga do)
  Future<void> badlo(ProductModel item, bool abHai) async {
    if (item.id == null) return;
    if (chalRahaHai.contains(item.id)) return;
    chalRahaHai.add(item.id!);

    // Pehle screen par dikha do — dukaan ko turant jawab mile. Fail hua to
    // neeche wapas palat dete hain.
    final puranaPublish = item.publish;
    final puranaNishaan = item.aajKhatamSe;

    item.publish = abHai;
    item.aajKhatamSe = abHai ? null : Timestamp.now();
    saareItem.refresh();

    final theek = await FireStoreUtils.setProduct(item);

    if (theek != true) {
      item.publish = puranaPublish;
      item.aajKhatamSe = puranaNishaan;
      saareItem.refresh();
      ShowToastDialog.showToast("Could not save. Check your internet and try again.");
    } else {
      ShowToastDialog.showToast(
        abHai ? "${item.name} is back on the menu" : "${item.name} is off for today",
      );
    }

    chalRahaHai.remove(item.id);
  }

  /// Sab kuch ek saath wapas chalu (din khatam hone par kaam ka)
  Future<void> sabWapasChalu() async {
    final band = saareItem.where((p) => (p.publish ?? true) == false).toList();
    if (band.isEmpty) return;

    ShowToastDialog.showLoader("Turning back on...");
    try {
      for (final item in band) {
        item.publish = true;
        item.aajKhatamSe = null;
        await FireStoreUtils.setProduct(item);
      }
      saareItem.refresh();
    } finally {
      // Beech mein kuch galat ho jaye to bhi loader band ho — warna app kaale
      // parde ke peeche jam jaata hai (poore app wala jaal, CLAUDE.md dekho).
      ShowToastDialog.closeLoader();
    }
    ShowToastDialog.showToast("All items are back on the menu");
  }
}
