import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'class_order.dart';
import 'package:flutter/services.dart';

import 'erp_api.dart';

String _campus = '';
String _withCampus(String path) => _campus.isEmpty ? path : path + (path.contains('?') ? '&' : '?') + 'campus=' + Uri.encodeQueryComponent(_campus);
Future<Map<String, dynamic>> _get(String path) => ErpApi.getJson(_withCampus(path));
Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) => ErpApi.postJson(_withCampus(path), body);

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _red = Color(0xFFDC2626);
const _green = Color(0xFF16A34A);
const _teal = Color(0xFF0F766E);
const _bg = Color(0xFFEFF3F4);

String _s(dynamic v) => '${v ?? ''}';
num _num(dynamic v) => v is num ? v : (num.tryParse('${v ?? ''}') ?? 0);
List<Map<String, dynamic>> _maps(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

String _rs(num n) {
  final v = n.round();
  final digits = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) b.write(',');
    b.write(digits[i]);
  }
  return (v < 0 ? '-' : '') + 'Rs. ' + b.toString();
}

String _ymd(DateTime d) =>
    d.year.toString() + '-' + d.month.toString().padLeft(2, '0') + '-' + d.day.toString().padLeft(2, '0');

String _msg(Object e) => e is ErpException ? e.message : 'Something went wrong. Check the internet and try again.';

String _newId() => DateTime.now().microsecondsSinceEpoch.toString() + '-' + Random().nextInt(1 << 30).toString();

String _receiptText(Map<String, dynamic> r) {
  final sc = _map(r['school']);
  final b = StringBuffer();
  b.writeln(_s(sc['schoolName']));
  if (_s(sc['address']).isNotEmpty) b.writeln(_s(sc['address']));
  if (_s(sc['phone']).isNotEmpty) b.writeln('Phone: ' + _s(sc['phone']));
  b.writeln('FEE RECEIPT');
  b.writeln('Receipt: ' + _s(r['receiptNo']) + '   Date: ' + _s(r['date']));
  b.writeln('Method: ' + _s(r['method']));
  b.writeln('------------------------');
  for (final l in _maps(r['lines'])) {
    final cancelled = l['cancelled'] == true;
    b.writeln(_s(l['studentName']) + ' (' + _s(l['className']) + ')' + (cancelled ? '  [CANCELLED]' : ''));
    b.writeln('  Paid: ' + _rs(_num(l['amount'])) + '   Balance: ' + _rs(_num(l['balanceAfter'])));
  }
  b.writeln('------------------------');
  b.writeln('Total received: ' + _rs(_num(r['total'])));
  if (_s(r['note']).isNotEmpty) b.writeln('Note: ' + _s(r['note']));
  return b.toString();
}

Future<void> _showReceipt(BuildContext context, Map<String, dynamic> receipt) {
  final text = _receiptText(receipt);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Receipt ' + _s(receipt['receiptNo'])),
      content: SingleChildScrollView(child: SelectableText(text, style: const TextStyle(fontFamily: 'monospace', fontSize: 12.5))),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: text));
            if (ctx.mounted) {
              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Receipt copied. Paste it into WhatsApp or SMS.')));
            }
          },
          child: const Text('Copy'),
        ),
        FilledButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Close')),
      ],
    ),
  );
}

Future<void> _openReceipt(BuildContext context, String receiptNo) async {
  try {
    final d = await _get('/api/mobile/admin/fees?op=receipt&receiptNo=' + Uri.encodeQueryComponent(receiptNo));
    if (!context.mounted) return;
    await _showReceipt(context, _map(d['receipt']));
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_msg(e))));
  }
}

class AdminFeesPage extends StatelessWidget {
  const AdminFeesPage({super.key, this.campusId = ''});
  final String campusId;

  @override
  Widget build(BuildContext context) {
    _campus = campusId;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _teal,
          foregroundColor: Colors.white,
          title: const Text('Fee Collection'),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [Tab(text: 'Collect'), Tab(text: 'Reports')],
          ),
        ),
        body: const TabBarView(children: [_CollectTab(), _ReportsTab()]),
      ),
    );
  }
}

class _CollectTab extends StatefulWidget {
  const _CollectTab();

  @override
  State<_CollectTab> createState() => _CollectTabState();
}

