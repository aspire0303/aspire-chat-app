import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'erp_api.dart';
import 'advance_leave.dart';

const Color _green = Color(0xFF15803D);
const Color _red = Color(0xFFDC2626);
const Color _amber = Color(0xFFD97706);
const Color _blue = Color(0xFF1D4ED8);
const Color _ink = Color(0xFF0F172A);
const Color _muted = Color(0xFF64748B);
const Color _bg = Color(0xFFFFF4EB);
const Color _accent = Color(0xFF7C3AED);

String _err(Object e) => e is ErpException ? e.message : '$e';

class _St {
  final String key;
  final String label;
  final Color color;
  const _St(this.key, this.label, this.color);
}

const List<_St> _sts = [
  _St('present', 'Present', _green),
  _St('absent', 'Absent', _red),
  _St('leave', 'Leave', _blue),
  _St('half', 'Half day', _amber),
];

const List<String> _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const List<String> _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _two(int n) => n < 10 ? '0$n' : '$n';
String _iso(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
DateTime _parse(String s) {
  final p = s.split('-');
  if (p.length != 3) return DateTime.now();
  return DateTime(int.tryParse(p[0]) ?? 2000, int.tryParse(p[1]) ?? 1, int.tryParse(p[2]) ?? 1);
}

String _nice(String s) {
  if (s.isEmpty) return '';
  final d = _parse(s);
  return '${_dayNames[d.weekday - 1]}, ${_two(d.day)} ${_monthNames[d.month - 1]} ${d.year}';
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog();
  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final TextEditingController _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Leave reason (optional)'),
      content: TextField(
        controller: _c,
        maxLength: 120,
        autofocus: true,
        style: const TextStyle(color: _ink),
        decoration: const InputDecoration(hintText: 'e.g. Fever'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(''), child: const Text('Skip')),
        TextButton(onPressed: () => Navigator.of(context).pop(_c.text.trim()), child: const Text('OK')),
      ],
    );
  }
}

class AdminAttendancePage extends StatefulWidget {
  const AdminAttendancePage({super.key});
  @override
  State<AdminAttendancePage> createState() => _AdminAttendancePageState();
}

