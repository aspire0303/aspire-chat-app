import 'dart:async';

import 'package:flutter/material.dart';
import 'campus_gate.dart';

import 'charts.dart' show lighten, darken;
import 'erp_api.dart';
import 'school_api.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);
const _amber = Color(0xFFF59E0B);
const _blue = Color(0xFF2563EB);
const _orange = Color(0xFFEA580C);
const _teal = Color(0xFF0F766E);
const _bg = Color(0xFFEFF3F4);
const _dot = '\u00B7';

const _ratingLabels = <String, String>{
  'fair': 'Fair',
  'good': 'Good',
  'excellent': 'Excellent',
  'very_satisfied': 'Very satisfied',
};

int _n(dynamic v) => v is num ? v.round() : (int.tryParse('${v ?? ''}') ?? 0);

BoxDecoration _cardDeco() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 12, offset: Offset(0, 6))],
    );

Widget _pill(String text, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: c.withAlpha(30), borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 11)),
    );

Widget _errorBox(String msg, VoidCallback retry) => Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          Text(msg, style: const TextStyle(color: _muted)),
          const SizedBox(height: 10),
          FilledButton.icon(onPressed: retry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
        ],
      ),
    );

Color _complaintColor(String s) => s == 'resolved' ? _green : (s == 'in_progress' ? _blue : _amber);
String _complaintLabel(String s) => s == 'resolved' ? 'Resolved' : (s == 'in_progress' ? 'In progress' : 'Open');

Color _leaveColor(String s) {
  switch (s) {
    case 'approved':
      return _green;
    case 'rejected':
      return _red;
    case 'cancelled':
      return _muted;
    default:
      return _amber;
  }
}

String _leaveLabel(String s) {
  switch (s) {
    case 'approved':
      return 'Approved';
    case 'rejected':
      return 'Rejected';
    case 'cancelled':
      return 'Cancelled';
    default:
      return 'Pending';
  }
}

String _roleLabel(String r) {
  switch (r) {
    case 'PARENT':
      return 'parent';
    case 'TEACHER':
      return 'teacher';
    case 'OWNER':
      return 'owner';
    default:
      return 'admin';
  }
}

