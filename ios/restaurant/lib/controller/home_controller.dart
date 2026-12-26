import 'dart:developer';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:restaurant/constant/collection_name.dart';
import 'package:restaurant/constant/constant.dart';
import 'package:restaurant/models/order_model.dart';
import 'package:restaurant/models/tax_model.dart';
import 'package:restaurant/models/user_model.dart';
import 'package:restaurant/models/vendor_model.dart';
import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/service/audio_player_service.dart';
import 'package:restaurant/service/order_awaaz.dart';
import 'package:restaurant/utils/fire_store_utils.dart';
import 'package:restaurant/utils/notification_service.dart';

class HomeController extends GetxController {
  RxBool isLoading = true.obs;

  Rx<TextEditingController> estimatedTimeController = TextEditingController().obs;

  RxInt selectedTabIndex = 0.obs;

  @override
  void onInit() {
    // TODO: implement onInit
    getUserProfile();
    super.onInit();
  }

  RxList<OrderModel> allOrderList = <OrderModel>[].obs;
  RxList<OrderModel> newOrderList = <OrderModel>[].obs;
  RxList<OrderModel> acceptedOrderList = <OrderModel>[].obs;
  RxList<OrderModel> completedOrderList = <OrderModel>[].obs;
  RxList<OrderModel> rejectedOrderList = <OrderModel>[].obs;
  RxList<OrderModel> cancelledOrderList = <OrderModel>[].obs;

  Rx<UserModel> userModel = UserModel().obs;
  Rx<VendorModel> vendermodel = VendorModel().obs;

  Future<void> getUserProfile({Map<String, dynamic>? location}) async {
    await FireStoreUtils.getUserProfile(FireStoreUtils.getCurrentUid()).then(
      (value) {
        if (value != null) {
          userModel.value = value;
        }
      },
    );

    if (location != null) {
      await getProductTax(
        latitude: location['lat'],
        longitude: location['lng'],
      );
    }

    if (userModel.value.vendorID != null || userModel.value.vendorID?.isNotEmpty == true) {
      await FireStoreUtils.getVendorById(userModel.value.vendorID!).then(
        (vender) async {
          if (vender?.id != null) {
            vendermodel.value = vender!;
            await _dukaanKiHaalatLagao();
          }
        },
      );
    }

    await getOrder();
    isLoading.value = false;
  }

  // ==========================================================================
  //  DUKAAN "KHULI / BAND"
  // --------------------------------------------------------------------------
  //  Dukaan band ho to grahak ke app mein wo "Closed" dikhti hai aur order
  //  nahi kar paata. (Pehle sirf working hours dekhi jaati thi — yaani
  //  achanak bandh karna mumkin hi nahi tha. Aaj dukaan par bheed hai, gas
  //  khatam hai, ya bandh hai — kuch nahi kar sakte the.)
  //
  //  PEHLE EK AUR KAAM BHI HOTA THA (ab nahi):
  //  Dukaan khuli hone par ek "hamesha chalne wali" foreground service chalu
  //  ho jaati thi taaki Samsung/Xiaomi app ko maar na paayein. Wo service
  //  hata di gayi hai — uske liye Play Store par `specialUse` wali alag
  //  declaration bharni padti thi. Switch ka grahak wala kaam jaisa tha
  //  waisa hi chal raha hai.
  //
  //  DHYAN: purani dukaanon ke document mein `reststatus` hai hi nahi. Aise
  //  mein KHULI maana jaata hai. Ulta karte to app update hote hi Jhabua ki
  //  saari dukaanein ek saath "band" ho jaatin.
  // ==========================================================================
  RxBool dukaanKhuli = true.obs;

  Future<void> _dukaanKiHaalatLagao() async {
    dukaanKhuli.value = vendermodel.value.reststatus ?? true;
  }

  /// Switch dabaya gaya
  Future<void> dukaanKhuliBadlo(bool khuli) async {
    final vendorId = vendermodel.value.id;
    if (vendorId == null || vendorId.isEmpty) return;

    // Switch turant hilna chahiye, warna dukaan wala do-teen baar daba dega
    final pehleWali = dukaanKhuli.value;
    dukaanKhuli.value = khuli;

    try {
      await FireStoreUtils.setDukaanKhuli(vendorId, khuli);
      vendermodel.value.reststatus = khuli;

      if (khuli) {
        ShowToastDialog.showToast("Shop is open - orders will come in");
      } else {
        ShowToastDialog.showToast("Shop is closed - no new orders");
      }
    } catch (e) {
      // Sabse khatarnaak haalat: dukaan wale ko laga band ho gayi, par
      // grahak ko abhi bhi khuli dikh rahi hai. Isliye switch WAPAS ulta
      // karke saaf batate hain ki save nahi hua.
      dukaanKhuli.value = pehleWali;
      log("Dukaan khuli/band save nahi hui: $e");
      ShowToastDialog.showToast("Not saved - check internet and try again");
    }
  }

