import 'package:cached_network_image/cached_network_image.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/themes/responsive.dart';
import 'package:flutter/material.dart';

/// App ki HAR photo isi se aati hai (57 jagah). Isliye yahan ka ek sudhar
/// poore app par asar karta hai.
///
/// ============================ 21 Aug 2026 — SCROLL KI SUSTI ============================
///
/// Sachin ki shikayat: "scroll bahut bekaar chalta hai, har jagah."
///
/// Do asli wajah yahin thi:
///
/// 1. **Har photo ke peeche ek CHALTI HUI GIF.**
///    `progressIndicatorBuilder` mein `simmer_gif.gif` lagta tha — 176 KB, 150x150,
///    **60 frame**. List mein 20 photo ek saath load ho rahi ho, to phone 20 chalti
///    hui GIF ek saath bana raha hota tha. Har frame par dobara paint. Scroll ka
///    girna yahi tha.
///    → Ab uski jagah ek saada grey dabba hai. Kuch chalta nahi, kuch decode nahi hota.
///
/// 2. **Photo apne POORE naap mein RAM mein khulti thi.**
///    Dukaan ki 2000x1500 wali photo 150x100 ke dabbe mein dikhani ho tab bhi poori
///    khulti thi — lagbhag 12 MB ek photo ka. 46 dukaan = sainkdon MB. Phone ki
///    memory bharti, safai (GC) baar-baar chalti, aur scroll atakta.
///    → Ab `memCacheWidth`/`memCacheHeight` se photo utni hi badi khulti hai jitni
///      screen par dikhni hai. Memory 50-100 guna tak kam.
///
/// 3. Chhoti baat: galti wali (error) photo `Image.network` se aati thi — yaani
///    bina cache ke, har baar dobara download. Ab wo bhi cache hoti hai.
/// =====================================================================================
///
/// ======================= 🔴 7 Sep 2026 — PHOTO KI SHAKAL BIGADTI THI =======================
///
/// Sachin ki shikayat: *"promotional banner sare fat jate hai, ajib lagte hai.
/// mene abhi ek banner lagaya, pura banner fat gaya."*
///
/// Upar wale sudhaar (21 Aug) mein DO galtiyan reh gayi thi. Dono milkar photo ko
/// pehle THOOSTI thi, phir KHINCHTI thi.
///
/// **Galti 1 — `memCacheWidth` aur `memCacheHeight` DONO ek saath diye jaate the.**
///
/// Flutter ka `ResizeImage` (jo `cached_network_image` andar se lagata hai) apne
/// default `ResizeImagePolicy.exact` par chalta hai. Uska matlab hai:
///
/// > "resizes the image to the exact width and height ... **regardless of whether
/// >  it matches the source image's intrinsic aspect ratio. This case is similar
/// >  to `BoxFit.fill`.**"
///
/// Yaani dono naap dete hi photo **jabardasti** us naap mein thoos di jaati thi —
/// chaudi photo khadi ho jaati, gol cheez anda ban jaati. **Ye poore app par lag
/// raha tha**, sirf banner par nahi.
///
/// → Ab **sirf EK taraf ka naap** jaata hai. Ek naap dene par `ResizeImage` doosri
///   taraf ka hisaab khud lagata hai, aur shakal jaisi ki taisi rehti hai.
///
/// **Galti 2 — naap na mile to 15% x 8% ka andaza lag jaata tha.**
///
/// Jahan bulane wale ne `height`/`width` nahi diya, wahan ye widget "screen ka 15%
/// chaudai x 8% oonchai" maan leta tha — Redmi par ~162x192 pixel. Home ka banner
/// wahi tha: 1600x900 ka banner **162x192 mein thoosa** jaata, phir usko **832x412
/// tak khincha** jaata. Isliye dhundhla, faila hua, aur adha kata dikhta tha.
///
/// → Ab agar dabbe ka naap **pakka** (tight) hai to wahi liya jaata hai. Andaza
///   sirf tab lagta hai jab dabba sach mein khula (loose/unbounded) ho — waise
///   maamlon mein purana bartaav jaisa ka taisa hai, taaki kisi screen ka layout
///   na hile.
/// =====================================================================================
class NetworkImageWidget extends StatelessWidget {
  final String imageUrl;
  final double? height;
  final double? width;
  final Widget? errorWidget;
  final BoxFit? fit;
  final double? borderRadius;
  final Color? color;

