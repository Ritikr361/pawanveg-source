// ============================================================================
//  27 Nov 2026 — BAHAR KE BUSINESS KA AD
//
//  Sachin: "alag alag vendor humko kahenge ki aapke app par marketing karni
//  hai, to hum unka ad run kar paayein, admin panel se manage karein."
//
//  Ye business PawanVeg par list nahi hote (mobile shop, coaching, kapde...).
//  Panel -> "External Ads" se banta hai, aur data wahi `advertisements`
//  collection mein `advertiserType: 'bahar'` ke saath jaata hai.
//
//  ⚠️ "Ad" / "Sponsored" ka nishaan HATANA MAT. Kukdukoo ki 7.2.5 Play par
//  "Deceptive Ads" mein reject hui thi kyunki ad aur asli saamaan mein farak
//  nahi dikhta tha. Yahan bhi wahi niyam lagta hai.
//
//  Ginti (`ad_stats/<adId>`): views aur clicks, sirf +1 (Firestore ke niyam
//  bhi yahi maante hain). Ek app-session mein ek ad ek hi baar "dekha" ginta
//  hai — warna scroll karte-karte ek grahak 20 view bana deta aur business ko
//  jhoothi ginti jaati.
//
//  28 Nov 2026 — Sachin: "ad actual mein ek ad ki tarah dikhna chahiye", aur
//  zyada jagah. Bazaar mein jo sabse achha chalta hai (Instagram/Facebook ka
//  native ad, AdMob ka app-open ad) usi dhaanche par:
//    • Card: upar logo + naam + "Sponsored", beech mein photo/video, neeche
//      heading aur poori chaudai ka button. Poora card dabta hai.
//    • App khulte hi poori screen (jagah 'open'): Skip 5 second baad, ek grahak
//      ko `capHours` (24) mein ek hi baar, aur sirf home khulne ke 30 sec ke
//      andar — baad mein beech kaam mein popup aana grahak ko chidhata hai.
//      Photo/video pehle poora load hota hai, tabhi screen khulti hai (kaali
//      khaali screen kabhi nahi). Load na ho to chupchaap chhod do.
//    • Order hone ke baad (jagah 'order'): "Order Placed" ke neeche ek card.
//    • `kism: 'notice'` = PawanVeg ki apni suchna — "Ad" ki jagah "PawanVeg".
// ============================================================================

import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:customer/constant/constant.dart';
import 'package:customer/models/advertisement_model.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/utils/dark_theme_provider.dart';
import 'package:customer/utils/fire_store_utils.dart';
import 'package:customer/utils/network_image_widget.dart';
import 'package:customer/widget/video_widget.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

class BaharAd {
  BaharAd._();

  static final Set<String> _dekheGaye = <String>{};

  /// Saare chalu bahar wale ad — home ka controller bharta hai, order screen padhti hai.
  static List<AdvertisementModel> sab = <AdvertisementModel>[];

  /// Ad screen par aaya. Ek session mein ek ad ek hi baar ginta hai.
  static void dekha(AdvertisementModel ad) {
    final id = ad.id;
    if (id == null || id.isEmpty || !_dekheGaye.add(id)) return;
    _badhao(id, 'views');
  }

