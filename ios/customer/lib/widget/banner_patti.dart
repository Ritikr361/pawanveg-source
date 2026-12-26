// ============================================================================
//  HOME KI BANNER PATTI — ek hi jagah, chaaron screen ke liye
// ----------------------------------------------------------------------------
//  Sachin ki shikayat (7 Sep 2026): *"promotional banner sare fat jate hai,
//  ajib lagte hai. mene abhi ek banner lagaya, pura banner fat gaya."*
//
//  Do alag-alag gadbadein ek saath ho rahi thi:
//
//  1. 🔴 PHOTO CHHOTI KARKE PHIR KHINCHI JAATI THI.
//     `NetworkImageWidget` ko banner ka naap diya hi nahi jaata tha. Naap na
//     mile to wo apne aap "screen ka 15% chaudai x 8% oonchai" maan leta tha —
//     yaani ~162x192 pixel. 1600x900 ka banner pehle 162x192 mein THOOSA jaata
//     (yahin shakal bigadti thi — chaudi photo khadi ho jaati), phir usi ko
//     832x412 tak KHINCHA jaata. Nateeja: dhundhla, faila hua, aur beech ka
//     hissa hi dikhta tha.
//     → Wo `network_image_widget.dart` mein theek kiya gaya (LayoutBuilder se
//       asli naap, aur ek hi taraf ka memCache taaki shakal na bigde).
//
//  2. DABBE KI SHAKAL BANNER SE MELTI NAHI THI.
//     Dabba pakka `height: 150` tha (~2:1), aur `BoxFit.cover` laga tha. 16:9
//     wale banner ka upar-neeche ka ~11-27% seedha KAT jaata tha.
//     → Ab dabba KHUD banner ki shakal le leta hai. Sachin ka faisla
//       (7 Sep 2026): *"jo bhi upload karo, poora dikhna chahiye."*
//
//  Isliye ab:
//    - har banner ka asli naap ek baar poochha jaata hai (`BannerNaap`)
//    - dabbe ki oonchai usi hisaab se banti hai, aur badalne par halke se
//      sarakti hai (jhatka nahi lagta)
//    - `BoxFit.contain` — kabhi kuch katta nahi
//
//  ⚠️ Pehle ye poora code CHAAR jagah copy tha (home_screen ka top aur bottom,
//     home_screen_two, dine_in_screen) — chaaron hoo-ba-hoo ek jaisa. Isliye
//     banner ka koi bhi sudhaar chaar jagah karna padta tha aur ek jagah chhoot
//     jaati thi. Ab wo chaaron yahi widget bulate hain.
// ============================================================================

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:customer/app/restaurant_details_screen/restaurant_details_screen.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/models/BannerModel.dart';
import 'package:customer/models/product_model.dart';
import 'package:customer/models/vendor_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/network_image_widget.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:customer/widget/dusre_app_ke_button.dart';

/// Do banner ke beech ki jagah.
const double _kBannerGap = 14;

/// Naap pata na chale tab tak ka andaza — wahi shakal jo pehle dikhti thi.
const double _kDefaultRatio = 2.0;

/// Sabse patla aur sabse mota dabba jo hum banne denge.
///
/// Bina hadd ke koi khadi (portrait) photo laga deta aur wo poori screen gher
/// leti. Hadd par pahunche banner par halki si khaali patti aayegi — par kuch
/// katega phir bhi nahi (`BoxFit.contain`).
const double _kSabseKamRatio = 1.0; // chaukor
const double _kSabseZyadaRatio = 3.2; // bahut chaudi patti

/// ---------------------------------------------------------------------------
///  Photo ki asli shakal (chaudai ÷ oonchai) — ek baar poochho, hamesha yaad.
/// ---------------------------------------------------------------------------
///
/// Naap Firestore mein likha hi nahi hota (`BannerModel` mein sirf `photo` hai),
/// isliye photo se hi poochna padta hai.
///
/// ⚠️ Poori photo RAM mein nahi kholi jaati — `ResizeImage(width: 160)` se ek
/// chhoti copy khulti hai. Shakal usse bhi utni hi sahi milti hai, aur memory
/// ~100 KB se zyada nahi lagti.
class BannerNaap {
  BannerNaap._();

