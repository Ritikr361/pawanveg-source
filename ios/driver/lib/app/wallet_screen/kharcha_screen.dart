import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' hide Constant;
import 'package:driver/constant/constant.dart';
import 'package:driver/constant/show_toast_dialog.dart';
import 'package:driver/guide/guide_core.dart';
import 'package:driver/guide/guides.dart';
import 'package:driver/themes/app_them_data.dart';
import 'package:driver/utils/fire_store_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

// ============================================================================
//  CASH SPENT FOR COMPANY — rider ka kharcha (8 Oct 2026)
// ----------------------------------------------------------------------------
//  Driver ne company ke kaam mein cash diya (dukaan ko payment, ya aur koi
//  kaam). Yahan request banti hai (`driver_expenses`, 'pending'). Master
//  Admin Accept kare to Cloud Function (driverKharcha.js) wallet mein
//  +rakam karta hai — karz ghatta hai. Reject par kuch nahi badalta.
//  App khud wallet KABHI nahi chhoota.
// ============================================================================

class KharchaScreen extends StatefulWidget {
  const KharchaScreen({super.key});

  @override
  State<KharchaScreen> createState() => _KharchaScreenState();
}

class _KharchaScreenState extends State<KharchaScreen> {
  final _rakam = TextEditingController();
  final _note = TextEditingController();
  File? _photo;
  bool _bhej = false;

  String get _uid => FireStoreUtils.getCurrentUid();

  Stream<QuerySnapshot<Map<String, dynamic>>> get _meri =>
      FirebaseFirestore.instance.collection('driver_expenses').where('driverId', isEqualTo: _uid).limit(50).snapshots();

  @override
  void dispose() {
    _rakam.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _photoLo() async {
    final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 50, maxWidth: 1280);
    if (x != null) setState(() => _photo = File(x.path));
  }

  Future<void> _bhejo() async {
    final rakam = double.tryParse(_rakam.text.trim());
    final note = _note.text.trim();
    if (rakam == null || rakam <= 0) {
      ShowToastDialog.showToast('Please enter the amount');
      return;
    }
    if (rakam > 20000) {
      ShowToastDialog.showToast('Amount is too large — call the office');
      return;
    }
    if (note.length < 3) {
      ShowToastDialog.showToast('Please write what the money was for');
      return;
    }
    setState(() => _bhej = true);
    ShowToastDialog.showLoader('Please wait');
    try {
      final ref = FirebaseFirestore.instance.collection('driver_expenses').doc();
      String? photo;
      if (_photo != null) {
        photo = await Constant.uploadUserImageToFireStorage(_photo!, 'profileImage/$_uid', 'expense_${ref.id}.jpg');
      }
      final u = Constant.userModel;
      await ref.set({
        'id': ref.id,
        'driverId': _uid,
        'driverName': '${u?.firstName ?? ''} ${u?.lastName ?? ''}'.trim(),
        'driverPhone': u?.phoneNumber ?? '',
        'amount': rakam,
        'note': note,
        if (photo != null) 'photo': photo,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast('Request sent. Wallet will update after the office approves.');
      _rakam.clear();
      _note.clear();
      setState(() => _photo = null);
    } catch (e) {
      ShowToastDialog.closeLoader();
      ShowToastDialog.showToast('Not sent - check internet and try again');
    }
    if (mounted) setState(() => _bhej = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
        backgroundColor: AppThemeData.driverApp300,
        foregroundColor: Colors.white,
        title: const Text('Cash spent for company', style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [GuideHelpButton(guide: Guides.kharcha)],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Paid cash for company work (for example, paid a shop)? Add it here. '
            'When the office approves, the amount is added to your wallet.',
            style: TextStyle(fontSize: 14, color: Color(0xFF5A6578), height: 1.35),
          ),
          const SizedBox(height: 16),
          GuideTarget(
            id: 'kharcha.rakam',
            child: TextField(
              controller: _rakam,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                prefixText: '₹ ',
                labelText: 'Amount',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 12),
          GuideTarget(
            id: 'kharcha.note',
            child: TextField(
              controller: _note,
              maxLength: 120,
              decoration: InputDecoration(
                labelText: 'What was it for?',
                hintText: 'e.g. Paid Sharma Bhojnalaya for order #1234',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          GuideTarget(
            id: 'kharcha.photo',
            child: OutlinedButton.icon(
              onPressed: _photoLo,
              icon: Icon(_photo == null ? Icons.photo_camera_outlined : Icons.check_circle_rounded,
                  color: _photo == null ? null : AppThemeData.success400),
              label: Text(_photo == null ? 'Add bill photo (optional)' : 'Bill photo added — tap to change'),
            ),
          ),
          const SizedBox(height: 16),
          GuideTarget(
            id: 'kharcha.bhejo',
            child: SizedBox(
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppThemeData.success400,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                onPressed: _bhej ? null : _bhejo,
                child: const Text('Send to office', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('My requests', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF14213A))),
          const SizedBox(height: 8),
          GuideTarget(
            id: 'kharcha.list',
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _meri,
              builder: (_, snap) {
                if (!snap.hasData) return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
                final docs = snap.data!.docs.map((d) => d.data()).toList()
                  ..sort((a, b) => ((b['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 1 << 62)
                      .compareTo((a['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 1 << 62));
                if (docs.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('No requests yet.', style: TextStyle(color: Color(0xFF5A6578))),
                  );
                }
                return Column(children: docs.map(_row).toList());
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Map<String, dynamic> d) {
    final status = (d['status'] ?? 'pending').toString();
    final (label, rang) = switch (status) {
      'approved' => ('Approved', AppThemeData.success400),
      'rejected' => ('Rejected', AppThemeData.danger300),
      _ => ('Pending', const Color(0xFFB8730B)),
    };
    final t = (d['createdAt'] as Timestamp?)?.toDate();
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(Constant.amountShow(amount: '${d['amount'] ?? 0}'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF14213A))),
            Text('${d['note'] ?? ''}', style: const TextStyle(fontSize: 13, color: Color(0xFF5A6578))),
            if (status == 'rejected' && (d['rejectReason'] ?? '').toString().isNotEmpty)
              Text('Reason: ${d['rejectReason']}', style: const TextStyle(fontSize: 12, color: AppThemeData.danger300)),
            if (t != null)
              Text('${t.day}/${t.month}/${t.year}', style: const TextStyle(fontSize: 12, color: Color(0xFF8A94A6))),
          ]),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: rang.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
          child: Text(label, style: TextStyle(color: rang, fontWeight: FontWeight.w800, fontSize: 12)),
        ),
      ]),
    );
  }
}