  /// Grahak ne ad dabaya — ginti + jo button panel mein chuna tha wo kholo.
  static Future<void> kholo(AdvertisementModel ad) async {
    final id = ad.id;
    if (id != null && id.isNotEmpty) _badhao(id, 'clicks');

    final Uri? uri = _uri(ad);
    if (uri == null) return;
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[bahar-ad] khul nahi paya ($uri): $e');
    }
  }

  static Uri? _uri(AdvertisementModel ad) {
    final value = (ad.buttonValue ?? '').trim();
    if (value.isEmpty) return null;
    switch (ad.buttonType) {
      case 'call':
        return Uri(scheme: 'tel', path: _number(value));
      case 'whatsapp':
        final n = _number(value);
        return Uri.parse('https://wa.me/${n.length == 10 ? '91$n' : n}');
      case 'link':
        // Panel https:// maangta hai; phir bhi bina scheme ka aaye to jod do
        return Uri.tryParse(value.startsWith('http') ? value : 'https://$value');
    }
    return null;
  }

  static String _number(String v) => v.replaceAll(RegExp(r'[^0-9]'), '');

  /// Bina login ke grahak ki ginti nahi jaati (niyam login maangte hain).
  /// Ginti kabhi app ke raste mein nahi aani chahiye — isliye na await, na error.
  static void _badhao(String adId, String field) {
    if (FirebaseAuth.instance.currentUser == null) return;
    FirebaseFirestore.instance
        .collection('ad_stats')
        .doc(adId)
        .set({field: FieldValue.increment(1)}, SetOptions(merge: true))
        .catchError((e) => debugPrint('[bahar-ad] ginti nahi gayi: $e'));
  }

  static String buttonText(AdvertisementModel ad) {
    final custom = (ad.ctaText ?? '').trim();
    if (custom.isNotEmpty) return custom;
    switch (ad.buttonType) {
      case 'call':
        return 'Call now';
      case 'whatsapp':
        return 'Chat on WhatsApp';
      default:
        return 'Learn more';
    }
  }

  static IconData buttonIcon(AdvertisementModel ad) {
    switch (ad.buttonType) {
      case 'call':
        return Icons.call;
      case 'whatsapp':
        return Icons.chat;
      default:
        return Icons.open_in_new;
    }
  }

  static Color buttonColor(AdvertisementModel ad) =>
      ad.buttonType == 'whatsapp' ? const Color(0xFF1FA855) : AppThemeData.primary300;

  // ---------------------------------------------------------------------------
  //  App khulte hi poori screen wala ad
  // ---------------------------------------------------------------------------
  static DateTime? _homeKhula;
  static bool _openHoChuka = false;

  /// Home pehli baar khula — yahin se 30 second ginte hain.
  static void homeKhula() => _homeKhula ??= DateTime.now();

  static Future<void> appOpenDikhao(List<AdvertisementModel> ads) async {
    if (_openHoChuka || ads.isEmpty) return;
    final shuru = _homeKhula ?? DateTime.now();
    if (DateTime.now().difference(shuru) > const Duration(seconds: 30)) return;

    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    AdvertisementModel? chuna;
    for (final ad in ads) {
      final last = prefs.getInt('adOpen_${ad.id}') ?? 0;
      final cap = (ad.capHours ?? 24).clamp(1, 24 * 30);
      if (now - last >= cap * 3600 * 1000) {
        chuna = ad;
        break;
      }
    }
    if (chuna == null || _openHoChuka) return;
    _openHoChuka = true; // ek session mein ek hi — chahe load fail ho

    // Pehle media poora taiyaar — tabhi screen kholo.
    // Khadi photo (openImage) di ho to wahi jeetti hai — poori screen ke liye wahi bani hai.
    final khadi = (chuna.openImage ?? '').trim();
    final isVideo = khadi.isEmpty && chuna.type == 'video_promotion' && (chuna.video ?? '').isNotEmpty;
    VideoPlayerController? video;
    try {
      final ctx = Get.context;
      if (ctx == null) return;
      if (isVideo) {
        video = VideoPlayerController.networkUrl(Uri.parse(chuna.video!));
        await video.initialize().timeout(const Duration(seconds: 8));
      } else {
        final url = khadi.isNotEmpty ? khadi : (chuna.coverImage ?? '');
        if (url.isEmpty) return;
        await precacheImage(CachedNetworkImageProvider(url), ctx).timeout(const Duration(seconds: 6));
      }
    } catch (e) {
      debugPrint('[bahar-ad] app-open ka media load nahi hua: $e');
      await video?.dispose();
      return;
    }

    final ctx = Get.overlayContext ?? Get.context;
    if (ctx == null || !ctx.mounted) {
      await video?.dispose();
      return;
    }
    await prefs.setInt('adOpen_${chuna.id}', now);
    dekha(chuna);
    final ad = chuna;
    final v = video;
    await showGeneralDialog(
      context: ctx,
      barrierDismissible: false,
      barrierColor: Colors.black,
      transitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => AppOpenAdScreen(ad: ad, video: v),
      transitionBuilder: (_, anim, __, child) => FadeTransition(
        opacity: anim,
        child: ScaleTransition(scale: Tween(begin: 0.96, end: 1.0).animate(anim), child: child),
      ),
    );
    await v?.dispose();
  }
}

