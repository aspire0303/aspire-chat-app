import 'package:flutter/material.dart';

import 'erp_api.dart';
import 'class_order.dart';
import 'parent_common.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _orange = Color(0xFFEA580C);
const _red = Color(0xFFDC2626);

const _typeLabel = <String, String>{'homework': 'Homework', 'syllabus': 'Syllabus', 'notes': 'Notes'};
const _typeColor = <String, Color>{
  'homework': Color(0xFFEA580C),
  'syllabus': Color(0xFF2563EB),
  'notes': Color(0xFF0F766E),
};

String _ymd(DateTime d) {
  String two(int x) => x < 10 ? '0$x' : '$x';
  return '${d.year}-${two(d.month)}-${two(d.day)}';
}

// Academics: everyone can view; Owner, Admin, Principal and Teachers can add, edit and delete.
// Parents pass studentId and studentName; staff open it with no arguments.
class AcademicsPage extends StatefulWidget {
  const AcademicsPage({super.key, this.studentId, this.studentName});
  final String? studentId;
  final String? studentName;

  @override
  State<AcademicsPage> createState() => _AcademicsPageState();
}

class _AcademicsPageState extends State<AcademicsPage> {
  List<Map<String, dynamic>> _items = [];
  List<String> _classes = [];
  List<String> _subjects = [];
  String _className = '';
  String _section = '';
  String _type = '';
  bool _canAdd = false;
  bool _loading = true;
  String? _error;

  bool get _isParent => widget.studentId != null;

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
      final q = <String>[];
      if (_isParent) {
        q.add('studentId=${Uri.encodeQueryComponent(widget.studentId!)}');
      } else if (_className.isNotEmpty) {
        q.add('class=${Uri.encodeQueryComponent(_className)}');
      }
      if (_type.isNotEmpty) q.add('type=$_type');
      final d = await ErpApi.getJson('/api/mobile/academics?${q.join('&')}');
      if (!mounted) return;
      setState(() {
        _items = ((d['entries'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _classes = ((d['classes'] as List?) ?? []).map((e) => '$e').toList()..sort(classCompare);
        _subjects = ((d['subjects'] as List?) ?? []).map((e) => '$e').toList();
        _className = '${d['className'] ?? ''}';
        _section = '${d['section'] ?? ''}';
        _canAdd = d['canAdd'] == true;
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

  void _toast(String m) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _edit(Map<String, dynamic>? entry) async {
    final r = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AcademicsForm(subjects: _subjects, entry: entry, className: _className, section: _section),
    );
    if (r == null) return;
    try {
      await ErpApi.postAuth('/api/mobile/academics', {'op': 'save', 'entry': r});
      if (!mounted) return;
      _toast('Saved.');
      _load();
    } on ErpException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> e) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this entry?'),
        content: Text('${e['subject'] ?? ''} - ${e['date'] ?? ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Delete', style: TextStyle(color: _red))),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await ErpApi.postAuth('/api/mobile/academics', {'op': 'delete', 'id': '${e['id']}'});
      if (!mounted) return;
      _toast('Deleted.');
      _load();
    } on ErpException catch (x) {
      if (mounted) _toast(x.message);
    }
  }

  Widget _filters() {
    final chips = <Widget>[];
    for (final k in ['', 'homework', 'syllabus', 'notes']) {
      chips.add(Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(k.isEmpty ? 'All' : _typeLabel[k]!),
          selected: _type == k,
          onSelected: (_) {
            setState(() => _type = k);
            _load();
          },
        ),
      ));
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!_isParent && _classes.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DropdownButton<String>(
                value: _classes.contains(_className) ? _className : null,
                isExpanded: true,
                hint: const Text('Choose class'),
                items: _classes.map((c) => DropdownMenuItem<String>(value: c, child: Text(c))).toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setState(() => _className = v);
                  _load();
                },
              ),
            ),
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: chips)),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> e) {
    final type = '${e['type'] ?? 'homework'}';
    final color = _typeColor[type] ?? _orange;
    final teacher = '${e['teacher'] ?? ''}'.trim();
    final rows = <Widget>[];
    void add(String label, String key) {
      final t = '${e[key] ?? ''}'.trim();
      if (t.isEmpty) return;
      rows.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _muted)),
            const SizedBox(height: 2),
            Text(t, style: const TextStyle(color: Color(0xFF334155), height: 1.4)),
          ],
        ),
      ));
    }

    add('Topic', 'topic');
    add('Classwork', 'classwork');
    add('Homework', 'homework');
    add('Note', 'note');
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: color.withAlpha(30), borderRadius: BorderRadius.circular(10)),
                child: Text(_typeLabel[type] ?? 'Homework', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: color)),
              ),
              const SizedBox(width: 8),
              Expanded(child: Text('${e['subject'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 15))),
              if (e['canEdit'] == true) ...[
                IconButton(visualDensity: VisualDensity.compact, onPressed: () => _edit(e), icon: const Icon(Icons.edit_rounded, size: 20, color: _muted)),
                IconButton(visualDensity: VisualDensity.compact, onPressed: () => _delete(e), icon: const Icon(Icons.delete_rounded, size: 20, color: _red)),
              ],
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (teacher.isNotEmpty) Text('By: $teacher', style: const TextStyle(fontSize: 12, color: _muted)),
                ...rows,
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = <Widget>[];
    var last = '';
    for (final e in _items) {
      final d = '${e['date'] ?? ''}';
      if (d != last) {
        last = d;
        list.add(Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: Text(d, style: const TextStyle(fontWeight: FontWeight.w800, color: _orange, fontSize: 13)),
        ));
      }
      list.add(_card(e));
    }
    final subtitle = _isParent ? '${widget.studentName ?? ''} - last 30 days' : (_className.isEmpty ? 'Last 30 days' : '$_className - last 30 days');
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4EC),
      floatingActionButton: _canAdd
          ? FloatingActionButton.extended(
              onPressed: () => _edit(null),
              backgroundColor: _orange,
              icon: const Icon(Icons.add_rounded, color: Colors.white),
              label: const Text('Add', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            )
          : null,
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(title: 'Academics', subtitle: subtitle, onBack: () => Navigator.of(context).pop()),
            _filters(),
            if (_loading && _items.isEmpty)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _items.isEmpty)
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
            else if (_items.isEmpty)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('Nothing posted in the last 30 days.', style: TextStyle(color: _muted))))
            else
              ...list,
            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }
}

