// ============================================================================
//  HOME KA BADA BANNER (HERO) — 15 Oct 2026
// ----------------------------------------------------------------------------
//  Sachin ne Zomato ka video bheja: sabse upar poori chaudai ka chalta hua
//  banner, aur location/search usi ke UPAR tairte hain. "Banner upar pura
//  dikhe" + banner mein chhota video bhi chal sake.
//
//  Kaise:
//   - Panel ke "top" banner hi yahan aate hain (menu_items, position = top).
//   - `photo` ka link .mp4/.webm ho to video — bina aawaz, khud chalta hai.
//     Photo/GIF ho to photo. (Panel 15 Oct se video upload leta hai.)
//   - Ek se zyada banner ho to khud aage sarakte hain: photo 4 sec, video
//     poora chal kar (ya 12 sec, jo pehle).
//   - Upar ka hissa (status bar + location + search) banner ke peeche hai —
//     wahan halka kaala parda hai taaki safed text padha jaye.
//
//  ⚠️ BANNER BANANE WALE KE LIYE: naap 1080 x 960 (9:8). Upar ka ~40% hissa
//     location/search ke peeche chhupega — wahan zaroori text mat rakhna.
//     Doosre naap ka banner bhi chalega (BoxFit.cover), bas kinare katenge.
//  ⚠️ Koi top banner publish na ho to home pehle jaisa hi dikhta hai.
// ============================================================================

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:customer/models/BannerModel.dart';
import 'package:customer/themes/app_them_data.dart';
import 'package:customer/widget/banner_patti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:video_player/video_player.dart';

/// Banner ka link video hai? (Storage ke link mein `?alt=media&token=` hota hai)
bool bannerVideoHai(String? url) {
  if (url == null || url.isEmpty) return false;
  final raasta = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
  return raasta.endsWith('.mp4') || raasta.endsWith('.webm');
}

// ----------------------------------------------------------------------------
//  VIDEO TURANT CHALE — 15 Oct 2026
//  Sachin: "banner 2-3 sec baad chalu hota hai, instant chalna chahiye."
//  Wajah: har baar internet se stream, aur doosre banner ka video tabhi load
//  hota tha jab uski baari aati. Ab:
//   - video ek baar phone mein save (flutter_cache_manager) — agli baar file se
//   - splash ke 3 sec mein hi `pehleSeLao()` download + taiyar kar deta hai
//   - controller poore app mein ek hi baar banta hai (yahan yaad rehta hai),
//     isliye banner badalne ya home par lautne par 0 der
// ----------------------------------------------------------------------------
class BannerVideoTaiyar {
  BannerVideoTaiyar._();
  static final Map<String, Future<VideoPlayerController?>> _yaad = {};
  static final Map<String, VideoPlayerController> _taiyar = {};

  /// Pehle se taiyar ho to turant (bina ek frame ke intezaar ke)
  static VideoPlayerController? abhi(String url) => _taiyar[url];

  static Future<VideoPlayerController?> lo(String url) => _yaad.putIfAbsent(url, () async {
        try {
          final file = await DefaultCacheManager().getSingleFile(url);
          final c = VideoPlayerController.file(file, videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true)); // grahak ka gaana na ruke
          await c.initialize();
          await c.setVolume(0);
          _taiyar[url] = c;
          return c;
        } catch (e) {
          debugPrint('[hero-banner] video taiyar nahi hua: $e');
          _yaad.remove(url); // agli baar phir koshish
          return null;
        }
      });

  /// Splash / home se — banner dikhne se pehle hi video taiyar
  static void pehleSeLao(List<BannerModel> banners) {
    for (final b in banners) {
      if (bannerVideoHai(b.photo)) {
        lo(b.photo!);
      } else if ((b.photo ?? '').isNotEmpty) {
        DefaultCacheManager().getSingleFile(b.photo!).ignore(); // photo bhi pehle se phone mein
      }
    }
  }
}

class HeroBanner extends StatefulWidget {
  const HeroBanner({super.key, required this.banners, required this.header});

  final List<BannerModel> banners;

  /// Location + search — banner ke upar tairta hai
  final Widget header;

  @override
  State<HeroBanner> createState() => _HeroBannerState();
}