Widget _seenSign(Map<String, dynamic> c) {
  final at = '${c['seenByParentAt'] ?? ''}';
  final seen = at.isNotEmpty;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(seen ? Icons.done_all_rounded : Icons.done_rounded, size: 16, color: seen ? _blue : _muted),
      const SizedBox(width: 4),
      Flexible(
        child: Text(
          seen ? 'Seen by parent ${shortTime(at)}' : 'Not seen by parent yet',
          style: TextStyle(color: seen ? _blue : _muted, fontWeight: FontWeight.w700, fontSize: 11.5),
        ),
      ),
    ],
  );
}

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.color, this.subtitle});
  final String title;
  final String? subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(8, top + 8, 16, 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [darken(color, 0.35), color, lighten(color, 0.25)]),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: [BoxShadow(color: color.withAlpha(90), blurRadius: 24, offset: const Offset(0, 12))],
      ),
      child: Row(
        children: [
          IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Menu card that loads its own count. The Leave card blinks while requests wait.
// ---------------------------------------------------------------------------
class StaffInboxTile extends StatefulWidget {
  const StaffInboxTile({super.key, required this.kind});
  final String kind; // 'complaints' or 'leave'

  @override
  State<StaffInboxTile> createState() => _StaffInboxTileState();
}

class _StaffInboxTileState extends State<StaffInboxTile> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  Timer? _timer;
  int _count = 0;

  bool get _isLeave => widget.kind == 'leave';

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 60), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _blink.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    var n = 0;
    try {
      if (_isLeave) {
        final l = await SchoolApi.leave();
        n = _n(l['pending']);
      } else {
        final c = await SchoolApi.complaints();
        n = asMaps(c['complaints']).where((x) => '${x['status']}' == 'open' && '${x['direction']}' == 'in' && '${x['byRole']}' == 'PARENT').length;
      }
    } on ErpException catch (_) {
      return;
    }
    if (!mounted) return;
    setState(() => _count = n);
    if (_isLeave && n > 0) {
      if (!_blink.isAnimating) _blink.repeat(reverse: true);
    } else {
      _blink.stop();
      _blink.value = 0;
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => CampusGate(child: _isLeave ? const StaffLeavePage() : const StaffComplaintsPage())));
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final color = _isLeave ? _teal : _orange;
    final icon = _isLeave ? Icons.event_busy_rounded : Icons.report_problem_rounded;
    final label = _isLeave ? 'Leave' : 'Complaints';
    final sub = _isLeave
        ? (_count > 0 ? '$_count waiting for you' : 'Student leave requests')
        : (_count > 0 ? '$_count from parents' : 'Send or view');
    final blinking = _isLeave && _count > 0;
    return GestureDetector(
      onTap: _open,
      child: AnimatedBuilder(
        animation: _blink,
        builder: (context, _) {
          final t = blinking ? _blink.value : 0.0;
          final glow = Color.lerp(color.withAlpha(110), _red.withAlpha(230), t)!;
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighten(color, 0.22), color, darken(color, 0.22)]),
              boxShadow: [BoxShadow(color: glow, blurRadius: 16 + 14 * t, offset: const Offset(0, 9))],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withAlpha((255 * t).round()), width: 3),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  Positioned(right: -16, top: -16, child: Container(width: 74, height: 74, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha(36)))),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Icon(icon, color: Colors.white, size: 26),
                            if (_count > 0)
                              Transform.scale(
                                scale: 1 + 0.18 * t,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: blinking ? _red : Colors.white, borderRadius: BorderRadius.circular(10)),
                                  child: Text('$_count', style: TextStyle(color: blinking ? Colors.white : color, fontWeight: FontWeight.w800, fontSize: 11)),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                        Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 11)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Complaints
// ---------------------------------------------------------------------------
class StaffComplaintsPage extends StatefulWidget {
  const StaffComplaintsPage({super.key});

  @override
  State<StaffComplaintsPage> createState() => _StaffComplaintsPageState();
}

class _StaffComplaintsPageState extends State<StaffComplaintsPage> {
  Map<String, dynamic>? _d;
  String? _error;
  bool _loading = true;
  String _filter = 'all';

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
      final d = await SchoolApi.complaints();
      if (!mounted) return;
      setState(() {
        _d = d;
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

  List<Map<String, dynamic>> get _list {
    final all = asMaps(_d?['complaints']);
    if (_filter == 'pending') return all.where((c) => '${c['status']}' != 'resolved').toList();
    if (_filter == 'resolved') return all.where((c) => '${c['status']}' == 'resolved').toList();
    return all;
  }

  Future<void> _new() async {
    final cats = ((_d?['categories'] as List?) ?? const []).map((e) => '$e').toList();
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _NewParentComplaintPage(categories: cats)));
    if (ok == true && mounted) _load();
  }

