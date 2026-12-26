import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:customer/models/cart_product_model.dart';
import 'package:customer/models/cashbackModel.dart';
import 'package:customer/models/tax_model.dart';
import 'package:customer/models/user_model.dart';
import 'package:customer/models/vendor_model.dart';

class OrderModel {
  ShippingAddress? address;
  String? status;
  String? couponId;
  String? vendorID;
  String? driverID;
  num? discount;
  String? authorID;
  String? estimatedTimeToPrepare;

  /// Dukaan ne `estimatedTimeToPrepare` KAB daala tha (7 Sep 2026).
  ///
  /// Bina iske grahak ko sirf "Preparation Time 00:35" likha dikhta tha —
  /// ghatta hua time dikhane ke liye shuruaat ka waqt chahiye. Dukaan ka app
  /// ise usi likhne mein bhar deta hai jisme status aur time jaate hain.
  ///
  /// Purane order par ye `null` hoga — tab app purana saada text hi dikhati hai.
  Timestamp? estimatedTimeSetAt;
  Timestamp? createdAt;
  Timestamp? triggerDelivery;
  List<TaxModel>? taxSetting;
  List<TaxModel>? driverDeliveryTax;
  List<TaxModel>? packagingTax;
  List<TaxModel>? platformTax;
  String? paymentMethod;
  List<CartProductModel>? products;
  String? adminCommissionType;
  VendorModel? vendor;
  String? id;
  String? adminCommission;
  String? couponCode;
  Map<String, dynamic>? specialDiscount;
  String? deliveryCharge;
  Timestamp? scheduleTime;
  String? tipAmount;
  String? notes;
  UserModel? author;
  UserModel? driver;
  bool? takeAway;
  List<dynamic>? rejectedByDrivers;
  CashbackModel? cashback;
  bool? isFreeDelivery;
  bool? isPosOrder;
  String? taxScope;
  String? platformFee;

  // ---------------------------------------------------------------------------
  // Set by the dispatch Cloud Function while an order is being offered to a
  // driver: who it is waiting on, and until when.
  //
  // The app never sets these - but it must still carry them. An order is saved
  // with .set(), which replaces the whole document, so any field the model does
  // not know about is wiped. That is exactly what used to happen here: the
  // deadline vanished, the sweeper had nothing left to time out on, and the
  // order sat on "Driver Pending" forever instead of moving to the next driver.
  //
  // Read them in, write them back untouched.
  // ---------------------------------------------------------------------------
  String? pendingDriverId;
  Timestamp? driverRequestDeadline;
  Timestamp? driverRequestedAt;

  // ---------------------------------------------------------------------------
  // Darwaze par QR se paisa aaya — sirf server likhta hai (doorQr.js).
  //
  // COD order par grahak delivery ke waqt online de de, to `doorQrPaid` lag
  // jaata hai aur `payment_method` 'UPI QR' ho jaata hai. Kamai ka hisaab
  // (earnings.js) isi nishaan se tay karta hai ki driver se us order ka cash
  // maanga jaye ya nahi.
  //
  // Isliye inka model mein hona zaroori hai — warna `.set()` par mit jaate aur
  // driver ke wallet se wo paisa ghat jaata jo uske paas aaya hi nahi tha.
  // ---------------------------------------------------------------------------
  bool? doorQrPaid;
  String? doorQrPaymentId;
  num? doorQrAmount;
  Timestamp? doorQrPaidAt;

  // ---------------------------------------------------------------------
  // Order ke waqt ka JAMA HUA hisaab.
  //
  // Pehle order par kul rakam kahin save hoti hi nahi thi — har baar
  // products, tax aur charges se dobara jodi jaati thi. Isliye agar baad
  // mein tax ya commission ki setting badal jaye, to purana order bhi
  // alag rakam dikhane lagta tha. COD order mein to kahin record hi nahi
  // hota tha ki customer se asal mein kitna maanga gaya.
  //
  // Ab ye teen cheezein order ke saath hamesha ke liye jam jaati hain.
  // Inhe kabhi dobara mat ginna — jo likha hai wahi sach hai.
  // ---------------------------------------------------------------------
  num? subTotal;      // sirf items ka jod (discount se pehle)
  num? totalTax;      // saara tax milakar
  num? totalAmount;   // customer se jitna liya gaya — ASLI RAKAM