class _CollectTabState extends State<_CollectTab> {
  final _ctl = TextEditingController();
  Timer? _timer;
  bool _loading = false;
  bool _searched = false;
  String? _error;
  List<Map<String, dynamic>> _families = [];

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 450), () => _search(v));
  }

  Future<void> _search(String q) async {
    final t = q.trim();
    if (t.length < 2) {
      setState(() {
        _families = [];
        _error = null;
        _searched = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await _get('/api/mobile/admin/fees?op=search&q=' + Uri.encodeQueryComponent(t));
      if (!mounted || _ctl.text.trim() != t) return;
      setState(() {
        _families = _maps(d['families']);
        _loading = false;
        _searched = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _msg(e);
        _loading = false;
      });
    }
  }

  Future<void> _open(Map<String, dynamic> family) async {
    await Navigator.of(context).push(MaterialPageRoute<bool>(builder: (_) => _FamilyPage(family: family)));
    if (mounted) _search(_ctl.text);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: TextField(
            controller: _ctl,
            onChanged: _changed,
            textInputAction: TextInputAction.search,
            onSubmitted: _search,
            decoration: InputDecoration(
              hintText: 'Search name, father, phone, CNIC, roll no, class',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
        ),
        if (_loading) const LinearProgressIndicator(),
        if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, style: const TextStyle(color: _red))),
        Expanded(
          child: _families.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _searched ? 'No student found.' : 'Type at least 2 letters to find a family.',
                      style: const TextStyle(color: _muted),
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: _families.length,
                  itemBuilder: (_, i) {
                    final f = _families[i];
                    final due = _num(f['totalDue']);
                    final kids = _maps(f['students']);
                    return Card(
                      elevation: 0,
                      margin: const EdgeInsets.only(bottom: 10),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => _open(f),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(_s(f['fatherName']).isEmpty ? 'Family' : _s(f['fatherName']),
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
                                  ),
                                  Text(due > 0 ? _rs(due) + ' due' : (due < 0 ? 'Advance ' + _rs(-due) : 'Paid up'),
                                      style: TextStyle(fontWeight: FontWeight.w800, color: due > 0 ? _red : _green)),
                                ],
                              ),
                              if (_s(f['phone']).isNotEmpty) Text(_s(f['phone']), style: const TextStyle(color: _muted, fontSize: 12)),
                              const SizedBox(height: 6),
                              for (final k in kids)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(
                                    children: [
                                      Expanded(child: Text(_s(k['name']) + '  \u00B7  ' + _s(k['className']) + ' ' + _s(k['section']), style: const TextStyle(fontSize: 13))),
                                      Text(_rs(_num(k['balance'])), style: TextStyle(fontSize: 13, color: _num(k['balance']) > 0 ? _red : _muted)),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _FamilyPage extends StatefulWidget {
  const _FamilyPage({required this.family});
  final Map<String, dynamic> family;

  @override
  State<_FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<_FamilyPage> {
  late List<Map<String, dynamic>> _students;
  final Map<String, TextEditingController> _amt = {};
  final _note = TextEditingController();
  String _method = 'Cash';
  bool _busy = false;
  String? _reqId;

  @override
  void initState() {
    super.initState();
    _students = _maps(widget.family['students']);
    for (final s in _students) {
      _amt[_s(s['id'])] = TextEditingController(text: _defaultAmount(s));
    }
  }

  @override
  void dispose() {
    for (final c in _amt.values) {
      c.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  String _defaultAmount(Map<String, dynamic> s) {
    final due = _num(s['balance']);
    return due > 0 ? due.round().toString() : '';
  }

  void _setBalance(String id, num balance) {
    for (final s in _students) {
      if (_s(s['id']) == id) {
        s['balance'] = balance;
        _amt[id]!.text = _defaultAmount(s);
      }
    }
  }

  Future<void> _refreshBalances() async {
    try {
      final ids = _students.map((s) => _s(s['id'])).join(',');
      final d = await _get('/api/mobile/admin/fees?op=balances&ids=' + Uri.encodeQueryComponent(ids));
      if (!mounted) return;
      setState(() {
        for (final r in _maps(d['students'])) {
          _setBalance(_s(r['id']), _num(r['balance']));
        }
      });
    } catch (_) {}
  }

  Future<void> _ledger(Map<String, dynamic> s) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => _LedgerPage(studentId: _s(s['id']), studentName: _s(s['name']))),
    );
    if (changed == true) await _refreshBalances();
  }

  Future<void> _review() async {
    final items = <Map<String, dynamic>>[];
    final lines = <String>[];
    num total = 0;
    var over = false;
    for (final s in _students) {
      final id = _s(s['id']);
      final a = int.tryParse(_amt[id]!.text.replaceAll(',', '').trim()) ?? 0;
      if (a <= 0) continue;
      if (a > max(0, _num(s['balance']))) over = true;
      items.add({'studentId': id, 'amount': a});
      lines.add(_s(s['name']) + ' (' + _s(s['className']) + ')   ' + _rs(a));
      total += a;
    }
    if (items.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter an amount for at least one student.')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(l)),
            const Divider(),
            Text('Total: ' + _rs(total), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text('Method: ' + _method),
            if (over)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text('This is more than the amount due. The extra will be kept as advance credit.', style: TextStyle(color: _red, fontSize: 12.5)),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Collect')),
        ],
      ),
    );
    if (ok == true) await _pay(items, over);
  }

  Future<void> _pay(List<Map<String, dynamic>> items, bool over) async {
    setState(() => _busy = true);
    _reqId ??= _newId();
    try {
      final d = await _post('/api/mobile/admin/fees', {
        'op': 'pay',
        'requestId': _reqId,
        'items': items,
        'method': _method,
        'date': _ymd(DateTime.now()),
        'note': _note.text.trim(),
        'allowAdvance': over,
      });
      final receipt = _map(d['receipt']);
      _reqId = null;
      _note.clear();
      if (!mounted) return;
      setState(() {
        _busy = false;
        for (final l in _maps(receipt['lines'])) {
          // Match by name and class since the receipt lines carry no student id.
          for (final s in _students) {
            if (_s(s['name']) == _s(l['studentName']) && _s(s['className']) == _s(l['className'])) {
              _setBalance(_s(s['id']), _num(l['balanceAfter']));
            }
          }
        }
      });
      await _showReceipt(context, receipt);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_msg(e) + (_reqId != null ? '  If the internet dropped, press Collect again. It will not post twice.' : '')),
        duration: const Duration(seconds: 6),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        title: Text(_s(widget.family['fatherName']).isEmpty ? 'Family' : _s(widget.family['fatherName'])),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          for (final s in _students)
            Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(_s(s['name']), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
                        ),
                        Text(
                          _num(s['balance']) > 0 ? _rs(_num(s['balance'])) + ' due' : (_num(s['balance']) < 0 ? 'Advance ' + _rs(-_num(s['balance'])) : 'Paid up'),
                          style: TextStyle(fontWeight: FontWeight.w800, color: _num(s['balance']) > 0 ? _red : _green),
                        ),
                      ],
                    ),
                    Text(_s(s['className']) + ' ' + _s(s['section']) + (_s(s['rollNo']).isEmpty ? '' : '  \u00B7  Roll ' + _s(s['rollNo'])), style: const TextStyle(color: _muted, fontSize: 12)),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _amt[_s(s['id'])],
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(labelText: 'Amount to collect (Rs.)', border: OutlineInputBorder()),
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(onPressed: () => _ledger(s), icon: const Icon(Icons.history_rounded, size: 18), label: const Text('History and reverse')),
                    ),
                  ],
                ),
              ),
            ),
          const Text('Payment method', style: TextStyle(fontWeight: FontWeight.w700, color: _ink)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              for (final m in const ['Cash', 'Bank', 'Online'])
                ChoiceChip(label: Text(m), selected: _method == m, onSelected: (_) => setState(() => _method = m)),
            ],
          ),
          const SizedBox(height: 12),
          TextField(controller: _note, maxLength: 200, decoration: const InputDecoration(labelText: 'Note (optional)', border: OutlineInputBorder())),
          const SizedBox(height: 8),
          SizedBox(
            height: 52,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _teal),
              onPressed: _busy ? null : _review,
              icon: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.payments_rounded),
              label: Text(_busy ? 'Saving...' : 'Review and collect'),
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerPage extends StatefulWidget {
  const _LedgerPage({required this.studentId, required this.studentName});
  final String studentId;
  final String studentName;

  @override
  State<_LedgerPage> createState() => _LedgerPageState();
}

