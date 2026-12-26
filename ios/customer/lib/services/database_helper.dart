import 'dart:convert';
import 'dart:developer';

import 'package:customer/constant/constant.dart';
import 'package:customer/models/cart_product_model.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('cart.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    try {
      return await openDatabase(
        path,
        version: 2,
        onCreate: _createDB,
        onUpgrade: _upgradeDB,
      );
    } catch (e) {
      // `cart.db` ki FILE hi toot gayi ho to `openDatabase` yahin fail ho jaata
      // hai — aur tab `onUpgrade` wala DROP TABLE tak baat pahunchti hi nahi.
      // Aisi haalat mein grahak ki cart hamesha ke liye atak jaati thi aur
      // theek karne ka ek hi tarika bachta tha: app uninstall karke dobara
      // install karna. 25 Aug 2026 ko grahak (+91 7610797120) ke saath yahi
      // hua, aur office ke phone par bhi.
      //
      // 1,500 grahakon ko "uninstall karke install karo" nahi kaha ja sakta,
      // isliye ab app khud hi tooti hui file mita kar nayi bana leta hai.
      // Nuksaan sirf itna: us grahak ki cart ek baar khaali ho jayegi — jo
      // waise bhi khuli hi nahi rahi thi.
      log("cart.db khul hi nahi rahi, nayi bana rahe hain :: $e");
      try {
        await deleteDatabase(path);
      } catch (e2) {
        log("purani cart.db mit bhi nahi rahi :: $e2");
      }
      return await openDatabase(
        path,
        version: 2,
        onCreate: _createDB,
        onUpgrade: _upgradeDB,
      );
    }
  }

  Future _createDB(Database db, int version) async {
    const idType = 'TEXT PRIMARY KEY';
    const textType = 'TEXT NOT NULL';
    const intType = 'INTEGER NOT NULL';

    await db.execute('''
    CREATE TABLE cart_products (
      id $idType,
      category_id $textType,
      name $textType,
      photo $textType,
      price $textType,
      discountPrice $textType,
      vendorID $textType,
      quantity $intType,
      extras_price $textType,
      extras $textType,
      variant_info TEXT,
      taxSetting TEXT
    )
    ''');
    print('Table cart_products created'); // Debugging
  }

  // v1 mein `id` par PRIMARY KEY thi hi nahi (line comment mein padi thi),
  // isliye `ConflictAlgorithm.replace` ke paas takrane ke liye kuch tha hi
  // nahi aur har insert ek NAYI row jod deta tha. Table dobara banane se
  // purani duplicate/bachi hui rows bhi saaf ho jaati hain.
  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('DROP TABLE IF EXISTS cart_products');
      await _createDB(db, newVersion);
    }
  }

  Future<void> insertCartProduct(CartProductModel product) async {
    log(product.toJson().toString());
    final db = await instance.database;
    await db.insert(
      'cart_products',
      product.toJson()
        ..['variant_info'] = jsonEncode(product.variantInfo)
        ..['extras'] = jsonEncode(product.extras)
        ..['taxSetting'] = jsonEncode(product.taxSetting),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<CartProductModel>> fetchCartProducts() async {
    final db = await instance.database;
    final maps = await db.query('cart_products');
    return List.generate(maps.length, (i) {
      return CartProductModel.fromJson(maps[i]);
    });
  }

  Future<void> updateCartProduct(CartProductModel product) async {
    final db = await instance.database;

    final Map<String, dynamic> data = {
      'id': product.id,
      'category_id': product.categoryId,
      'name': product.name,
      'photo': product.photo,
      'price': product.price,
      'discountPrice': product.discountPrice,
      'vendorID': product.vendorID,
      'quantity': product.quantity,
      'extras_price': product.extrasPrice,
      'variant_info': jsonEncode(product.variantInfo ?? {}),
      'extras': jsonEncode(product.extras ?? []),
      'taxSetting': jsonEncode(product.taxSetting ?? []),
    };

    await db.update(
      'cart_products',
      data,
      where: 'id = ?',
      whereArgs: [product.id],
    );
  }

  Future<void> deleteCartProduct(String id) async {
    final db = await instance.database;
    await db.delete(
      'cart_products',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future close() async {
    final db = await instance.database;
    db.close();
  }

  Future<void> deleteAllCartProducts() async {
    final db = await database;
    cartItem.clear();
    await db.delete('cart_products');
  }
}
