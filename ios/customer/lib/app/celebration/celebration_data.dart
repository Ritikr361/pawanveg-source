import 'dart:convert';

import 'package:customer/utils/preferences.dart';
import 'package:flutter/material.dart';

// ============================================================================
//  PAWANVEG CELEBRATIONS — party / event booking (16 Oct 2026, DEMO)
// ----------------------------------------------------------------------------
//  Sachin: "birthday, anniversary jaise chhote program — hall, decoration,
//  sound, khana sab hum manage karenge, grahak app mein apne hisaab se chune."
//  Ye pehla roop DIKHANE ke liye: daam aur hall SAMPLE hain (asli naam/daam
//  vendors se baat karke panel se aayenge), booking sirf phone mein save.
//  Asli version: Firestore `celebration_bookings` + panel + Razorpay advance.
// ============================================================================

/// Celebrations live hai? false = home card par "Coming soon" (16 Oct 2026, Sachin).
/// Jaanch ki build mein `--dart-define=CELEBRATION_LIVE=true` se poora flow.
const bool kCelebrationLive = bool.fromEnvironment('CELEBRATION_LIVE');

class Mauka {
  const Mauka(this.id, this.naam, this.emoji, this.rang);
  final String id;
  final String naam;
  final String emoji;
  final List<Color> rang;
}

const kMauke = <Mauka>[
  Mauka('birthday', 'Birthday', '🎂', [Color(0xFFFF6B9D), Color(0xFFFF9A5A)]),
  Mauka('anniversary', 'Anniversary', '💍', [Color(0xFFB24592), Color(0xFFF15F79)]),
  Mauka('baby', 'Baby Shower', '👶', [Color(0xFF43C6AC), Color(0xFF7CD8F0)]),
  Mauka('kitty', 'Kitty Party', '👯', [Color(0xFFF7971E), Color(0xFFFFD200)]),
  Mauka('puja', 'Puja / Griha Pravesh', '🪔', [Color(0xFFE65C00), Color(0xFFF9D423)]),
  Mauka('office', 'Office Party', '🏢', [Color(0xFF4568DC), Color(0xFFB06AB3)]),
];

/// Ek seva ka ek vikalp — jaise Decoration → "Balloon Arch"
class Vikalp {
  const Vikalp(this.id, this.naam, this.emoji, this.daam, this.detail, {this.perPlate = false});
  final String id;
  final String naam;
  final String emoji;
  final int daam; // perPlate ho to har mehmaan ka
  final String detail;
  final bool perPlate;

  int kul(int mehmaan) => perPlate ? daam * mehmaan : daam;
}

class Seva {
  const Seva(this.id, this.naam, this.emoji, this.vikalp, {this.zaroori = false});
  final String id;
  final String naam;
  final String emoji;
  final List<Vikalp> vikalp;
  final bool zaroori;
}

