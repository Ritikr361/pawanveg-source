// ============================================================================
//  PAYOUT KA BANK KHAATA (16 Dec 2026) — auto payout isi khaate mein jaata hai
// ----------------------------------------------------------------------------
//  Detail seedha server ke `payoutKhaataJodo` ko jaati hai (RazorpayX mein
//  khaata banta hai, Live mein ₹1 bhej kar jaanch). App Firestore mein kuch
//  nahi likhta. Poora account number phone par bhi save nahi hota — server
//  sirf aakhri 4 ank lautata hai.
//
//  ⚠️ driver/lib/app/withdraw_method_setup_screens/payout_khaata_screen.dart
//     isi ki copy hai (sirf import aur rang alag) — dono saath badlo.
// ============================================================================
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:restaurant/constant/show_toast_dialog.dart';
import 'package:restaurant/themes/app_them_data.dart';

Color get _rang => AppThemeData.secondary300;

class PayoutKhaataScreen extends StatefulWidget {
  const PayoutKhaataScreen({super.key});

  @override
  State<PayoutKhaataScreen> createState() => _PayoutKhaataScreenState();
}

class _PayoutKhaataScreenState extends State<PayoutKhaataScreen> {
  final _form = GlobalKey<FormState>();
  final _naam = TextEditingController();
  final _acc = TextEditingController();
  final _acc2 = TextEditingController();
  final _ifsc = TextEditingController();
  final _upi = TextEditingController();
  String _type = 'bank';
  bool _load = true;
  bool _bhej = false;
  Map<String, dynamic>? _abhi;

  HttpsCallable _fn(String naam) => FirebaseFunctions.instanceFor(region: 'asia-south1').httpsCallable(naam);

  @override
  void initState() {
    super.initState();
    _laao();
  }

  @override
  void dispose() {
    for (final c in [_naam, _acc, _acc2, _ifsc, _upi]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _laao() async {
    try {
      final r = await _fn('payoutKhaataDekho').call<dynamic>({});
      final m = Map<String, dynamic>.from(r.data as Map);
      if (mounted) setState(() => _abhi = m['hai'] == true ? m : null);
    } catch (e) {
      debugPrint('[payoutKhaata] dekho fail: $e');
    }
    if (mounted) setState(() => _load = false);
  }

  Future<void> _save() async {
    if (_bhej || !(_form.currentState?.validate() ?? false)) return;
    setState(() => _bhej = true);
    ShowToastDialog.showLoader('Please wait');
    try {
      final data = _type == 'bank'
          ? {'type': 'bank', 'holderName': _naam.text.trim(), 'accountNumber': _acc.text.trim(), 'ifsc': _ifsc.text.trim().toUpperCase()}
          : {'type': 'upi', 'holderName': _naam.text.trim(), 'vpa': _upi.text.trim()};
      final r = await _fn('payoutKhaataJodo').call<dynamic>(data);
      final m = Map<String, dynamic>.from(r.data as Map);
      ShowToastDialog.closeLoader();
      final st = m['status'];
      ShowToastDialog.showToast(st == 'chalu'
          ? 'Account saved. Payouts will come here.'
          : 'Account saved. We are checking it — payouts start after the check.');
      _acc.clear();
      _acc2.clear();
      await _laao();
    } on FirebaseFunctionsException catch (e) {
      ShowToastDialog.closeLoader();
      debugPrint('[payoutKhaata] ${e.code} ${e.message}');
      ShowToastDialog.showToast(e.message ?? 'Could not save. Try again.');
    } catch (e) {
      ShowToastDialog.closeLoader();
      debugPrint('[payoutKhaata] $e');
      ShowToastDialog.showToast('Could not save. Check internet and try again.');
    }
    if (mounted) setState(() => _bhej = false);
  }

  String _statusText(String? s) {
    switch (s) {
      case 'chalu':
        return 'Active — payouts come here';
      case 'jaanch-chal-rahi':
        return 'Bank check in progress';
      case 'admin-jaanch':
        return 'Our team is checking this account';
      case 'galat':
        return 'Account could not be verified — please add a correct one';
      default:
        return s ?? '';
    }
  }

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: const OutlineInputBorder(),
        focusedBorder: OutlineInputBorder(borderSide: BorderSide(color: _rang, width: 2)),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payout bank account')),
      body: _load
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _form,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (_abhi != null)
                    Card(
                      child: ListTile(
                        leading: Icon(_abhi!['type'] == 'upi' ? Icons.qr_code_rounded : Icons.account_balance_rounded, color: _rang),
                        title: Text(_abhi!['type'] == 'upi' ? '${_abhi!['vpa']}' : 'A/c ****${_abhi!['last4']}  ${_abhi!['ifsc']}'),
                        subtitle: Text('${_abhi!['holderName']}\n${_statusText(_abhi!['status'] as String?)}'),
                        isThreeLine: true,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(_abhi == null ? 'Add the account where your money should come.' : 'Change account',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  const Text('Money in your wallet is sent here automatically. If you change the account, payouts stop for 24 hours for safety.',
                      style: TextStyle(fontSize: 12.5, color: Colors.black54)),
                  const SizedBox(height: 12),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'bank', label: Text('Bank'), icon: Icon(Icons.account_balance_rounded)),
                      ButtonSegment(value: 'upi', label: Text('UPI'), icon: Icon(Icons.qr_code_rounded)),
                    ],
                    selected: {_type},
                    onSelectionChanged: (s) => setState(() => _type = s.first),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _naam,
                    textCapitalization: TextCapitalization.words,
                    decoration: _dec('Account holder name', hint: 'Same as in bank'),
                    validator: (v) => (v ?? '').trim().length < 3 ? 'Write the full name as in bank' : null,
                  ),
                  const SizedBox(height: 12),
                  if (_type == 'bank') ...[
                    TextFormField(
                      controller: _acc,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(18)],
                      decoration: _dec('Account number'),
                      validator: (v) => RegExp(r'^\d{9,18}$').hasMatch((v ?? '').trim()) ? null : 'Account number should be 9 to 18 digits',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _acc2,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(18)],
                      decoration: _dec('Account number again'),
                      validator: (v) => (v ?? '').trim() == _acc.text.trim() ? null : 'Both account numbers are not same',
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _ifsc,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [LengthLimitingTextInputFormatter(11)],
                      decoration: _dec('IFSC code', hint: 'e.g. SBIN0001234'),
                      validator: (v) => RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$').hasMatch((v ?? '').trim().toUpperCase()) ? null : 'IFSC is 11 letters, like SBIN0001234',
                    ),
                  ] else
                    TextFormField(
                      controller: _upi,
                      keyboardType: TextInputType.emailAddress,
                      decoration: _dec('UPI ID', hint: 'e.g. name@okaxis'),
                      validator: (v) => RegExp(r'^[a-zA-Z0-9.\-_]{2,}@[a-zA-Z0-9]{2,}$').hasMatch((v ?? '').trim()) ? null : 'Write a correct UPI ID',
                    ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: _rang, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48)),
                    onPressed: _bhej ? null : _save,
                    child: const Text('Save account'),
                  ),
                ]),
              ),
            ),
    );
  }
}