/// "Ad" ka nishaan (pila, Google jaisa) — suchna ho to "PawanVeg".
/// ⚠️ Hatana mat — Play ki Deceptive Ads policy (upar dekho).
class SponsoredChip extends StatelessWidget {
  final AdvertisementModel? ad;

  const SponsoredChip({super.key, this.ad});

  @override
  Widget build(BuildContext context) {
    final notice = ad?.isNotice ?? false;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: notice ? AppThemeData.primary300 : const Color(0xFFFFC83D),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        notice ? 'PawanVeg' : 'Ad',
        style: TextStyle(
          color: notice ? Colors.white : Colors.black,
          fontSize: 10.5,
          fontFamily: AppThemeData.bold,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

/// Logo — na ho to naam ka pehla akshar rangeen gol mein.
class _AdLogo extends StatelessWidget {
  final AdvertisementModel ad;
  final double size;

  const _AdLogo({required this.ad, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final logo = (ad.profileImage ?? '').trim();
    if (logo.isNotEmpty) {
      return ClipOval(child: NetworkImageWidget(imageUrl: logo, height: size, width: size, fit: BoxFit.cover));
    }
    final naam = (ad.businessName ?? ad.title ?? '').trim();
    return Container(
      height: size,
      width: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppThemeData.primary300.withValues(alpha: 0.12)),
      child: Text(
        naam.isEmpty ? '?' : naam.characters.first.toUpperCase(),
        style: TextStyle(color: AppThemeData.primary300, fontFamily: AppThemeData.bold, fontSize: size * 0.42),
      ),
    );
  }
}

/// Upar wali line: logo · naam · "Sponsored" + Ad ka nishaan
class _AdHeader extends StatelessWidget {
  final AdvertisementModel ad;
  final bool dark;
  final bool light; // kaale background par (app-open)

  const _AdHeader({required this.ad, required this.dark, this.light = false});

  @override
  Widget build(BuildContext context) {
    final naamRang = light ? Colors.white : (dark ? AppThemeData.grey50 : AppThemeData.grey900);
    final chhotaRang = light ? Colors.white70 : (dark ? AppThemeData.grey400 : AppThemeData.grey500);
    final naam = (ad.businessName ?? '').trim();
    return Row(
      children: [
        _AdLogo(ad: ad),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                naam.isEmpty ? (ad.isNotice ? 'PawanVeg' : '') : naam,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: naamRang, fontFamily: AppThemeData.semiBold, fontSize: 14),
              ),
              Text(
                ad.isNotice ? 'Announcement' : 'Sponsored',
                style: TextStyle(color: chhotaRang, fontFamily: AppThemeData.regular, fontSize: 11.5),
              ),
            ],
          ),
        ),
        if (!light) SponsoredChip(ad: ad),
      ],
    );
  }
}

class _OfferRibbon extends StatelessWidget {
  final String text;

  const _OfferRibbon(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFFF3B30), Color(0xFFFF7A00)]),
        borderRadius: BorderRadius.circular(8),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6, offset: const Offset(0, 2))],
      ),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(color: Colors.white, fontFamily: AppThemeData.bold, fontSize: 12, letterSpacing: 0.4),
      ),
    );
  }
}

/// Poori chaudai ka button — ad ki jaan yahi hai
class _AdButton extends StatelessWidget {
  final AdvertisementModel ad;
  final VoidCallback onTap;
  final double height;

