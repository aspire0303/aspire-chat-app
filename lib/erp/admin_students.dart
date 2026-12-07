import 'dart:async';

import 'package:flutter/material.dart';
import 'class_order.dart';
import 'package:flutter/services.dart';

import 'erp_api.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _red = Color(0xFFDC2626);
const _green = Color(0xFF16A34A);
const _amber = Color(0xFFF59E0B);
const _blue = Color(0xFF2563EB);
const _navy = Color(0xFF143A73);
const _bg = Color(0xFFEFF3F4);

String _s(dynamic v) => '${v ?? ''}'.trim();
num _num(dynamic v) => v is num ? v : (num.tryParse('${v ?? ''}') ?? 0);
List<Map<String, dynamic>> _maps(dynamic v) =>
    v is List ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList() : <Map<String, dynamic>>[];
Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
String _msg(Object e) => e is ErpException ? e.message : 'Something went wrong. Check the internet and try again.';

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

String _date(String s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(s);
  return m == null ? (s.isEmpty ? '-' : s) : '${m.group(3)}-${m.group(2)}-${m.group(1)}';
}

Future<Map<String, dynamic>> _get(String campus, String path) =>
    ErpApi.getJson(campus.isEmpty ? path : path + '&campus=' + Uri.encodeQueryComponent(campus));

Color _stateColor(String s) => s == 'Active' ? _green : (s == 'Left' ? _amber : _red);
String _stateText(String s) => s == 'Left' ? 'Old' : s;

class AdminStudentsPage extends StatelessWidget {
  const AdminStudentsPage({super.key, this.campusId = ''});
  final String campusId;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          title: const Text('Students'),
          actions: [
            IconButton(
              tooltip: 'Search',
              icon: const Icon(Icons.search_rounded),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _SearchPage(campus: campusId))),
            ),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [Tab(text: 'Active'), Tab(text: 'Old')],
          ),
        ),
        body: TabBarView(children: [
          _ListTab(campus: campusId, view: 'active'),
          _ListTab(campus: campusId, view: 'old'),
        ]),
      ),
    );
  }
}

void _openProfile(BuildContext context, String campus, String id) {
  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _ProfilePage(campus: campus, id: id)));
}

class _Tile extends StatelessWidget {
  const _Tile(this.m, this.onTap);
  final Map<String, dynamic> m;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = _s(m['state']);
    final cls = _s(m['className']) + (_s(m['section']).isEmpty ? '' : '-' + _s(m['section']));
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 5, 12, 5),
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        onTap: onTap,
        title: Text(_s(m['name']), style: const TextStyle(fontWeight: FontWeight.w700, color: _ink)),
        subtitle: Text('s/o ' + _s(m['fatherName']) + '  |  ' + cls + '  |  Roll ' + _s(m['rollNo']) + '  |  Adm ' + _s(m['admissionNo']),
            style: const TextStyle(fontSize: 12, color: _muted)),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(color: _stateColor(state).withAlpha(36), borderRadius: BorderRadius.circular(20)),
          child: Text(_stateText(state), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _stateColor(state))),
        ),
      ),
    );
  }
}

class _ListTab extends StatefulWidget {
  const _ListTab({required this.campus, required this.view});
  final String campus;
  final String view;

  @override
  State<_ListTab> createState() => _ListTabState();
}

class _ListTabState extends State<_ListTab> with AutomaticKeepAliveClientMixin {
  bool _loading = true;
  String? _error;
  String _cls = '';
  List<String> _classes = [];
  List<Map<String, dynamic>> _students = [];
  int _count = 0;

  @override
  bool get wantKeepAlive => true;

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
      final d = await _get(widget.campus, '/api/mobile/admin/students?op=list&view=${widget.view}&class=${Uri.encodeQueryComponent(_cls)}');
      if (!mounted) return;
      setState(() {
        _classes = (d['classes'] is List) ? ((d['classes'] as List).map((e) => '$e').toList()..sort(classCompare)) : [];
        _students = _maps(d['students']);
        _count = _num(d['count']).round();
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _classes.contains(_cls) ? _cls : '',
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Class', filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderSide: BorderSide.none), isDense: true),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('All classes')),
                    for (final c in _classes) DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) {
                    _cls = v ?? '';
                    _load();
                  },
                ),
              ),
              const SizedBox(width: 10),
              Text('$_count', style: const TextStyle(fontWeight: FontWeight.w800, color: _navy, fontSize: 18)),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? ListView(children: [Padding(padding: const EdgeInsets.all(20), child: Text(_error!, style: const TextStyle(color: _red)))])
                    : _students.isEmpty
                        ? ListView(children: const [Padding(padding: EdgeInsets.all(24), child: Text('No students found.', style: TextStyle(color: _muted)))])
                        : ListView.builder(
                            itemCount: _students.length,
                            itemBuilder: (_, i) => _Tile(_students[i], () => _openProfile(context, widget.campus, _s(_students[i]['id']))),
                          ),
          ),
        ),
      ],
    );
  }
}

