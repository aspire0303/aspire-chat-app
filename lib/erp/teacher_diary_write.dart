import 'package:flutter/material.dart';

import 'erp_api.dart';

// WRITE DIARY for one class and section on one date: the same steps as the ERP web diary.
// One row per subject with one text box (saved in the "classwork" field). Existing topic, homework
// and note text are kept as they are. Teachers edit only their own entries.

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _orange = Color(0xFFEA580C);
const _bg = Color(0xFFFFF4EC);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

String _pad(int n) => n.toString().padLeft(2, '0');
String _ymd(DateTime d) => '${d.year}-${_pad(d.month)}-${_pad(d.day)}';
DateTime _parse(String s) {
  final p = s.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String _nice(String s) {
  final d = _parse(s);
  return '${_days[d.weekday - 1]}, ${_pad(d.day)}-${_pad(d.month)}-${d.year}';
}

class _Row {
  _Row({this.id = '', this.subject = '', String text = '', this.topic = '', this.homework = '', this.note = '', this.by = '', this.mine = true})
      : ctl = TextEditingController(text: text),
        saved = text;
  String id;
  String subject;
  String topic;
  String homework;
  String note;
  String by;
  bool mine;
  bool dirty = false;
  String saved;
  final TextEditingController ctl;
  bool get blank => id.isEmpty && subject.isEmpty && ctl.text.trim().isEmpty;
}

class TeacherDiaryWritePage extends StatefulWidget {
  const TeacherDiaryWritePage({super.key, required this.className, required this.section});
  final String className;
  final String section;

  @override
  State<TeacherDiaryWritePage> createState() => _TeacherDiaryWritePageState();
}

class _TeacherDiaryWritePageState extends State<TeacherDiaryWritePage> {
  String _date = _ymd(DateTime.now());
  List<String> _subjects = [];
  List<_Row> _rows = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  int get _dirtyCount => _rows.where((r) => r.dirty).length;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final r in _rows) {
      r.ctl.dispose();
    }
    super.dispose();
  }

  void _snack(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<bool> _confirm(String title, String body, String yes) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: Text(yes)),
        ],
      ),
    );
    return r == true;
  }

  Future<bool> _leaveOk() async {
    if (_dirtyCount == 0) return true;
    return _confirm('Unsaved changes', 'You have unsaved diary text. Leave it and continue?', 'Leave');
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ErpApi.teacherDiary(widget.className, widget.section, _date);
      if (!mounted) return;
      final subs = ((d['subjects'] as List?) ?? []).map((e) => '$e').toList();
      final ents = ((d['entries'] as List?) ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      int order(String s) {
        final i = subs.indexWhere((x) => x.toLowerCase() == s.toLowerCase());
        return i == -1 ? 999 : i;
      }

      ents.sort((a, b) => order('${a['subject']}').compareTo(order('${b['subject']}')));
      for (final r in _rows) {
        r.ctl.dispose();
      }
      final rows = ents
          .map((e) => _Row(
                id: '${e['id'] ?? ''}',
                subject: '${e['subject'] ?? ''}',
                text: '${e['classwork'] ?? ''}',
                topic: '${e['topic'] ?? ''}',
                homework: '${e['homework'] ?? ''}',
                note: '${e['note'] ?? ''}',
                by: '${e['by'] ?? ''}',
                mine: e['mine'] == true,
              ))
          .toList();
      if (rows.isEmpty) rows.add(_Row());
      setState(() {
        _subjects = subs;
        _rows = rows;
        _loading = false;
      });
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load the diary. Check the connection and try again.';
        _loading = false;
      });
    }
  }

  List<String> _missing() => _subjects.where((s) => !_rows.any((r) => r.subject.toLowerCase() == s.toLowerCase())).toList();

  List<String> _optionsFor(_Row row) =>
      _subjects.where((s) => !_rows.any((r) => !identical(r, row) && r.subject.toLowerCase() == s.toLowerCase())).toList();

  void _addRow([String subject = '']) {
    setState(() {
      if (_rows.isNotEmpty && _rows.last.blank) {
        if (subject.isNotEmpty) {
          _rows.last.subject = subject;
          _rows.last.dirty = true;
        }
      } else {
        final r = _Row(subject: subject);
        r.dirty = subject.isNotEmpty;
        _rows.add(r);
      }
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _parse(_date), firstDate: DateTime(2024), lastDate: DateTime(2100));
    if (d == null) return;
    await _setDate(_ymd(d));
  }

  Future<void> _setDate(String s) async {
    if (s == _date) return;
    if (!await _leaveOk()) return;
    setState(() => _date = s);
    _load();
  }

  Future<void> _save() async {
    final todo = _rows.where((r) => r.dirty).toList();
    if (todo.isEmpty) {
      _snack('Nothing to save yet. Choose a subject and write the diary first.');
      return;
    }
    if (todo.any((r) => r.subject.trim().isEmpty)) {
      _snack('Select the subject for the new row.');
      return;
    }
    final noText = todo.where((r) => r.id.isEmpty && r.ctl.text.trim().isEmpty).toList();
    if (noText.isNotEmpty) {
      _snack('Write the diary for ${noText.map((r) => r.subject).join(', ')} before saving.');
      return;
    }
    bool empty(_Row r) => r.ctl.text.trim().isEmpty && r.topic.trim().isEmpty && r.homework.trim().isEmpty && r.note.trim().isEmpty;
    final clears = todo.where((r) => r.id.isNotEmpty && empty(r)).toList();
    if (clears.isNotEmpty) {
      final ok = await _confirm('Remove from diary?', 'These subjects have no text left and will be removed: ${clears.map((r) => r.subject).join(', ')}.', 'Continue');
      if (!ok) return;
    }
    setState(() => _saving = true);
    final failed = <String>[];
    var done = 0;
    for (final r in todo) {
      try {
        if (r.id.isNotEmpty && empty(r)) {
          await ErpApi.teacherDiaryDelete(r.id);
        } else {
          await ErpApi.teacherDiarySave({
            'id': r.id,
            'date': _date,
            'className': widget.className,
            'section': widget.section,
            'subject': r.subject,
            'topic': r.topic,
            'classwork': r.ctl.text.trim(),
            'homework': r.homework,
            'note': r.note,
          });
        }
        done++;
      } on ErpException catch (e) {
        failed.add('${r.subject}: ${e.message}');
      } catch (_) {
        failed.add('${r.subject}: could not save');
      }
    }
    if (!mounted) return;
    setState(() => _saving = false);
    _snack(failed.isEmpty ? 'Diary saved ($done subject${done == 1 ? '' : 's'}). Parents are notified.' : 'Saved $done. Not saved: ${failed.join(' | ')}');
    await _load();
  }

  Widget _chip(String t, Color c, {bool dashed = false, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: dashed ? Colors.white : c.withAlpha(40),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: dashed ? c : c.withAlpha(0), width: 1.2),
        ),
        child: Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12.5)),
      ),
    );
  }

  Widget _rowCard(_Row r) {
    final isNew = r.id.isEmpty;
    final opts = _optionsFor(r);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: r.dirty ? _orange : const Color(0x00000000), width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 12, offset: Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isNew)
            DropdownButton<String>(
              isExpanded: true,
              value: opts.contains(r.subject) ? r.subject : null,
              hint: const Text('Choose subject'),
              items: opts.map((s) => DropdownMenuItem<String>(value: s, child: Text(s))).toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  r.subject = v;
                  r.dirty = true;
                });
              },
            )
          else
            Row(
              children: [
                Expanded(child: Text(r.subject, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 16))),
                if (!r.mine) _chip('Read only', _muted),
              ],
            ),
          if (!r.mine && r.by.isNotEmpty) Text('Written by ${r.by}', style: const TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 8),
          TextField(
            controller: r.ctl,
            readOnly: !r.mine,
            minLines: 3,
            maxLines: 9,
            maxLength: 1200,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: 'Write the diary for this subject',
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
            onChanged: (v) {
              final d = v != r.saved || (r.id.isEmpty && r.subject.isNotEmpty && v.trim().isNotEmpty);
              if (d != r.dirty) setState(() => r.dirty = d);
            },
          ),
          if (r.topic.trim().isNotEmpty || r.homework.trim().isNotEmpty || r.note.trim().isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 2),
              child: Text('Earlier topic, homework or note text on this subject is kept.', style: TextStyle(fontSize: 11.5, color: _muted)),
            ),
          if (isNew && _rows.length > 1)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _rows.remove(r);
                  r.ctl.dispose();
                  if (_rows.isEmpty) _rows.add(_Row());
                }),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Remove row'),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final missing = _missing();
    final secLabel = widget.section.isEmpty ? '' : ' - ${widget.section}';
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back_rounded),
                    onPressed: () async {
                      if (await _leaveOk() && mounted) Navigator.of(context).pop();
                    },
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Diary', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: _ink)),
                        Text('${widget.className}$secLabel', style: const TextStyle(color: _muted, fontSize: 13)),
                      ],
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: () async { if (await _leaveOk()) _load(); }),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(icon: const Icon(Icons.chevron_left_rounded), onPressed: () => _setDate(_ymd(_parse(_date).subtract(const Duration(days: 1))))),
                  Expanded(
                    child: TextButton(
                      onPressed: _pickDate,
                      child: Text(_nice(_date), style: const TextStyle(fontWeight: FontWeight.w800, color: _orange, fontSize: 14)),
                    ),
                  ),
                  IconButton(icon: const Icon(Icons.chevron_right_rounded), onPressed: () => _setDate(_ymd(_parse(_date).add(const Duration(days: 1))))),
                  TextButton(onPressed: () => _setDate(_ymd(DateTime.now())), child: const Text('Today')),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: _muted)),
                                const SizedBox(height: 10),
                                FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
                              ],
                            ),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView(
                            padding: const EdgeInsets.only(bottom: 24),
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              if (_subjects.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        missing.isEmpty ? 'All subjects are written for this day.' : 'Still missing (tap to add):',
                                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: missing.isEmpty ? _green : _red),
                                      ),
                                      if (missing.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Wrap(spacing: 8, runSpacing: 8, children: missing.map((s) => _chip(s, _red, dashed: true, onTap: () => _addRow(s))).toList()),
                                      ],
                                    ],
                                  ),
                                ),
                              ..._rows.map(_rowCard),
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Row(
            children: [
              OutlinedButton.icon(
                onPressed: (_loading || _saving || _optionsFor(_Row()).isEmpty) ? null : () => _addRow(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add subject'),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed: (_loading || _saving) ? null : _save,
                  icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.check_rounded),
                  label: Text(_saving ? 'Saving...' : (_dirtyCount > 0 ? 'Save diary ($_dirtyCount)' : 'Save diary')),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}