// ⚠️ SAMPLE daam — Jhabua ke vendors se asli rate aane par panel se badlenge
const kSevayein = <Seva>[
  Seva('hall', 'Party Hall', '🏛️', [
    Vikalp('home', 'At my home / terrace', '🏠', 0, 'We come to your place'),
    Vikalp('hall_s', 'Small Hall (AC)', '🏛️', 6000, 'Up to 60 guests · AC · parking'),
    Vikalp('hall_m', 'Banquet Hall (AC)', '🏰', 12000, 'Up to 150 guests · stage · AC'),
    Vikalp('lawn', 'Garden Lawn', '🌳', 15000, 'Up to 300 guests · open air'),
  ], zaroori: true),
  Seva('decor', 'Decoration', '🎈', [
    Vikalp('balloon', 'Balloon Decoration', '🎈', 2500, 'Balloon arch + name banner'),
    Vikalp('theme', 'Theme Decoration', '🦄', 6000, 'Cartoon / colour theme, cake table, backdrop'),
    Vikalp('flower', 'Flower Decoration', '💐', 9000, 'Fresh flowers, stage & entry'),
    Vikalp('led', 'LED & Neon Setup', '✨', 7500, 'Neon sign, fairy lights, photo wall'),
  ]),
  Seva('food', 'Food (Pure Veg)', '🍽️', [
    Vikalp('snacks', 'Snacks & Drinks', '🥪', 120, 'Sandwich, pakoda, cold drink', perPlate: true),
    Vikalp('thali', 'Special Thali', '🍛', 220, 'Paneer, dal, 2 sabzi, roti, rice, sweet', perPlate: true),
    Vikalp('buffet', 'Grand Buffet', '🥘', 380, 'Starters, 2 paneer, live counter, 2 sweets', perPlate: true),
  ]),
  Seva('cake', 'Cake', '🎂', [
    Vikalp('cake1', 'Cake 1 kg', '🎂', 700, 'Flavour of your choice'),
    Vikalp('cake2', 'Cake 2 kg designer', '🍰', 1800, 'Photo / theme cake'),
  ]),
  Seva('sound', 'Sound & DJ', '🔊', [
    Vikalp('mic', 'Speaker + Mic', '🎤', 1500, 'For speeches & music'),
    Vikalp('dj', 'DJ with lights', '🎧', 5000, '3 hours, DJ + dance lights'),
  ]),
  Seva('photo', 'Photography', '📸', [
    Vikalp('photo', 'Photographer', '📷', 3000, '3 hours, 150+ edited photos'),
    Vikalp('photovideo', 'Photo + Video', '🎥', 6500, 'Photos + 3 min highlight reel'),
  ]),
  Seva('extra', 'Fun Extras', '🎭', [
    Vikalp('anchor', 'Anchor & Games', '🎙️', 2500, 'Host, games, prizes'),
    Vikalp('magic', 'Magic Show', '🎩', 3500, '45 minute show for kids'),
    Vikalp('gifts', 'Return Gifts', '🎁', 80, 'Small gift for every guest', perPlate: true),
  ]),
];

/// Bana-banaya package — kaunse vikalp pehle se chune hon
class Package {
  const Package(this.id, this.naam, this.tag, this.rang, this.chune, this.mehmaan);
  final String id;
  final String naam;
  final String tag;
  final List<Color> rang;
  final Map<String, String> chune; // seva → vikalp
  final int mehmaan;
}

const kPackages = <Package>[
  Package('ghar', 'Home Party', 'Best for small birthdays', [Color(0xFFFF9A5A), Color(0xFFFF6B9D)],
      {'hall': 'home', 'decor': 'balloon', 'food': 'snacks', 'cake': 'cake1'}, 25),
  Package('silver', 'Silver', 'Most popular', [Color(0xFF8E9EAB), Color(0xFF5A6B78)],
      {'hall': 'hall_s', 'decor': 'theme', 'food': 'thali', 'cake': 'cake1', 'sound': 'mic'}, 50),
  Package('gold', 'Gold', 'Everything taken care of', [Color(0xFFF7B733), Color(0xFFE08E0B)],
      {'hall': 'hall_m', 'decor': 'flower', 'food': 'buffet', 'cake': 'cake2', 'sound': 'dj', 'photo': 'photo', 'extra': 'anchor'}, 100),
];

Vikalp? vikalpDhundho(String sevaId, String? vikalpId) {
  if (vikalpId == null) return null;
  for (final s in kSevayein) {
    if (s.id != sevaId) continue;
    for (final v in s.vikalp) {
      if (v.id == vikalpId) return v;
    }
  }
  return null;
}

int kulDaam(Map<String, String> chune, int mehmaan) {
  var k = 0;
  chune.forEach((s, v) => k += vikalpDhundho(s, v)?.kul(mehmaan) ?? 0);
  return k;
}

int packageDaam(Package p) => kulDaam(p.chune, p.mehmaan);

