import 'dart:async';
import 'package:driver/services/meta_events.dart';
import 'package:driver/app/home_screen/door_qr_screen.dart';
import 'package:driver/controllers/door_qr_controller.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/send_notification.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/models/order_model.dart';
import 'package:driver/services/audio_player_service.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:get/get.dart';

class DeliverOrderController extends GetxController {
  RxBool isLoading = true.obs;
  RxBool conformPickup = false.obs;

  @override
  void onInit() {
    // TODO: implement onInit
    getArgument();
    super.onInit();
  }

  Rx<OrderModel> orderModel = OrderModel().obs;

  RxInt totalQuantity = 0.obs;

  void getArgument() {
    dynamic argumentData = Get.arguments;
    if (argumentData != null) {
      orderModel.value = argumentData['orderModel'];
      for (var element in orderModel.value.products!) {
        totalQuantity.value += (element.quantity ?? 0);
      }

      // COD order hai to QR ABHI SE background mein bana lo — driver abhi
      // raste mein hai, grahak ke saamne khada nahi. Button dabate waqt QR
      // pehle se taiyaar milta hai aur screen turant khulti hai.
      // Poori wajah `DoorQrPrewarm` ke upar likhi hai.
      if (isCod) {
        DoorQrPrewarm.shuruKaro(orderModel.value.id);
      }
    }
    isLoading.value = false;
  }

  // ---------------------------------------------------------------------------
  //  Darwaze par online payment
  //
  //  COD order par grahak kehta hai "online de dun?". Tab driver ye button
  //  dabata hai — usi rakam ka QR banta hai aur paisa aate hi mohar lag jaati
  //  hai. Rakam server order se khud nikalta hai, yahan se bheji nahi jaati.
  // ---------------------------------------------------------------------------
  bool get isCod =>
      (orderModel.value.paymentMethod ?? '').toLowerCase() == 'cod' && orderModel.value.doorQrPaid != true;

  bool get isPaidAtDoor => orderModel.value.doorQrPaid == true;

  Future<void> openDoorQr() async {
    final result = await Get.to(() => const DoorQrScreen(), arguments: {'orderModel': orderModel.value});

    // QR screen usi OrderModel par mohar laga chuki hoti hai (ek hi object
    // hai). Yahan dobara likhna sirf isliye ki ye screen kisi aur raste se
    // khuli ho to bhi haal sahi dikhe.
    if (result == true) {
      orderModel.value.doorQrPaid = true;
      orderModel.value.paymentMethod = 'UPI QR';
      orderModel.refresh();
      update();
    }
  }

  Future<void> completedOrder() async {
    ShowToastDialog.showLoader("Please wait");
    await AudioPlayerService.playSound(false);

    // 12 Dec 2026 (C4): pehle order ki TAAZA copy padho. Server beech mein
    // `payment_method` ('UPI QR' — darwaze par QR) ya total badal deta hai;
    // purani copy se likhne par niyam mana kar dete the aur order atak jaata.
    // Ab sirf `status` jaata hai, aur pehle dekhte hain ki order abhi zinda hai.
    final OrderModel? taaza = await FireStoreUtils.getOrderById(orderModel.value.id ?? '');
    if (taaza != null) {
      if (taaza.status == Constant.orderCancelled || taaza.status == Constant.orderRejected) {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("This order was cancelled. It cannot be marked delivered.");
        return;
      }
      orderModel.value = taaza;
    }
    if (orderModel.value.status != Constant.orderCompleted) {
      final bool hoGaya = await FireStoreUtils.updateOrderFields(orderModel.value.id, {'status': Constant.orderCompleted});
      if (!hoGaya) {
        ShowToastDialog.closeLoader();
        ShowToastDialog.showToast("Could not mark the order delivered. Check your internet and try again.");
        return;
      }
    }
    orderModel.value.status = Constant.orderCompleted;
    unawaited(MetaEvents.orderPahunchaya());
    Constant.userModel?.orderRequestData?.remove(orderModel.value.id);
    Constant.userModel?.inProgressOrderID?.remove(orderModel.value.id);
    await FireStoreUtils.driverOrderList(Constant.userModel!.id!, requestHatao: orderModel.value.id, chaluHatao: orderModel.value.id);
    // -----------------------------------------------------------------------
    //  Driver ki kamai ab YAHAN SE nahi jaati
    //
    //  Pehle driver ka apna phone poora hisaab (COD ka katna, ya delivery
    //  charge + tip ka judna) laga kar seedha wallet likhta tha. Uska net
    //  chala jaye ya app band ho jaye to paisa kabhi hilta hi nahi tha.
    //
    //  Ab `onOrderCompletedEarnings` (earnings.js) ye kaam karta hai — order
    //  "Order Completed" hote hi, apne aap. `isFreeDelivery` wali shart bhi
    //  wahin chali gayi hai.
    // -----------------------------------------------------------------------
    // -----------------------------------------------------------------------
    //  Cashback aur referral ka paisa ab YAHAN SE nahi jaata
    //
    //  Pehle ye dono kaam isi jagah hote the - driver ka phone grahak ke
    //  wallet mein cashback daalta tha, aur bulane wale ko referral ka paisa.
    //
    //  Teen dikkatein thi:
    //    1. Driver ka net chala jaye, app band ho jaye, ya wo screen se hat
    //       jaye - to grahak ka cashback KABHI aata hi nahi tha. Kisi ko pata
    //       bhi nahi chalta.
    //    2. Paisa banane ka kaam kisi ke phone ke haath mein nahi hona chahiye.
    //    3. Dukaan ka app bhi takeaway par yahi kaam alag se karta tha - ek hi
    //       cheez do jagah likhi hui thi.
    //
    //  Ab `onOrderCompleted` Cloud Function ye karta hai
    //  (firebase/functions/products/walletCredits.js). Order "Order Completed"
    //  hote hi apne aap chalta hai - chahe driver ne poora kiya ho, dukaan ne,
    //  ya panel se. Aur wo do baar paisa nahi bhejta.
    // -----------------------------------------------------------------------

    SendNotification.sendFcmMessage(Constant.driverCompleted, orderModel.value.author?.fcmToken ?? '', {});
    update();
    ShowToastDialog.closeLoader();
    Get.back(result: Constant.userModel);
  }
}
