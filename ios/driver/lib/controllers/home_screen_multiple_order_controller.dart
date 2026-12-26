import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue;
import 'package:driver/services/meta_events.dart';
import 'package:driver/constant/collection_name.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/send_notification.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/models/order_model.dart';
import 'package:driver/models/user_model.dart';
import 'package:driver/services/audio_player_service.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:get/get.dart';

class HomeScreenMultipleOrderController extends GetxController {
  Rx<UserModel> driverModel = Constant.userModel!.obs;
  RxBool isLoading = true.obs;
  RxInt selectedTabIndex = 0.obs;

  RxList<dynamic> newOrder = [].obs;
  RxList<dynamic> activeOrder = [].obs;

  @override
  void onInit() {
    // TODO: implement onInt
    getDriver();
    super.onInit();
  }

  Future<void> getDriver() async {
    FireStoreUtils.fireStore.collection(CollectionName.users).doc(FireStoreUtils.getCurrentUid()).snapshots().listen(
      (event) async {
        if (event.exists) {
          driverModel.value = UserModel.fromJson(event.data()!);
          Constant.userModel = driverModel.value;
          newOrder.clear();
          activeOrder.clear();
          if (driverModel.value.orderRequestData != null) {
            for (var element in driverModel.value.orderRequestData!) {
              newOrder.add(element);
            }
          }

          if (driverModel.value.inProgressOrderID != null) {
            for (var element in driverModel.value.inProgressOrderID!) {
              activeOrder.add(element);
            }
          }
          if (driverModel.value.vendorID?.isEmpty == true) {
            if (newOrder.isEmpty == true) {
              await AudioPlayerService.playSound(false);
            } else {
              await AudioPlayerService.playSound(true);
            }
          }
        }
      },
    );
    isLoading.value = false;
  }

  Future<void> acceptOrder(OrderModel currentOrder) async {
    ShowToastDialog.showLoader("Please wait");
    await AudioPlayerService.playSound(false);

    // 12 Dec 2026 (C1/C2/C4): pehle ORDER par accept likho — sirf accept wale
    // field. Pehle poora order set() hota tha aur dukaan ka `estimatedTimeSetAt`
    // mit jaata tha (grahak ka countdown gayab). Fail ho to list mein mat jodo,
    // push mat bhejo.
    final bool hoGaya = await FireStoreUtils.orderAcceptLikho(currentOrder, driverModel.value);
    if (!hoGaya) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast("Could not accept this order. It may have been cancelled or given to another driver. Please try again.");
      return;
    }

    driverModel.value.inProgressOrderID ??= [];
    driverModel.value.orderRequestData?.remove(currentOrder.id);
    driverModel.value.inProgressOrderID?.add(currentOrder.id);
    await FireStoreUtils.driverOrderList(driverModel.value.id!, requestHatao: currentOrder.id, chaluJodo: currentOrder.id);

    currentOrder.status = Constant.driverAccepted;
    unawaited(MetaEvents.orderLiya());
    currentOrder.driverID = driverModel.value.id;
    currentOrder.driver = driverModel.value;
    currentOrder.pendingDriverId = null;
    currentOrder.driverRequestDeadline = null;
    currentOrder.driverRequestedAt = null;

    await SendNotification.sendFcmMessage(Constant.driverAcceptedNotification, currentOrder.author!.fcmToken.toString(), {});
    await SendNotification.sendFcmMessage(Constant.driverAcceptedNotification, currentOrder.vendor!.fcmToken.toString(), {});
    ShowToastDialog.closeLoader();
  }

  Future<void> rejectOrder(OrderModel currentOrder) async {
    ShowToastDialog.showLoader("Please wait");
    await AudioPlayerService.playSound(false);
    currentOrder.rejectedByDrivers?.add(driverModel.value.id);
    // Sirf ek field (12 Dec C1) — poora order nahi
    await FireStoreUtils.updateOrderFields(currentOrder.id, {
      'rejectedByDrivers': FieldValue.arrayUnion([driverModel.value.id]),
    });
    driverModel.value.orderRequestData?.remove(currentOrder.id);
    await FireStoreUtils.driverOrderList(driverModel.value.id!, requestHatao: currentOrder.id);
    ShowToastDialog.closeLoader();
  }
}