  Future<void> _open(Map<String, dynamic> c) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StaffComplaintDetailPage(complaint: c)));
    if (mounted) _load();
  }

  Widget _chip(String key, String label) {
    final on = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: on ? Colors.white : _ink)),
        selected: on,
        selectedColor: _orange,
        backgroundColor: Colors.white,
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }

  Widget _item(Map<String, dynamic> c) {
    final out = '${c['direction']}' == 'out';
    final st = '${c['status']}';
    final student = '${c['studentName'] ?? ''}';
    final about = student.isEmpty ? '' : '$student (${c['className']})';
    final from = out ? 'To parent: ${c['targetParentName'] ?? ''}' : 'From ${_roleLabel('${c['byRole']}')}: ${c['byName']}';
    return GestureDetector(
      onTap: () => _open(c),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.all(14),
        decoration: _cardDeco(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('${c['subject']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink))),
                const SizedBox(width: 8),
                _pill(_complaintLabel(st), _complaintColor(st)),
              ],
            ),
            const SizedBox(height: 4),
            Text(from, style: const TextStyle(color: _muted, fontSize: 12)),
            if (about.isNotEmpty) Text('About $about', style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 2),
            Text('${c['category']} $_dot ${shortDate(c['createdAt'])}', style: const TextStyle(color: _muted, fontSize: 11.5)),
            if (st == 'resolved') Padding(padding: const EdgeInsets.only(top: 4), child: Text('Resolved by ${c['resolvedBy']} $_dot ${shortTime(c['resolvedAt'])}', style: const TextStyle(color: _green, fontSize: 11.5, fontWeight: FontWeight.w700))),if (out) Padding(padding: const EdgeInsets.only(top: 6), child: _seenSign(c)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final pending = _n((_d?['counts'] as Map?)?['pending']);
    return Scaffold(
      backgroundColor: _bg,
      floatingActionButton: _d == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _new,
              backgroundColor: _orange,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Complaint to parent'),
            ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _Header(title: 'Complaints', color: _orange, subtitle: _d == null ? null : '$pending pending'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [_chip('all', 'All'), _chip('pending', 'Pending'), _chip('resolved', 'Resolved')]),
            ),
            if (_loading && _d == null)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _d == null)
              _errorBox(_error!, _load)
            else if (list.isEmpty)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('No complaints here.', style: TextStyle(color: _muted))))
            else
              for (final c in list) _item(c),
            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }
}

class _NewParentComplaintPage extends StatefulWidget {
  const _NewParentComplaintPage({required this.categories});
  final List<String> categories;

  @override
  State<_NewParentComplaintPage> createState() => _NewParentComplaintPageState();
}

class _NewParentComplaintPageState extends State<_NewParentComplaintPage> {
  final _search = TextEditingController();
  final _subject = TextEditingController();
  final _text = TextEditingController();
  List<Map<String, dynamic>> _students = [];
  String _pickedId = '';
  bool _searching = false;
  bool _busy = false;
  String? _error;
  late String _cat;

  @override
  void initState() {
    super.initState();
    _cat = widget.categories.contains('Other') ? 'Other' : (widget.categories.isNotEmpty ? widget.categories.first : 'Other');
    _find();
  }

