import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

// ============================================================================
//  MISSION KI TASVEEREIN — apni banayi SVG (16 Oct 2026)
// ----------------------------------------------------------------------------
//  Sachin: "emoji bahut bekaar lagte hai, image use karo". Har cheez ki apni
//  vector tasveer — kisi bhi size par saaf, app mein koi bhaari file nahi.
//  Gift ki asli photo panel (Settings → Photo URL) se aaye to wo dikhti hai.
// ============================================================================

class MissionArt {
  static const helmet = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="h" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFA54F"/><stop offset="1" stop-color="#E0560A"/></linearGradient>
<linearGradient id="v" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#4C6496"/><stop offset="1" stop-color="#0E1830"/></linearGradient>
</defs>
<ellipse cx="62" cy="106" rx="40" ry="6" fill="#000" opacity=".14"/>
<path d="M16 76 C16 40 40 16 68 16 C92 16 108 36 108 62 L108 86 C108 92 103 96 97 96 L28 96 C21 96 16 90 16 84 Z" fill="url(#h)"/>
<path d="M52 50 C52 43 57 39 64 39 L105 39 C107 46 108.5 54 108 62 L108 70 L61 70 C56 70 52 66 52 61 Z" fill="url(#v)"/>
<path d="M62 44 L98 44 C100 44 101 46 100 48 L98 51 L62 51 Z" fill="#fff" opacity=".28"/>
<path d="M22 70 C24 44 43 25 66 23" stroke="#fff" stroke-width="5" fill="none" stroke-linecap="round" opacity=".55"/>
<path d="M36 33 C44 26 53 22 62 21" stroke="#FFE1C2" stroke-width="4" stroke-linecap="round" fill="none"/>
<rect x="16" y="86" width="92" height="11" rx="5.5" fill="#8F3D07"/>
<circle cx="34" cy="80" r="4" fill="#8F3D07" opacity=".55"/>
</svg>''';

  static const headphones = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="b" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5B6B8C"/><stop offset="1" stop-color="#1B2436"/></linearGradient>
<linearGradient id="c" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFA54F"/><stop offset="1" stop-color="#D9520A"/></linearGradient>
</defs>
<ellipse cx="60" cy="108" rx="40" ry="5" fill="#000" opacity=".14"/>
<path d="M22 70 C22 40 39 20 60 20 C81 20 98 40 98 70" stroke="url(#b)" stroke-width="10" fill="none" stroke-linecap="round"/>
<path d="M30 52 C34 38 45 28 58 27" stroke="#fff" stroke-width="3" fill="none" stroke-linecap="round" opacity=".35"/>
<rect x="10" y="60" width="28" height="42" rx="13" fill="url(#c)"/>
<rect x="82" y="60" width="28" height="42" rx="13" fill="url(#c)"/>
<rect x="30" y="64" width="12" height="34" rx="6" fill="#1B2436"/>
<rect x="78" y="64" width="12" height="34" rx="6" fill="#1B2436"/>
<rect x="15" y="66" width="6" height="22" rx="3" fill="#fff" opacity=".4"/>
<rect x="87" y="66" width="6" height="22" rx="3" fill="#fff" opacity=".4"/>
</svg>''';

