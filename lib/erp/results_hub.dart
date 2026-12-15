import 'package:flutter/material.dart';

import 'class_report.dart';
import 'erp_api.dart';
import 'school_api.dart' show asMaps;
import 'student_photo.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);
const _amber = Color(0xFFD97706);
const _teal = Color(0xFF0F766E);
const _blue = Color(0xFF2563EB);
const _purple = Color(0xFF7C3AED);
const _bg = Color(0xFFEAF5EE);

double? _dbl(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse('${v ?? ''}');
}

String _fmt(dynamic v) {
  final n = _dbl(v);
  if (n == null) return '-';
  return n == n.roundToDouble() ? n.round().toString() : n.toStringAsFixed(1);
}

String _pct(dynamic v) => _dbl(v) == null ? '-' : '${_fmt(v)}%';
int _int(dynamic v) => (_dbl(v) ?? 0).round();
List<Map<String, dynamic>> _list(dynamic v) => asMaps(v);

BoxDecoration _card([Color? edge]) => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: edge == null ? null : Border.all(color: edge.withAlpha(110), width: 1.5),
      boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 12, offset: Offset(0, 6))],
    );

Widget _pill(String text, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(12)),
      child: Text(text, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
    );

class _Header extends StatelessWidget {
  const _Header({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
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
                Text(title, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                Text(subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget _errorBox(String msg, VoidCallback retry) => Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(msg, textAlign: TextAlign.center, style: const TextStyle(color: _red)),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: retry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
        ],
      ),
    );

// ---------------------------------------------------------------------------
// 1. Results card: weekly tests, monthly tests, semester papers
// ---------------------------------------------------------------------------
class ResultsHubPage extends StatefulWidget {
  const ResultsHubPage({super.key});

  @override
  State<ResultsHubPage> createState() => _ResultsHubPageState();
}

class _ResultsHubPageState extends State<ResultsHubPage> {
  Map<String, dynamic> _d = {};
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
      final d = await ErpApi.getJson('/api/mobile/results');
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

  String _dates(Map<String, dynamic> e) {
    final a = '${e['startDate'] ?? ''}';
    final b = '${e['endDate'] ?? ''}';
    if (a.isEmpty) return '';
    return (b.isEmpty || a == b) ? a : '$a to $b';
  }

  Widget _examTile(Map<String, dynamic> e) {
    final status = '${e['status'] ?? ''}';
    final color = status == 'Published' ? _green : (status == 'Completed' ? _blue : _amber);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      decoration: _card(color),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(12)),
          child: Icon(Icons.workspace_premium_rounded, color: color),
        ),
        title: Text('${e['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
        subtitle: Text(_dates(e), style: const TextStyle(fontSize: 12, color: _muted)),
        trailing: status.isEmpty ? const Icon(Icons.chevron_right_rounded) : _pill(status, color),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ResultsExamPage(examId: '${e['id']}', examName: '${e['name']}'))),
      ),
    );
  }

  Widget _tab(String group, String empty) {
    final list = _list((_d['groups'] as Map?)?[group]);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (list.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Center(child: Text(empty, textAlign: TextAlign.center, style: const TextStyle(color: _muted)))),
          for (final e in list) _examTile(e),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: AppBar(
          backgroundColor: _green,
          foregroundColor: Colors.white,
          title: const Text('Results', style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [IconButton(tooltip: 'Refresh', onPressed: _load, icon: const Icon(Icons.refresh_rounded))],
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [Tab(text: 'Weekly tests'), Tab(text: 'Monthly tests'), Tab(text: 'Semester & papers')],
          ),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : (_error != null
                ? SingleChildScrollView(child: _errorBox(_error!, _load))
                : TabBarView(children: [
                    _tab('weekly', 'No weekly tests yet.'),
                    _tab('monthly', 'No monthly tests yet.'),
                    _tab('semester', 'No semester papers yet.'),
                  ])),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 2. One exam, class by class
// ---------------------------------------------------------------------------
class ResultsExamPage extends StatefulWidget {
  const ResultsExamPage({super.key, required this.examId, required this.examName});
  final String examId;
  final String examName;

  @override
  State<ResultsExamPage> createState() => _ResultsExamPageState();
}

class _ResultsExamPageState extends State<ResultsExamPage> {
  List<Map<String, dynamic>> _classes = [];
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
      final d = await ErpApi.getJson('/api/mobile/results?examId=${Uri.encodeQueryComponent(widget.examId)}');
      if (!mounted) return;
      setState(() {
        _classes = _list(d['classes']);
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

  Widget _stat(String label, String value, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: color.withAlpha(28), borderRadius: BorderRadius.circular(14)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: color)),
            Text(label, style: const TextStyle(fontSize: 10.5, color: _muted, fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _summary() {
    var students = 0;
    var passed = 0;
    var failed = 0;
    var incomplete = 0;
    var sum = 0.0;
    var n = 0;
    for (final c in _classes) {
      students += _int(c['students']);
      passed += _int(c['passed']);
      failed += _int(c['failed']);
      incomplete += _int(c['incomplete']);
      final a = _dbl(c['average']);
      if (a != null && _int(c['entered']) > 0) {
        sum += a;
        n++;
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          _stat('Classes', '${_classes.length}', _teal),
          _stat('Students', '$students', _blue),
          _stat('Passed', '$passed', _green),
          _stat('Failed', '$failed', _red),
          _stat('Average', n == 0 ? '-' : '${_fmt(sum / n)}%', _amber),
          if (incomplete > 0) _stat('Marks missing', '$incomplete', _purple),
        ],
      ),
    );
  }

  Widget _classCard(Map<String, dynamic> c) {
    final entered = _int(c['entered']);
    final passed = _int(c['passed']);
    final rate = entered == 0 ? 0.0 : passed / entered;
    final published = c['published'] == true;
    final incomplete = _int(c['incomplete']);
    final cls = '${c['className']}';
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ResultsAnalysisPage(examId: widget.examId, examName: widget.examName, cls: cls))),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.all(14),
        decoration: _card(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(cls, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink))),
                if (published) _pill('Visible to parents', _green) else _pill('Not published', _muted),
                const Icon(Icons.chevron_right_rounded, color: _muted),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _pill('${_int(c['students'])} students', _blue),
                _pill('Passed $passed', _green),
                _pill('Failed ${_int(c['failed'])}', _red),
                _pill('Average ${_pct(c['average'])}', _amber),
                _pill('Highest ${_pct(c['highest'])}', _teal),
                if (incomplete > 0) _pill('$incomplete incomplete', _purple),
              ],
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: rate,
                minHeight: 8,
                backgroundColor: _red.withAlpha(45),
                valueColor: const AlwaysStoppedAnimation<Color>(_green),
              ),
            ),
            const SizedBox(height: 4),
            Text(entered == 0 ? 'No marks entered yet' : 'Pass rate ${_fmt(rate * 100)}% of $entered students with marks', style: const TextStyle(fontSize: 11.5, color: _muted)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _Header(title: widget.examName, subtitle: 'Tap a class for top achievers and students who need attention'),
            if (_loading)
              const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              _errorBox(_error!, _load)
            else ...[
              _summary(),
              if (_classes.isEmpty) const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('No classes found for this exam.', style: TextStyle(color: _muted)))),
              for (final c in _classes) _classCard(c),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. One class: top achievers, students who need attention, subjects, grades
