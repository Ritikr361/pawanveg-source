import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:driver/constant/collection_name.dart';
import 'package:driver/models/order_model.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

const String _qrRegion = 'asia-south1';

HttpsCallable _qrFn(String name) =>
    FirebaseFunctions.instanceFor(region: _qrRegion).httpsCallable(name);

// ============================================================================
//  QR PEHLE SE BANA LO
// ----------------------------------------------------------------------------
//  Pehle QR tab banna shuru hota tha jab driver button dabata tha — aur driver
//  grahak ke saamne khada 10-15 second dekhta rehta tha. Us der ki teen wajah:
//
//    1. Cloud Function "so raha" hota hai (cold start) — sabse bada hissa
//    2. Razorpay se QR banwana
//    3. Razorpay ke server se QR ki tasveer utarna (kamzor 4G par sabse bura)
//
//  Teeno kaam ab UDHAR ho jaate hain jab driver delivery wali screen kholta
//  hai — yaani grahak tak pahunchne se pehle. Button dabate waqt QR pehle se
//  taiyaar rakha hota hai, screen turant khulti hai.
//
//  Kuch bigad jaye (net na ho, prewarm fail ho) to purana rasta jyon ka tyon
//  chalta hai — bas thoda intezaar hota hai. Yaani ye sirf tez karta hai, kaam
//  kisi haal mein rukta nahi.
//
//  Suraksha par koi asar nahi: rakam ab bhi server hi nikalta hai aur QR
//  single-use hai. Jo QR kabhi istemaal na ho wo apne aap band ho jaata hai,
//  aur QR banane ka Razorpay koi paisa nahi leta.
// ============================================================================
class DoorQrPrewarm {
  static String? _orderId;
  static Map<String, dynamic>? _taiyaar;
  static Future<void>? _chalRaha;

  /// Delivery screen khulte hi background mein bulao. Iska jawab koi nahi
  /// dekhta — fail ho to chup-chaap chhod dete hain.
  static void shuruKaro(String? orderId) {
    if (orderId == null || orderId.isEmpty) return;

    // Usi order ka kaam pehle se chal raha ya ho chuka hai to dobara nahi.
    if (_orderId == orderId && (_chalRaha != null || _taiyaar != null)) return;

    _orderId = orderId;
    _taiyaar = null;
    _chalRaha = _banao(orderId).whenComplete(() => _chalRaha = null);
  }

  static Future<void> _banao(String orderId) async {
    try {
      final result = await _qrFn('doorQrCreate')
          .call<Map<String, dynamic>>({'orderId': orderId});
      final data = Map<String, dynamic>.from(result.data);

      // Jis order ke liye chala tha wo screen band ho chuki ho to phenk do.
      if (_orderId != orderId) return;
      _taiyaar = data;

      // Tasveer bhi abhi utaar lo, warna screen khulne par phir rukna padega.
      // Ye Flutter ke apne image cache mein chali jaati hai — wahin se
      // `Image.network` bina net ke turant utha leta hai.
      final url = (data['imageUrl'] ?? '').toString();
      if (url.isNotEmpty) {
        await _tasveerUtaaro(url).timeout(const Duration(seconds: 20));
      }
    } catch (_) {
      // Chup. Button dabane par purana rasta khud kaam kar lega.
      if (_orderId == orderId) _taiyaar = null;
    }
  }

  /// Tasveer utar kar Flutter ke image cache mein daal do, aur utarne tak
  /// ruko. (`precacheImage` ke liye BuildContext chahiye hota hai, jo yahan
  /// background mein hai hi nahi — isliye seedha ImageStream se kaam lete
  /// hain. Cache dono ka ek hi hai.)
  static Future<void> _tasveerUtaaro(String url) {
    final poora = Completer<void>();
    final dhaara = NetworkImage(url).resolve(ImageConfiguration.empty);

    late ImageStreamListener sunne;
    void khatam() {
      dhaara.removeListener(sunne);
      if (!poora.isCompleted) poora.complete();
    }

    // Na utar paye to bhi rukna nahi — screen khud dobara koshish karegi.
    sunne = ImageStreamListener((_, __) => khatam(), onError: (_, __) => khatam());
    dhaara.addListener(sunne);

    return poora.future;
  }