  static const phone = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="p" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#2E3B59"/><stop offset="1" stop-color="#0B1220"/></linearGradient>
<linearGradient id="s" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FF9A3D"/><stop offset=".55" stop-color="#E8460C"/><stop offset="1" stop-color="#7B2FF7"/></linearGradient>
</defs>
<ellipse cx="60" cy="110" rx="30" ry="5" fill="#000" opacity=".14"/>
<rect x="32" y="8" width="56" height="100" rx="13" fill="url(#p)"/>
<rect x="36.5" y="13" width="47" height="90" rx="9" fill="url(#s)"/>
<rect x="52" y="17" width="16" height="5" rx="2.5" fill="#0B1220"/>
<rect x="43" y="34" width="14" height="14" rx="4" fill="#fff" opacity=".35"/>
<rect x="63" y="34" width="14" height="14" rx="4" fill="#fff" opacity=".35"/>
<rect x="43" y="54" width="14" height="14" rx="4" fill="#fff" opacity=".35"/>
<rect x="63" y="54" width="14" height="14" rx="4" fill="#fff" opacity=".35"/>
<rect x="48" y="92" width="24" height="3.5" rx="1.75" fill="#fff" opacity=".7"/>
<path d="M36.5 60 L83.5 22 L83.5 40 L36.5 78 Z" fill="#fff" opacity=".12"/>
</svg>''';

  static const trophy = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="g" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFE98A"/><stop offset=".6" stop-color="#FFC21A"/><stop offset="1" stop-color="#E08A00"/></linearGradient>
<linearGradient id="d" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5B3A12"/><stop offset="1" stop-color="#3A240A"/></linearGradient>
</defs>
<ellipse cx="60" cy="110" rx="34" ry="5" fill="#000" opacity=".14"/>
<path d="M36 34 H22 C22 52 30 60 42 62" stroke="#E9A40C" stroke-width="7" fill="none" stroke-linecap="round"/>
<path d="M84 34 H98 C98 52 90 60 78 62" stroke="#E9A40C" stroke-width="7" fill="none" stroke-linecap="round"/>
<path d="M34 18 H86 V44 C86 62 74 76 60 76 C46 76 34 62 34 44 Z" fill="url(#g)"/>
<path d="M60 30 L64.4 39 L74 40.3 L67 47 L68.8 56.6 L60 52 L51.2 56.6 L53 47 L46 40.3 L55.6 39 Z" fill="#fff" opacity=".92"/>
<path d="M42 24 V44 C42 52 46 60 51 64" stroke="#fff" stroke-width="4" opacity=".5" fill="none" stroke-linecap="round"/>
<rect x="53" y="74" width="14" height="14" fill="#E39A0B"/>
<rect x="40" y="86" width="40" height="10" rx="3" fill="url(#d)"/>
<rect x="33" y="95" width="54" height="12" rx="4" fill="#2E1C08"/>
<rect x="50" y="99" width="20" height="4" rx="2" fill="#FFC21A" opacity=".8"/>
</svg>''';

  static const flame = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="f1" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FF8A00"/><stop offset="1" stop-color="#FF2E3A"/></linearGradient>
<linearGradient id="f2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE066"/><stop offset="1" stop-color="#FFA000"/></linearGradient>
</defs>
<path d="M60 8 C67 30 90 42 90 72 C90 93 76 110 60 110 C44 110 30 93 30 72 C30 55 41 46 46 33 C50 46 54 50 58 53 C55 38 55 24 60 8 Z" fill="url(#f1)"/>
<path d="M60 48 C64 60 77 66 77 83 C77 97 69 106 60 106 C51 106 43 97 43 85 C43 74 50 70 52 62 C55 70 58 72 60 72 C58 64 58 56 60 48 Z" fill="url(#f2)"/>
<ellipse cx="60" cy="92" rx="8" ry="11" fill="#FFF6D1"/>
</svg>''';

  static const bolt = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="y" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFF27A"/><stop offset=".55" stop-color="#FFC400"/><stop offset="1" stop-color="#FF8A00"/></linearGradient>
</defs>
<path d="M68 6 L26 66 H56 L46 114 L94 46 H63 Z" fill="url(#y)" stroke="#E08A00" stroke-width="3" stroke-linejoin="round"/>
<path d="M64 16 L36 60 H50" stroke="#fff" stroke-width="4" fill="none" stroke-linecap="round" stroke-linejoin="round" opacity=".6"/>
</svg>''';