// ---------------------------------------------------------------------------
List<Map<String, dynamic>> _failedSubs(Map<String, dynamic> s) =>
    _list(s['subjects']).where((x) => x['pass'] == false && x['absent'] != true && x['pending'] != true).toList();

String _subLine(Map<String, dynamic> x) => '${x['subject']} ${_fmt(x['obtained'])}/${_fmt(x['total'])}';

String _strengthNote(Map<String, dynamic> s) {
  final subs = _list(s['subjects']).where((x) => _dbl(x['percent']) != null && x['absent'] != true).toList();
  if (subs.isEmpty) return '';
  subs.sort((a, b) => _dbl(b['percent'])!.compareTo(_dbl(a['percent'])!));
  final best = subs.first;
  final weak = subs.last;
  if (subs.length == 1) return '${best['subject']} ${_pct(best['percent'])}';
  return 'Strongest: ${best['subject']} ${_pct(best['percent'])}.  Weakest: ${weak['subject']} ${_pct(weak['percent'])}.';
}

List<String> _reasons(Map<String, dynamic> s, double avg) {
  final out = <String>[];
  final failed = _failedSubs(s);
  if (failed.isNotEmpty) {
    out.add('Failed in ${failed.length} subject${failed.length == 1 ? '' : 's'}: ${failed.map(_subLine).join(', ')}');
  }
  final absent = _list(s['subjects']).where((x) => x['absent'] == true).toList();
  if (absent.isNotEmpty) {
    out.add('Absent in ${absent.map((x) => '${x['subject']}').join(', ')}');
  }
  final p = _dbl(s['percent']);
  if (p != null && avg > 0 && p < avg - 15) {
    out.add('${_fmt(p)}% is ${_fmt(avg - p)} points below the class average (${_fmt(avg)}%)');
  } else if (failed.isEmpty && '${s['result']}' == 'Fail') {
    out.add('Overall result is Fail (${_pct(p)})');
  }
  final pend = _int(s['pendingCount']);
  if (pend > 0 && out.isNotEmpty) {
    out.add('Marks not entered yet for $pend subject${pend == 1 ? '' : 's'}');
  }
  return out;
}

