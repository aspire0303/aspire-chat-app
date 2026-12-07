import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'class_order.dart';

import 'erp_api.dart';
import 'parent_common.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _orange = Color(0xFFEA580C);
const _red = Color(0xFFDC2626);
const _green = Color(0xFF16A34A);

const _stepTitle = <String>['Left school', 'Reached destination', 'Left destination', 'Reached school'];
const _stepShort = <String>['1. Left school', '2. At destination', '3. Left destination', '4. At school'];
const _stepHint = <String>[
  'IN: tick each student as they board the bus at school.',
  'OUT: tick each student as they get off at the destination.',
  'IN: tick each student as they board to return.',
  'OUT: tick each student as they get off at school.',
];

String _ymd(DateTime d) {
  String two(int x) => x < 10 ? '0$x' : '$x';
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

List<Map<String, dynamic>> _maps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

int _int(dynamic v) => v is num ? v.round() : (int.tryParse('${v ?? ''}') ?? 0);

void _toast(BuildContext c, String m) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
}

String _classLabel(Map<String, dynamic> s) {
  final sec = '${s['section'] ?? ''}'.trim();
  return '${s['className'] ?? ''}${sec.isEmpty ? '' : ' - $sec'}';
}

Widget _studentLines(Map<String, dynamic> s) {
  final father = '${s['fatherName'] ?? ''}'.trim();
  final phone = '${s['phone'] ?? ''}'.trim();
  final roll = '${s['rollNo'] ?? ''}'.trim();
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('${s['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 14)),
      Text('S/o ${father.isEmpty ? '-' : father}', style: const TextStyle(fontSize: 12, color: _muted)),
      Text('Class ${_classLabel(s)}${roll.isEmpty ? '' : '  |  Roll $roll'}', style: const TextStyle(fontSize: 12, color: _muted)),
      Text('Phone: ${phone.isEmpty ? 'not on file' : phone}', style: TextStyle(fontSize: 12, color: phone.isEmpty ? _red : const Color(0xFF334155), fontWeight: FontWeight.w600)),
    ],
  );
}

// ---------------------------------------------------------------- list of trips
class TripsPage extends StatefulWidget {
  const TripsPage({super.key});

  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends State<TripsPage> {
  List<Map<String, dynamic>> _trips = [];
  bool _canCreate = false;
  bool _loading = true;
  String? _error;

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
      final d = await ErpApi.getJson('/api/mobile/trips?op=list');
      if (!mounted) return;
      setState(() {
        _trips = _maps(d['trips']);
        _canCreate = d['canCreate'] == true;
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

  Future<void> _open(String id) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TripDetailPage(id: id)));
    if (mounted) _load();
  }

  Future<void> _create() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) => const TripFormPage()));
    if (ok == true && mounted) _load();
  }

  Widget _card(Map<String, dynamic> t) {
    final counts = ((t['counts'] as List?) ?? const []).map(_int).toList();
    final total = _int(t['total']);
    var step = 0;
    for (var k = 0; k < counts.length; k++) {
      if (counts[k] > 0) step = k;
    }
    final closed = '${t['status']}' == 'closed';
    final done = counts.length == 4 && total > 0 && counts[3] == total;
    final color = closed ? _muted : (done ? _green : _orange);
    return InkWell(
      onTap: () => _open('${t['id']}'),
      borderRadius: BorderRadius.circular(18),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 12, offset: Offset(0, 6))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('${t['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 15))),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(10)),
                  child: Text(closed ? 'Closed' : (done ? 'All back' : 'Active'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text('${t['destination']}  |  ${t['date']}', style: const TextStyle(fontSize: 12, color: _muted)),
            const SizedBox(height: 8),
            Text('${_stepTitle[step]}: ${counts.length > step ? counts[step] : 0} of $total students', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF334155), fontSize: 13)),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: total == 0 || counts.length <= step ? 0 : counts[step] / total,
              minHeight: 6,
              color: color,
              backgroundColor: const Color(0xFFE2E8F0),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4EC),
      floatingActionButton: _canCreate
          ? FloatingActionButton.extended(
              onPressed: _create,
              backgroundColor: _orange,
              icon: const Icon(Icons.add_rounded, color: Colors.white),
              label: const Text('New trip', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(title: 'Trip attendance', subtitle: 'Track every student on a trip', onBack: () => Navigator.of(context).pop()),
            if (_loading && _trips.isEmpty)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _trips.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(_error!, style: const TextStyle(color: _muted)),
                    const SizedBox(height: 10),
                    FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
                  ],
                ),
              )
            else if (_trips.isEmpty)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('No trips yet. Tap New trip to start one.', style: TextStyle(color: _muted))))
            else
              ..._trips.map(_card),
            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- create or edit a trip