  Future<void> getProductTax({required double latitude, required double longitude}) async {
    await FireStoreUtils.getTaxList(latitude, longitude).then((value) {
      if (value != null) {
        Constant.taxProductList = value.where((TaxModel taxModel) => taxModel.scope == "product" && taxModel.enable == true).toList();
      }
    });
  }

  RxList<UserModel> driverUserList = <UserModel>[].obs;
  Rx<UserModel> selectDriverUser = UserModel().obs;
  Future<void> getAllDriverList() async {
    await FireStoreUtils.getAvalibleDrivers().then(
      (value) {
        if (value.isNotEmpty == true) {
          driverUserList.value = value;
        }
      },
    );
    isLoading.value = false;
  }

  Future<void> getOrder() async {
    FireStoreUtils.fireStore.collection(CollectionName.restaurantOrders).where('vendorID', isEqualTo: Constant.userModel!.vendorID).orderBy('createdAt', descending: true).snapshots().listen(
      (event) async {
        allOrderList.clear();

        // ---------------------------------------------------------------
        //  Ek kharab order poori list na gira de
        //
        //  Pehle yahan seedha OrderModel.fromJson() chalta tha, bina kisi
        //  bachaav ke. Kisi EK order ka data thoda bhi tedha ho (jaise
        //  quantity number ki jagah text, ya koi field null) to yahin
        //  exception aa jaata tha, poori list banna ruk jaata tha, aur
        //  dukaan wale ko screen par laal error box dikhta tha —
        //  EK BHI ORDER NAHI.
        //
        //  Ye khud dekha ja chuka hai: ek galat dhaanche wale test order
        //  se poori list gayab ho gayi thi.
        //
        //  Ab har order alag se parse hota hai. Jo order kharab hai wo
        //  chhod diya jaata hai (log ke saath), baaki saare dikhte rehte
        //  hain. Ek order ka dikhna band hona bura hai — par SAARE order
        //  ka gayab ho jaana usse bahut zyada bura hai.
        //
        //  (Driver app mein aisa bachaav pehle se hai —
        //   dash_board_controller.dart ka "watchOrdersStatus parse error")
        // ---------------------------------------------------------------
        int kharab = 0;
        for (var element in event.docs) {
          try {
            allOrderList.add(OrderModel.fromJson(element.data()));
          } catch (e) {
            kharab++;
            log("Order #${element.id} padha nahi ja saka, chhod diya: $e");
          }
        }
        if (kharab > 0) {
          log("$kharab order ka data theek nahi tha — baaki ${allOrderList.length} dikha rahe hain");
        }

        // Chhaantna ab loop ke BAAHAR — pehle har order par dobara chalta
        // tha (bekaar ka kaam), aur beech mein adhoori list bhi dikh jaati thi.
        newOrderList.value = allOrderList.where((p0) => p0.status == Constant.orderPlaced).toList();
        acceptedOrderList.value = allOrderList
            .where((p0) =>
                p0.status == Constant.orderAccepted ||
                p0.status == Constant.driverAccepted ||
                p0.status == Constant.driverPending ||
                p0.status == Constant.driverRejected ||
                p0.status == Constant.orderShipped ||
                p0.status == Constant.orderInTransit)
            .toList();
        completedOrderList.value = allOrderList.where((p0) => p0.status == Constant.orderCompleted).toList();
        rejectedOrderList.value = allOrderList.where((p0) => p0.status == Constant.orderRejected).toList();
        cancelledOrderList.value = allOrderList.where((p0) => p0.status == Constant.orderCancelled).toList();
        update();

        // 12 Dec 2026 (jaanch C5): pehle `every(scheduleTime == null)` tha — yaani
        // EK bhi scheduled order pada ho to saare naye (turant wale) order ki
        // ghanti band ho jaati thi. Ab ghanti un sab par jo turant wale hain, ya
        // jinka schedule ka waqt aa chuka hai.
        final abhi = Timestamp.now();
        final bajneWale = newOrderList.where((e) => e.scheduleTime == null || e.scheduleTime!.compareTo(abhi) <= 0).toList();
        if (newOrderList.isNotEmpty == true) {
          if (bajneWale.isNotEmpty) {
            // Yahan ghanti NAHI — har snapshot par dobara shuru hoti thi. Ghanti aur
            // bolna dono OrderAwaaz ka chakkar sambhalta hai.
            // 16 Oct 2026: order bol kar bhi batao (service/order_awaaz.dart) —
            // ghanti aur awaaz baari-baari, jab tak accept/reject na ho
            await OrderAwaaz.naye(bajneWale);
          } else {
            await OrderAwaaz.band();
            await AudioPlayerService.playSound(false);
          }
        } else {
          log("PlaySound :::::: 22");
          await OrderAwaaz.band();
          await AudioPlayerService.playSound(false);
        }
      },
    );
  }
}
