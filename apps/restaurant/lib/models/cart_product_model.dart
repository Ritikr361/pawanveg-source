import 'dart:convert';
import 'package:restaurant/models/tax_model.dart';

/// Firestore se aayi value ko text mein badlo (null ho to null hi rehne do)
String? _asText(dynamic v) => v?.toString();

/// Firestore se aayi value ko poore number mein badlo.
///
/// Number aaye to seedha, text aaye ("2" ya "2.0") to usse nikaal lo,
/// aur kuch bhi samajh na aaye to null — taaki app girne ke bajaye bas
/// ye ek jaankari chhod de.
int? _asNumber(dynamic v) {
  if (v == null) return null;
  if (v is int) return v;
  if (v is num) return v.toInt();
  return double.tryParse(v.toString())?.toInt();
}

class CartProductModel {
  String? id;
  String? categoryId;
  String? name;
  String? photo;
  String? price;
  String? discountPrice;
  String? vendorID;
  int? quantity;
  String? extrasPrice;
  List<dynamic>? extras;
  VariantInfo? variantInfo;
  List<TaxModel>? taxSetting;

  CartProductModel({this.id, this.categoryId, this.name, this.photo, this.price, this.discountPrice, this.vendorID, this.quantity, this.extrasPrice, this.variantInfo, this.extras, this.taxSetting});

  CartProductModel.fromJson(Map<String, dynamic> json) {
    id = json['id'];
    categoryId = json['category_id'];
    name = json['name'];
    photo = json['photo'];
    // Ye teeno jaan-boojh kar "jo bhi aaye, sambhal lo" wale tareeke se
    // padhe jaate hain.
    //
    // Wajah: Firestore mein type ki koi rok nahi hai. Panel, app, POS aur
    // purana data — sab alag-alag tarike se likh chuke hain. Kabhi quantity
    // number hoti hai to kabhi text ("2"). Pehle yahan seedha assign hota
    // tha, aur ek bhi aisa order aane par "type 'String' is not a subtype
    // of type 'int?'" aa jaata tha — jisse DUKAAN KI POORI ORDER LIST
    // gayab ho jaati thi (ek order ki galti, aur ek bhi order nahi dikhta).
    price = _asText(json['price']) ?? "0.0";
    discountPrice = _asText(json['discountPrice']) ?? "0.0";
    vendorID = json['vendorID']?.toString();
    quantity = _asNumber(json['quantity']);
    extrasPrice = _asText(json['extras_price']);

    extras = json['extras'] == "null" || json['extras'] == null
        ? null
        : "String" == json['extras'].runtimeType.toString()
            ? List<dynamic>.from(jsonDecode(json['extras']))
            : List<dynamic>.from(json['extras']);

    variantInfo = json['variant_info'] == "null" || json['variant_info'] == null
        ? null
        : "String" == json['variant_info'].runtimeType.toString()
            ? VariantInfo.fromJson(jsonDecode(json['variant_info']))
            : VariantInfo.fromJson(json['variant_info']);

    taxSetting = json['taxSetting'] == null
        ? []
        : json['taxSetting'] is String
            ? (jsonDecode(json['taxSetting']) as List).map((e) => TaxModel.fromJson(e)).toList()
            : json['taxSetting'] is List
                ? (json['taxSetting'] as List).map((e) => TaxModel.fromJson(e)).toList()
                : [];
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['category_id'] = categoryId;
    data['name'] = name;
    data['photo'] = photo;
    data['price'] = price;
    data['discountPrice'] = discountPrice;
    data['vendorID'] = vendorID;
    data['quantity'] = quantity;
    data['extras_price'] = extrasPrice;
    data['extras'] = extras;
    if (variantInfo != null) {
      data['variant_info'] = variantInfo?.toJson(); // Handle null value
    }
    // ✅ Convert List<Map> to String
    data['taxSetting'] = taxSetting == null ? [] : taxSetting!.map((e) => e.toJson()).toList();
    return data;
  }
}

class VariantInfo {
  String? variantId;
  String? variantPrice;
  String? variantSku;
  String? variantImage;
  Map<String, dynamic>? variantOptions;

  VariantInfo({this.variantId, this.variantPrice, this.variantSku, this.variantImage, this.variantOptions});

  VariantInfo.fromJson(Map<String, dynamic> json) {
    variantId = json['variant_id'] ?? '';
    variantPrice = json['variant_price'].toString();
    variantSku = json['variant_sku'] ?? '';
    variantImage = json['variant_image'] ?? '';
    variantOptions = json['variant_options'] ?? {};
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['variant_id'] = variantId;
    data['variant_price'] = variantPrice;
    data['variant_sku'] = variantSku;
    data['variant_image'] = variantImage;
    data['variant_options'] = variantOptions;
    return data;
  }
}