class _SearchPage extends StatefulWidget {
  const _SearchPage({required this.campus});
  final String campus;

  @override
  State<_SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<_SearchPage> {
  final _ctl = TextEditingController();
  Timer? _timer;
  bool _loading = false;
  String? _error;
  List<Map<String, dynamic>> _families = [];
  int _seq = 0;

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _changed(String v) {
    _timer?.cancel();
    if (v.trim().length < 2) {
      setState(() {
        _families = [];
        _error = null;
        _loading = false;
      });
      return;
    }
    _timer = Timer(const Duration(milliseconds: 350), () => _run(v.trim()));
  }

  Future<void> _run(String q) async {
    final my = ++_seq;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await _get(widget.campus, '/api/mobile/admin/students?op=search&q=' + Uri.encodeQueryComponent(q));
      if (!mounted || my != _seq) return;
      setState(() {
        _families = _maps(d['families']);
        _loading = false;
      });
    } catch (e) {
      if (!mounted || my != _seq) return;
      setState(() {
        _error = _msg(e);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: TextField(
          controller: _ctl,
          autofocus: true,
          onChanged: _changed,
          style: const TextStyle(color: Colors.white),
          cursorColor: Colors.white,
          decoration: const InputDecoration(hintText: 'Student, father, phone, admission no...', hintStyle: TextStyle(color: Colors.white60), border: InputBorder.none),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(padding: const EdgeInsets.all(20), child: Text(_error!, style: const TextStyle(color: _red)))
              : _families.isEmpty
                  ? Padding(padding: const EdgeInsets.all(24), child: Text(_ctl.text.trim().length < 2 ? 'Type at least 2 letters.' : 'No student found.', style: const TextStyle(color: _muted)))
                  : ListView(
                      children: [
                        for (final f in _families) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                            child: Text('Family: ' + _s(f['fatherName']) + (_s(f['phone']).isEmpty ? '' : '  |  ' + _s(f['phone'])),
                                style: const TextStyle(fontWeight: FontWeight.w800, color: _navy)),
                          ),
                          for (final s in _maps(f['students'])) _Tile(s, () => _openProfile(context, widget.campus, _s(s['id']))),
                        ],
                      ],
                    ),
    );
  }
}

const _fields = <List<String>>[
  ['Name', 'name'], ['Father name', 'fatherName'], ['Class', 'className'], ['Section', 'section'],
  ['Roll no', 'rollNo'], ['Admission no', 'admissionNo'], ['Admission date', 'admissionDate'], ['Gender', 'gender'],
  ['Date of birth', 'dateOfBirth'], ['Phone', 'phone'], ['WhatsApp', 'whatsapp'], ['Mother phone', 'motherPhone'],
  ['CNIC', 'cnic'], ['Religion', 'religion'], ['Group', 'group'], ['Address', 'address'],
  ['Left date', 'leftDate'], ['Left reason', 'leftReason'],
];

class _ProfilePage extends StatefulWidget {
  const _ProfilePage({required this.campus, required this.id});
  final String campus;
  final String id;

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> {
  bool _loading = true;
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
      final d = await _get(widget.campus, '/api/mobile/admin/students?op=student&id=' + Uri.encodeQueryComponent(widget.id));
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

  Widget _stat(String label, String value, Color c) => Expanded(
        child: Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
            const SizedBox(height: 4),
            FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800))),
          ]),
        ),
      );

  Widget _section(String title, Color c, List<Widget> kids) => Container(
        margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: c.withAlpha(30), borderRadius: BorderRadius.circular(8), border: Border(left: BorderSide(color: c, width: 4))),
            child: Text(title.toUpperCase(), style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5, color: c)),
          ),
          const SizedBox(height: 8),
          ...kids,
        ]),
      );

  Widget _kv(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(width: 110, child: Text(k, style: const TextStyle(color: _muted, fontSize: 12.5))),
          Expanded(child: Text(v.isEmpty ? '-' : v, style: const TextStyle(color: _ink, fontWeight: FontWeight.w600, fontSize: 13.5))),
          if (v.isNotEmpty)
            IconButton(
              tooltip: 'Copy',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 18, color: _muted),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: v));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Copied: ' + k), duration: const Duration(seconds: 1)));
              },
            ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final p = _map(_d['profile']);
    final fees = _map(_d['fees']);
    final state = _s(_d['state']);
    final balance = _num(fees['balance']);
    final cls = _s(p['className']) + (_s(p['section']).isEmpty ? '' : '-' + _s(p['section']));
    return SelectionArea(child: Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(backgroundColor: _navy, foregroundColor: Colors.white, title: Text(_s(p['name']).isEmpty ? 'Student' : _s(p['name']))),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Padding(padding: const EdgeInsets.all(20), child: Text(_error!, style: const TextStyle(color: _red)))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 30),
                    children: [
                      Container(
                        margin: const EdgeInsets.all(12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0B1F3A), Color(0xFF143A73), Color(0xFF1D5FD1)]),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(_s(p['name']), style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text('s/o ' + _s(p['fatherName']), style: const TextStyle(color: Colors.white70)),
                          const SizedBox(height: 10),
                          Wrap(spacing: 6, runSpacing: 6, children: [
                            for (final t in ['Class ' + cls, 'Roll ' + (_s(p['rollNo']).isEmpty ? '-' : _s(p['rollNo'])), 'Adm ' + (_s(p['admissionNo']).isEmpty ? '-' : _s(p['admissionNo'])), _stateText(state)])
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(color: Colors.white.withAlpha(40), borderRadius: BorderRadius.circular(20)),
                                child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                              ),
                          ]),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(children: [
                          _stat(balance < 0 ? 'Advance' : 'Balance due', _rs(balance.abs()), balance > 0 ? _red : _green),
                          _stat('Total paid', _rs(_num(fees['paid'])), _green),
                          _stat('Total charged', _rs(_num(fees['charged'])), _blue),
                        ]),
                      ),
                      _section('Student data', const Color(0xFF0891B2), [
                        for (final f in _fields) _kv(f[0], _s(p[f[1]])),
                        _kv('Subjects', p['subjects'] is List ? (p['subjects'] as List).join(', ') : ''),
                      ]),
                      _section('Fee bills', const Color(0xFFD97706), [
                        if (_maps(fees['invoices']).isEmpty) const Text('No fee bills.', style: TextStyle(color: _muted)),
                        for (final i in _maps(fees['invoices']))
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(10)),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Row(children: [
                                Text(_s(i['month']), style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                                const Spacer(),
                                Text(i['balance'] == null ? '-' : (_num(i['balance']) > 0 ? 'Due ' + _rs(_num(i['balance'])) : 'Paid'),
                                    style: TextStyle(fontWeight: FontWeight.w700, color: i['balance'] != null && _num(i['balance']) > 0 ? _red : _green)),
                              ]),
                              const SizedBox(height: 4),
                              Text(_maps(i['lines']).map((l) => _s(l['name']) + ' ' + _rs(_num(l['amount']))).join(', '), style: const TextStyle(fontSize: 12, color: _muted)),
                              if (_num(i['discount']) > 0) Text('Discount ' + _rs(_num(i['discount'])), style: const TextStyle(fontSize: 12, color: _muted)),
                            ]),
                          ),
                      ]),
                      _section('Payments', _green, [
                        if (_maps(fees['payments']).isEmpty) const Text('No payments.', style: TextStyle(color: _muted)),
                        for (final y in _maps(fees['payments']))
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(children: [
                              Expanded(
                                child: Text(_date(_s(y['date'])) + '  |  ' + _s(y['receiptNo']) + '  |  ' + _s(y['method']),
                                    style: TextStyle(fontSize: 12.5, color: y['cancelled'] == true ? _muted : _ink, decoration: y['cancelled'] == true ? TextDecoration.lineThrough : null)),
                              ),
                              Text(y['cancelled'] == true ? 'Cancelled' : _rs(_num(y['amount'])), style: TextStyle(fontWeight: FontWeight.w700, color: y['cancelled'] == true ? _muted : _green)),
                            ]),
                          ),
                      ]),
                    ],
                  ),
                ),
    ));
  }
}