  static const target = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="r" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FF6B5B"/><stop offset="1" stop-color="#D91E36"/></linearGradient>
<linearGradient id="a" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#FFA54F"/><stop offset="1" stop-color="#E0560A"/></linearGradient>
</defs>
<ellipse cx="56" cy="110" rx="34" ry="5" fill="#000" opacity=".14"/>
<circle cx="56" cy="62" r="46" fill="url(#r)"/>
<circle cx="56" cy="62" r="34" fill="#fff"/>
<circle cx="56" cy="62" r="23" fill="url(#r)"/>
<circle cx="56" cy="62" r="11" fill="#fff"/>
<circle cx="56" cy="62" r="5" fill="#D91E36"/>
<path d="M58 60 L100 18" stroke="url(#a)" stroke-width="6" stroke-linecap="round"/>
<path d="M100 18 L92 10 L114 6 L110 28 Z" fill="#E0560A"/>
<path d="M28 40 C34 30 44 24 56 22" stroke="#fff" stroke-width="4" fill="none" stroke-linecap="round" opacity=".45"/>
</svg>''';

  static const coin = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="c" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FFF0A0"/><stop offset=".5" stop-color="#FFC21A"/><stop offset="1" stop-color="#D98200"/></linearGradient>
</defs>
<circle cx="60" cy="60" r="54" fill="#C27300"/>
<circle cx="60" cy="56" r="54" fill="url(#c)"/>
<circle cx="60" cy="56" r="42" fill="none" stroke="#fff" stroke-width="4" opacity=".55"/>
<path d="M30 34 C38 24 48 19 60 18" stroke="#fff" stroke-width="6" fill="none" stroke-linecap="round" opacity=".6"/>
</svg>''';

  static const lock = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="l" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#7F8BA3"/><stop offset="1" stop-color="#3D4860"/></linearGradient>
</defs>
<path d="M36 54 V40 C36 26 46 16 60 16 C74 16 84 26 84 40 V54" stroke="#9AA4B8" stroke-width="10" fill="none" stroke-linecap="round"/>
<rect x="24" y="50" width="72" height="58" rx="14" fill="url(#l)"/>
<circle cx="60" cy="74" r="8" fill="#1B2436"/>
<rect x="56.5" y="76" width="7" height="16" rx="3.5" fill="#1B2436"/>
<rect x="30" y="56" width="60" height="6" rx="3" fill="#fff" opacity=".18"/>
</svg>''';

  static const giftBox = '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs>
<linearGradient id="b" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#FF6B8A"/><stop offset="1" stop-color="#C3184A"/></linearGradient>
<linearGradient id="r" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFE98A"/><stop offset="1" stop-color="#F2A20C"/></linearGradient>
</defs>
<ellipse cx="60" cy="110" rx="40" ry="5" fill="#000" opacity=".14"/>
<rect x="20" y="52" width="80" height="54" rx="8" fill="url(#b)"/>
<rect x="14" y="38" width="92" height="20" rx="7" fill="#E8325F"/>
<rect x="52" y="38" width="16" height="68" fill="url(#r)"/>
<path d="M60 38 C48 20 30 22 34 34 C37 42 52 40 60 38 Z" fill="url(#r)"/>
<path d="M60 38 C72 20 90 22 86 34 C83 42 68 40 60 38 Z" fill="url(#r)"/>
<rect x="24" y="62" width="22" height="5" rx="2.5" fill="#fff" opacity=".3"/>
</svg>''';