class ResultsAnalysisPage extends StatefulWidget {
  const ResultsAnalysisPage({super.key, required this.examId, required this.examName, required this.cls});
  final String examId;
  final String examName;
  final String cls;

  @override
  State<ResultsAnalysisPage> createState() => _ResultsAnalysisPageState();
}

class _ResultsAnalysisPageState extends State<ResultsAnalysisPage> {
  Map<String, dynamic> _d = {};
  bool _loading = true;
  String? _error;
  bool _allAttention = false;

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

  Widget _section(String title, String sub, Color color, IconData icon) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
                  Text(sub, style: const TextStyle(fontSize: 11.5, color: _muted)),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _studentLine(Map<String, dynamic> s) {
    final roll = '${s['rollNo'] ?? ''}';
    final pos = s['position'];
    final grade = '${s['grade'] ?? ''}';
    final parts = <String>[
      if (roll.isNotEmpty) 'Roll $roll',
      '${_fmt(s['obtainedMarks'])}/${_fmt(s['totalMarks'])}',
      if (pos != null) 'Position $pos',
      if (grade.isNotEmpty) 'Grade $grade',
    ];
    return Text(parts.join('  -  '), style: const TextStyle(fontSize: 11.5, color: _muted));
  }

  Widget _topTile(int rank, Map<String, dynamic> s) {
    final medal = rank == 1 ? const Color(0xFFF59E0B) : (rank == 2 ? const Color(0xFF94A3B8) : (rank == 3 ? const Color(0xFFB45309) : _teal));
    final note = _strengthNote(s);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: _card(_green),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: medal, shape: BoxShape.circle),
            child: Text('$rank', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          StudentPhoto(studentId: '${s['studentId']}', name: '${s['name']}', size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                _studentLine(s),
                if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(note, style: const TextStyle(fontSize: 12, color: _ink))),
              ],
            ),
          ),
          _pill(_pct(s['percent']), _green),
        ],
      ),
    );
  }

  Widget _attentionTile(Map<String, dynamic> s, List<String> why) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: _card(_red),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StudentPhoto(studentId: '${s['studentId']}', name: '${s['name']}', size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${s['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                _studentLine(s),
                const SizedBox(height: 4),
                for (final w in why)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(padding: EdgeInsets.only(top: 3, right: 6), child: Icon(Icons.circle, size: 6, color: _red)),
                        Expanded(child: Text(w, style: const TextStyle(fontSize: 12, color: _ink))),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          _pill(_pct(s['percent']), _red),
        ],
      ),
    );
  }

  Widget _subjectBar(String name, double avg, int failed, int n, bool best, bool worst) {
    final color = avg >= 75 ? _green : (avg >= 50 ? _amber : _red);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(name, style: const TextStyle(fontWeight: FontWeight.w700, color: _ink, fontSize: 13))),
              if (best) _pill('Strongest', _green),
              if (worst) _pill('Weakest', _red),
              const SizedBox(width: 8),
              Text('${_fmt(avg)}%', style: TextStyle(fontWeight: FontWeight.w800, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(value: (avg / 100).clamp(0.0, 1.0), minHeight: 7, backgroundColor: color.withAlpha(35), valueColor: AlwaysStoppedAnimation<Color>(color)),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(failed == 0 ? 'All $n students passed' : '$failed of $n students failed', style: const TextStyle(fontSize: 11, color: _muted)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final students = _list(_d['students']);
    final stats = Map<String, dynamic>.from((_d['stats'] as Map?) ?? {});

    final scored = students.where((s) => _dbl(s['percent']) != null && '${s['result']}' != 'Incomplete').toList();
    scored.sort((a, b) => _dbl(b['percent'])!.compareTo(_dbl(a['percent'])!));
    var avg = _dbl(stats['average']) ?? 0.0;
    if (avg == 0 && scored.isNotEmpty) {
      var t = 0.0;
      for (final s in scored) {
        t += _dbl(s['percent'])!;
      }
      avg = t / scored.length;
    }
    final top = scored.take(5).toList();

    final attention = <Map<String, dynamic>>[];
    for (final s in students) {
      final why = _reasons(s, avg);
      if (why.isNotEmpty) attention.add({'s': s, 'why': why, 'fails': _failedSubs(s).length});
    }
    attention.sort((a, b) {
      final c = (b['fails'] as int).compareTo(a['fails'] as int);
      if (c != 0) return c;
      final pa = _dbl((a['s'] as Map)['percent']) ?? -1;
      final pb = _dbl((b['s'] as Map)['percent']) ?? -1;
      return pa.compareTo(pb);
    });
    final shownAttention = _allAttention ? attention : attention.take(8).toList();

    final bySubject = <String, List<Map<String, dynamic>>>{};
    for (final s in students) {
      for (final sb in _list(s['subjects'])) {
        if (sb['absent'] == true || sb['pending'] == true || _dbl(sb['percent']) == null) continue;
        bySubject.putIfAbsent('${sb['subject']}', () => <Map<String, dynamic>>[]).add(sb);
      }
    }
    final subjNames = <String>[];
    final subjAvg = <String, double>{};
    final subjFail = <String, int>{};
    bySubject.forEach((name, rows) {
      var t = 0.0;
      var f = 0;
      for (final r in rows) {
        t += _dbl(r['percent'])!;
        if (r['pass'] == false) f++;
      }
      subjNames.add(name);
      subjAvg[name] = t / rows.length;
      subjFail[name] = f;
    });
    subjNames.sort((a, b) => subjAvg[b]!.compareTo(subjAvg[a]!));

    final grades = <String, int>{};
    for (final s in scored) {
      final g = '${s['grade'] ?? ''}';
      if (g.isNotEmpty) grades[g] = (grades[g] ?? 0) + 1;
    }
    final missing = students.where((s) => _int(s['pendingCount']) > 0).length;

    return Scaffold(
      backgroundColor: _bg,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _Header(title: 'Results analysis', subtitle: '${widget.examName}  -  ${widget.cls}'),
            if (_loading)
              const SizedBox(height: 240, child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              _errorBox(_error!, _load)
            else if (students.isEmpty || scored.isEmpty)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('No marks entered yet for this exam and class.', style: TextStyle(color: _muted))))
            else ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _pill('Students ${_fmt(stats['students'] ?? students.length)}', _blue),
                    _pill('Passed ${_fmt(stats['passed'])}', _green),
                    _pill('Needs attention ${attention.length}', _red),
                    _pill('Average ${_fmt(avg)}%', _amber),
                    _pill('Highest ${_pct(stats['highest'] ?? (scored.isEmpty ? null : scored.first['percent']))}', _teal),
                    if (missing > 0) _pill('$missing with marks missing', _purple),
                  ],
                ),
              ),
              _section('Top achievers', 'Highest percentages in ${widget.cls}', _green, Icons.emoji_events_rounded),
              for (var i = 0; i < top.length; i++) _topTile(i + 1, top[i]),
              _section(
                'Needs attention',
                'Failed a subject, absent in a paper, or far below the class average (${_fmt(avg)}%)',
                _red,
                Icons.warning_amber_rounded,
              ),
              if (attention.isEmpty)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  padding: const EdgeInsets.all(14),
                  decoration: _card(_green),
                  child: const Text('No student needs attention in this exam.', style: TextStyle(color: _ink, fontWeight: FontWeight.w700)),
                )
              else ...[
                for (final a in shownAttention) _attentionTile(Map<String, dynamic>.from(a['s'] as Map), List<String>.from(a['why'] as List)),
                if (attention.length > 8)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: TextButton(
                      onPressed: () => setState(() => _allAttention = !_allAttention),
                      child: Text(_allAttention ? 'Show fewer' : 'Show all ${attention.length} students'),
                    ),
                  ),
              ],
              if (subjNames.isNotEmpty) ...[
                _section('Subjects', 'Class average and how many failed, best to weakest', _blue, Icons.bar_chart_rounded),
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  padding: const EdgeInsets.all(14),
                  decoration: _card(),
                  child: Column(
                    children: [
                      for (var i = 0; i < subjNames.length; i++)
                        _subjectBar(
                          subjNames[i],
                          subjAvg[subjNames[i]]!,
                          subjFail[subjNames[i]]!,
                          bySubject[subjNames[i]]!.length,
                          i == 0 && subjNames.length > 1,
                          i == subjNames.length - 1 && subjNames.length > 1,
                        ),
                    ],
                  ),
                ),
              ],
              if (grades.isNotEmpty) ...[
                _section('Grades', 'Number of students in each grade', _purple, Icons.pie_chart_rounded),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [for (final e in grades.entries) _pill('${e.key}: ${e.value}', _purple)],
                  ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ClassReportPage(examId: widget.examId, cls: widget.cls))),
                  icon: const Icon(Icons.table_rows_rounded),
                  label: const Text('Full class list, marks by date and publishing', style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}