class _AcademicsForm extends StatefulWidget {
  const _AcademicsForm({required this.subjects, required this.className, required this.section, this.entry});
  final List<String> subjects;
  final String className;
  final String section;
  final Map<String, dynamic>? entry;

  @override
  State<_AcademicsForm> createState() => _AcademicsFormState();
}

class _AcademicsFormState extends State<_AcademicsForm> {
  late String _type;
  late DateTime _date;
  late final TextEditingController _subject;
  late final TextEditingController _topic;
  late final TextEditingController _classwork;
  late final TextEditingController _homework;
  late final TextEditingController _note;
  String? _err;

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    final t = '${e?['type'] ?? 'homework'}';
    _type = _typeLabel.containsKey(t) ? t : 'homework';
    _date = DateTime.tryParse('${e?['date'] ?? ''}') ?? DateTime.now();
    _subject = TextEditingController(text: '${e?['subject'] ?? ''}');
    _topic = TextEditingController(text: '${e?['topic'] ?? ''}');
    _classwork = TextEditingController(text: '${e?['classwork'] ?? ''}');
    _homework = TextEditingController(text: '${e?['homework'] ?? ''}');
    _note = TextEditingController(text: '${e?['note'] ?? ''}');
  }

  @override
  void dispose() {
    _subject.dispose();
    _topic.dispose();
    _classwork.dispose();
    _homework.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime(2100));
    if (d != null) setState(() => _date = d);
  }

  void _save() {
    final subject = _subject.text.trim();
    if (subject.isEmpty) {
      setState(() => _err = 'Enter the subject.');
      return;
    }
    if (_topic.text.trim().isEmpty && _classwork.text.trim().isEmpty && _homework.text.trim().isEmpty && _note.text.trim().isEmpty) {
      setState(() => _err = 'Write the topic, classwork, homework or a note.');
      return;
    }
    Navigator.of(context).pop(<String, dynamic>{
      if (widget.entry != null) 'id': widget.entry!['id'],
      'type': _type,
      'date': _ymd(_date),
      'className': '${widget.entry?['className'] ?? widget.className}',
      'section': '${widget.entry?['section'] ?? widget.section}',
      'subject': subject,
      'topic': _topic.text.trim(),
      'classwork': _classwork.text.trim(),
      'homework': _homework.text.trim(),
      'note': _note.text.trim(),
    });
  }

  Widget _field(TextEditingController c, String label, {int lines = 2}) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: TextField(
        controller: c,
        minLines: 1,
        maxLines: lines + 2,
        decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final typeChips = <Widget>[];
    for (final k in ['homework', 'syllabus', 'notes']) {
      typeChips.add(Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(label: Text(_typeLabel[k]!), selected: _type == k, onSelected: (_) => setState(() => _type = k)),
      ));
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.entry == null ? 'Add to Academics' : 'Edit entry', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _ink)),
            const SizedBox(height: 10),
            Row(children: typeChips),
            const SizedBox(height: 6),
            OutlinedButton.icon(onPressed: _pickDate, icon: const Icon(Icons.calendar_today_rounded, size: 18), label: Text(_ymd(_date))),
            _field(_subject, 'Subject', lines: 1),
            if (widget.subjects.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  children: widget.subjects.map((s) => ActionChip(label: Text(s), onPressed: () => setState(() => _subject.text = s))).toList(),
                ),
              ),
            _field(_topic, 'Topic'),
            _field(_classwork, 'Classwork'),
            _field(_homework, 'Homework'),
            _field(_note, 'Note'),
            if (_err != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_err!, style: const TextStyle(color: _red))),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(child: OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel'))),
                const SizedBox(width: 10),
                Expanded(child: FilledButton(onPressed: _save, style: FilledButton.styleFrom(backgroundColor: _orange), child: const Text('Save'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}