  @override
  void dispose() {
    _search.dispose();
    _subject.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _find() async {
    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final d = await SchoolApi.findStudents(_search.text.trim());
      if (!mounted) return;
      setState(() {
        _students = asMaps(d['students']);
        _searching = false;
      });
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _searching = false;
      });
    }
  }

  Future<void> _send() async {
    final subject = _subject.text.trim();
    final text = _text.text.trim();
    if (_pickedId.isEmpty) {
      setState(() => _error = 'Choose the student this complaint is about.');
      return;
    }
    if (subject.length < 3 || text.length < 5) {
      setState(() => _error = 'Write a short title and describe the complaint.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SchoolApi.complaintCreate({'category': _cat, 'subject': subject, 'text': text, 'studentId': _pickedId});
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

  @override
  Widget build(BuildContext context) {
    final cats = widget.categories.isEmpty ? <String>['Other'] : widget.categories;
    return Scaffold(
      backgroundColor: _bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          const _Header(title: 'Complaint to parent', color: _orange, subtitle: 'The parent of the chosen student will get it'),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: _cardDeco(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Student', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                const SizedBox(height: 8),
                TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _find(),
                  decoration: InputDecoration(
                    hintText: 'Search by student, father or class',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(onPressed: _find, icon: const Icon(Icons.search_rounded)),
                  ),
                ),
                const SizedBox(height: 8),
                if (_searching)
                  const Padding(padding: EdgeInsets.all(12), child: Center(child: CircularProgressIndicator()))
                else if (_students.isEmpty)
                  const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('No students found.', style: TextStyle(color: _muted)))
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final s in _students)
                          ListTile(
                            dense: true,
                            selected: _pickedId == '${s['id']}',
                            selectedTileColor: _orange.withAlpha(25),
                            title: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text('${s['className']}${'${s['section']}'.isEmpty ? '' : ' $_dot ${s['section']}'}${'${s['fatherName']}'.isEmpty ? '' : ' $_dot Father: ${s['fatherName']}'}'),
                            trailing: _pickedId == '${s['id']}' ? const Icon(Icons.check_circle_rounded, color: _orange) : null,
                            onTap: () => setState(() => _pickedId = '${s['id']}'),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _cat,
                  decoration: const InputDecoration(labelText: 'Category', border: OutlineInputBorder()),
                  items: [for (final c in cats) DropdownMenuItem(value: c, child: Text(c))],
                  onChanged: (v) => setState(() => _cat = v ?? 'Other'),
                ),
                const SizedBox(height: 12),
                TextField(controller: _subject, maxLength: 80, decoration: const InputDecoration(labelText: 'Title', border: OutlineInputBorder())),
                const SizedBox(height: 4),
                TextField(
                  controller: _text,
                  maxLines: 6,
                  maxLength: 1500,
                  decoration: const InputDecoration(labelText: 'Describe the complaint', alignLabelWithHint: true, border: OutlineInputBorder()),
                ),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: const TextStyle(color: _red))),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _send,
                    style: FilledButton.styleFrom(backgroundColor: _orange, padding: const EdgeInsets.symmetric(vertical: 14)),
                    icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded),
                    label: const Text('Send to parent'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

class StaffComplaintDetailPage extends StatefulWidget {
  const StaffComplaintDetailPage({super.key, required this.complaint});
  final Map<String, dynamic> complaint;

  @override
  State<StaffComplaintDetailPage> createState() => _StaffComplaintDetailPageState();
}

class _StaffComplaintDetailPageState extends State<StaffComplaintDetailPage> {
  late Map<String, dynamic> _c;
  final _note = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _c = Map<String, dynamic>.from(widget.complaint);
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _act(String action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await SchoolApi.complaintAction('${_c['id']}', action, note: _note.text.trim());
      final cc = r['complaint'];
      if (!mounted) return;
      setState(() {
        if (cc is Map) _c = Map<String, dynamic>.from(cc);
        _busy = false;
        _note.clear();
      });
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busy = false;
      });
    }
  }

  Widget _box(Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: _cardDeco(),
        child: child,
      );

  @override
  Widget build(BuildContext context) {
    final st = '${_c['status']}';
    final resolved = st == 'resolved';
    final out = '${_c['direction']}' == 'out';
    final history = asMaps(_c['history']);
    final student = '${_c['studentName'] ?? ''}';
    final rating = '${_c['rating'] ?? ''}';
    return Scaffold(
      backgroundColor: _bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _Header(title: '${_c['subject']}', color: _orange, subtitle: _complaintLabel(st)),
          _box(Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                _pill(_complaintLabel(st), _complaintColor(st)),
                const SizedBox(width: 8),
                Flexible(child: Text('${_c['category']} $_dot ${shortDate(_c['createdAt'])}', style: const TextStyle(color: _muted, fontSize: 12))),
              ]),
              const SizedBox(height: 8),
              Text(out ? 'To parent: ${_c['targetParentName'] ?? ''}' : 'From ${_roleLabel('${_c['byRole']}')}: ${_c['byName']}', style: const TextStyle(color: _muted, fontSize: 12.5)),
              if (out) Text('Sent by: ${_c['byName']}', style: const TextStyle(color: _muted, fontSize: 12.5)),
              if (student.isNotEmpty) Text('About $student (${_c['className']})', style: const TextStyle(color: _muted, fontSize: 12.5)),
              if (out) Padding(padding: const EdgeInsets.only(top: 8), child: _seenSign(_c)),
              const SizedBox(height: 10),
              Text('${_c['text']}', style: const TextStyle(color: Color(0xFF334155), height: 1.45)),
            ],
          )),
          if (resolved)
            _box(Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Resolution', style: TextStyle(fontWeight: FontWeight.w800, color: _green)),
                const SizedBox(height: 6),
                Text('${_c['resolutionNote']}', style: const TextStyle(color: Color(0xFF334155), height: 1.4)),
                const SizedBox(height: 4),
                Text('${_c['resolvedBy']} $_dot ${shortTime(_c['resolvedAt'])}', style: const TextStyle(color: _muted, fontSize: 11.5)),
                if (rating.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('Parent rating: ${_ratingLabels[rating] ?? rating}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                  if ('${_c['ratingNote'] ?? ''}'.isNotEmpty) Text('${_c['ratingNote']}', style: const TextStyle(color: Color(0xFF334155))),
                ],
              ],
            )),
          _box(Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('History', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
              const SizedBox(height: 8),
              for (final h in history.reversed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${h['by']} $_dot ${h['action']}', style: const TextStyle(fontWeight: FontWeight.w700, color: _ink, fontSize: 12.5)),
                      if ('${h['note'] ?? ''}'.isNotEmpty) Text('${h['note']}', style: const TextStyle(color: Color(0xFF334155), height: 1.35)),
                      Text(shortTime(h['at']), style: const TextStyle(color: _muted, fontSize: 11)),
                    ],
                  ),
                ),
            ],
          )),
          _box(Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Reply or update', style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
              const SizedBox(height: 8),
              TextField(controller: _note, maxLines: 3, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Write a note (needed to mark solved)')),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: const TextStyle(color: _red))),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _act('reply'),
                    style: FilledButton.styleFrom(backgroundColor: _orange),
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('Send reply'),
                  ),
                  if (st == 'open') OutlinedButton(onPressed: _busy ? null : () => _act('progress'), child: const Text('In progress')),
                  if (!resolved)
                    FilledButton(
                      onPressed: _busy ? null : () => _act('resolve'),
                      style: FilledButton.styleFrom(backgroundColor: _green),
                      child: const Text('Mark solved'),
                    ),
                  if (resolved) OutlinedButton(onPressed: _busy ? null : () => _act('reopen'), child: const Text('Reopen')),
                ],
              ),
            ],
          )),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Leave