  // 12 Dec 2026 (jaanch B1): Razorpay ki pehchaan order BANTE waqt hi likhi
  // jaati hai (refund/sweeper pakka milaan karte hain). Rules ise baad mein
  // badalne nahi dete — isliye model ise padh kar jaisa-ka-taisa lautata hai,
  // warna koi bhi poora set() ise mita deta.
  String? razorpayPaymentId;
  String? razorpayOrderId;
  String? razorpaySignature;

  OrderModel(
      {this.address,
      this.status,
      this.couponId,
      this.vendorID,
      this.driverID,
      this.discount,
      this.authorID,
      this.estimatedTimeToPrepare,
      this.estimatedTimeSetAt,
      this.createdAt,
      this.triggerDelivery,
      this.taxSetting,
      this.paymentMethod,
      this.products,
      this.adminCommissionType,
      this.vendor,
      this.id,
      this.adminCommission,
      this.couponCode,
      this.specialDiscount,
      this.deliveryCharge,
      this.scheduleTime,
      this.tipAmount,
      this.notes,
      this.author,
      this.driver,
      this.takeAway,
      this.rejectedByDrivers,
      this.cashback,
      this.isFreeDelivery,
      this.driverDeliveryTax,
      this.packagingTax,
      this.platformTax,
      this.taxScope,
      this.platformFee,
      this.subTotal,
      this.totalTax,
      this.totalAmount,
      this.isPosOrder, this.pendingDriverId, this.driverRequestDeadline, this.driverRequestedAt, this.doorQrPaid, this.doorQrPaymentId, this.doorQrAmount, this.doorQrPaidAt});