String rupaye(int n) {
  final s = n.toString();
  if (s.length <= 3) return '₹$s';
  final aakhri = s.substring(s.length - 3);
  var baaki = s.substring(0, s.length - 3);
  final parts = <String>[];
  while (baaki.length > 2) {
    parts.insert(0, baaki.substring(baaki.length - 2));
    baaki = baaki.substring(0, baaki.length - 2);
  }
  if (baaki.isNotEmpty) parts.insert(0, baaki);
  return '₹${parts.join(',')},$aakhri';
}

const double kAdvance = 0.25; // 25% advance se booking pakki

// ---------------------------------------------------------------------------
//  Booking — DEMO: phone mein (SharedPreferences)
// ---------------------------------------------------------------------------
class Booking {
  Booking({required this.id, required this.mauka, required this.tareekh, required this.mehmaan, required this.chune, required this.banaya, this.naam = ''});
  final String id;
  final String mauka;
  final DateTime tareekh;
  final int mehmaan;
  final Map<String, String> chune;
  final DateTime banaya;
  final String naam; // jaise "Riya's 5th Birthday"

  int get kul => kulDaam(chune, mehmaan);
  int get advance => (kul * kAdvance).round();

  Map<String, dynamic> toJson() => {
        'id': id, 'mauka': mauka, 'tareekh': tareekh.millisecondsSinceEpoch, 'mehmaan': mehmaan,
        'chune': chune, 'banaya': banaya.millisecondsSinceEpoch, 'naam': naam,
      };

  static Booking fromJson(Map<String, dynamic> j) => Booking(
        id: '${j['id']}',
        mauka: '${j['mauka']}',
        tareekh: DateTime.fromMillisecondsSinceEpoch((j['tareekh'] as num).toInt()),
        mehmaan: (j['mehmaan'] as num).toInt(),
        chune: Map<String, String>.from(j['chune'] as Map),
        banaya: DateTime.fromMillisecondsSinceEpoch((j['banaya'] as num).toInt()),
        naam: '${j['naam'] ?? ''}',
      );
}

class BookingStore {
  BookingStore._();
  static const _k = 'celebration_bookings_demo';

  static List<Booking> sab() {
    try {
      return (jsonDecode(Preferences.getString(_k, defaultValue: '[]')) as List).map((e) => Booking.fromJson(Map<String, dynamic>.from(e))).toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> jodo(Booking b) async {
    final l = sab()..insert(0, b);
    await Preferences.setString(_k, jsonEncode(l.map((e) => e.toJson()).toList()));
  }
}

Mauka maukaDhundho(String id) => kMauke.firstWhere((m) => m.id == id, orElse: () => kMauke.first);

const kMahine = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String tareekhLikho(DateTime d) => '${d.day} ${kMahine[d.month - 1]} ${d.year}';

// ---------------------------------------------------------------------------
//  Photo (16 Oct 2026, Sachin: "emoji cartoon jaisa lagta hai, asli photo do")
//  Abhi CC0/Public Domain (assets/images/celebration/PHOTO-CREDITS.txt).
//  Baad mein Imagen (AI) se apni photo — service account ko Vertex AI User role chahiye.
// ---------------------------------------------------------------------------
String celPhoto(String id) => 'assets/images/celebration/$id.jpg';
String maukaPhoto(Mauka m) => celPhoto(m.id);
String sevaPhoto(Seva s) => celPhoto(s.vikalp.firstWhere((v) => v.id != 'home', orElse: () => s.vikalp.first).id);
String packagePhoto(Package p) => celPhoto({'ghar': 'balloon', 'silver': 'hall_m', 'gold': 'flower'}[p.id] ?? 'hero');

/// Photo, dabbe ke hisaab se (cover), gol kinaare
class CelPhoto extends StatelessWidget {
  const CelPhoto(this.path, {super.key, this.radius = 0, this.width, this.height});
  final String path;
  final double radius;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(path, fit: BoxFit.cover, width: width, height: height, errorBuilder: (_, __, ___) => Container(color: const Color(0xFFFFE4E1)));
    return radius > 0 ? ClipRRect(borderRadius: BorderRadius.circular(radius), child: img) : img;
  }
}