// ---------------------------------------------------------------------------
class _NoteDialog extends StatefulWidget {
  const _NoteDialog({required this.title, required this.hint, required this.mustWrite, required this.okLabel, required this.okColor});
  final String title;
  final String hint;
  final bool mustWrite;
  final String okLabel;
  final Color okColor;

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _c = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(controller: _c, maxLines: 3, maxLength: 300, decoration: InputDecoration(hintText: widget.hint, border: const OutlineInputBorder())),
          if (_err != null) Text(_err!, style: const TextStyle(color: _red, fontSize: 12.5)),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: widget.okColor),
          onPressed: () {
            final t = _c.text.trim();
            if (widget.mustWrite && t.length < 3) {
              setState(() => _err = 'Please write the reason.');
              return;
            }
            Navigator.of(context).pop(t);
          },
          child: Text(widget.okLabel),
        ),
      ],
    );
  }
}

class StaffLeavePage extends StatefulWidget {
  const StaffLeavePage({super.key});

  @override
  State<StaffLeavePage> createState() => _StaffLeavePageState();
}

class _StaffLeavePageState extends State<StaffLeavePage> {
  Map<String, dynamic>? _d;
  String? _error;
  bool _loading = true;
  String _filter = 'pending';
  String _busyId = '';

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
      final d = await SchoolApi.leave();
      if (!mounted) return;
      setState(() {
        _d = d;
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

  List<Map<String, dynamic>> get _list {
    final all = asMaps(_d?['requests']);
    if (_filter == 'pending') return all.where((r) => '${r['status']}' == 'pending').toList();
    return all;
  }

  Future<void> _decide(Map<String, dynamic> r, bool approve) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => _NoteDialog(
        title: approve ? 'Approve this leave?' : 'Reject this leave?',
        hint: approve ? 'Note for the parent (optional)' : 'Reason for rejecting (required)',
        mustWrite: !approve,
        okLabel: approve ? 'Approve' : 'Reject',
        okColor: approve ? _green : _red,
      ),
    );
    if (note == null || !mounted) return;
    setState(() => _busyId = '${r['id']}');
    try {
      await SchoolApi.leaveDecide('${r['id']}', approve, note);
      if (!mounted) return;
      setState(() => _busyId = '');
      _load();
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() => _busyId = '');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      _load();
    }
  }

  Widget _chip(String key, String label) {
    final on = _filter == key;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label, style: TextStyle(fontWeight: FontWeight.w700, color: on ? Colors.white : _ink)),
        selected: on,
        selectedColor: _teal,
        backgroundColor: Colors.white,
        onSelected: (_) => setState(() => _filter = key),
      ),
    );
  }

  int _days(String a, String b) {
    final x = DateTime.tryParse(a);
    final y = DateTime.tryParse(b);
    if (x == null || y == null) return 1;
    return y.difference(x).inDays + 1;
  }

  Widget _item(Map<String, dynamic> r) {
    final st = '${r['status']}';
    final from = '${r['from']}';
    final to = '${r['to']}';
    final days = _days(from, to);
    final note = '${r['decisionNote'] ?? ''}';
    final decided = st == 'approved' || st == 'rejected';
    final busy = _busyId == '${r['id']}';
    final section = '${r['section'] ?? ''}';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('${r['studentName']} (${r['className']}${section.isEmpty ? '' : ' $_dot $section'})', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink))),
              _pill(_leaveLabel(st), _leaveColor(st)),
            ],
          ),
          const SizedBox(height: 4),
          Text('${to == from ? from : '$from to $to'}  $_dot  $days ${days == 1 ? 'day' : 'days'}', style: const TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
          Text('Parent: ${r['parentName']}', style: const TextStyle(color: _muted, fontSize: 12)),
          const SizedBox(height: 4),
          Text('${r['reason']}', style: const TextStyle(color: Color(0xFF334155), height: 1.35)),
          if (decided) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: _leaveColor(st).withAlpha(24), borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${st == 'approved' ? 'Approved' : 'Rejected'} by ${r['decidedBy']}', style: TextStyle(color: _leaveColor(st), fontWeight: FontWeight.w800, fontSize: 12.5)),
                  if (note.isNotEmpty) Text(note, style: const TextStyle(color: Color(0xFF334155), height: 1.35)),
                  Text(shortTime(r['decidedAt']), style: const TextStyle(color: _muted, fontSize: 11)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Text('Sent ${shortDate(r['createdAt'])}', style: const TextStyle(color: _muted, fontSize: 11.5)),
          if (st == 'pending') ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : () => _decide(r, true),
                    style: FilledButton.styleFrom(backgroundColor: _green),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Approve'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: busy ? null : () => _decide(r, false),
                    style: FilledButton.styleFrom(backgroundColor: _red),
                    icon: const Icon(Icons.close_rounded),
                    label: const Text('Reject'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    final pending = _n(_d?['pending']);
    return Scaffold(
      backgroundColor: _bg,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _Header(title: 'Leave requests', color: _teal, subtitle: _d == null ? null : '$pending waiting for a decision'),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [_chip('pending', 'Pending'), _chip('all', 'All')]),
            ),
            if (_loading && _d == null)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _d == null)
              _errorBox(_error!, _load)
            else if (list.isEmpty)
              Padding(padding: const EdgeInsets.all(28), child: Center(child: Text(_filter == 'pending' ? 'No pending leave requests.' : 'No leave requests yet.', style: const TextStyle(color: _muted))))
            else
              for (final r in list) _item(r),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}