class TripFormPage extends StatefulWidget {
  const TripFormPage({super.key, this.trip, this.students = const []});
  final Map<String, dynamic>? trip;
  final List<Map<String, dynamic>> students;

  @override
  State<TripFormPage> createState() => _TripFormPageState();
}

class _TripFormPageState extends State<TripFormPage> {
  final _name = TextEditingController();
  final _dest = TextEditingController();
  final _search = TextEditingController();
  DateTime _date = DateTime.now();
  List<String> _classes = [];
  final Set<String> _picked = <String>{};
  final Set<String> _loadingClasses = <String>{};
  final Map<String, List<Map<String, dynamic>>> _byClass = {};
  final Map<String, Map<String, dynamic>> _selected = {};
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final t = widget.trip;
    if (t != null) {
      _name.text = '${t['name'] ?? ''}';
      _dest.text = '${t['destination'] ?? ''}';
      _date = DateTime.tryParse('${t['date'] ?? ''}') ?? DateTime.now();
      for (final s in widget.students) {
        _selected['${s['id']}'] = s;
      }
    }
    _loadClasses();
  }

  @override
  void dispose() {
    _name.dispose();
    _dest.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadClasses() async {
    try {
      final d = await ErpApi.getJson('/api/mobile/trips?op=classes');
      if (!mounted) return;
      final list = ((d['classes'] as List?) ?? const []).map((e) => '$e').toList()..sort(classCompare);
      setState(() => _classes = list);
      for (final s in widget.students) {
        final c = '${s['className'] ?? ''}';
        if (list.contains(c) && !_picked.contains(c)) _toggleClass(c);
      }
    } on ErpException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _toggleClass(String c) async {
    if (_picked.contains(c)) {
      setState(() => _picked.remove(c));
      return;
    }
    setState(() => _picked.add(c));
    if (_byClass.containsKey(c)) return;
    setState(() => _loadingClasses.add(c));
    try {
      final d = await ErpApi.getJson('/api/mobile/trips?op=students&class=${Uri.encodeQueryComponent(c)}');
      if (!mounted) return;
      setState(() {
        _byClass[c] = _maps(d['students']);
        _loadingClasses.remove(c);
      });
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _picked.remove(c);
        _loadingClasses.remove(c);
        _error = e.message;
      });
    }
  }

  List<Map<String, dynamic>> _visible(String c) {
    final q = _search.text.trim().toLowerCase();
    final all = _byClass[c] ?? <Map<String, dynamic>>[];
    if (q.isEmpty) return all;
    return all.where((s) => ('${s['name']} ${s['fatherName']} ${s['rollNo']}').toLowerCase().contains(q)).toList();
  }

  String _summary() {
    final counts = <String, int>{};
    for (final s in _selected.values) {
      final c = '${s['className'] ?? ''}';
      counts[c] = (counts[c] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort(classCompare);
    return keys.map((k) => '$k: ${counts[k]}').join('    ');
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d != null) setState(() => _date = d);
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      setState(() => _error = 'Enter the trip name.');
      return;
    }
    if (_dest.text.trim().isEmpty) {
      setState(() => _error = 'Enter the destination.');
      return;
    }
    if (_selected.isEmpty) {
      setState(() => _error = 'Select at least one student.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ErpApi.postAuth('/api/mobile/trips', {
        'op': 'save',
        'trip': {
          if (widget.trip != null) 'id': widget.trip!['id'],
          'name': _name.text.trim(),
          'destination': _dest.text.trim(),
          'date': _ymd(_date),
          'studentIds': _selected.keys.toList(),
        },
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  Widget _studentRow(Map<String, dynamic> s) {
    final id = '${s['id']}';
    final on = _selected.containsKey(id);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFFFEDD5) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: on ? _orange : const Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        onTap: () => setState(() {
          if (on) {
            _selected.remove(id);
          } else {
            _selected[id] = s;
          }
        }),
        child: Row(
          children: [
            Checkbox(
              value: on,
              activeColor: _orange,
              onChanged: (v) => setState(() {
                if (v == true) {
                  _selected[id] = s;
                } else {
                  _selected.remove(id);
                }
              }),
            ),
            Expanded(child: _studentLines(s)),
          ],
        ),
      ),
    );
  }

  Widget _classHeader(String c, List<Map<String, dynamic>> shown) {
    final all = _byClass[c] ?? <Map<String, dynamic>>[];
    final n = all.where((s) => _selected.containsKey('${s['id']}')).length;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 0),
      child: Row(
        children: [
          Expanded(child: Text('Class $c  ($n of ${all.length} selected)', style: const TextStyle(fontWeight: FontWeight.w800, color: _orange, fontSize: 13))),
          TextButton(
            onPressed: () => setState(() {
              for (final s in shown) {
                _selected['${s['id']}'] = s;
              }
            }),
            child: const Text('Select all'),
          ),
          TextButton(
            onPressed: () => setState(() {
              for (final s in shown) {
                _selected.remove('${s['id']}');
              }
            }),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shownClasses = _picked.toList()..sort(classCompare);
    final body = <Widget>[];
    for (final c in shownClasses) {
      final shown = _visible(c);
      body.add(_classHeader(c, shown));
      if (_loadingClasses.contains(c)) {
        body.add(const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())));
      }
      body.addAll(shown.map(_studentRow));
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4EC),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          ParentHeader(title: widget.trip == null ? 'New trip' : 'Edit trip', subtitle: '${_selected.length} students selected', onBack: () => Navigator.of(context).pop()),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(controller: _name, decoration: const InputDecoration(labelText: 'Trip name', border: OutlineInputBorder(), filled: true, fillColor: Colors.white)),
                const SizedBox(height: 10),
                TextField(controller: _dest, decoration: const InputDecoration(labelText: 'Destination', border: OutlineInputBorder(), filled: true, fillColor: Colors.white)),
                const SizedBox(height: 10),
                OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.calendar_today_rounded, size: 18), label: Text('Date: ${_ymd(_date)}')),
                const SizedBox(height: 14),
                const Text('Tap one or more classes', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 0,
                  children: _classes.map((c) => FilterChip(label: Text(c), selected: _picked.contains(c), onSelected: (_) => _toggleClass(c))).toList(),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'Search name, father or roll no', prefixIcon: Icon(Icons.search_rounded), border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
                ),
                if (_selected.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Selected: ${_summary()}', style: const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF334155), fontSize: 12)),
                  ),
              ],
            ),
          ),
          ...body,
          if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text(_error!, style: const TextStyle(color: _red))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
            child: FilledButton(
              onPressed: _busy ? null : _save,
              style: FilledButton.styleFrom(backgroundColor: _orange, minimumSize: const Size.fromHeight(48)),
              child: Text(_busy ? 'Saving...' : 'Save trip (${_selected.length} students)'),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- the four checkpoints
class TripDetailPage extends StatefulWidget {
  const TripDetailPage({super.key, required this.id});
  final String id;

  @override
  State<TripDetailPage> createState() => _TripDetailPageState();
}

class _TripDetailPageState extends State<TripDetailPage> {
  Map<String, dynamic> _trip = {};
  List<Map<String, dynamic>> _students = [];
  int _step = 0;
  bool _loading = true;
  String? _error;

  bool get _closed => '${_trip['status']}' == 'closed';
  bool get _canEdit => _trip['canEdit'] == true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final d = await ErpApi.getJson('/api/mobile/trips?op=detail&id=${Uri.encodeQueryComponent(widget.id)}');
      if (!mounted) return;
      setState(() {
        _trip = Map<String, dynamic>.from((d['trip'] as Map?) ?? {});
        _students = _maps(d['students']);
        _loading = false;
        _error = null;
      });
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  bool _m(Map<String, dynamic> s, int k) {
    final l = (s['m'] as List?) ?? const [];
    return k < l.length && l[k] == true;
  }

  // Students who should be checked at this step but are not yet.
  List<Map<String, dynamic>> get _missing {
    return _students.where((s) => (_step == 0 || _m(s, _step - 1)) && !_m(s, _step)).toList();
  }

  int get _expected => _students.where((s) => _step == 0 || _m(s, _step - 1)).length;
  int get _done => _students.where((s) => _m(s, _step)).length;

  Future<void> _mark(List<String> ids, bool present) async {
    if (ids.isEmpty || _closed) return;
    setState(() {
      for (final s in _students) {
        if (ids.contains('${s['id']}')) {
          final l = ((s['m'] as List?) ?? const []).map((e) => e == true).toList();
          while (l.length < 4) {
            l.add(false);
          }
          l[_step] = present;
          s['m'] = l;
        }
      }
    });
    try {
      await ErpApi.postAuth('/api/mobile/trips', {'op': 'mark', 'id': widget.id, 'step': _step, 'studentIds': ids, 'present': present});
    } on ErpException catch (e) {
      if (mounted) _toast(context, e.message);
      _load();
    }
  }

  Future<void> _edit() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) => TripFormPage(trip: _trip, students: _students)));
    if (ok == true && mounted) _load();
  }

  Future<void> _toggleClosed() async {
    if (!_closed && _missing.isNotEmpty) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Students are still missing'),
          content: Text('${_missing.length} student(s) are not marked at this checkpoint. Close the trip anyway?'),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Close trip', style: TextStyle(color: _red))),
          ],
        ),
      );
      if (yes != true) return;
    }
    try {
      await ErpApi.postAuth('/api/mobile/trips', {'op': 'status', 'id': widget.id, 'status': _closed ? 'active' : 'closed'});
      if (mounted) _load();
    } on ErpException catch (e) {
      if (mounted) _toast(context, e.message);
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this trip?'),
        content: const Text('The trip and all its checkpoint records will be removed.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete', style: TextStyle(color: _red))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await ErpApi.postAuth('/api/mobile/trips', {'op': 'delete', 'id': widget.id});
      if (mounted) Navigator.of(context).pop();
    } on ErpException catch (e) {
      if (mounted) _toast(context, e.message);
    }
  }

  Widget _stepChips() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Row(
        children: List.generate(4, (k) {
          final n = _students.where((s) => _m(s, k)).length;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text('${_stepShort[k]} ($n)'),
              selected: _step == k,
              onSelected: (_) => setState(() => _step = k),
            ),
          );
        }),
      ),
    );
  }

  Widget _summary() {
    final missing = _missing;
    final allDone = _students.isNotEmpty && missing.isEmpty && _expected > 0;
    final color = missing.isNotEmpty ? _red : _green;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha(110)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_stepTitle[_step], style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 15)),
          Text(_stepHint[_step], style: const TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 8),
          Text('Marked $_done of $_expected${_step > 0 ? ' (students who were on the previous checkpoint)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700, color: _ink)),
          if (allDone)
            const Padding(padding: EdgeInsets.only(top: 6), child: Text('Everyone is accounted for at this checkpoint.', style: TextStyle(color: _green, fontWeight: FontWeight.w800)))
          else if (missing.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('MISSING (${missing.length}):', style: const TextStyle(fontWeight: FontWeight.w900, color: _red)),
            const SizedBox(height: 4),
            ...missing.map((s) {
              final phone = '${s['phone'] ?? ''}'.trim();
              return InkWell(
                onTap: phone.isEmpty
                    ? null
                    : () {
                        Clipboard.setData(ClipboardData(text: phone));
                        _toast(context, 'Phone number copied.');
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text('${s['name']}  |  ${_classLabel(s)}  |  ${phone.isEmpty ? 'no phone' : phone}', style: const TextStyle(color: _red, fontWeight: FontWeight.w700, fontSize: 13)),
                ),
              );
            }),
          ],
          if (!_closed) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton(onPressed: missing.isEmpty ? null : () => _mark(missing.map((s) => '${s['id']}').toList(), true), child: const Text('Mark all present')),
                const SizedBox(width: 8),
                TextButton(onPressed: _done == 0 ? null : () => _mark(_students.where((s) => _m(s, _step)).map((s) => '${s['id']}').toList(), false), child: const Text('Clear this checkpoint')),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(Map<String, dynamic> s) {
    final on = _m(s, _step);
    final blocked = _step > 0 && !_m(s, _step - 1);
    final times = ((s['at'] as List?) ?? const []);
    final by = ((s['by'] as List?) ?? const []);
    final stamp = on && _step < times.length ? DateTime.tryParse('${times[_step]}')?.toLocal() : null;
    String two(int x) => x < 10 ? '0$x' : '$x';
    final who = on && _step < by.length ? '${by[_step]}' : '';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFDCFCE7) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: on ? _green : const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Checkbox(
            value: on,
            activeColor: _green,
            onChanged: _closed ? null : (v) => _mark(['${s['id']}'], v == true),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _studentLines(s),
                if (blocked) const Text('Was not marked at the previous checkpoint', style: TextStyle(fontSize: 11, color: _red, fontWeight: FontWeight.w700)),
                if (stamp != null) Text('Marked ${two(stamp.hour)}:${two(stamp.minute)}${who.isEmpty ? '' : ' by $who'}', style: const TextStyle(fontSize: 11, color: _green, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[];
    if (_canEdit) {
      if (!_closed) actions.add(IconButton(onPressed: _edit, icon: const Icon(Icons.edit_rounded, color: Colors.white)));
      actions.add(IconButton(onPressed: _toggleClosed, icon: Icon(_closed ? Icons.lock_open_rounded : Icons.lock_rounded, color: Colors.white)));
      actions.add(IconButton(onPressed: _delete, icon: const Icon(Icons.delete_rounded, color: Colors.white)));
    }
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4EC),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(
              title: '${_trip['name'] ?? 'Trip'}',
              subtitle: '${_trip['destination'] ?? ''}  |  ${_trip['date'] ?? ''}${_closed ? '  |  CLOSED' : ''}',
              onBack: () => Navigator.of(context).pop(),
              actions: actions,
            ),
            if (_loading && _students.isEmpty)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _students.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(_error!, style: const TextStyle(color: _muted)),
                    const SizedBox(height: 10),
                    FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
                  ],
                ),
              )
            else ...[
              _stepChips(),
              _summary(),
              ..._students.map(_row),
            ],
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}