  static final Map<String, double> _yaad = <String, double>{};
  static final Map<String, Future<double?>> _chalRahe = <String, Future<double?>>{};

  /// Pata ho to shakal, warna `null`.
  static double? yaadSe(String url) => _yaad[url];

  static Future<double?> poochho(String url) {
    if (url.isEmpty) return Future<double?>.value(null);
    final double? yaad = _yaad[url];
    if (yaad != null) return Future<double?>.value(yaad);

    // Ek hi photo ke liye do baar kaam na ho.
    return _chalRahe.putIfAbsent(url, () => _nikalo(url));
  }

  static Future<double?> _nikalo(String url) async {
    final Completer<double?> jawab = Completer<double?>();

    // Sirf shakal chahiye, isliye 160 pixel chaudi copy kaafi hai.
    final ImageStream dhara = ResizeImage(
      CachedNetworkImageProvider(url),
      width: 160,
    ).resolve(ImageConfiguration.empty);

    late final ImageStreamListener sunneWala;
    void khatam(double? r) {
      if (!jawab.isCompleted) jawab.complete(r);
      dhara.removeListener(sunneWala);
    }

    sunneWala = ImageStreamListener(
      (ImageInfo info, bool _) {
        final int w = info.image.width;
        final int h = info.image.height;
        khatam(h > 0 ? w / h : null);
      },
      onError: (Object e, StackTrace? s) {
        debugPrint('[banner] naap nahi mila ($url): $e');
        khatam(null);
      },
    );
    dhara.addListener(sunneWala);

    final double? r = await jawab.future;
    if (r != null && r > 0) _yaad[url] = r;
    _chalRahe.remove(url);
    return r;
  }
}

/// ---------------------------------------------------------------------------
///  Banner par click — store, product, ya baahar ka link
/// ---------------------------------------------------------------------------
///
/// Ye chaaron copy mein hoo-ba-hoo ek jaisa tha.
Future<void> bannerParClick(BannerModel bannerModel) async {
  try {
    if (bannerModel.redirect_type == "store") {
      ShowToastDialog.showLoader("Please wait");
      final VendorModel? vendorModel =
          await FireStoreUtils.getVendorById(bannerModel.redirect_id.toString());
      ShowToastDialog.closeLoader();
      if (vendorModel == null) {
        ShowToastDialog.showToast("This store is not available anymore.");
        return;
      }
      if (vendorModel.zoneId == Constant.selectedZone?.id) {
        Get.to(const RestaurantDetailsScreen(), arguments: {"vendorModel": vendorModel});
      } else {
        ShowToastDialog.showToast(
            "Sorry, The Zone is not available in your area. change the other location first.");
      }
    } else if (bannerModel.redirect_type == "product") {
      ShowToastDialog.showLoader("Please wait");
      final ProductModel? productModel =
          await FireStoreUtils.getProductById(bannerModel.redirect_id.toString());
      final VendorModel? vendorModel = productModel == null
          ? null
          : await FireStoreUtils.getVendorById(productModel.vendorID.toString());
      ShowToastDialog.closeLoader();
      if (vendorModel == null) {
        ShowToastDialog.showToast("This item is not available anymore.");
        return;
      }
      if (vendorModel.zoneId == Constant.selectedZone?.id) {
        Get.to(const RestaurantDetailsScreen(), arguments: {"vendorModel": vendorModel});
      } else {
        ShowToastDialog.showToast(
            "Sorry, The Zone is not available in your area. change the other location first.");
      }
    } else if (bannerModel.redirect_type == "external_link") {
      // 16 Oct 2026 (Sachin): PAPTO jaise banner par click → seedha Play Store
      // ka page (download ke liye). Panel mein link Play Store ka ho
      // (…/details?id=com.pawanvegride.rider) to Play Store APP khulta hai —
      // browser nahi, aur "Open with" ka chooser bhi nahi (dusre_app_ke_button.dart).
      final String link = bannerModel.redirect_id.toString();
      final String? package = Uri.tryParse(link)?.queryParameters['id'];
      if (link.contains('play.google.com/store/apps') && package != null && package.isNotEmpty) {
        await playStoreKholo(package);
        return;
      }
      final Uri uri = Uri.parse(link);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        ShowToastDialog.showToast("Could not launch");
      }
    }
  } catch (e) {
    // Loader kabhi khula na reh jaye — poore app ka wahi purana jaal.
    ShowToastDialog.closeLoader();
    debugPrint('[banner] click par gadbad: $e');
  }
}

