// ============================================================================
//  KHOJ ENGINE — grahak app ka search (Nov 2026)
// ----------------------------------------------------------------------------
//  Sachin: "search sahi item nahi dhoondta". Live menu par jaancha: pehle sirf
//  naam mein hubahu spelling dhoondhta tha — "panir" par 391 paneer item mein
//  se 0, "thali" par 33 mein se 11 (baaki sirf category mein "thali" the).
//
//  Ab teen tarah se milta hai, sab phone par (server ka kharcha nahi):
//    1. Awaaz jaisi spelling ek hi: daal=dal, paneer=panir, dhosa=dosa
//    2. Hindi likhne/bolne par bhi: पनीर = paneer (mic Hindi de sakta hai)
//    3. Naam ke saath category mein bhi, aur thodi galat spelling par bhi
//
//  ZAROORI NIYAM: pakka mel (`pakkaHadd` ya upar) mil jaaye to andaaze wale
//  mel mat dikhao — warna "pasta" par "pista" bhi aa jaayega. Andaaza tabhi
//  jab pakka kuch na mile, aur screen par saaf likha ho ki ye milte-julte hain.
//
//  Is file mein Flutter nahi hai — isliye bina phone ke test ho jaati hai.
// ============================================================================

const int pakkaHadd = 50;

const Map<String, String> _swar = {
  'अ': 'a', 'आ': 'a', 'इ': 'i', 'ई': 'i', 'उ': 'u', 'ऊ': 'u', 'ए': 'e', 'ऐ': 'ai', 'ओ': 'o', 'औ': 'au', 'ऋ': 'ri',
};
const Map<String, String> _matra = {
  'ा': 'a', 'ि': 'i', 'ी': 'i', 'ु': 'u', 'ू': 'u', 'े': 'e', 'ै': 'ai', 'ो': 'o', 'ौ': 'au', 'ृ': 'ri',
};
const Map<String, String> _vyanjan = {
  'क': 'k', 'ख': 'kh', 'ग': 'g', 'घ': 'gh', 'ङ': 'n', 'च': 'ch', 'छ': 'chh', 'ज': 'j', 'झ': 'jh', 'ञ': 'n',
  'ट': 't', 'ठ': 'th', 'ड': 'd', 'ढ': 'dh', 'ण': 'n', 'त': 't', 'थ': 'th', 'द': 'd', 'ध': 'dh', 'न': 'n',
  'प': 'p', 'फ': 'ph', 'ब': 'b', 'भ': 'bh', 'म': 'm', 'य': 'y', 'र': 'r', 'ल': 'l', 'व': 'v', 'श': 'sh',
  'ष': 'sh', 'स': 's', 'ह': 'h',
};
const String _nukta = '़';
const String _virama = '्';
const String _anusvar = 'ं';
const String _chandra = 'ँ';

/// पनीर -> panir. Saadhaaran roman; shabd ke aakhir ka 'a' nahi jodte.
String _hindiSeRoman(String s) {
  final out = StringBuffer();
  final chars = s.split('');
  for (int i = 0; i < chars.length; i++) {
    final c = chars[i];
    if (_vyanjan.containsKey(c)) {
      out.write(_vyanjan[c]);
      int j = i + 1;
      if (j < chars.length && chars[j] == _nukta) j++;
      final agla = j < chars.length ? chars[j] : '';
      if (_vyanjan.containsKey(agla) || _swar.containsKey(agla) || agla == _anusvar || agla == _chandra) {
        out.write('a');
      }
    } else if (_matra.containsKey(c)) {
      out.write(_matra[c]);
    } else if (_swar.containsKey(c)) {
      out.write(_swar[c]);
    } else if (c == _anusvar || c == _chandra) {
      out.write('n');
    } else if (c == _virama || c == _nukta) {
      // kuch nahi jodna
    } else {
      out.write(c);
    }
  }
  return out.toString();
}

/// Ek jaisi awaaz wali spelling ko ek bana deta hai.
String khojSaaf(String text) {
  var s = _hindiSeRoman(text.toLowerCase());
  s = s.replaceAll(RegExp(r'[^a-z0-9 ]+'), ' ');
  s = s
      .replaceAll('ee', 'i')
      .replaceAll('ea', 'i')
      .replaceAll('ie', 'i')
      .replaceAll('ei', 'i')
      .replaceAll('oo', 'u')
      .replaceAll('ou', 'u')
      .replaceAll('ph', 'f')
      .replaceAll('sh', 's')
      .replaceAll('chh', 'c')
      .replaceAll('ch', 'c')
      .replaceAll('ck', 'k')
      .replaceAll('kh', 'k')
      .replaceAll('gh', 'g')
      .replaceAll('dh', 'd')
      .replaceAll('th', 't')
      .replaceAll('bh', 'b')
      .replaceAll('jh', 'j')
      .replaceAll('q', 'k')
      .replaceAll('w', 'v')
      .replaceAll('z', 'j');
  // Dohre akshar ek: pizza=piza, aaloo=alu, rotti=roti
  s = s.replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m[1]!);
  return s.replaceAll(RegExp(r' +'), ' ').trim();
}