  /// Prewarm abhi chal raha ho to uske khatam hone ka intezaar karo.
  ///
  /// 24 Aug 2026 — ek hi order ke DO QR ban jaate the, ek hi second mein.
  /// Wajah: `lo()` tab tak `null` deta hai jab tak prewarm ka jawab nahi aata.
  /// Driver ne button jaldi daba diya to `createQr()` ko kuch mila hi nahi aur
  /// usne `doorQrCreate` dobara bula liya — jabki pehli call abhi chal rahi
  /// thi. Server par "purana QR ho to wahi lauta do" wali jaanch hai, par wo
  /// yahan bekaar ho jaati hai: dono call ek saath dekhti hain "koi QR nahi
  /// hai" aur dono bana deti hain.
  ///
  /// Nateeja: ek QR par paisa aa jaata tha aur doosra 30 minute tak ZINDA
  /// pada rehta tha. Koi use scan kar leta to grahak ka paisa DOBARA kat
  /// jaata, aur wo kisi order se juda bhi nahi hota.
  ///
  /// Isliye ab pehle ruk kar dekhte hain. Prewarm atak jaye to 8 second se
  /// zyada nahi rukte — driver darwaze par khada hai.
  static Future<void> ruko(String? orderId) async {
    if (orderId == null || _orderId != orderId) return;
    final chal = _chalRaha;
    if (chal == null) return;
    try {
      await chal.timeout(const Duration(seconds: 8));
    } catch (_) {
      // Atak gaya ya fail hua — neeche wala purana rasta khud sambhal lega.
    }
  }

  /// Screen khulte waqt: taiyaar QR mila to turant, warna `null`.
  ///
  /// Jo QR khatam hone wale hain unhe nahi dete — grahak scan karta rehta aur
  /// kuch na hota. Ek minute se kam bacha ho to naya hi banega.
  static Map<String, dynamic>? lo(String? orderId) {
    if (orderId == null || _orderId != orderId) return null;

    final data = _taiyaar;
    if (data == null) return null;

    final closeBy = int.tryParse((data['closeBy'] ?? 0).toString()) ?? 0;
    if (closeBy * 1000 < DateTime.now().millisecondsSinceEpoch + 60 * 1000) {
      _taiyaar = null;
      return null;
    }
    return data;
  }

  /// Paisa aa gaya, ya QR band ho gaya — ab is copy ka koi kaam nahi.
  static void bhoolJao(String? orderId) {
    if (orderId == null || _orderId == orderId) {
      _orderId = null;
      _taiyaar = null;
    }
  }
}

/// COD order ka paisa darwaze par QR se lena.
///
/// Poora faisla server ka hai — ye controller sirf dikhata hai. App khud kabhi
/// "paisa aa gaya" nahi likh sakta (`door_payments` par likhne ka haq kisi app
/// ko nahi hai), isliye yahan ka koi bhi bug paise ka nuksaan nahi kar sakta.
///
/// Paisa aane ki khabar TEEN raston se aati hai:
///
///   1. Order ko sunna — webhook paisa aate hi order par `doorQrPaid` likhta
///      hai, aur order padhne ka haq driver ke paas pehle se hai. Yahi sabse
///      tez rasta hai, tick turant lag jaata hai.
///   2. `door_payments/<qrId>` ko sunna — agar Firestore ke niyam ijaazat dein.
///   3. Har 2 second `doorQrCheck` — ye Razorpay se khud poochta hai.
///
/// Teen isliye ki webhook Razorpay ke dashboard par set karna padta hai. Wo set
/// na ho, ya der se aaye, tab bhi driver darwaze par atkega nahi.
class DoorQrController extends GetxController {
  /// Shuru mein tez poochho — grahak abhi-abhi paisa de raha hai.
  static const Duration _pollTez = Duration(seconds: 2);

