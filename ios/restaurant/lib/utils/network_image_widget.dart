import 'package:cached_network_image/cached_network_image.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/themes/responsive.dart';
import 'package:flutter/material.dart';

/// App ki HAR photo isi se aati hai. Yahan ka ek sudhar poore app par asar karta hai.
///
/// ===================== 21 Aug 2026 — SCROLL KI SUSTI =====================
///
/// Do wajah yahin thi:
///
/// 1. **Photo apne POORE naap mein RAM mein khulti thi.** Dukaan ki 2000x1500
///    wali photo 150x100 ke dabbe mein dikhani ho tab bhi poori khulti thi —
///    lagbhag 12 MB ek photo ka. Lambi list mein sainkdon MB. Phone ki memory
///    bharti, safai (GC) baar-baar chalti, aur scroll atakta.
///    -> Ab `memCacheWidth`/`memCacheHeight` se photo utni hi badi khulti hai
///       jitni screen par dikhni hai. Memory 50-100 guna tak kam.
///
/// 2. **Har photo ke peeche ek CHALTA HUA loader.** List mein 20 photo load ho
///    rahi ho to 20 animation ek saath chalti thi — har frame par dobara paint.
///    -> Ab ek saada grey dabba. Kuch chalta nahi, kuch decode nahi hota.
///
/// 3. Galti wali (error) photo `Image.network` se aati thi — bina cache ke, har
///    baar dobara download. Ab wo bhi cache hoti hai.
/// =========================================================================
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
    final double asliHeight = height ?? Responsive.height(8, context);
    final double asliWidth = width ?? Responsive.width(15, context);

    final double ratio = MediaQuery.of(context).devicePixelRatio;

    int? cacheNaap(double dp) {
      if (dp <= 0 || dp.isInfinite || dp.isNaN) return null;
      final int px = (dp * ratio).round();
      if (px < 16) return 16;
      if (px > 2000) return 2000;
      return px;
    }

    final Widget khaliDabba = Container(
      height: asliHeight,
      width: asliWidth,
      color: Colors.grey.withValues(alpha: 0.18),
    );

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit ?? BoxFit.cover,
      height: asliHeight,
      width: asliWidth,
      color: color,
      memCacheWidth: cacheNaap(asliWidth),
      memCacheHeight: cacheNaap(asliHeight),
      maxWidthDiskCache: 1200,
      placeholder: (context, url) => khaliDabba,
      fadeInDuration: const Duration(milliseconds: 120),
      fadeOutDuration: const Duration(milliseconds: 60),
      errorWidget: (context, url, error) =>
          errorWidget ??
          CachedNetworkImage(
            imageUrl: Constant.placeholderImage,
            fit: fit ?? BoxFit.cover,
            height: asliHeight,
            width: asliWidth,
            memCacheWidth: cacheNaap(asliWidth),
            memCacheHeight: cacheNaap(asliHeight),
            placeholder: (context, url) => khaliDabba,
            errorWidget: (context, url, error) => khaliDabba,
          ),
    );
  }
}
