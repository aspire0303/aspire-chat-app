import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'erp_api.dart';
import 'receipt_reader.dart';
import 'parent_common.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _orange = Color(0xFFEA580C);
const _green = Color(0xFF16A34A);
const _redC = Color(0xFFDC2626);

List<Map<String, dynamic>> _asMaps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

String _day(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return '';
  String two(int x) => x < 10 ? '0$x' : '$x';
  return '${two(d.day)}-${two(d.month)}-${d.year}  ${two(d.hour)}:${two(d.minute)}';
}

// Parents pay the school by Easypaisa, JazzCash or bank transfer, then send the transaction ID here.
class ParentPaymentsPage extends StatefulWidget {
  const ParentPaymentsPage({super.key});

  @override
  State<ParentPaymentsPage> createState() => _ParentPaymentsPageState();
}

class _ParentPaymentsPageState extends State<ParentPaymentsPage> {
  Map<String, dynamic> _info = {};
  List<Map<String, dynamic>> _children = [];
  List<Map<String, dynamic>> _payments = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _ok;
  String? _childId;
  String _method = 'easypaisa';
  bool _scanning = false;
  bool _scanWarn = false;
  String? _scanMsg;
  final _amount = TextEditingController();
  final _txn = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _txn.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ErpApi.getJson('/api/mobile/parent/payments');
      if (!mounted) return;
      final kids = _asMaps(d['children']);
      setState(() {
        _info = Map<String, dynamic>.from((d['info'] as Map?) ?? {});
        _children = kids;
        _payments = _asMaps(d['payments']);
        if (_childId == null && kids.isNotEmpty) _childId = '${kids.first['id']}';
        _loading = false;
      });
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amount.text.trim());
    if (_childId == null) {
      setState(() => _error = 'Choose your child.');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter the amount you paid.');
      return;
    }
    if (_txn.text.trim().length < 4) {
      setState(() => _error = 'Enter the transaction ID from your payment message.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _ok = null;
    });
    try {
      await ErpApi.postAuth('/api/mobile/parent/payments', {
        'studentId': _childId,
        'method': _method,
        'amount': amount,
        'txnId': _txn.text.trim(),
        'note': _note.text.trim(),
      });
      if (!mounted) return;
      _amount.clear();
      _txn.clear();
      _note.clear();
      setState(() {
        _busy = false;
        _ok = 'Sent. The school will check your payment and approve it.';
        _scanMsg = null;
      });
      await _load();
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  String? _pickMethod(String? hint) {
    if (hint == null) return null;
    for (final m in _asMaps(_info['methods'])) {
      final s = '${m['key']} ${m['label']}'.toLowerCase().replaceAll(' ', '');
      if (s.contains(hint)) return '${m['key']}';
    }
    return null;
  }

  // The parent picks a payment screenshot. The text is read on the phone and the form is filled in.
  Future<void> _scan() async {
    setState(() {
      _scanning = true;
      _scanWarn = false;
      _scanMsg = null;
      _error = null;
      _ok = null;
    });
    TextRecognizer? rec;
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.image);
      final path = (r == null || r.files.isEmpty) ? null : r.files.first.path;
      if (path == null) {
        if (mounted) setState(() => _scanning = false);
        return;
      }
      rec = TextRecognizer(script: TextRecognitionScript.latin);
      final text = (await rec.processImage(InputImage.fromFilePath(path))).text;
      final f = readReceipt(text);
      if (!mounted) return;
      if (!f.found) {
        setState(() {
          _scanning = false;
          _scanWarn = true;
          _scanMsg = 'Could not read the payment details from this picture. Try a clearer screenshot or type them below.';
        });
        return;
      }
      String? matched;
      for (final x in _asMaps(_info['methods'])) {
        if (receiptMentionsAccount(text, '${x['number'] ?? ''}')) {
          matched = '${x['key']}';
          break;
        }
      }
      final mk = matched ?? _pickMethod(f.methodHint);
      final amount = f.amount;
      final id = f.txnId;
      final warn = <String>[];
      if (amount == null) warn.add('Amount not found, please enter it.');
      if (id == null) warn.add('Transaction ID not found, please enter it.');
      if (id != null && _payments.any((p) => '${p['txnId']}'.toUpperCase() == id.toUpperCase())) {
        warn.add('This transaction ID was already sent.');
      }
      if (matched == null) warn.add('The school account number was not found in this picture. Check that you paid the right account.');
      final extra = warn.isEmpty ? '' : '\n' + warn.join('\n');
      setState(() {
        if (amount != null) _amount.text = amount == amount.roundToDouble() ? '${amount.round()}' : amount.toStringAsFixed(2);
        if (id != null) _txn.text = id;
        if (mk != null) _method = mk;
        _scanning = false;
        _scanWarn = warn.isNotEmpty;
        _scanMsg = 'Filled in from your picture. Please check the amount and ID, then submit.' + extra;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _scanWarn = true;
        _scanMsg = 'Could not read this picture. Please type the details below.';
      });
    } finally {
      await rec?.close();
    }
  }

  Map<String, dynamic> _methodInfo() {
    for (final m in _asMaps(_info['methods'])) {
      if ('${m['key']}' == _method) return m;
    }
    return {};
  }

  String _label(String key) {
    for (final m in _asMaps(_info['methods'])) {
      if ('${m['key']}' == key) return '${m['label']}';
    }
    return key;
  }

  Widget _box({required Widget child}) => Container(
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 12, offset: Offset(0, 6))],
        ),
        child: child,
      );

  Widget _detailRow(String label, String value, {bool copy = false}) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          SizedBox(width: 92, child: Text(label, style: const TextStyle(fontSize: 12, color: _muted))),
          Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 14))),
          if (copy)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 18, color: _orange),
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Copied')));
              },
            ),
        ],
      ),
    );
  }

  Widget _payCard() {
    final m = _methodInfo();
    return _box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('1. Pay the school', style: TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 15)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: _asMaps(_info['methods'])
                .map((x) => ChoiceChip(
                      label: Text('${x['label']}'),
                      selected: _method == '${x['key']}',
                      onSelected: (_) => setState(() => _method = '${x['key']}'),
                    ))
                .toList(),
          ),
          _detailRow('Account title', '${m['accountTitle'] ?? ''}'),
          _detailRow('Number', '${m['number'] ?? ''}', copy: true),
          _detailRow('Bank', '${m['bankName'] ?? ''}'),
          if ('${m['note'] ?? ''}'.trim().isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 8), child: Text('${m['note']}', style: const TextStyle(fontSize: 12, color: _muted))),
        ],
      ),
    );
  }

  Widget _formCard() {
    return _box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('2. Tell the school you paid', style: TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 15)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: (_scanning || _busy) ? null : _scan,
            icon: _scanning ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.image_search_rounded),
            label: Text(_scanning ? 'Reading picture...' : 'Upload payment screenshot to fill in'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46), foregroundColor: _orange, side: const BorderSide(color: _orange)),
          ),
          if (_scanMsg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_scanMsg!, style: TextStyle(fontSize: 12.5, color: _scanWarn ? _redC : _green, fontWeight: FontWeight.w700))),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _childId,
            decoration: const InputDecoration(labelText: 'Child', border: OutlineInputBorder()),
            items: _children.map((c) => DropdownMenuItem<String>(value: '${c['id']}', child: Text('${c['name']}  (Class ${c['className']})'))).toList(),
            onChanged: (v) => setState(() => _childId = v),
          ),
          const SizedBox(height: 10),
          TextField(controller: _amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount paid (Rs)', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: _txn, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Transaction ID', border: OutlineInputBorder())),
          const SizedBox(height: 10),
          TextField(controller: _note, decoration: const InputDecoration(labelText: 'Note (optional, for example the month)', border: OutlineInputBorder())),
          if (_error != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_error!, style: const TextStyle(color: _redC))),
          if (_ok != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(_ok!, style: const TextStyle(color: _green, fontWeight: FontWeight.w700))),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(backgroundColor: _orange, minimumSize: const Size.fromHeight(48)),
            child: Text(_busy ? 'Sending...' : 'Submit payment'),
          ),
        ],
      ),
    );
  }

  Widget _history(Map<String, dynamic> p) {
    final st = '${p['status']}';
    final color = st == 'approved' ? _green : (st == 'rejected' ? _redC : _orange);
    final label = st == 'approved' ? 'Approved' : (st == 'rejected' ? 'Rejected' : 'Waiting for school');
    final rn = '${p['reviewNote'] ?? ''}'.trim();
    return _box(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('Rs ${p['amount']}  |  ${_label('${p['method']}')}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 14))),
              Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 4),
          Text('${p['studentName']}  |  ID ${p['txnId']}', style: const TextStyle(fontSize: 12, color: _muted)),
          Text(_day(p['createdAt']), style: const TextStyle(fontSize: 12, color: _muted)),
          if (rn.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text('School: $rn', style: const TextStyle(fontSize: 12, color: _ink))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4EC),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(title: 'Pay fee', subtitle: 'Easypaisa, JazzCash or bank', onBack: () => Navigator.of(context).pop()),
            if (_loading && _children.isEmpty)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_children.isEmpty)
              Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    Text(_error ?? 'No children found on your account.', style: const TextStyle(color: _muted)),
                    const SizedBox(height: 10),
                    FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
                  ],
                ),
              )
            else ...[
              _payCard(),
              _formCard(),
              if (_payments.isNotEmpty)
                const Padding(padding: EdgeInsets.fromLTRB(16, 18, 16, 0), child: Text('Your payments', style: TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 15))),
              ..._payments.map(_history),
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}