/// ---------------------------------------------------------------------------
///  Banner ki patti
/// ---------------------------------------------------------------------------
class BannerPatti extends StatefulWidget {
  /// Dikhane wale banner (`controller.bannerModel` / `bannerBottomModel`).
  final List<BannerModel> banners;

  /// Wahi purana controller jo `HomeController` mein pehle se bana hua hai.
  final PageController pageController;

  /// Abhi kaun sa banner saamne hai.
  final RxInt currentPage;

  const BannerPatti({
    super.key,
    required this.banners,
    required this.pageController,
    required this.currentPage,
  });

  @override
  State<BannerPatti> createState() => _BannerPattiState();
}

class _BannerPattiState extends State<BannerPatti> {
  @override
  void initState() {
    super.initState();
    _naapPoochho();
  }

  @override
  void didUpdateWidget(covariant BannerPatti purana) {
    super.didUpdateWidget(purana);
    _naapPoochho();
  }

  /// Har banner ka naap ek baar poochh lo. Jo mile, screen turant taaza ho jaye.
  void _naapPoochho() {
    for (final BannerModel b in widget.banners) {
      final String url = b.photo?.toString() ?? '';
      if (url.isEmpty || BannerNaap.yaadSe(url) != null) continue;
      BannerNaap.poochho(url).then((double? r) {
        if (r != null && mounted) setState(() {});
      });
    }
  }

  /// Jis banner par abhi nazar hai uski shakal (hadd ke andar).
  double _abKiShakal() {
    if (widget.banners.isEmpty) return _kDefaultRatio;
    final int i = widget.currentPage.value.clamp(0, widget.banners.length - 1);
    final String url = widget.banners[i].photo?.toString() ?? '';
    final double r = BannerNaap.yaadSe(url) ?? _kDefaultRatio;
    return r.clamp(_kSabseKamRatio, _kSabseZyadaRatio);
  }

  @override
  Widget build(BuildContext context) {
    if (widget.banners.isEmpty) return const SizedBox();

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // PageView ka har panna `viewportFraction` jitna chauda hota hai, aur
        // uske andar se `_kBannerGap` ki jagah nikal jaati hai.
        final double pattiChaudai =
            c.hasBoundedWidth ? c.maxWidth : MediaQuery.of(context).size.width;
        final double photoChaudai =
            (pattiChaudai * widget.pageController.viewportFraction) - _kBannerGap;

        return Obx(() {
          final double oonchai = photoChaudai / _abKiShakal();

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Oonchai badalti hai to halke se sarakti hai — jhatka nahi lagta.
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                height: oonchai,
                child: PageView.builder(
                  physics: const BouncingScrollPhysics(),
                  controller: widget.pageController,
                  scrollDirection: Axis.horizontal,
                  itemCount: widget.banners.length,
                  padEnds: false,
                  pageSnapping: true,
                  allowImplicitScrolling: true,
                  onPageChanged: (int value) => widget.currentPage.value = value,
                  itemBuilder: (BuildContext context, int index) {
                    final BannerModel bannerModel = widget.banners[index];
                    return InkWell(
                      onTap: () => bannerParClick(bannerModel),
                      child: Padding(
                        padding: const EdgeInsets.only(right: _kBannerGap),
                        child: ClipRRect(
                          borderRadius: const BorderRadius.all(Radius.circular(12)),
                          child: NetworkImageWidget(
                            imageUrl: bannerModel.photo.toString(),
                            // 🔴 `cover` NAHI — wahi banner ko kaat raha tha.
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (widget.banners.length > 1)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List<Widget>.generate(
                      widget.banners.length,
                      (int index) => Container(
                        margin: const EdgeInsets.only(right: 5),
                        height: 9,
                        width: 9,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.currentPage.value == index
                              ? AppThemeData.primary300
                              : Colors.black12,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        });
      },
    );
  }
}
