import 'package:customer/utils/khoj_engine.dart';
import 'package:flutter_test/flutter_test.dart';

// Asli shikayat ke mamle: live menu par inme se kai spelling 0 result deti thi.
int ank(String q, String naam, {String? cat}) =>
    khojAnk(KhojText(q), KhojText(naam), category: cat == null ? null : KhojText(cat));

void main() {
  group('galat spelling par bhi mile', () {
    final mamle = {
      'panir': 'Paneer Tikka',
      'paner': 'Paneer Tikka',
      'pneer': 'Paneer Tikka',
      'panner': 'Paneer Tikka',
      'sendwich': 'Veg Sandwich',
      'sandwitch': 'Veg Sandwich',
      'bargar': 'Veg Burger',
      'burgar': 'Veg Burger',
      'manchurain': 'Veg Manchurian',
      'manchuriyan': 'Veg Manchurian',
      'chowmin': 'Veg Chowmein',
      'chaumin': 'Veg Chowmein',
      'biriyani': 'Veg Biryani',
      'piza': 'Cheese Pizza',
      'daal': 'Dal Fry',
      'dhosa': 'Masala Dosa',
      'parantha': 'Aloo Paratha',
    };
    mamle.forEach((q, naam) {
      test('$q -> $naam', () => expect(ank(q, naam), greaterThan(0)));
    });
  });

  group('Hindi se bhi mile', () {
    final mamle = {
      'पनीर': 'Paneer Tikka',
      'पिज़्ज़ा': 'Cheese Pizza',
      'दाल': 'Dal Fry',
      'थाली': 'Special Thali',
      'रोटी': 'Tandoori Roti',
      'बर्गर': 'Veg Burger',
      'मंचूरियन': 'Veg Manchurian',
      'सैंडविच': 'Veg Sandwich',
    };
    mamle.forEach((q, naam) {
      test('$q -> $naam', () => expect(ank(q, naam), greaterThan(0)));
    });
  });

  test('category se mile, par naam se neeche', () {
    expect(ank('thali', 'Mini Special', cat: 'Thali'), pakkaHadd);
    expect(ank('thali', 'Special Thali', cat: 'Main'), greaterThan(pakkaHadd));
  });

  test('sahi spelling pakka mel, galat spelling andaaza', () {
    expect(ank('paneer', 'Paneer Tikka'), greaterThanOrEqualTo(pakkaHadd));
    expect(ank('panir', 'Paneer Tikka'), greaterThanOrEqualTo(pakkaHadd)); // awaaz ek
    expect(ank('bargar', 'Veg Burger'), lessThan(pakkaHadd));
  });

  test('kram: poora naam > shuru > shabd > beech', () {
    expect(ank('dosa', 'Dosa'), greaterThan(ank('dosa', 'Dosa Plain')));
    expect(ank('dosa', 'Dosa Plain'), greaterThan(ank('dosa', 'Masala Dosa')));
    expect(ank('man', 'Veg Manchurian'), greaterThan(ank('man', 'Roman Roti')));
  });

  test('kai shabd kisi bhi kram mein, sab milne chahiye', () {
    expect(ank('pizza paneer', 'Paneer Pizza'), greaterThan(0));
    expect(ank('paneer burger', 'Paneer Pizza'), 0);
    expect(ank('coldcoffee', 'Cold Coffee'), greaterThan(0));
  });

  test('galat cheez na mile', () {
    expect(ank('pizza', 'Veg Burger'), 0);
    expect(ank('dal', 'Paneer Tikka'), 0);
    expect(ank('xyz', 'Paneer Tikka'), 0);
    expect(ank('', 'Paneer Tikka'), 0);
    expect(ank('dal', 'Dil Khush'), 0); // chhote shabd par andaaza nahi
  });

  test('pasta aur pista pakka mel nahi', () {
    expect(ank('pasta', 'Pista Shake'), lessThan(pakkaHadd));
  });
}