  const NetworkImageWidget({
    super.key,
    this.height,
    this.width,
    this.fit,
    required this.imageUrl,
    this.borderRadius,
    this.errorWidget,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints c) {
        // Naap ka kram: bulane wale ne jo diya > dabbe ka pakka naap > andaza.
        //
        // ⚠️ "Pakka" (tight) hi lete hain, "zyada se zyada" (loose) nahi. Loose
        // dabbe mein photo ko poori chaudai de dena kai screen ka layout hila
        // deta (chat ka photo 50-200 ke beech ka hai, waghairah).
        final bool pakkiChaudai = c.hasTightWidth && c.maxWidth.isFinite;
        final bool pakkiOonchai = c.hasTightHeight && c.maxHeight.isFinite;

        final double asliWidth = width ?? (pakkiChaudai ? c.maxWidth : Responsive.width(15, context));
        final double asliHeight = height ?? (pakkiOonchai ? c.maxHeight : Responsive.height(8, context));

        // Phone ki screen ke hisaab se asli pixel. `devicePixelRatio` isliye ki
        // photo dhundhli na dikhe — bas fizool badi na khule.
        final double ratio = MediaQuery.of(context).devicePixelRatio;

        int? cacheNaap(double dp) {
          if (dp <= 0 || dp.isInfinite || dp.isNaN) return null;
          final int px = (dp * ratio).round();
          // Bahut chhota ya bahut bada naap se bachao.
          if (px < 16) return 16;
          if (px > 2000) return 2000;
          return px;
        }

        // 🔴 DONO naap kabhi ek saath mat dena — photo ki shakal bigad jaati hai
        // (upar "Galti 1" dekho). Lambi taraf ka naap dete hain, doosri taraf
        // `ResizeImage` khud shakal ke hisaab se nikaal leta hai.
        final bool chaudaDabba = asliWidth > asliHeight;
        final int? memW = chaudaDabba ? cacheNaap(asliWidth) : null;
        final int? memH = chaudaDabba ? null : cacheNaap(asliHeight);

        // Loading ke waqt ka saada dabba. Koi animation nahi, koi decode nahi.
        final Widget khaliDabba = Container(
          height: asliHeight,
          width: asliWidth,
          color: Colors.grey.withValues(alpha: 0.18),
        );

        return CachedNetworkImage(
          imageUrl: imageUrl,
          fit: fit ?? BoxFit.fitWidth,
          height: asliHeight,
          width: asliWidth,
          color: color,

          // Photo utni hi badi khulti hai jitni dikhni hai.
          memCacheWidth: memW,
          memCacheHeight: memH,
          maxWidthDiskCache: 1200,

          // `placeholder` `progressIndicatorBuilder` se sasta hai — wo download ke
          // har update par dobara banta tha.
          placeholder: (context, url) => khaliDabba,

          // Halka sa fade. Lambi animation scroll par bojh banti hai.
          fadeInDuration: const Duration(milliseconds: 120),
          fadeOutDuration: const Duration(milliseconds: 60),

          errorWidget: (context, url, error) =>
              errorWidget ??
              CachedNetworkImage(
                imageUrl: Constant.placeholderImage,
                fit: fit ?? BoxFit.fitWidth,
                height: asliHeight,
                width: asliWidth,
                memCacheWidth: memW,
                memCacheHeight: memH,
                placeholder: (context, url) => khaliDabba,
                errorWidget: (context, url, error) => khaliDabba,
              ),
        );
      },
    );
  }
}
