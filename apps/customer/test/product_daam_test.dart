import 'package:customer/models/product_model.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> item(dynamic dis, {List variants = const []}) => {
      'name': 'Palak',
      'price': '20',
      'disPrice': dis,
      'item_attribute': {'attributes': [], 'variants': variants},
    };

void main() {
  test('khaali chhoot aur khaali variant: asli daam, koi error nahi', () {
    for (final d in ['', null, ' ', 'abc']) {
      final p = ProductModel.fromJson(item(d));
      expect(p.itemAttribute, isNull);
      expect(double.parse(p.disPrice.toString()), 0);
      expect(p.price, '20');
    }
  });
  test('asli chhoot waisi hi rahe', () {
    expect(ProductModel.fromJson(item('40')).disPrice, '40');
    expect(double.parse(ProductModel.fromJson(item(40)).disPrice.toString()), 40);
  });
  test('asli variant bana rahe', () {
    final p = ProductModel.fromJson(item('0', variants: [
      {'variant_id': '1', 'variant_sku': 'Half', 'variant_price': '90'}
    ]));
    expect(p.itemAttribute!.variants!.length, 1);
  });
}
