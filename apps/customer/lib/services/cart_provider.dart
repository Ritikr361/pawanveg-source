import 'dart:async';
import 'dart:developer';

import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/models/cart_product_model.dart';
import 'package:customer/services/database_helper.dart';
import 'package:customer/themes/custom_dialog_box.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';

class CartProvider with ChangeNotifier {
  final _cartStreamController = StreamController<List<CartProductModel>>.broadcast();
  List<CartProductModel> _cartItems = [];

  Stream<List<CartProductModel>> get cartStream => _cartStreamController.stream;

  CartProvider() {
    _initCart();
  }

  Future<void> _initCart() async {
    _cartItems = await DatabaseHelper.instance.fetchCartProducts();
    _cartStreamController.sink.add(_cartItems);
  }

  Future<void> addToCart(BuildContext context, CartProductModel product, int quantity) async {
    _cartItems = await DatabaseHelper.instance.fetchCartProducts();
    if ((_cartItems.where((item) => item.id == product.id)).isNotEmpty) {
      var index = _cartItems.indexWhere((item) => item.id == product.id);
      _cartItems[index].quantity = quantity;
      if (product.extras != null || product.extras!.isNotEmpty) {
        _cartItems[index].extras = product.extras;
        _cartItems[index].extrasPrice = product.extrasPrice;
      } else {
        _cartItems[index].extras = [];
        _cartItems[index].extrasPrice = "0";
      }
      await DatabaseHelper.instance.updateCartProduct(_cartItems[index]);
    } else {
      if (_cartItems.isEmpty || _cartItems.where((item) => item.vendorID == product.vendorID).isNotEmpty) {
        await _nayaSaamanDaalo(product, quantity);
      } else {
        showDialog(
            context: context,
            builder: (BuildContext dialogContext) {
              return CustomDialogBox(
                title: "Alert",
                descriptions: "Your cart already contains items from another restaurant. Would you like to replace them with items from this restaurant instead?",
                positiveString: "Add",
                negativeString: "Cancel",
                positiveClick: () async {
                  // Pehle dialog band karo, PHIR purani cart ke poori tarah saaf
                  // hone ka intezaar karo. Pehle `deleteAllCartProducts()` aur
                  // `addToCart()` dono bina `await` ke chalte the — dono ek doosre
                  // se daud lagate the: kaun baad mein khatam hua, uspar tay hota
                  // tha ki abhi-abhi daala hua saaman mit jaye, ya purani rows
                  // bachi rahein aur dialog dobara aaye.
                  Get.back();
                  cartItem.clear();
                  _cartItems.clear();
                  await DatabaseHelper.instance.deleteAllCartProducts();
                  await _nayaSaamanDaalo(product, quantity);
                  await _initCart();
                },
                negativeClick: () {
                  Get.back();
                },
                img: null,
              );
            });
      }
    }
    _initCart();
  }

  // Naya saaman daalne ki EK hi jagah. Alag isliye kiya taaki cart badalne wale
  // raste ko `BuildContext` async gap ke aar-paar le jaana na pade.
  Future<void> _nayaSaamanDaalo(CartProductModel product, int quantity) async {
    product.quantity = quantity;

    // Pehle DATABASE, uske baad screen wali list. Pehle ulta tha — saaman
    // memory ki list mein jud jaata tha aur `insertCartProduct` ke fail hone par
    // (jaise kisi column ka NOT NULL toot gaya) dukaan ke page par to "1 items"
    // dikhta rehta tha, par cart.db mein kuch hota hi nahi tha — aur cart
    // kholne par "Item Not available" aata tha. Ab jo save nahi hua, wo dikhega
    // bhi nahi.
    try {
      await DatabaseHelper.instance.insertCartProduct(product);
    } catch (e) {
      log("===> cart insert FAIL: $e");
      ShowToastDialog.showToast("Could not add this item to the cart. Please try again.");
      return;
    }
    _cartItems.add(product);
    cartItem.add(product);
    log("===> insert");
  }

  Future<void> removeFromCart(CartProductModel product, int quantity) async {
    _cartItems = await DatabaseHelper.instance.fetchCartProducts();
    var index = _cartItems.indexWhere((item) => item.id == product.id);
    if (index >= 0) {
      _cartItems[index].quantity = quantity;
      if (_cartItems[index].quantity == 0) {
        await DatabaseHelper.instance.deleteCartProduct(product.id!);
        _cartItems.removeAt(index);
        // `index` DATABASE wali list (`_cartItems`) se nikla hai, isliye use
        // seedha screen wali list (`cartItem`) par lagana galat tha. Dono ka
        // kram hamesha ek nahi hota — `ConflictAlgorithm.replace` row ko mita
        // kar dobara daalta hai, jisse wo database mein AAKHIR mein chali jaati
        // hai jabki screen wali list mein apni purani jagah par rehti hai.
        // Us haalat mein `removeAt(index)` ya to GALAT item hataata tha, ya
        // `cartItem` chhoti hui to RangeError se app crash kar jaati thi.
        cartItem.removeWhere((e) => e.id == product.id);
      } else {
        await DatabaseHelper.instance.updateCartProduct(_cartItems[index]);
      }
    }
    _initCart();
  }

  Future<void> clearDatabase() async {
    // Ye sirf memory ki list saaf karta tha; rows `cart.db` mein padi rehti thi.
    // Wahi bachi hui rows baad mein "items from another restaurant" wala dialog
    // le aati thi, jabki screen par cart khaali dikh rahi hoti thi.
    await DatabaseHelper.instance.deleteAllCartProducts();
    _cartItems.clear();
    cartItem.clear();
    _cartStreamController.sink.add(_cartItems);
  }
}
