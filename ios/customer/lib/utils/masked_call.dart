import 'dart:async';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:cloud_functions/cloud_functions.dart';
import 'package:customer/constant/constant.dart';
import 'package:customer/constant/show_toast_dialog.dart';
import 'package:customer/utils/preferences.dart';

/// ===========================================================================
///  DRIVER KO CALL, BINA NUMBER DIKHAYE (18 Nov 2026) — NUMBER-MASKING-PLAN.md
/// ---------------------------------------------------------------------------
///  `settings/maskedCall.enabled` on ho to server (Exotel) dono phone jodta hai.
///  Setting off ho to pehle jaisi seedhi call — isliye yeh app live masking
///  chalu hone se pehle bhi Play par ja sakta hai.
///
///  ⚠️ Masking on hone par server fail ho to seedhi call KABHI nahi lagani.
/// ===========================================================================
class MaskedCall {
  static const String _yaadKey = 'maskedCallChalu';
  static bool _chal = false;

  /// Setting na padh payein (net nahi) to phone par aakhri jaani hui baat maano.
  static Future<bool> _maskingChalu() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('settings')
          .doc('maskedCall')
          .get()
          .timeout(const Duration(seconds: 5));
      final chalu = snap.data()?['enabled'] == true;
      await Preferences.pref.setBool(_yaadKey, chalu);
      return chalu;
    } catch (e) {
      log('MaskedCall setting nahi padhi: $e');
      return Preferences.pref.getBool(_yaadKey) ?? false;
    }
  }

  static Future<void> lagao({required String? orderId, required String seedhaNumber}) async {
    if (_chal) return; // do baar dabane par do call nahi
    _chal = true;
    ShowToastDialog.showLoader('Connecting call...');
    try {
      if (!await _maskingChalu()) {
        ShowToastDialog.closeLoader();
        if (seedhaNumber.trim().isEmpty) {
          ShowToastDialog.showToast('Phone number not available.');
          return;
        }
        await Constant.makePhoneCall(seedhaNumber);
        return;
      }

      await FirebaseFunctions.instanceFor(region: 'asia-south1')
          .httpsCallable('maskedCall', options: HttpsCallableOptions(timeout: const Duration(seconds: 25)))
          .call({'orderId': orderId ?? ''});
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast('Your phone will ring now. Please answer to connect.');
    } on FirebaseFunctionsException catch (e) {
      log('MaskedCall fail: ${e.code}');
      ShowToastDialog.closeLoader();
      final sandesh = (e.message ?? '').trim();
      ShowToastDialog.showToast(e.code == 'internal' || sandesh.isEmpty ? 'Could not connect the call. Please try again.' : sandesh);
    } catch (e) {
      log('MaskedCall fail: $e');
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast('Could not connect the call. Please check your internet.');
    } finally {
      _chal = false;
    }
  }
}