class _LedgerPageState extends State<_LedgerPage> {
  bool _loading = true;
  bool _changed = false;
  String? _error;
  Map<String, dynamic> _d = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await _get('/api/mobile/admin/fees?op=student&id=' + Uri.encodeQueryComponent(widget.studentId));
      if (!mounted) return;
      setState(() {
        _d = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _msg(e);
        _loading = false;
      });
    }
  }

  Future<void> _reverse(Map<String, dynamic> p) async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reverse this payment?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_rs(_num(p['amount'])) + '  \u00B7  ' + _s(p['receiptNo']) + '  \u00B7  ' + _s(p['date'])),
            const SizedBox(height: 10),
            TextField(controller: reason, maxLength: 200, decoration: const InputDecoration(labelText: 'Reason (required)', border: OutlineInputBorder())),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Keep it')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: _red), onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Reverse')),
        ],
      ),
    );
    final text = reason.text.trim();
    reason.dispose();
    if (ok != true) return;
    if (text.length < 3) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('A reason is required.')));
      return;
    }
    try {
      await _post('/api/mobile/admin/fees', {'op': 'cancel', 'id': _s(p['id']), 'reason': text});
      _changed = true;
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_msg(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = _maps(_d['rows']).where((r) => _num(r['balance']) > 0).toList();
    final pays = _maps(_d['payments']);
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        title: Text(widget.studentName),
        leading: BackButton(onPressed: () => Navigator.of(context).pop(_changed)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, style: const TextStyle(color: _red))))
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                  children: [
                    Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Balance: ' + _rs(_num(_d['balance'])), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _num(_d['balance']) > 0 ? _red : _green)),
                            const SizedBox(height: 6),
                            if (rows.isEmpty) const Text('No unpaid months.', style: TextStyle(color: _muted)),
                            for (final r in rows)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Row(
                                  children: [
                                    Expanded(child: Text(_s(r['month']))),
                                    Text(_rs(_num(r['balance'])) + ' unpaid', style: const TextStyle(color: _red)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('Payments', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                    const SizedBox(height: 6),
                    if (pays.isEmpty) const Text('No payments yet.', style: TextStyle(color: _muted)),
                    for (final p in pays)
                      Card(
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: ListTile(
                          title: Text(
                            _rs(_num(p['amount'])) + '  \u00B7  ' + _s(p['method']),
                            style: TextStyle(fontWeight: FontWeight.w700, decoration: p['cancelled'] == true ? TextDecoration.lineThrough : null, color: p['cancelled'] == true ? _red : _ink),
                          ),
                          subtitle: Text(_s(p['receiptNo']) + '  \u00B7  ' + _s(p['date']) + (_s(p['by']).isEmpty ? '' : '\nBy ' + _s(p['by'])) + (p['cancelled'] == true ? '\nReversed: ' + _s(p['cancelReason']) : '')),
                          isThreeLine: _s(p['by']).isNotEmpty || p['cancelled'] == true,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(tooltip: 'Receipt', icon: const Icon(Icons.receipt_long_rounded), onPressed: () => _openReceipt(context, _s(p['receiptNo']))),
                              if (p['cancelled'] != true) IconButton(tooltip: 'Reverse', icon: const Icon(Icons.undo_rounded, color: _red), onPressed: () => _reverse(p)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
    );
  }
}

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  String _mode = 'daily';
  DateTime _day = DateTime.now();
  String _cls = '';
  bool _loading = false;
  String? _error;
  Map<String, dynamic> _d = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final path = _mode == 'daily'
          ? '/api/mobile/admin/fees?op=report&from=' + _ymd(_day) + '&to=' + _ymd(_day)
          : '/api/mobile/admin/fees?op=defaulters&class=' + Uri.encodeQueryComponent(_cls);
      final d = await _get(path);
      if (!mounted) return;
      setState(() {
        _d = d;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _msg(e);
        _loading = false;
      });
    }
  }

  Future<void> _pickDay() async {
    final p = await showDatePicker(context: context, initialDate: _day, firstDate: DateTime(2020), lastDate: DateTime.now().add(const Duration(days: 1)));
    if (p != null) {
      setState(() => _day = p);
      _load();
    }
  }

  Widget _daily() {
    final by = _map(_d['byMethod']);
    final pays = _maps(_d['payments']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(onPressed: () { setState(() => _day = _day.subtract(const Duration(days: 1))); _load(); }, icon: const Icon(Icons.chevron_left_rounded)),
            Expanded(child: OutlinedButton.icon(onPressed: _pickDay, icon: const Icon(Icons.calendar_today_rounded, size: 16), label: Text(_ymd(_day)))),
            IconButton(onPressed: () { setState(() => _day = _day.add(const Duration(days: 1))); _load(); }, icon: const Icon(Icons.chevron_right_rounded)),
          ],
        ),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Collected', style: TextStyle(color: _muted)),
                Text(_rs(_num(_d['collected'])), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _green)),
                const SizedBox(height: 6),
                for (final k in by.keys) Text(k + ': ' + _rs(_num(by[k]))),
                if (_num(_d['cancelledCount']) > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Reversed: ' + _s(_d['cancelledCount']) + ' payment(s), ' + _rs(_num(_d['cancelledTotal'])), style: const TextStyle(color: _red, fontSize: 12.5)),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (pays.isEmpty && !_loading) const Padding(padding: EdgeInsets.all(12), child: Text('No payments on this day.', style: TextStyle(color: _muted))),
        for (final p in pays)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              onTap: () => _openReceipt(context, _s(p['receiptNo'])),
              title: Text(_s(p['studentName']) + '  \u00B7  ' + _s(p['className']), style: TextStyle(fontWeight: FontWeight.w700, decoration: p['cancelled'] == true ? TextDecoration.lineThrough : null)),
              subtitle: Text(_s(p['receiptNo']) + '  \u00B7  ' + _s(p['method']) + (_s(p['by']).isEmpty ? '' : '  \u00B7  ' + _s(p['by']))),
              trailing: Text(_rs(_num(p['amount'])), style: TextStyle(fontWeight: FontWeight.w800, color: p['cancelled'] == true ? _red : _ink)),
            ),
          ),
      ],
    );
  }

  Widget _defaulters() {
    final classes = (_d['classes'] is List ? ((_d['classes'] as List).map((e) => _s(e)).toList()..sort(classCompare)) : <String>[]);
    final list = _maps(_d['students']);
    final value = (_cls.isEmpty || classes.contains(_cls)) ? _cls : '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButton<String>(
          value: value,
          isExpanded: true,
          items: [
            const DropdownMenuItem(value: '', child: Text('All classes')),
            for (final c in classes) DropdownMenuItem(value: c, child: Text(c)),
          ],
          onChanged: (v) {
            setState(() => _cls = v ?? '');
            _load();
          },
        ),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_s(_d['count']) + ' students with dues', style: const TextStyle(color: _muted)),
                Text(_rs(_num(_d['total'])), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: _red)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final s in list)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            child: ListTile(
              title: Text(_s(s['name']), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(_s(s['className']) + ' ' + _s(s['section']) + '  \u00B7  ' + _s(s['fatherName']) + (_s(s['phone']).isEmpty ? '' : '  \u00B7  ' + _s(s['phone']))),
              trailing: Text(_rs(_num(s['balance'])), style: const TextStyle(fontWeight: FontWeight.w800, color: _red)),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(label: const Text('Daily collection'), selected: _mode == 'daily', onSelected: (_) { setState(() { _mode = 'daily'; _d = {}; }); _load(); }),
              ChoiceChip(label: const Text('Defaulters'), selected: _mode == 'defaulters', onSelected: (_) { setState(() { _mode = 'defaulters'; _d = {}; }); _load(); }),
            ],
          ),
          const SizedBox(height: 8),
          if (_loading) const LinearProgressIndicator(),
          if (_error != null) Padding(padding: const EdgeInsets.all(12), child: Text(_error!, style: const TextStyle(color: _red))),
          if (_error == null && _d.isNotEmpty) (_mode == 'daily' ? _daily() : _defaulters()),
        ],
      ),
    );
  }
}