  const _AdButton({required this.ad, required this.onTap, this.height = 44});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          elevation: 0,
          backgroundColor: BaharAd.buttonColor(ad),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(horizontal: 14),
        ),
        child: Row(
          children: [
            Icon(BaharAd.buttonIcon(ad), size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                BaharAd.buttonText(ad),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: AppThemeData.semiBold, fontSize: 14.5),
              ),
            ),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Ad ka bada card — Instagram/Facebook ke native ad jaisa.
/// Dukaanon ki list ke beech, order ke baad, aur "View all" screen par.
class BaharAdBadaCard extends StatelessWidget {
  final AdvertisementModel ad;
  final EdgeInsets margin;

  const BaharAdBadaCard({super.key, required this.ad, this.margin = const EdgeInsets.only(bottom: 20)});

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    BaharAd.dekha(ad);
    final isVideo = ad.type == 'video_promotion';
    final offer = (ad.offerTag ?? '').trim();

    return Padding(
      padding: margin,
      child: Material(
        color: dark ? AppThemeData.grey900 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: ad.hasButton ? () => BaharAd.kholo(ad) : null,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: dark ? AppThemeData.grey800 : AppThemeData.grey200),
            ),
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _AdHeader(ad: ad, dark: dark),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    children: [
                      AspectRatio(
                        aspectRatio: 2,
                        child: isVideo
                            ? VideoAdvWidget(url: ad.video ?? '', width: double.infinity)
                            : NetworkImageWidget(imageUrl: ad.coverImage ?? '', width: double.infinity, fit: BoxFit.cover),
                      ),
                      if (offer.isNotEmpty) Positioned(top: 10, left: 10, child: _OfferRibbon(offer)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  ad.title ?? '',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: AppThemeData.bold,
                    fontSize: 16,
                    height: 1.25,
                    color: dark ? AppThemeData.grey50 : AppThemeData.grey900,
                  ),
                ),
                if ((ad.description ?? '').trim().isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    ad.description!.trim(),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: AppThemeData.regular,
                      fontSize: 13,
                      height: 1.3,
                      color: dark ? AppThemeData.grey400 : AppThemeData.grey600,
                    ),
                  ),
                ],
                if (ad.hasButton) ...[
                  const SizedBox(height: 12),
                  _AdButton(ad: ad, onTap: () => BaharAd.kholo(ad)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Home ki "Highlights for you" line ka chhota ad (dukaan wale card ki chaudai par)
class BaharAdChhotaCard extends StatelessWidget {
  final AdvertisementModel ad;
  final double width;

  const BaharAdChhotaCard({super.key, required this.ad, required this.width});

  @override
  Widget build(BuildContext context) {
    final dark = Provider.of<DarkThemeProvider>(context).getThem();
    BaharAd.dekha(ad);
    final isVideo = ad.type == 'video_promotion';
    final offer = (ad.offerTag ?? '').trim();
    final naam = (ad.businessName ?? '').trim();

    return Container(
      width: width,
      margin: const EdgeInsets.only(right: 16),
      child: Material(
        color: dark ? AppThemeData.grey900 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: ad.hasButton ? () => BaharAd.kholo(ad) : null,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: dark ? AppThemeData.grey800 : AppThemeData.grey200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Photo hamesha 2:1 (panel yahi naap maangta hai) — kinare ka likha na kate.
                // Bachi oonchai neeche wali line le leti hai.
                AspectRatio(
                  aspectRatio: 2,
                  child: LayoutBuilder(
                    builder: (context, c) => Stack(
                      children: [
                        SizedBox(
                          height: c.maxHeight,
                          width: double.infinity,
                          child: isVideo
                              ? VideoAdvWidget(url: ad.video ?? '', height: c.maxHeight, width: double.infinity)
                              : NetworkImageWidget(imageUrl: ad.coverImage ?? '', height: c.maxHeight, width: double.infinity, fit: BoxFit.cover),
                        ),
                        Positioned(top: 8, right: 8, child: SponsoredChip(ad: ad)),
                        if (offer.isNotEmpty) Positioned(top: 8, left: 8, child: _OfferRibbon(offer)),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  child: Row(
                    children: [
                      _AdLogo(ad: ad, size: 36),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ad.title ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppThemeData.semiBold,
                                fontSize: 14,
                                color: dark ? AppThemeData.grey50 : AppThemeData.grey900,
                              ),
                            ),
                            Text(
                              ad.isNotice
                                  ? 'Announcement${naam.isEmpty || naam == 'PawanVeg' ? '' : ' · $naam'}'
                                  : 'Sponsored${naam.isEmpty ? '' : ' · $naam'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontFamily: AppThemeData.regular,
                                fontSize: 11.5,
                                color: dark ? AppThemeData.grey400 : AppThemeData.grey500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (ad.hasButton) ...[
                        const SizedBox(width: 6),
                        Material(
                          color: BaharAd.buttonColor(ad),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => BaharAd.kholo(ad),
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: Icon(BaharAd.buttonIcon(ad), size: 18, color: Colors.white),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Order hone ke baad — "Order Placed" ke neeche ek ad (jagah 'order').
class BaharAdOrderKeBaad extends StatefulWidget {
  const BaharAdOrderKeBaad({super.key});

  @override
  State<BaharAdOrderKeBaad> createState() => _BaharAdOrderKeBaadState();
}

class _BaharAdOrderKeBaadState extends State<BaharAdOrderKeBaad> {
  AdvertisementModel? ad;

  @override
  void initState() {
    super.initState();
    _chuno();
  }

  Future<void> _chuno() async {
    if (!Constant.isEnableAdsFeature) return;
    var list = BaharAd.sab;
    if (list.isEmpty) {
      list = (await FireStoreUtils.getAllAdvertisement()).where((a) => a.isBahar).toList();
    }
    final order = list.where((a) => a.orderMeDikhe).toList();
    if (order.isEmpty || !mounted) return;
    setState(() => ad = _helplineWala(order[Random().nextInt(order.length)]));
  }

  /// 4 Dec 2026 (Sachin): order ke baad wali screen par Call/WhatsApp hamesha
  /// PawanVeg helpline (+91 8989161188) par jaaye — ad wale business/dukaan ka
  /// number nahi. Nakal banate hain, kyunki `BaharAd.sab` ki asli copy baaki
  /// jagah (home, app-open) par wahi ad ke apne number ke saath chalti hai.
  static AdvertisementModel _helplineWala(AdvertisementModel asli) {
    if (asli.buttonType != 'call' && asli.buttonType != 'whatsapp') return asli;
    return AdvertisementModel.fromJson(asli.toJson()..['buttonValue'] = Constant.helplineNumber);
  }

  @override
  Widget build(BuildContext context) {
    if (ad == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: BaharAdBadaCard(ad: ad!, margin: EdgeInsets.zero),
    );
  }
}

/// App khulte hi poori screen — Skip `skipAfter` second baad.
class AppOpenAdScreen extends StatefulWidget {
  final AdvertisementModel ad;
  final VideoPlayerController? video; // pehle se initialize kiya hua

  const AppOpenAdScreen({super.key, required this.ad, this.video});

  @override
  State<AppOpenAdScreen> createState() => _AppOpenAdScreenState();
}

class _AppOpenAdScreenState extends State<AppOpenAdScreen> {
  late int baaki;
  late final int kul;
  Timer? _timer;
  bool mute = true;

  @override
  void initState() {
    super.initState();
    kul = (widget.ad.skipAfter ?? 5).clamp(0, 15);
    baaki = kul;
    final v = widget.video;
    if (v != null) {
      v.setVolume(0);
      v.setLooping(true);
      v.play();
    }
    if (baaki > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() => baaki--);
        if (baaki <= 0) t.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.video?.pause();
    super.dispose();
  }

  void _band() => Navigator.of(context).pop();

  void _dabaya() {
    if (!widget.ad.hasButton) return;
    BaharAd.kholo(widget.ad);
    _band();
  }

  Widget _media() {
    final v = widget.video;
    if (v != null) {
      return Center(child: AspectRatio(aspectRatio: v.value.aspectRatio, child: VideoPlayer(v)));
    }
    final khadi = (widget.ad.openImage ?? '').trim();
    if (khadi.isNotEmpty) {
      // Poori screen ke liye bani photo — kinare thode kat sakte hain, par screen bhari dikhe
      return Image(image: CachedNetworkImageProvider(khadi), fit: BoxFit.cover);
    }
    final img = CachedNetworkImageProvider(widget.ad.coverImage ?? '');
    // Photo kisi bhi naap ki ho — peeche wahi photo dhundhli, aage poori photo
    return Stack(
      fit: StackFit.expand,
      children: [
        ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
          child: Image(image: img, fit: BoxFit.cover),
        ),
        Container(color: Colors.black.withValues(alpha: 0.35)),
        Center(child: Image(image: img, fit: BoxFit.contain)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ad = widget.ad;
    final skipHo = baaki <= 0;
    return PopScope(
      canPop: skipHo,
      child: Material(
        color: Colors.black,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(onTap: _dabaya, child: _media()),
            // Upar aur neeche halka andhera — likha saaf padhe
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0, 0.18, 0.5, 1],
                    colors: [
                      Colors.black.withValues(alpha: 0.6),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.9),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        SponsoredChip(ad: ad),
                        const Spacer(),
                        _SkipButton(baaki: baaki, kul: kul, onTap: skipHo ? _band : null),
                      ],
                    ),
                    const Spacer(),
                    if ((ad.offerTag ?? '').trim().isNotEmpty) ...[
                      Align(alignment: Alignment.centerLeft, child: _OfferRibbon(ad.offerTag!.trim())),
                      const SizedBox(height: 12),
                    ],
                    _AdHeader(ad: ad, dark: true, light: true),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        ad.title ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white, fontFamily: AppThemeData.bold, fontSize: 22, height: 1.2),
                      ),
                    ),
                    if ((ad.description ?? '').trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          ad.description!.trim(),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white70, fontFamily: AppThemeData.regular, fontSize: 14, height: 1.35),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (ad.hasButton) Expanded(child: _AdButton(ad: ad, onTap: _dabaya, height: 50)),
                        if (widget.video != null) ...[
                          if (ad.hasButton) const SizedBox(width: 10),
                          Material(
                            color: Colors.white.withValues(alpha: 0.18),
                            shape: const CircleBorder(),
                            child: IconButton(
                              icon: Icon(mute ? Icons.volume_off : Icons.volume_up, color: Colors.white),
                              onPressed: () {
                                setState(() => mute = !mute);
                                widget.video!.setVolume(mute ? 0 : 1);
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SkipButton extends StatelessWidget {
  final int baaki;
  final int kul;
  final VoidCallback? onTap;

  const _SkipButton({required this.baaki, required this.kul, this.onTap});

  @override
  Widget build(BuildContext context) {
    final ready = onTap != null;
    return Material(
      color: Colors.black.withValues(alpha: 0.55),
      shape: StadiumBorder(side: BorderSide(color: Colors.white.withValues(alpha: 0.35))),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 7, 10, 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                ready ? 'Skip' : 'Skip in $baaki',
                style: TextStyle(color: Colors.white, fontFamily: AppThemeData.semiBold, fontSize: 13.5),
              ),
              const SizedBox(width: 6),
              ready
                  ? const Icon(Icons.close, color: Colors.white, size: 18)
                  : SizedBox(
                      height: 16,
                      width: 16,
                      child: CircularProgressIndicator(
                        value: kul == 0 ? 1 : 1 - baaki / kul,
                        strokeWidth: 2,
                        color: Colors.white,
                        backgroundColor: Colors.white24,
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}