class _AdminAttendancePageState extends State<AdminAttendancePage> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _classes = [];
  List<Map<String, dynamic>> _roster = [];
  final Map<String, Map<String, dynamic>> _entries = {};
  Map<String, dynamic> _advance = {};
  String _today = '';
  String _date = '';
  String? _cls;
  String? _sec;
  bool _saved = false;
  bool _holiday = false;
  bool _loading = true;
  bool _busy = false;
  bool _dirty = false;
  bool _remoteChanged = false;
  bool _inFlight = false;
  String _markedBy = '';
  String _markedAt = '';
  String _sig = '';
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boot();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _poll();
  }

  void _poll() {
    if (!mounted || _cls == null || _sec == null || _busy) return;
    _loadDay(quiet: true);
  }

  Future<void> _boot() async {
    try {
      final d = await ErpApi.getJson('/api/mobile/admin/attendance?op=classes');
      if (!mounted) return;
      final list = <Map<String, dynamic>>[];
      final raw = d['classes'];
      if (raw is List) {
        for (final c in raw) {
          if (c is Map) list.add(Map<String, dynamic>.from(c));
        }
      }
      setState(() {
        _classes = list;
        _today = '${d['today'] ?? ''}';
        _date = _today;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = _err(e);
        _loading = false;
      });
    }
  }

  List<String> _sectionsOf(String? cls) {
    if (cls == null) return [];
    for (final c in _classes) {
      if ('${c['className']}' == cls) {
        final s = c['sections'];
        if (s is List) return s.map((e) => '$e').toList();
      }
    }
    return [];
  }

  Future<void> _loadDay({bool quiet = false}) async {
    final cls = _cls;
    final sec = _sec;
    final date = _date;
    if (cls == null || sec == null || date.isEmpty) return;
    if (quiet && _inFlight) return;
    _inFlight = true;
    if (!quiet) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final q = '/api/mobile/admin/attendance?date=${Uri.encodeQueryComponent(date)}&cls=${Uri.encodeQueryComponent(cls)}&sec=${Uri.encodeQueryComponent(sec)}';
      final d = await ErpApi.getJson(q);
      if (!mounted) return;
      if (cls != _cls || sec != _sec || date != _date) return;
      final sig = jsonEncode([d['roster'], d['entries'], d['advance'], d['saved']]);
      if (quiet) {
        if (sig == _sig) return;
        if (_dirty) {
          if (!_remoteChanged) setState(() => _remoteChanged = true);
          return;
        }
      }
      _apply(d, sig);
    } catch (e) {
      if (!quiet && mounted) {
        setState(() {
          _error = _err(e);
          _loading = false;
        });
      }
    } finally {
      _inFlight = false;
    }
  }

  void _apply(Map<String, dynamic> d, String sig) {
    final roster = <Map<String, dynamic>>[];
    final rawRoster = d['roster'];
    if (rawRoster is List) {
      for (final r in rawRoster) {
        if (r is Map) roster.add(Map<String, dynamic>.from(r));
      }
    }
    final ents = d['entries'] is Map ? d['entries'] as Map : <dynamic, dynamic>{};
    final adv = d['advance'] is Map ? Map<String, dynamic>.from(d['advance'] as Map) : <String, dynamic>{};
    final saved = d['saved'] == true;
    final next = <String, Map<String, dynamic>>{};
    var hol = 0;
    for (final r in roster) {
      final id = '${r['studentId']}';
      final e = ents[id];
      if (e is Map) {
        final st = '${e['status']}';
        if (st == 'holiday') {
          hol++;
          continue;
        }
        if (st == 'present' || st == 'absent' || st == 'leave' || st == 'half') {
          final m = <String, dynamic>{'status': st};
          final lt = '${e['leaveTime'] ?? ''}';
          final rs = '${e['reason'] ?? ''}';
          if (lt.isNotEmpty) m['leaveTime'] = lt;
          if (rs.isNotEmpty) m['reason'] = rs;
          next[id] = m;
        }
      } else if (!saved && adv.containsKey(id)) {
        final a = adv[id];
        final rs = a is Map ? '${a['reason'] ?? ''}' : '';
        next[id] = <String, dynamic>{'status': 'leave', if (rs.isNotEmpty) 'reason': rs};
      }
    }
    setState(() {
      _roster = roster;
      _entries
        ..clear()
        ..addAll(next);
      _advance = adv;
      _saved = saved;
      _holiday = roster.isNotEmpty && hol == roster.length;
      _markedBy = '${d['markedBy'] ?? ''}';
      _markedAt = '${d['markedAt'] ?? ''}';
      _sig = sig;
      _dirty = false;
      _remoteChanged = false;
      _loading = false;
      _error = null;
    });
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('You have unsaved attendance changes.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Keep editing')),
          TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Discard')),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _pickClass(String? v) async {
    if (v == null || v == _cls) return;
    if (!await _confirmDiscard()) return;
    final secs = _sectionsOf(v);
    setState(() {
      _cls = v;
      _sec = secs.length == 1 ? secs.first : null;
      _roster = [];
      _entries.clear();
      _dirty = false;
      _saved = false;
      _sig = '';
      _error = null;
      _remoteChanged = false;
    });
    if (_sec != null) await _loadDay();
  }

  Future<void> _pickSection(String? v) async {
    if (v == null || v == _sec) return;
    if (!await _confirmDiscard()) return;
    setState(() {
      _sec = v;
      _roster = [];
      _entries.clear();
      _dirty = false;
      _saved = false;
      _sig = '';
      _error = null;
      _remoteChanged = false;
    });
    await _loadDay();
  }

  Future<void> _setDate(String s) async {
    if (s == _date || s.isEmpty) return;
    if (!await _confirmDiscard()) return;
    setState(() {
      _date = s;
      _dirty = false;
      _sig = '';
      _remoteChanged = false;
    });
    await _loadDay();
  }

  Future<void> _shift(int n) async {
    final d = _parse(_date);
    final nd = DateTime(d.year, d.month, d.day + n);
    final s = _iso(nd);
    if (_today.isNotEmpty && s.compareTo(_today) > 0) return;
    await _setDate(s);
  }

  Future<void> _pickDate() async {
    if (_today.isEmpty) return;
    final d = await showDatePicker(
      context: context,
      initialDate: _parse(_date),
      firstDate: DateTime(2020),
      lastDate: _parse(_today),
    );
    if (d == null) return;
    await _setDate(_iso(d));
  }

  Future<void> _refreshTap() async {
    if (!await _confirmDiscard()) return;
    await _loadDay();
  }

  Future<void> _reload() async {
    setState(() => _dirty = false);
    await _loadDay();
  }

  Future<void> _set(String id, String status) async {
    final old = _entries[id];
    if (old != null && old['status'] == status && status != 'half') return;
    final e = <String, dynamic>{'status': status};
    if (status == 'half') {
      final t = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 11, minute: 0),
        helpText: 'Time the student leaves',
      );
      if (t == null || !mounted) return;
      e['leaveTime'] = '${_two(t.hour)}:${_two(t.minute)}';
    } else if (status == 'leave') {
      final r = await showDialog<String>(context: context, builder: (_) => const _ReasonDialog());
      if (!mounted) return;
      if (r != null && r.isNotEmpty) e['reason'] = r;
    }
    setState(() {
      _entries[id] = e;
      _dirty = true;
    });
  }

  void _markRestPresent() {
    setState(() {
      for (final r in _roster) {
        final id = '${r['studentId']}';
        if (!_entries.containsKey(id)) _entries[id] = <String, dynamic>{'status': 'present'};
      }
      _dirty = true;
    });
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _save() async {
    final missing = _roster.where((r) => !_entries.containsKey('${r['studentId']}')).length;
    if (missing > 0) {
      _snack('$missing student(s) are not marked yet.');
      return;
    }
    if (_date != _today) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Change past attendance?'),
          content: Text('You are saving attendance for ${_nice(_date)}.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
            TextButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Save')),
          ],
        ),
      );
      if (ok != true) return;
    }
    setState(() => _busy = true);
    try {
      await ErpApi.postJson('/api/mobile/admin/attendance', {
        'date': _date,
        'className': _cls,
        'section': _sec,
        'entries': _entries,
      });
      _snack('Attendance saved.');
      if (mounted) setState(() => _dirty = false);
      await _loadDay();
    } catch (e) {
      _snack(_err(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int _count(String k) => _entries.values.where((e) => e['status'] == k).length;

  String _stamp() {
    if (!_saved) return 'Not saved yet';
    String when = '';
    try {
      final t = DateTime.parse(_markedAt).toLocal();
      when = ' - ${_two(t.day)} ${_monthNames[t.month - 1]} ${_two(t.hour)}:${_two(t.minute)}';
    } catch (_) {}
    return 'Saved by ${_markedBy.isEmpty ? 'staff' : _markedBy}$when';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        title: const Text('Attendance', style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          IconButton(
            tooltip: 'Advance leave',
            onPressed: (_cls == null || _sec == null)
                ? null
                : () async {
                    if (!await _confirmDiscard()) return;
                    if (!mounted) return;
                    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => AdvanceLeavePage(className: _cls!, section: _sec!, roster: _roster)));
                    if (mounted) await _loadDay();
                  },
            icon: const Icon(Icons.event_available_rounded),
          ),
          IconButton(tooltip: 'Refresh', onPressed: _refreshTap, icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _body(),
      bottomNavigationBar: _bottom(),
    );
  }

  Widget _body() {
    if (_loading && _classes.isEmpty && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_classes.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error ?? 'No classes found.', textAlign: TextAlign.center, style: const TextStyle(color: _ink, fontSize: 15)),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                setState(() {
                  _loading = true;
                  _error = null;
                });
                _boot();
              },
              child: const Text('Retry'),
            ),
          ]),
        ),
      );
    }
    return Column(children: [
      _controls(),
      if (_remoteChanged) _banner(),
      if (_holiday) _holidayNote(),
      Expanded(child: _list()),
    ]);
  }

  Widget _drop(String label, String? value, List<DropdownMenuItem<String>> items, ValueChanged<String?> onChanged) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          hint: const Text('Select'),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _controls() {
    final secs = _sectionsOf(_cls);
    final canNext = _today.isNotEmpty && _date.compareTo(_today) < 0;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded, color: _ink)),
          Expanded(
            child: InkWell(
              onTap: _pickDate,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.calendar_month_rounded, size: 18, color: _green),
                  const SizedBox(width: 6),
                  Text(_nice(_date), style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
          ),
          IconButton(
            onPressed: canNext ? () => _shift(1) : null,
            icon: Icon(Icons.chevron_right_rounded, color: canNext ? _ink : const Color(0xFFCBD5E1)),
          ),
        ]),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(
            child: _drop(
              'Class',
              _cls,
              _classes
                  .map((c) => DropdownMenuItem<String>(
                        value: '${c['className']}',
                        child: Text('${c['className']}', style: const TextStyle(color: _ink, fontSize: 15)),
                      ))
                  .toList(),
              _pickClass,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _drop(
              'Section',
              _sec,
              secs
                  .map((s) => DropdownMenuItem<String>(
                        value: s,
                        child: Text(s.isEmpty ? 'No section' : s, style: const TextStyle(color: _ink, fontSize: 15)),
                      ))
                  .toList(),
              _pickSection,
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _banner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _amber),
      ),
      child: Row(children: [
        const Icon(Icons.sync_problem_rounded, color: _amber),
        const SizedBox(width: 8),
        const Expanded(
          child: Text('This class was changed in the ERP while you were editing.', style: TextStyle(color: _ink, fontSize: 13)),
        ),
        TextButton(onPressed: _reload, child: const Text('Reload')),
      ]),
    );
  }

  Widget _holidayNote() {
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFDBEAFE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _blue),
      ),
      child: const Text(
        'This day is marked as a public holiday in the ERP. Saving here replaces the holiday with the marks below.',
        style: TextStyle(color: _ink, fontSize: 13),
      ),
    );
  }

  Widget _list() {
    if (_cls == null || _sec == null) {
      return const Center(child: Text('Choose a class and section.', style: TextStyle(color: _muted, fontSize: 15)));
    }
    if (_loading && _roster.isEmpty) return const Center(child: CircularProgressIndicator());
    if (_error != null && _roster.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: _red, fontSize: 15)),
        ),
      );
    }
    if (_roster.isEmpty) {
      return const Center(child: Text('No students in this class and section.', style: TextStyle(color: _muted, fontSize: 15)));
    }
    return RefreshIndicator(
      onRefresh: _refreshTap,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        itemCount: _roster.length + 1,
        itemBuilder: (c, i) => i == 0 ? _summary() : _tile(_roster[i - 1]),
      ),
    );
  }

  Widget _chip(String label, int n, Color col) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(20)),
      child: Text('$label $n', style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800)),
    );
  }

  Widget _summary() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            _chip('P', _count('present'), _green),
            _chip('A', _count('absent'), _red),
            _chip('L', _count('leave'), _blue),
            _chip('H', _count('half'), _amber),
            _chip('Total', _roster.length, _ink),
          ]),
        ),
        const SizedBox(height: 4),
        Row(children: [
          Expanded(child: Text(_stamp(), style: const TextStyle(color: _muted, fontSize: 12))),
          TextButton(onPressed: _markRestPresent, child: const Text('Mark unmarked present')),
        ]),
      ]),
    );
  }

  Widget _btn(_St s, bool sel, VoidCallback onTap) {
    return Material(
      color: sel ? s.color : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: s.color)),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: SizedBox(
          height: 38,
          child: Center(
            child: Text(s.label, style: TextStyle(color: sel ? Colors.white : s.color, fontSize: 12, fontWeight: FontWeight.w800)),
          ),
        ),
      ),
    );
  }

  Widget _tile(Map<String, dynamic> r) {
    final id = '${r['studentId']}';
    final e = _entries[id];
    final cur = e == null ? '' : '${e['status']}';
    String extra = '';
    if (e != null && cur == 'half' && '${e['leaveTime'] ?? ''}'.isNotEmpty) extra = 'Leaves at ${e['leaveTime']}';
    if (e != null && cur == 'leave' && '${e['reason'] ?? ''}'.isNotEmpty) extra = 'Reason: ${e['reason']}';
    final adv = _advance[id];
    final father = '${r['fatherName'] ?? ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cur.isEmpty ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xFFE2E8F0),
            child: FittedBox(child: Text('${r['rollNo'] ?? ''}', style: const TextStyle(color: _ink, fontSize: 12, fontWeight: FontWeight.w800))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${r['name'] ?? ''}', style: const TextStyle(color: _ink, fontSize: 15, fontWeight: FontWeight.w800)),
              if (father.isNotEmpty) Text('S/D of $father', style: const TextStyle(color: _muted, fontSize: 12)),
            ]),
          ),
        ]),
        if (adv != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Advance leave: ${adv is Map ? (adv['reason'] ?? '') : ''}',
              style: const TextStyle(color: _blue, fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        if (extra.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(extra, style: const TextStyle(color: _muted, fontSize: 12)),
          ),
        const SizedBox(height: 8),
        Row(children: [
          for (final s in _sts)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _btn(s, cur == s.key, () => _set(id, s.key)),
              ),
            ),
        ]),
      ]),
    );
  }

  Widget? _bottom() {
    if (_roster.isEmpty) return null;
    final left = _roster.where((r) => !_entries.containsKey('${r['studentId']}')).length;
    final canSave = !_busy && left == 0 && (_dirty || !_saved);
    return Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(children: [
            Expanded(
              child: Text(
                left > 0 ? '$left not marked' : (_dirty ? 'Unsaved changes' : (_saved ? 'All saved' : 'Ready to save')),
                style: TextStyle(color: left > 0 ? _red : _ink, fontSize: 14, fontWeight: FontWeight.w800),
              ),
            ),
            ElevatedButton.icon(
              onPressed: canSave ? _save : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                disabledBackgroundColor: const Color(0xFFCBD5E1),
                disabledForegroundColor: const Color(0xFF475569),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              ),
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(_saved ? 'Save changes' : 'Save attendance', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      ),
    );
  }
}