  /// Do minute baad dheema. Itni der mein paisa aa hi jaata hai; uske baad
  /// driver aam taur par cash le chuka hota hai.
  static const Duration _pollDheema = Duration(seconds: 5);
  static const Duration _tezKitniDer = Duration(minutes: 2);

  Rx<OrderModel> orderModel = OrderModel().obs;

  RxString qrId = ''.obs;
  RxString imageUrl = ''.obs;
  RxDouble amount = 0.0.obs;

  /// creating | showing | paid | expired | failed
  RxString status = 'creating'.obs;
  RxString errorText = ''.obs;
  RxBool isClosing = false.obs;

  /// Razorpay ki tasveer ek poora poster hai (logo, "Powered by Razorpay",
  /// dukaan ka naam) — usme asli QR sirf beech ka chhota sa chaukor hota hai.
  /// Isliye hum poster ko kaat kar sirf QR bada dikhate hain.
  ///
  /// Ye switch us kaatne ko band kar deta hai. Zaroorat sirf tab padegi jab
  /// Razorpay kabhi poster ka naqsha badal de aur kata hua hissa galat aane
  /// lage — tab driver "Poora poster dekho" daba kar kaam chala sakta hai.
  RxBool posterPura = false.obs;

  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _watch;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _orderWatch;
  Timer? _poll;
  DateTime? _dikhayaTab;

  @override
  void onInit() {
    final dynamic args = Get.arguments;
    if (args != null && args['orderModel'] != null) {
      orderModel.value = args['orderModel'];
    }
    super.onInit();
    createQr();
  }

  @override
  void onClose() {
    _stopWatching();
    super.onClose();
  }

  void _stopWatching() {
    _watch?.cancel();
    _watch = null;
    _orderWatch?.cancel();
    _orderWatch = null;
    _poll?.cancel();
    _poll = null;
  }

  HttpsCallable _fn(String name) => _qrFn(name);

  // ---------------------------------------------------------------------------
  //  QR banao
  //
  //  Rakam yahan se BHEJI NAHI JAATI. Server order dekh kar khud nikalta hai —
  //  warna badla hua APK ₹500 ke order ka ₹1 wala QR bana leta.
  // ---------------------------------------------------------------------------
  Future<void> createQr() async {
    status.value = 'creating';
    errorText.value = '';

    // ---- Pehle se taiyaar QR ----
    //
    // Delivery screen khulte hi background mein ban chuka hota hai. Mil gaya
    // to yahan ek bhi second nahi lagta.
    //
    // Pehle `ruko()` — wo call abhi chal rahi ho to uska jawab aane do. Bina
    // ruke poochhne se dono call ek saath chal jaati thi aur DO QR ban jaate
    // the (poori baat `DoorQrPrewarm.ruko` par likhi hai).
    await DoorQrPrewarm.ruko(orderModel.value.id);
    final pehleSe = DoorQrPrewarm.lo(orderModel.value.id);
    if (pehleSe != null && _lagao(pehleSe)) return;

    try {
      final result = await _fn('doorQrCreate').call<Map<String, dynamic>>({
        'orderId': orderModel.value.id,
      });

      if (_lagao(Map<String, dynamic>.from(result.data))) return;

      status.value = 'failed';
      errorText.value = 'QR nahi ban paya. Cash le lijiye.';
    } on FirebaseFunctionsException catch (e) {
      // Server saaf wajah bhejta hai (COD nahi hai, order aapka nahi hai,
      // rakam likhi nahi hai). Wahi dikhana chahiye — driver darwaze par khada
      // hai, use pata hona chahiye ki cash lena hai.
      status.value = 'failed';
      errorText.value = e.message ?? 'QR nahi ban paya. Cash le lijiye.';
    } catch (e) {
      status.value = 'failed';
      errorText.value = 'QR nahi ban paya. Cash le lijiye.';
    }
  }

