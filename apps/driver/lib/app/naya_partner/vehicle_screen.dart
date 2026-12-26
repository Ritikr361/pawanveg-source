import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/utils/fire_store_utils.dart';

// ============================================================================
//  Gaadi ki jaankari — naya rider (8 Oct 2026, naya_partner.dart)
// ----------------------------------------------------------------------------
//  users/{uid} ke purane field hi: `carName` (gaadi ka prakar) aur
//  `carNumber` — panel mein bhi yahi dikhte hain.
// ============================================================================

class VehicleScreen extends StatefulWidget {
  const VehicleScreen({super.key});

  @override
  State<VehicleScreen> createState() => _VehicleScreenState();
}

class _VehicleScreenState extends State<VehicleScreen> {
  static const _prakar = ['Bike', 'Scooter', 'Electric scooter', 'Cycle'];
  String? _chuna;
  final _number = TextEditingController();

  @override
  void initState() {
    super.initState();
    final u = Constant.userModel;
    if (_prakar.contains(u?.carName)) _chuna = u!.carName;
    _number.text = u?.carNumber ?? '';
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final num = _number.text.trim().toUpperCase();
    if (_chuna == null) {
      ShowToastDialog.showToast('Please choose your vehicle');
      return;
    }
    // Cycle par number nahi hota
    if (_chuna != 'Cycle' && num.length < 4) {
      ShowToastDialog.showToast('Please enter your vehicle number');
      return;
    }
    ShowToastDialog.showLoader('Please wait');
    try {
      final n = _chuna == 'Cycle' && num.isEmpty ? '-' : num;
      await FirebaseFirestore.instance.collection('users').doc(FireStoreUtils.getCurrentUid()).update({'carName': _chuna, 'carNumber': n});
      Constant.userModel?.carName = _chuna;
      Constant.userModel?.carNumber = n;
      ShowToastDialog.closeLoader();
      Get.back();
    } catch (e) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast('Not saved - check internet and try again');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E1830), // 16 Oct 2026: navy
        foregroundColor: Colors.white,
        title: const Text('Your vehicle', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [GuideHelpButton(guide: Guides.vehicle)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Which vehicle will you use?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF14213A))),
          const SizedBox(height: 12),
          GuideTarget(
            id: 'veh.prakar',
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: _prakar.map((p) {
                final chuna = _chuna == p;
                return ChoiceChip(
                  label: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                    child: Text(p, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: chuna ? Colors.white : const Color(0xFF14213A))),
                  ),
                  selected: chuna,
                  selectedColor: AppThemeData.success400,
                  backgroundColor: Colors.white,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _chuna = p),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Vehicle number', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Color(0xFF14213A))),
          const SizedBox(height: 8),
          GuideTarget(
            id: 'veh.number',
            child: TextField(
              controller: _number,
              textCapitalization: TextCapitalization.characters,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, letterSpacing: 1),
              decoration: InputDecoration(
                hintText: 'MP 45 AB 1234',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text('Not needed for a cycle.', style: TextStyle(fontSize: 13, color: Color(0xFF5A6578))),
          const SizedBox(height: 28),
          GuideTarget(
            id: 'veh.save',
            child: SizedBox(
              height: 54,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppThemeData.success400,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _save,
                child: const Text('Save', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
