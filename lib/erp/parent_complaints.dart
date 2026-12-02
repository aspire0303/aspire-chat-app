import 'package:flutter/material.dart';

import 'erp_api.dart';
import 'parent_common.dart';
import 'school_api.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _green = Color(0xFF16A34A);
const _amber = Color(0xFFF59E0B);
const _orange = Color(0xFFEA580C);
const _bg = Color(0xFFFFF4EC);
const _dot = '\u00B7';

const _ratings = [
  ['fair', 'Fair'],
  ['good', 'Good'],
  ['excellent', 'Excellent'],
  ['very_satisfied', 'Very satisfied'],
];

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

class ParentComplaintsPage extends StatefulWidget {
  const ParentComplaintsPage({super.key});

  @override
  State<ParentComplaintsPage> createState() => _ParentComplaintsPageState();
}

class _ParentComplaintsPageState extends State<ParentComplaintsPage> {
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
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _NewComplaintPage(
        children: asMaps(_d?['children']),
        categories: ((_d?['categories'] as List?) ?? const []).map((e) => '$e').toList(),
      ),
    ));
    if (ok == true && mounted) _load();
  }

  Future<void> _open(Map<String, dynamic> c) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ParentComplaintDetailPage(complaint: c)));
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
    final resolved = '${c['status']}' == 'resolved';
    final isNew = out && c['seen'] != true;
    final who = out ? 'From school: ${c['byName']}' : 'Your complaint';
    final about = '${c['studentName'] ?? ''}'.isEmpty ? '' : ' $_dot ${c['studentName']} (${c['className']})';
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
                if (isNew) Container(width: 9, height: 9, margin: const EdgeInsets.only(right: 8), decoration: const BoxDecoration(color: _orange, shape: BoxShape.circle)),
                Expanded(child: Text('${c['subject']}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: _ink))),
                const SizedBox(width: 8),
                _pill(resolved ? 'Resolved' : 'Pending', resolved ? _green : _amber),
              ],
            ),
            const SizedBox(height: 4),
            Text('$who$about', style: const TextStyle(color: _muted, fontSize: 12)),
            const SizedBox(height: 2),
            Text('${c['category']} $_dot ${shortDate(c['createdAt'])}${isNew ? ' $_dot New' : ''}', style: const TextStyle(color: _muted, fontSize: 11.5)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return Scaffold(
      backgroundColor: _bg,
      floatingActionButton: _d == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _new,
              backgroundColor: _orange,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New complaint'),
            ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(
              title: 'Complaints',
              subtitle: _d == null ? null : '${numOf((_d!['counts'] as Map?)?['pending']).round()} pending',
              onBack: () => Navigator.of(context).pop(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [_chip('all', 'All'), _chip('pending', 'Pending'), _chip('resolved', 'Resolved')]),
            ),
            if (_loading && _d == null)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _d == null)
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

class _NewComplaintPage extends StatefulWidget {
  const _NewComplaintPage({required this.children, required this.categories});
  final List<Map<String, dynamic>> children;
  final List<String> categories;

  @override
  State<_NewComplaintPage> createState() => _NewComplaintPageState();
}

class _NewComplaintPageState extends State<_NewComplaintPage> {
  final _subject = TextEditingController();
  final _text = TextEditingController();
  late String _child;
  late String _cat;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _child = widget.children.length == 1 ? '${widget.children.first['id']}' : '';
    _cat = widget.categories.contains('Other') ? 'Other' : (widget.categories.isNotEmpty ? widget.categories.first : 'Other');
  }

  @override
  void dispose() {
    _subject.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final subject = _subject.text.trim();
    final text = _text.text.trim();
    if (subject.length < 3 || text.length < 5) {
      setState(() => _error = 'Write a short title and describe the complaint.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SchoolApi.complaintCreate({
        'category': _cat,
        'subject': subject,
        'text': text,
        if (_child.isNotEmpty) 'studentId': _child,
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

  @override
  Widget build(BuildContext context) {
    final cats = widget.categories.isEmpty ? <String>['Other'] : widget.categories;
    return Scaffold(
      backgroundColor: _bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          ParentHeader(title: 'New complaint', subtitle: 'Goes to the class teacher, admin and owner', onBack: () => Navigator.of(context).pop()),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: _cardDeco(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _child,
                  decoration: const InputDecoration(labelText: 'About which child', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Not about a specific child')),
                    for (final k in widget.children) DropdownMenuItem(value: '${k['id']}', child: Text('${k['name']} (${k['className']})')),
                  ],
                  onChanged: (v) => setState(() => _child = v ?? ''),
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
                  decoration: const InputDecoration(labelText: 'Describe your complaint', alignLabelWithHint: true, border: OutlineInputBorder()),
                ),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: const TextStyle(color: Color(0xFFDC2626)))),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _send,
                    style: FilledButton.styleFrom(backgroundColor: _orange, padding: const EdgeInsets.symmetric(vertical: 14)),
                    icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded),
                    label: const Text('Send complaint'),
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

class ParentComplaintDetailPage extends StatefulWidget {
  const ParentComplaintDetailPage({super.key, required this.complaint});
  final Map<String, dynamic> complaint;

  @override
  State<ParentComplaintDetailPage> createState() => _ParentComplaintDetailPageState();
}

class _ParentComplaintDetailPageState extends State<ParentComplaintDetailPage> {
  late Map<String, dynamic> _c;
  final _reply = TextEditingController();
  final _rateNote = TextEditingController();
  String _rating = '';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _c = Map<String, dynamic>.from(widget.complaint);
    _markSeen();
  }

  @override
  void dispose() {
    _reply.dispose();
    _rateNote.dispose();
    super.dispose();
  }

  Future<void> _markSeen() async {
    if ('${_c['direction']}' != 'out' || _c['seen'] == true) return;
    try {
      final r = await SchoolApi.complaintAction('${_c['id']}', 'seen');
      final cc = r['complaint'];
      if (mounted && cc is Map) setState(() => _c = Map<String, dynamic>.from(cc));
    } on ErpException catch (_) {
      // the staff side will simply keep showing "not seen yet"
    }
  }

  Future<void> _act(String action, {String note = '', String rating = ''}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await SchoolApi.complaintAction('${_c['id']}', action, note: note, rating: rating);
      final cc = r['complaint'];
      if (!mounted) return;
      setState(() {
        if (cc is Map) _c = Map<String, dynamic>.from(cc);
        _busy = false;
        _reply.clear();
        _rateNote.clear();
        _rating = '';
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
    final resolved = '${_c['status']}' == 'resolved';
    final out = '${_c['direction']}' == 'out';
    final mine = '${_c['byRole']}' == 'PARENT';
    final history = asMaps(_c['history']);
    final rated = '${_c['rating'] ?? ''}'.isNotEmpty;
    final ratingLabel = _ratings.firstWhere((r) => r[0] == '${_c['rating']}', orElse: () => ['', ''])[1];
    return Scaffold(
      backgroundColor: _bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          ParentHeader(title: '${_c['subject']}', subtitle: resolved ? 'Resolved' : 'Pending', onBack: () => Navigator.of(context).pop()),
          _box(Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                _pill(resolved ? 'Resolved' : 'Pending', resolved ? _green : _amber),
                const SizedBox(width: 8),
                Text('${_c['category']} $_dot ${shortDate(_c['createdAt'])}', style: const TextStyle(color: _muted, fontSize: 12)),
              ]),
              const SizedBox(height: 8),
              Text(out ? 'From school: ${_c['byName']}' : 'Your complaint', style: const TextStyle(color: _muted, fontSize: 12.5)),
              if ('${_c['studentName'] ?? ''}'.isNotEmpty) Text('About ${_c['studentName']} (${_c['className']})', style: const TextStyle(color: _muted, fontSize: 12.5)),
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
              ],
            )),
          if (resolved && mine)
            _box(Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(rated ? 'Your rating: $ratingLabel' : 'How satisfied are you?', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                if (!rated) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    for (final r in _ratings)
                      ChoiceChip(
                        label: Text(r[1]),
                        selected: _rating == r[0],
                        selectedColor: _orange.withAlpha(60),
                        onSelected: (_) => setState(() => _rating = r[0]),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  TextField(controller: _rateNote, decoration: const InputDecoration(labelText: 'Comment (optional)', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: (_busy || _rating.isEmpty) ? null : () => _act('rate', note: _rateNote.text.trim(), rating: _rating),
                    style: FilledButton.styleFrom(backgroundColor: _orange),
                    child: const Text('Send rating'),
                  ),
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
              Text(resolved ? 'Reply (this opens the complaint again)' : 'Reply', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
              const SizedBox(height: 8),
              TextField(controller: _reply, maxLines: 3, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'Write your reply')),
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: const TextStyle(color: Color(0xFFDC2626)))),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: _busy ? null : () => _act('reply', note: _reply.text.trim()),
                style: FilledButton.styleFrom(backgroundColor: _orange),
                icon: const Icon(Icons.send_rounded),
                label: const Text('Send reply'),
              ),
            ],
          )),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}