class _HeroBannerState extends State<HeroBanner> {
  final _page = PageController();
  int _abhi = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    BannerVideoTaiyar.pehleSeLao(widget.banners); // agle banner ka video bhi abhi se
    _agleKaTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _page.dispose();
    super.dispose();
  }

  void _agleKaTimer() {
    _timer?.cancel();
    if (widget.banners.length < 2) return;
    final video = bannerVideoHai(widget.banners[_abhi].photo);
    // Video apne khatam hone par khud `_aage()` bulata hai; ye bas hadd hai
    _timer = Timer(Duration(seconds: video ? 12 : 4), _aage);
  }

  void _aage() {
    if (!mounted || widget.banners.length < 2) return;
    final agla = (_abhi + 1) % widget.banners.length;
    _page.animateToPage(agla, duration: const Duration(milliseconds: 450), curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final chaudai = MediaQuery.of(context).size.width;
    final upar = MediaQuery.of(context).viewPadding.top;
    // Header (~120) + banner ka dikhne wala hissa (chaudai ÷ 2)
    final oonchai = upar + 120 + chaudai / 2;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light, // banner par status bar ke safed icon
      child: SizedBox(
        height: oonchai,
        child: Stack(
          children: [
            PageView.builder(
              controller: _page,
              itemCount: widget.banners.length,
              onPageChanged: (i) {
                setState(() => _abhi = i);
                _agleKaTimer();
              },
              itemBuilder: (context, i) {
                final b = widget.banners[i];
                return GestureDetector(
                  onTap: () => bannerParClick(b),
                  child: bannerVideoHai(b.photo)
                      ? _BannerVideo(
                          url: b.photo!,
                          chalu: i == _abhi,
                          akela: widget.banners.length == 1,
                          khatam: _aage,
                        )
                      : CachedNetworkImage(
                          imageUrl: b.photo ?? '',
                          fit: BoxFit.cover,
                          width: double.infinity,
                          height: double.infinity,
                          placeholder: (_, __) => Container(color: AppThemeData.primary300),
                          errorWidget: (_, __, ___) => Container(color: AppThemeData.primary300),
                        ),
                );
              },
            ),
            // Upar halka kaala parda — header ka safed text padha jaye
            IgnorePointer(
              child: Container(
                height: upar + 140,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x99000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
            Padding(padding: EdgeInsets.only(top: upar), child: widget.header),
            if (widget.banners.length > 1)
              Positioned(
                left: 0,
                right: 0,
                bottom: 10,
                child: IgnorePointer(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      widget.banners.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _abhi ? 18 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _abhi ? Colors.white : const Color(0x80FFFFFF),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Banner ka video — bina aawaz, poori jagah bhar kar (cover).
class _BannerVideo extends StatefulWidget {
  const _BannerVideo({required this.url, required this.chalu, required this.akela, required this.khatam});

  final String url;

  /// Abhi dikh raha hai? Peeche wale panne ka video ruka rehta hai.
  final bool chalu;

  /// Akela banner ho to video baar-baar chalta hai
  final bool akela;
  final VoidCallback khatam;

  @override
  State<_BannerVideo> createState() => _BannerVideoState();
}

class _BannerVideoState extends State<_BannerVideo> {
  VideoPlayerController? _c;
  bool _khatamBola = false;

  @override
  void initState() {
    super.initState();
    final turant = BannerVideoTaiyar.abhi(widget.url);
    if (turant != null) {
      _lagao(turant);
    } else {
      BannerVideoTaiyar.lo(widget.url).then((c) {
        if (mounted && c != null) setState(() => _lagao(c));
      });
    }
  }

  void _lagao(VideoPlayerController c) {
    _c = c;
    c.setLooping(widget.akela);
    c.addListener(_dekho);
    if (widget.chalu) {
      c.seekTo(Duration.zero);
      c.play();
    }
  }

  void _dekho() {
    final v = _c?.value;
    if (v == null || !widget.chalu) return;
    if (!widget.akela && v.isInitialized && !_khatamBola && v.duration > Duration.zero && v.position >= v.duration) {
      _khatamBola = true;
      widget.khatam();
    }
  }

  @override
  void didUpdateWidget(covariant _BannerVideo old) {
    super.didUpdateWidget(old);
    final c = _c;
    if (c == null) return;
    if (widget.chalu && !old.chalu) {
      _khatamBola = false;
      c.seekTo(Duration.zero);
      c.play();
    } else if (!widget.chalu && old.chalu) {
      c.pause();
    }
  }

  @override
  void dispose() {
    // Controller saanjha hai (BannerVideoTaiyar) — dispose nahi, bas rok do
    _c?.removeListener(_dekho);
    _c?.pause();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return Container(color: AppThemeData.primary300);
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
      ),
    );
  }
}