  OrderModel.fromJson(Map<String, dynamic> json) {
    address = json['address'] != null ? ShippingAddress.fromJson(json['address']) : null;
    status = json['status'];
    couponId = json['couponId'];
    vendorID = json['vendorID'];
    driverID = json['driverID'];
    discount = json['discount'];
    authorID = json['authorID'];
    estimatedTimeToPrepare = json['estimatedTimeToPrepare'];
    estimatedTimeSetAt = json['estimatedTimeSetAt'];
    createdAt = json['createdAt'];
    // Dhyan: likhte waqt naam 'triggerDelivery' hai (neeche toJson mein),
    // par yahan 'triggerDelevery' padha ja raha tha - ek 'i' ki jagah 'e'.
    // Isliye ye field kabhi mil hi nahi paati thi aur hamesha abhi ka waqt
    // laga diya jaata tha. Purane data mein galat naam ho sakta hai, isliye
    // dono padh lete hain - par likha sirf sahi naam se jaata hai.
    triggerDelivery = json['triggerDelivery'] ?? json['triggerDelevery'] ?? Timestamp.now();
    paymentMethod = json['payment_method'];
    if (json['products'] != null) {
      products = <CartProductModel>[];
      json['products'].forEach((v) {
        products!.add(CartProductModel.fromJson(v));
      });
    }
    adminCommissionType = json['adminCommissionType'];
    vendor = json['vendor'] != null ? VendorModel.fromJson(json['vendor']) : null;
    id = json['id'];
    adminCommission = json['adminCommission'];
    couponCode = json['couponCode'];
    specialDiscount = json['specialDiscount'];
    deliveryCharge = json['deliveryCharge'].toString().isEmpty ? "0.0" : json['deliveryCharge'] ?? '0.0';
    scheduleTime = json['scheduleTime'];
    tipAmount = json['tip_amount'].toString().isEmpty ? "0.0" : json['tip_amount'] ?? "0.0";
    notes = json['notes'];
    author = json['author'] != null ? UserModel.fromJson(json['author']) : null;
    driver = json['driver'] != null ? UserModel.fromJson(json['driver']) : null;
    takeAway = json['takeAway'];
    rejectedByDrivers = json['rejectedByDrivers'] ?? [];
    cashback = json['cashback'] != null ? CashbackModel.fromJson(json['cashback']) : null;
    isFreeDelivery = json['isFreeDelivery'] ?? false;
    if (json['taxSetting'] != null) {
      taxSetting = <TaxModel>[];
      json['taxSetting'].forEach((v) {
        taxSetting!.add(TaxModel.fromJson(v));
      });
    }
    if (json['platformTax'] != null) {
      platformTax = <TaxModel>[];
      json['platformTax'].forEach((v) {
        platformTax!.add(TaxModel.fromJson(v));
      });
    }
    if (json['packagingTax'] != null) {
      packagingTax = <TaxModel>[];
      json['packagingTax'].forEach((v) {
        packagingTax!.add(TaxModel.fromJson(v));
      });
    }

    if (json['driverDeliveryTax'] != null) {
      driverDeliveryTax = <TaxModel>[];
      json['driverDeliveryTax'].forEach((v) {
        driverDeliveryTax!.add(TaxModel.fromJson(v));
      });
    }
    taxScope = json['taxScope'];
    platformFee = json['platformFee'];
    isPosOrder = json['isPosOrder'] ?? false;
    pendingDriverId = json['pendingDriverId'];
    driverRequestDeadline = json['driverRequestDeadline'];
    driverRequestedAt = json['driverRequestedAt'];
    doorQrPaid = json['doorQrPaid'] ?? false;
    doorQrPaymentId = json['doorQrPaymentId'];
    doorQrAmount = json['doorQrAmount'];
    doorQrPaidAt = json['doorQrPaidAt'];

    // Purane order (is badlav se pehle wale) mein ye fields nahi honge,
    // isliye null aayega. Aise order ka total dobara jodna hi padega.
    subTotal = json['subTotal'];
    totalTax = json['totalTax'];
    totalAmount = json['totalAmount'];
    razorpayPaymentId = json['razorpay_payment_id']?.toString();
    razorpayOrderId = json['razorpay_order_id']?.toString();
    razorpaySignature = json['razorpay_signature']?.toString();
  }

  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    if (address != null) {
      data['address'] = address!.toJson();
    }
    data['status'] = status;
    data['couponId'] = couponId;
    data['vendorID'] = vendorID;
    data['driverID'] = driverID;
    data['discount'] = discount;
    data['authorID'] = authorID;
    data['estimatedTimeToPrepare'] = estimatedTimeToPrepare;
    data['estimatedTimeSetAt'] = estimatedTimeSetAt;
    data['createdAt'] = createdAt;
    data['triggerDelivery'] = triggerDelivery;
    data['payment_method'] = paymentMethod;
    if (products != null) {
      data['products'] = products!.map((v) => v.toJson()).toList();
    }
    data['adminCommissionType'] = adminCommissionType;
    if (vendor != null) {
      data['vendor'] = vendor!.toJson();
    }
    data['id'] = id;
    data['adminCommission'] = adminCommission;
    data['couponCode'] = couponCode;
    data['specialDiscount'] = specialDiscount;
    data['deliveryCharge'] = deliveryCharge;
    data['scheduleTime'] = scheduleTime;
    data['tip_amount'] = tipAmount;
    data['notes'] = notes;
    if (author != null) {
      data['author'] = author!.toJson();
    }
    if (driver != null) {
      data['driver'] = driver!.toJson();
    }
    data['takeAway'] = takeAway;
    data['rejectedByDrivers'] = rejectedByDrivers;
    data['cashback'] = cashback?.toJson();
    data['isFreeDelivery'] = isFreeDelivery ?? false;
    if (taxSetting != null) {
      data['taxSetting'] = taxSetting!.map((v) => v.toJson()).toList();
    }
    if (platformTax != null) {
      data['platformTax'] = platformTax!.map((v) => v.toJson()).toList();
    }
    if (packagingTax != null) {
      data['packagingTax'] = packagingTax!.map((v) => v.toJson()).toList();
    }
    if (driverDeliveryTax != null) {
      data['driverDeliveryTax'] = driverDeliveryTax!.map((v) => v.toJson()).toList();
    }
    data['taxScope'] = taxScope;
    data['platformFee'] = platformFee;
    data['isPosOrder'] = isPosOrder ?? false;
    // Only written when the server put them there, so an ordinary save never
    // adds an empty key to every order.
    if (pendingDriverId != null) {
      data['pendingDriverId'] = pendingDriverId;
    }
    if (driverRequestDeadline != null) {
      data['driverRequestDeadline'] = driverRequestDeadline;
    }
    if (driverRequestedAt != null) {
      data['driverRequestedAt'] = driverRequestedAt;
    }
    if (doorQrPaid == true) {
      data['doorQrPaid'] = true;
      data['doorQrPaymentId'] = doorQrPaymentId;
      data['doorQrAmount'] = doorQrAmount;
      data['doorQrPaidAt'] = doorQrPaidAt;
    }
    data['subTotal'] = subTotal;
    data['totalTax'] = totalTax;
    data['totalAmount'] = totalAmount;
    // Sirf tab jab ho — COD/wallet order par khaali key nahi jaati.
    if (razorpayPaymentId != null) data['razorpay_payment_id'] = razorpayPaymentId;
    if (razorpayOrderId != null) data['razorpay_order_id'] = razorpayOrderId;
    if (razorpaySignature != null) data['razorpay_signature'] = razorpaySignature;
    return data;
  }
}
