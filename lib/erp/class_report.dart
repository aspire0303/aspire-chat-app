import 'package:flutter/material.dart';

import 'erp_api.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);
const _amber = Color(0xFFF59E0B);
const _teal = Color(0xFF0F766E);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _fmt(dynamic v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null) return '-';
  return n == n.roundToDouble() ? n.round().toString() : n.toStringAsFixed(1);
}

List<Map<String, dynamic>> _list(dynamic v) =>
    ((v as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

String _day(dynamic iso) {
  final p = '$iso'.split('-');
  if (p.length != 3) return '$iso';
  final m = int.tryParse(p[1]) ?? 0;
  if (m < 1 || m > 12) return '$iso';
  return '${int.tryParse(p[2]) ?? p[2]} ${_months[m - 1]}';
}

class ClassReportPage extends StatefulWidget {
  final String examId;
  final String cls;
  const ClassReportPage({super.key, required this.examId, required this.cls});

  @override
  State<ClassReportPage> createState() => _ClassReportPageState();
}

class _ClassReportPageState extends State<ClassReportPage> {
  Map<String, dynamic> _d = {};
  bool _loading = true;
  String? _error;
  String _subject = '';
  String _q = '';
  bool _pubBusy = false;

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
      final d = await ErpApi.getJson('/api/mobile/class-report?examId=${Uri.encodeQueryComponent(widget.examId)}&cls=${Uri.encodeQueryComponent(widget.cls)}');
      if (!mounted) return;
      setState(() {
        _d = Map<String, dynamic>.from(d);
        _loading = false;
      });
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.unauthorized ? 'Your session expired. Go back and sign in again.' : e.message;
        _loading = false;
      });
    }
  }

  Future<void> _setPublished(bool publish, {bool force = false}) async {
    final name = '${_d['examName'] ?? ''}';
    if (!force) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(publish ? 'Publish results?' : 'Unpublish results?'),
          content: Text(publish
              ? '$name for ${widget.cls} will be visible to the parents of this class, and they will be notified.'
              : 'Parents of ${widget.cls} will no longer see $name.'),
          actions: [
            TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(publish ? 'Publish' : 'Unpublish')),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _pubBusy = true);
    try {
      final r = await ErpApi.postJson('/api/mobile/class-report/publish', {'examId': widget.examId, 'cls': widget.cls, 'publish': publish, 'force': force});
      if (!mounted) return;
      if (r['needsConfirm'] == true) {
        setState(() => _pubBusy = false);
        final go = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Marks are missing'),
            content: Text('${r['incomplete']} student(s) have missing marks. Publish anyway?'),
            actions: [
              TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Publish anyway')),
            ],
          ),
        );
        if (go == true && mounted) await _setPublished(true, force: true);
        return;
      }
      setState(() {
        _d['published'] = r['published'] == true;
        _pubBusy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(publish ? 'Published. ${r['notified'] ?? 0} parent account(s) notified.' : 'Unpublished.')));
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() => _pubBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget? _publishBar() {
    if (_loading || _error != null || _d['canPublish'] != true) return null;
    final published = _d['published'] == true;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
        child: published
            ? OutlinedButton.icon(
                onPressed: _pubBusy ? null : () => _setPublished(false),
                icon: const Icon(Icons.visibility_off_rounded),
                label: const Text('Unpublish (hide from parents)'),
              )
            : FilledButton.icon(
                onPressed: _pubBusy ? null : () => _setPublished(true),
                icon: const Icon(Icons.send_rounded),
                label: const Text('Publish to parents'),
              ),
      ),
    );
  }

  Widget _pill(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
      );

  BoxDecoration get _card => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 12, offset: Offset(0, 6))],
      );

  Color _resColor(String res) => res == 'Pass' ? _green : (res == 'Fail' ? _red : _amber);

  Widget _testChips(List<Map<String, dynamic>> tests, {bool withSubject = true}) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in tests)
          _pill(
            '${_day(t['date'])}${withSubject ? ' ${t['subject']}' : ''}: ${t['absent'] == true ? 'Abs' : _fmt(t['obtained'])}/${_fmt(t['total'])}',
            t['absent'] == true ? _red : _teal,
          ),
      ],
    );
  }

  Widget _student(Map<String, dynamic> s) {
    final subs = _list(s['subjects']);
    final tests = _list(s['tests']);
    final res = '${s['result'] ?? ''}';
    final pct = s['percent'] == null ? '-' : '${_fmt(s['percent'])}%';
    final pos = s['position'];
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      decoration: _card,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          leading: Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: _teal, borderRadius: BorderRadius.circular(14)),
            child: Text('${s['rollNo']}'.isEmpty ? '-' : '${s['rollNo']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
          title: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
          subtitle: Text('${_fmt(s['obtainedMarks'])} / ${_fmt(s['totalMarks'])}  -  $pct${pos != null ? '  -  Position $pos' : ''}', style: const TextStyle(fontSize: 12, color: _muted)),
          trailing: res.isEmpty ? null : _pill(res == 'Fail' ? 'Needs work' : res, _resColor(res)),
          children: [
            for (final sb in subs)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    Expanded(child: Text('${sb['subject']}', style: const TextStyle(fontWeight: FontWeight.w700, color: _ink, fontSize: 13))),
                    Text(sb['absent'] == true ? 'Absent' : '${_fmt(sb['obtained'])} / ${_fmt(sb['total'])}', style: const TextStyle(fontSize: 13, color: _ink)),
                    SizedBox(width: 56, child: Text(sb['percent'] == null ? '-' : '${_fmt(sb['percent'])}%', textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: _muted))),
                  ],
                ),
              ),
            if (tests.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Align(alignment: Alignment.centerLeft, child: Text('MARKS BY DATE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _muted))),
              const SizedBox(height: 6),
              Align(alignment: Alignment.centerLeft, child: _testChips(tests)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _subjectRow(Map<String, dynamic> s) {
    final subs = _list(s['subjects']);
    final sub = subs.firstWhere((x) => '${x['subject']}' == _subject, orElse: () => <String, dynamic>{});
    final tests = _list(s['tests']).where((t) => '${t['subject']}' == _subject).toList();
    final got = sub['absent'] == true ? 'Absent' : '${_fmt(sub['obtained'])} / ${_fmt(sub['total'])}';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _teal, borderRadius: BorderRadius.circular(12)),
                child: Text('${s['rollNo']}'.isEmpty ? '-' : '${s['rollNo']}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 12)),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink))),
              Text(sub.isEmpty ? '-' : got, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
            ],
          ),
          if (tests.isNotEmpty) ...[
            const SizedBox(height: 8),
            _testChips(tests, withSubject: false),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final students = _list(_d['students']);
    final subjects = ((_d['subjects'] as List?) ?? []).map((e) => '$e').toList();
    final dates = (_d['dates'] as List?) ?? [];
    final stats = Map<String, dynamic>.from((_d['stats'] as Map?) ?? {});
    final q = _q.trim().toLowerCase();
    final shown = q.isEmpty ? students : students.where((r) => '${r['name']} ${r['rollNo']}'.toLowerCase().contains(q)).toList();
    final published = _d['published'] == true;
    return Scaffold(
      backgroundColor: const Color(0xFFEAF5EE),
      bottomNavigationBar: _publishBar(),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(8, top + 8, 16, 18),
              decoration: const BoxDecoration(
                gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF064E3B), Color(0xFF16A34A), Color(0xFF4ADE80)]),
                borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
                boxShadow: [BoxShadow(color: Color(0x5516A34A), blurRadius: 24, offset: Offset(0, 12))],
              ),
              child: Row(
                children: [
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded, color: Colors.white)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Class report', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                        Text('${_d['examName'] ?? ''}  -  ${widget.cls}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_loading)
              const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: _red)),
                    const SizedBox(height: 12),
                    FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
                  ],
                ),
              )
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _pill('Students ${_fmt(stats['students'])}', _teal),
                    _pill('Passed ${_fmt(stats['passed'])}', _green),
                    _pill('Average ${stats['average'] == null ? '-' : '${_fmt(stats['average'])}%'}', _amber),
                    if (_d['periodic'] == true) _pill('Test dates ${dates.length}', _teal),
                    _pill(published ? 'Visible to parents' : 'Not published yet', published ? _green : _muted),
                  ],
                ),
              ),
              if (subjects.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('All subjects', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                        selected: _subject.isEmpty,
                        onSelected: (_) => setState(() => _subject = ''),
                      ),
                      for (final sb in subjects)
                        ChoiceChip(
                          label: Text(sb, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                          selected: _subject == sb,
                          onSelected: (_) => setState(() => _subject = sb),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: TextField(
                  onChanged: (v) => setState(() => _q = v),
                  decoration: InputDecoration(
                    hintText: 'Search by name or roll number',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                  ),
                ),
              ),
              if (shown.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No marks entered yet for this exam and class.', style: TextStyle(color: _muted))))
              else
                for (final r in shown) (_subject.isEmpty ? _student(r) : _subjectRow(r)),
            ],
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}