/// Bina swar ka dhaancha: burger/bargar = brgr.
String _dhaancha(String shabd) => shabd.replaceAll(RegExp(r'[aeiouyh]'), '');

/// Kitne badlav se ek shabd doosra banta hai (ulte do akshar = 1 badlav).
int _doori(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var pichhla2 = List<int>.filled(b.length + 1, 0);
  var pichhla = List<int>.generate(b.length + 1, (i) => i);
  for (int i = 1; i <= a.length; i++) {
    final abhi = List<int>.filled(b.length + 1, 0);
    abhi[0] = i;
    for (int j = 1; j <= b.length; j++) {
      final kharcha = a[i - 1] == b[j - 1] ? 0 : 1;
      var m = pichhla[j] + 1;
      if (abhi[j - 1] + 1 < m) m = abhi[j - 1] + 1;
      if (pichhla[j - 1] + kharcha < m) m = pichhla[j - 1] + kharcha;
      if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1] && pichhla2[j - 2] + 1 < m) {
        m = pichhla2[j - 2] + 1;
      }
      abhi[j] = m;
    }
    pichhla2 = pichhla;
    pichhla = abhi;
  }
  return pichhla[b.length];
}

/// Pehle se saaf kiya hua text, taaki har akshar par 3000 item dobara saaf na hon.
class KhojText {
  final String saaf;
  final List<String> shabd;
  final String binaSpace;

  KhojText._(this.saaf, this.shabd, this.binaSpace);

  factory KhojText(String text) {
    final s = khojSaaf(text);
    return KhojText._(s, s.split(' ').where((e) => e.isNotEmpty).toList(), s.replaceAll(' ', ''));
  }
}

bool _andaazaMila(String q, String shabd) {
  if (q.length < 4 || shabd.length < 3 || q[0] != shabd[0]) return false;
  final hadd = q.length >= 6 ? 2 : 1;
  if (_doori(q, shabd) <= hadd) return true;
  // Adhoora likha ho: "manchuri" -> "manchurian" ka shuru ka hissa
  if (shabd.length > q.length && _doori(q, shabd.substring(0, q.length)) <= hadd) return true;
  final dq = _dhaancha(q), ds = _dhaancha(shabd);
  return dq.length >= 3 && dq == ds;
}

int _pakkaAnk(String q, KhojText t) {
  if (t.saaf == q) return 120;
  if (t.saaf.startsWith(q)) return 110;
  if (t.shabd.contains(q)) return 100;
  if (t.shabd.any((s) => s.startsWith(q))) return 90;
  if (q.length >= 3 && t.saaf.contains(q)) return 60;
  return 0;
}

/// Naam aur category ke hisaab se ank. 0 = nahi mila. `pakkaHadd` se neeche = andaaza.
int khojAnk(KhojText query, KhojText naam, {KhojText? category}) {
  if (query.shabd.isEmpty) return 0;

  // Poora likha hua ek saath mila ("dosa plain"), ya bina space ("coldcoffee")
  final poora = _pakkaAnk(query.saaf, naam);
  if (poora > 0) return poora;
  if (query.binaSpace.length >= 4 && naam.binaSpace.contains(query.binaSpace)) return 70;

  int kul = 0;
  int sabseKam = 1000;
  for (final q in query.shabd) {
    var ank = _pakkaAnk(q, naam);
    if (ank == 0 && category != null && _pakkaAnk(q, category) > 0) ank = pakkaHadd;
    if (ank == 0 && naam.shabd.any((s) => _andaazaMila(q, s))) ank = 30;
    if (ank == 0 && category != null && category.shabd.any((s) => _andaazaMila(q, s))) ank = 20;
    if (ank == 0) return 0; // har shabd kahin na kahin milna chahiye
    kul += ank;
    if (ank < sabseKam) sabseKam = ank;
  }
  // Ek shabd bhi andaaze se mila to poora mel andaaza hi gina jaaye.
  return sabseKam < pakkaHadd ? sabseKam : kul ~/ query.shabd.length;
}