  static String medal(int place) {
    final c = switch (place) {
      1 => ['#FFF0A0', '#FFC21A', '#D98200'],
      2 => ['#F4F7FB', '#C3CBD8', '#8892A4'],
      _ => ['#FFD3A8', '#E08A4A', '#9C5221'],
    };
    return '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs><linearGradient id="m" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${c[0]}"/><stop offset=".5" stop-color="${c[1]}"/><stop offset="1" stop-color="${c[2]}"/></linearGradient></defs>
<path d="M34 6 H54 L66 46 H46 Z" fill="#E8460C"/>
<path d="M86 6 H66 L54 46 H74 Z" fill="#2F6BFF"/>
<circle cx="60" cy="76" r="38" fill="${c[2]}"/>
<circle cx="60" cy="73" r="38" fill="url(#m)"/>
<circle cx="60" cy="73" r="28" fill="none" stroke="#fff" stroke-width="4" opacity=".55"/>
</svg>''';
  }

  // Level ki dhaal — har level ka apna rang
  static String shield(Color a, Color b) {
    String hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
    return '''
<svg viewBox="0 0 120 120" xmlns="http://www.w3.org/2000/svg">
<defs><linearGradient id="s" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="${hex(a)}"/><stop offset="1" stop-color="${hex(b)}"/></linearGradient></defs>
<path d="M60 6 L104 22 V56 C104 84 86 104 60 114 C34 104 16 84 16 56 V22 Z" fill="${hex(b)}"/>
<path d="M60 4 L102 19 V54 C102 81 85 100 60 110 C35 100 18 81 18 54 V19 Z" fill="url(#s)"/>
<path d="M60 14 L94 26 V54 C94 76 80 92 60 100 C40 92 26 76 26 54 V26 Z" fill="none" stroke="#fff" stroke-width="3" opacity=".45"/>
<path d="M60 32 L66.5 45.5 L81 47.3 L70.4 57.4 L73.2 71.8 L60 64.8 L46.8 71.8 L49.6 57.4 L39 47.3 L53.5 45.5 Z" fill="#fff"/>
<path d="M30 30 L60 19" stroke="#fff" stroke-width="5" stroke-linecap="round" opacity=".5"/>
</svg>''';
  }

  /// Gift ki id se tasveer (panel naya gift jode to dabba)
  static String gift(String? id) {
    final x = (id ?? '').toLowerCase();
    if (x.contains('helmet')) return helmet;
    if (x.contains('ear') || x.contains('head')) return headphones;
    if (x.contains('phone') || x.contains('mobile')) return phone;
    return giftBox;
  }
}

class Art extends StatelessWidget {
  final String svg;
  final double size;
  final bool fika; // band / taala — rang hata do

  const Art(this.svg, {super.key, this.size = 48, this.fika = false});

  static const _grey = ColorFilter.matrix(<double>[
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    0.55,
    0,
  ]);

  @override
  Widget build(BuildContext context) {
    final w = SvgPicture.string(svg, width: size, height: size);
    return fika ? ColorFiltered(colorFilter: _grey, child: w) : w;
  }
}

/// Gift ki asli photo (app ke andar) — Wikimedia Commons se, credit: assets/images/mission/CREDITS.txt
String? giftPhoto(String? id) {
  final x = (id ?? '').toLowerCase();
  if (x.contains('holder') || x.contains('stand') || x.contains('mount')) return 'assets/images/mission/holder.jpg';
  if (x.contains('helmet')) return 'assets/images/mission/helmet.jpg';
  if (x.contains('ear') || x.contains('head')) return 'assets/images/mission/earphone.jpg';
  if (x.contains('phone') || x.contains('mobile')) return 'assets/images/mission/phone.jpg';
  return null;
}

/// Gift: panel ki photo (https) > app ki asli photo > apni SVG tasveer. Gol frame mein.
class GiftArt extends StatelessWidget {
  final Map<String, dynamic> gift;
  final double size;
  final bool fika;

  const GiftArt(this.gift, {super.key, this.size = 56, this.fika = false});

  @override
  Widget build(BuildContext context) {
    final url = '${gift['photo'] ?? ''}';
    final asset = giftPhoto('${gift['id']}');
    final svg = Art(MissionArt.gift('${gift['id']}'), size: size, fika: fika);
    if (!url.startsWith('https://') && asset == null) return svg;
    final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
    final img = url.startsWith('https://')
        ? Image.network(url, width: size, height: size, fit: BoxFit.cover, cacheWidth: px, errorBuilder: (_, __, ___) => svg)
        : Image.asset(asset!, width: size, height: size, fit: BoxFit.cover, cacheWidth: px, errorBuilder: (_, __, ___) => svg);
    final gol = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: size > 30 ? 2.5 : 1),
        boxShadow: size > 30 ? const [BoxShadow(color: Color(0x33000000), blurRadius: 8, offset: Offset(0, 3))] : null,
      ),
      child: ClipOval(child: img),
    );
    return fika ? ColorFiltered(colorFilter: Art._grey, child: gol) : gol;
  }
}
