// ============================================================================
//  "AAJ KHATAM" SCREEN — 2 Sep 2026
// ----------------------------------------------------------------------------
//  Poori wajah `controller/aaj_khatam_controller.dart` ke upar likhi hai.
//
//  Yahan jaan-boojh kar bahut kam cheezein dikhti hain: sirf item ka naam,
//  daam, aur ek switch. Photo, category, description — kuch nahi. Wajah: ye
//  screen BHEED KE WAKT khulti hai. Us waqt dukaan wale ko dhoondhna aur
//  tap karna aasan hona chahiye, dekhna nahi.
//
//  Poora item badalna ho to "Manage Products" pehle se hai.
// ============================================================================

import 'package:restaurant/guide/guides.dart';
import 'package:restaurant/guide/guide_core.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/controller/aaj_khatam_controller.dart';
import 'package:restaurant/models/product_model.dart';
import 'package:restaurant/themes/app_them_data.dart';
import 'package:restaurant/utils/dark_theme_provider.dart';
import 'package:restaurant/widget/translated_text.dart';

class AajKhatamScreen extends StatelessWidget {
  const AajKhatamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeChange = Provider.of<DarkThemeProvider>(context);
    final andhera = themeChange.getThem();

    return GetX(
      init: AajKhatamController(),
      builder: (controller) {
        return Scaffold(
          backgroundColor: andhera ? AppThemeData.surfaceDark : AppThemeData.surface,
          appBar: AppBar(
            backgroundColor: AppThemeData.secondary300,
            centerTitle: false,
            iconTheme: const IconThemeData(color: AppThemeData.grey50),
            title: TranslatedText(
              "Out of Stock Today",
              style: const TextStyle(
                color: AppThemeData.grey50,
                fontSize: 18,
                fontFamily: AppThemeData.medium,
              ),
            ),
            actions: [
              GuideHelpButton(guide: Guides.aajKhatam),
              if (controller.kitneKhatamHain > 0)
                GuideTarget(id: 'khatam.sabChalu', child: TextButton(
                  onPressed: () => _sabWapasPoocho(context, controller),
                  child: TranslatedText(
                    "Turn all back on",
                    style: const TextStyle(
                      color: AppThemeData.grey50,
                      fontSize: 14,
                      fontFamily: AppThemeData.medium,
                    ),
                  ),
                )),
            ],
          ),
          body: controller.isLoading.value
              ? Constant.loader()
              : Column(
                  children: [
                    _samjhaneWaliPatti(controller, andhera),
                    _khojKaKhana(controller, andhera),
                    Expanded(
                      child: controller.saareItem.isEmpty
                          ? Constant.showEmptyView(message: "No items yet")
                          : _list(controller, andhera),
                    ),
                  ],
                ),
        );
      },
    );
  }

  // --------------------------------------------------------------------------
  //  Upar ki patti — yahi wo baat hai jo dukaan ko sabse zyada chahiye
  // --------------------------------------------------------------------------
  //  "Kal subah apne aap wapas chalu ho jayega" — ye likha na ho to dukaan
  //  wala item band karne se darta hai (kahin hamesha ke liye na hat jaye),
  //  aur wapas chalu karna bhool bhi jaata hai.
  Widget _samjhaneWaliPatti(AajKhatamController controller, bool andhera) {
    final kitne = controller.kitneKhatamHain;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: kitne > 0
            ? (andhera ? AppThemeData.warning500 : AppThemeData.warning50)
            : (andhera ? AppThemeData.grey800 : AppThemeData.grey100),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            kitne > 0 ? Icons.info_outline : Icons.check_circle_outline,
            size: 20,
            color: andhera ? AppThemeData.grey100 : AppThemeData.grey700,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TranslatedText(
              kitne > 0
                  ? "$kitne item(s) are off today. They will come back on the menu automatically at 5 AM tomorrow."
                  : "All items are on. Turn off whatever runs out today — customers will not see it.",
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                fontFamily: AppThemeData.regular,
                color: andhera ? AppThemeData.grey100 : AppThemeData.grey700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _khojKaKhana(AajKhatamController controller, bool andhera) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: GuideTarget(id: 'khatam.search', child: TextField(
        onChanged: (v) => controller.khoj.value = v,
        style: TextStyle(
          fontFamily: AppThemeData.regular,
          color: andhera ? AppThemeData.grey100 : AppThemeData.grey900,
        ),
        decoration: InputDecoration(
          hintText: "Search item",
          hintStyle: const TextStyle(
            fontFamily: AppThemeData.regular,
            color: AppThemeData.grey500,
          ),
          prefixIcon: const Icon(Icons.search, color: AppThemeData.grey500),
          filled: true,
          fillColor: andhera ? AppThemeData.grey800 : AppThemeData.grey50,
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 12),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppThemeData.grey300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppThemeData.grey300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: AppThemeData.secondary300),
          ),
        ),
      )),
    );
  }

  Widget _list(AajKhatamController controller, bool andhera) {
    final list = controller.dikhaneWaleItem;
    if (list.isEmpty) {
      return Constant.showEmptyView(message: "No item found with that name");
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: list.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, i) => _ekItem(controller, list[i], andhera),
    );
  }

  Widget _ekItem(AajKhatamController controller, ProductModel item, bool andhera) {
    final hai = (item.publish ?? true) == true;
    final ruka = controller.chalRahaHai.contains(item.id);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: andhera ? AppThemeData.grey800 : AppThemeData.grey50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hai ? AppThemeData.grey200 : AppThemeData.danger200,
          width: hai ? 1 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.name ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontFamily: AppThemeData.medium,
                    color: hai
                        ? (andhera ? AppThemeData.grey50 : AppThemeData.grey900)
                        : AppThemeData.grey500,
                    decoration: hai ? TextDecoration.none : TextDecoration.lineThrough,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  hai
                      ? "${Constant.currencyModel?.symbol ?? ''}${item.price ?? ''}"
                      : "Off today",
                  style: TextStyle(
                    fontSize: 12,
                    fontFamily: AppThemeData.regular,
                    color: hai ? AppThemeData.grey500 : AppThemeData.danger300,
                  ),
                ),
              ],
            ),
          ),
          if (ruka)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            GuideTarget(id: 'khatam.switch0', child: Switch(
              value: hai,
              activeThumbColor: AppThemeData.success400,
              inactiveThumbColor: AppThemeData.danger300,
              onChanged: (v) => controller.badlo(item, v),
            )),
        ],
      ),
    );
  }

  // --------------------------------------------------------------------------
  //  "Sab wapas chalu" par ek baar poochte hain
  // --------------------------------------------------------------------------
  //  Bina poochhe chala dete to galti se dabne par wo item bhi menu par aa
  //  jaate jo sach mein khatam hain — aur phir wahi order aa jaata jo lene se
  //  hum bachna chah rahe hain.
  void _sabWapasPoocho(BuildContext context, AajKhatamController controller) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: TranslatedText(
          "Turn all items back on?",
          style: const TextStyle(fontFamily: AppThemeData.semiBold, fontSize: 17),
        ),
        content: TranslatedText(
          "${controller.kitneKhatamHain} item(s) are off right now. All of them will return to the menu.",
          style: const TextStyle(fontFamily: AppThemeData.regular, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: TranslatedText("Cancel", style: const TextStyle(fontFamily: AppThemeData.medium)),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              controller.sabWapasChalu();
            },
            child: TranslatedText(
              "Yes, turn on",
              style: TextStyle(fontFamily: AppThemeData.semiBold, color: AppThemeData.secondary300),
            ),
          ),
        ],
      ),
    );
  }
}