  /// Server ka jawab screen par laga do. Adhoora ho to `false`.
  bool _lagao(Map<String, dynamic> data) {
    final id = (data['qrId'] ?? '').toString();
    final url = (data['imageUrl'] ?? '').toString();
    if (id.isEmpty || url.isEmpty) return false;

    qrId.value = id;
    imageUrl.value = url;
    amount.value = double.tryParse((data['amount'] ?? 0).toString()) ?? 0;

    status.value = 'showing';
    _dikhayaTab = DateTime.now();
    _startWatching();
    return true;
  }

  void _startWatching() {
    _stopWatching();

    // ---- 1. Order ko suno — sabse tez ----
    //
    // Webhook paisa aate hi order par `doorQrPaid: true` likh deta hai, aur
    // order padhne ka haq driver ke paas pehle se hai. Isliye tick turant lag
    // jaata hai, agli poochh ka intezaar nahi karna padta.
    final orderId = orderModel.value.id;
    if (orderId != null && orderId.isNotEmpty) {
      _orderWatch = FirebaseFirestore.instance
          .collection(CollectionName.restaurantOrders)
          .doc(orderId)
          .snapshots()
          .listen((snap) {
        final data = snap.data();
        if (data != null && data['doorQrPaid'] == true) {
          // Webhook ne teeno cheezein ek saath likhi hain, isliye yahan parchi
          // ka number aur samay dono mil jaate hain.
          _markPaid(
            paymentId: data['doorQrPaymentId'] as String?,
            paidAt: data['doorQrPaidAt'] as Timestamp?,
          );
        }
      }, onError: (_) {
        // Neeche wale do raste chalte rahenge.
      });
    }

    // ---- 2. QR ke apne kagaz ko suno ----
    _watch = FirebaseFirestore.instance
        .collection('door_payments')
        .doc(qrId.value)
        .snapshots()
        .listen((snap) {
      final data = snap.data();
      if (data == null) return;
      if (data['status'] == 'paid') {
        _markPaid(
          paymentId: data['paymentId'] as String?,
          paidAt: data['paidAt'] as Timestamp?,
        );
      }
    }, onError: (_) {
      // Sunna fail ho jaye to bhi neeche wali poochh chalti rahegi.
    });

    // ---- 3. Khud poochho ----
    _pollLagao(_pollTez);
  }

  void _pollLagao(Duration gap) {
    _poll?.cancel();
    _poll = Timer.periodic(gap, (_) {
      // Do minute baad dheema — tab tak paisa aa hi jaata hai.
      final shuru = _dikhayaTab;
      if (gap == _pollTez &&
          shuru != null &&
          DateTime.now().difference(shuru) > _tezKitniDer) {
        _pollLagao(_pollDheema);
        return;
      }
      _check();
    });
  }

  Future<void> _check() async {
    if (status.value != 'showing') return;

    try {
      final result = await _fn('doorQrCheck').call<Map<String, dynamic>>({
        'qrId': qrId.value,
      });
      final data = Map<String, dynamic>.from(result.data);
      if (data['status'] == 'paid') {
        // `doorQrCheck` samay nahi lautata — wo neeche wali `_parchiBharo()`
        // order se utha legi.
        _markPaid(paymentId: data['paymentId'] as String?);
      } else if (data['status'] == 'expired') {
        _stopWatching();
        status.value = 'expired';
        DoorQrPrewarm.bhoolJao(orderModel.value.id);
      }
    } catch (_) {
      // Net ek baar chuka to koi baat nahi — agli baar phir poochenge.
    }
  }

