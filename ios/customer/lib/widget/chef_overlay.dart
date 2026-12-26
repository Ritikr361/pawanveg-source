// 4 Dec 2026 — "Pawan" chef (Sachin ne Play par bhejne ko kaha, vc36).
// App khulte hi Pawan bada ho kar intro deta hai (Hindi aawaz ke saath),
// phir side se jhaank kar Hindi mein random baat bolta hai.
// Animation + aawaz: assets/chef/chef-overlay.html, assets/chef/vo/*.mp3
//
// Touch:
//  - Intro ke dauraan WebView touch leta hai (tap = Skip, ✕ = band).
//  - Intro ke baad overlay IgnorePointer — neeche ki screen pehle jaisi chalti hai.
//    Jhaankte waqt bubble ke kone par Flutter ka apna chhota ✕ aata hai.
//  - ✕ dabaya to Pawan is baar ke liye band; app dobara khulne par hi aata hai
//    (static flag — process ke saath mit jaata hai).
//  - Home screen dobara bane (tab badla) to intro dobara NAHI chalta (page 'ready'
//    bhejta hai, Flutter pawanShuru(noIntro) bulata hai).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_android/webview_flutter_android.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart';

class ChefOverlay extends StatefulWidget {
  final Widget child;
  const ChefOverlay({super.key, required this.child});

  // is baar app khulne par
  static bool _band = false;
  static bool _introHoChuka = false;

  @override
  State<ChefOverlay> createState() => _ChefOverlayState();
}

class _ChefOverlayState extends State<ChefOverlay> {
  WebViewController? _web;
  bool _introKhatam = false;
  Offset? _crossAt; // bubble ka upar-daaya kona (jhaankte waqt)
  Timer? _pehredaar;

  @override
  void initState() {
    super.initState();
    if (ChefOverlay._band) return;
    _introKhatam = ChefOverlay._introHoChuka;
    // iPhone: aawaz bina tap ke tabhi chalti hai jab ye banate waqt hi bata do
    final PlatformWebViewControllerCreationParams params = WebViewPlatform.instance is WebKitWebViewPlatform
        ? WebKitWebViewControllerCreationParams(
            allowsInlineMediaPlayback: true,
            mediaTypesRequiringUserAction: const <PlaybackMediaTypes>{},
          )
        : const PlatformWebViewControllerCreationParams();
    final web = WebViewController.fromPlatformCreationParams(params)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.transparent)
      ..addJavaScriptChannel('PawanChannel', onMessageReceived: (m) => _sandesh(m.message));
    final p = web.platform;
    if (p is AndroidWebViewController) {
      p.setMediaPlaybackRequiresUserGesture(false); // intro ki aawaz bina tap ke
    }
    web.loadFlutterAsset('assets/chef/chef-overlay.html');
    _web = web;
    // kuch bhi atke to 25 sec baad touch zaroor wapas (app kabhi jam na ho)
    if (!_introKhatam) _pehredaar = Timer(const Duration(seconds: 25), () => _sandesh('introDone'));
  }

  void _sandesh(String m) {
    if (!mounted) return;
    if (m == 'ready') {
      _web?.runJavaScript('window.pawanShuru(${ChefOverlay._introHoChuka})');
    } else if (m == 'introDone') {
      ChefOverlay._introHoChuka = true;
      if (!_introKhatam) setState(() => _introKhatam = true);
    } else if (m == 'closed') {
      _bandKaro();
    } else if (m == 'peekEnd') {
      setState(() => _crossAt = null);
    } else if (m.startsWith('peek:')) {
      final xy = m.substring(5).split(',');
      final x = double.tryParse(xy[0]), y = double.tryParse(xy[1]);
      if (x != null && y != null) setState(() => _crossAt = Offset(x, y));
    }
  }

  void _bandKaro() {
    ChefOverlay._band = true;
    ChefOverlay._introHoChuka = true;
    _web?.runJavaScript('window.pawanBand && window.pawanBand()');
    if (mounted) setState(() { _crossAt = null; _web = null; });
  }

  @override
  void dispose() {
    _pehredaar?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final web = _web;
    final cross = _crossAt;
    return Stack(
      children: [
        widget.child,
        if (web != null)
          Positioned.fill(
            child: IgnorePointer(ignoring: _introKhatam, child: WebViewWidget(controller: web)),
          ),
        if (web != null && cross != null)
          Positioned(
            left: cross.dx - 14,
            top: cross.dy - 14,
            child: GestureDetector(
              onTap: _bandKaro,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.75),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.close, size: 15, color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}