  void _markPaid({String? paymentId, Timestamp? paidAt}) {
    // Jo bhi nayi jaankari mile use pehle bhar do — chahe tick pehle hi lag
    // chuka ho. Teen raste (order, door_payments, poochh) mein se koi ek pehle
    // pahunchta hai, aur zaroori nahi ki uske paas poori parchi ho.
    if (paymentId != null) orderModel.value.doorQrPaymentId = paymentId;
    if (paidAt != null) orderModel.value.doorQrPaidAt = paidAt;

    if (status.value == 'paid') {
      orderModel.refresh();
      return;
    }
    _stopWatching();
    status.value = 'paid';
    DoorQrPrewarm.bhoolJao(orderModel.value.id);

    // ---- Apni copy par bhi mohar ----
    //
    // Server order par `doorQrPaid` aur `payment_method` likh chuka hai. Par is
    // screen ke peeche wali screen ke paas order ki PURANI copy padi hai, aur
    // "Make Order Delivered" dabate hi wo poora order `.set()` se save karta
    // hai — yaani purani copy nayi ko mita deti.
    //
    // Isliye yahan bhi wahi cheezein likh dete hain. (Teesri suraksha server
    // par hai: kamai ka hisaab `door_payments` bhi dekhta hai, isliye ye chhoot
    // bhi jaye to paisa sahi rahega.)
    orderModel.value.doorQrPaid = true;
    orderModel.value.doorQrAmount = amount.value;
    orderModel.value.paymentMethod = 'UPI QR';
    orderModel.refresh();

    // 24 Aug 2026 — order #56d0fb013a par `doorQrPaymentId` aur `doorQrPaidAt`
    // dono null mile the, jabki paisa aa chuka tha. Wajah: yahan sirf teen
    // field par mohar lagti thi, aur baaki do khaali jaakar server ki likhi
    // hui value mita dete the (`setOrder` poora `.set()` karta hai, merge
    // nahi). Paisa to sahi tha, par order dekh kar ye pata hi nahi chalta tha
    // ki kaunse payment se aaya — mahine ka hisaab milana mushkil ho jaata.
    if (orderModel.value.doorQrPaymentId == null ||
        orderModel.value.doorQrPaidAt == null) {
      _parchiBharo();
    }
  }

  /// Parchi ki kami order se poori karo.
  ///
  /// `door_payments` se na padh kar ORDER se padhte hain — driver ko order
  /// padhne ka haq pakka hai, `door_payments` par niyam rok sakte hain (isi
  /// liye upar wale listener ka `onError` chup rehta hai).
  Future<void> _parchiBharo() async {
    final orderId = orderModel.value.id;
    if (orderId == null || orderId.isEmpty) return;
    try {
      final snap = await FirebaseFirestore.instance
          .collection(CollectionName.restaurantOrders)
          .doc(orderId)
          .get();
      final d = snap.data();
      if (d == null) return;
      orderModel.value.doorQrPaymentId ??= d['doorQrPaymentId'] as String?;
      orderModel.value.doorQrPaidAt ??= d['doorQrPaidAt'] as Timestamp?;
      orderModel.refresh();
    } catch (_) {
      // Na mile to bhi paisa sahi rahega — server ka hisaab `door_payments`
      // dekhta hai. Ye sirf order par nishaan poora karne ke liye hai.
    }
  }

  // ---------------------------------------------------------------------------
  //  Grahak mana kar de — QR band karo aur cash lo
  // ---------------------------------------------------------------------------
  Future<void> cancelQr() async {
    if (isClosing.value) return;
    isClosing.value = true;

    // Band ho raha hai to pehle se rakhi copy bhi phenk do, warna dobara
    // button dabane par mara hua QR dikh jayega.
    DoorQrPrewarm.bhoolJao(orderModel.value.id);

    try {
      await _fn('doorQrCancel').call<Map<String, dynamic>>({'qrId': qrId.value});
    } catch (_) {
      // Band na bhi ho paya to koi nuksaan nahi — QR apne aap khatam ho jaata
      // hai, aur grahak ne diya hi nahi to kuch aata bhi nahi.
    }

    _stopWatching();
    isClosing.value = false;
    Get.back(result: false);
  }
}
