import 'package:flutter/material.dart';

import 'erp_api.dart';
import 'parent_common.dart';
import 'school_api.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);
const _amber = Color(0xFFF59E0B);
const _teal = Color(0xFF0F766E);
const _bg = Color(0xFFFFF4EC);
const _dot = '\u00B7';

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

Color _statusColor(String s) {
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

String _statusLabel(String s) {
  switch (s) {
    case 'approved':
      return 'Accepted';
    case 'rejected':
      return 'Rejected';
    case 'cancelled':
      return 'Cancelled';
    default:
      return 'Pending';
  }
}

class ParentLeavePage extends StatefulWidget {
  const ParentLeavePage({super.key});

  @override
  State<ParentLeavePage> createState() => _ParentLeavePageState();
}

class _ParentLeavePageState extends State<ParentLeavePage> {
  Map<String, dynamic>? _d;
  String? _error;
  bool _loading = true;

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

  Future<void> _apply() async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => _ApplyLeavePage(children: asMaps(_d?['children']))));
    if (ok == true && mounted) _load();
  }

  Future<void> _cancel(Map<String, dynamic> r) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel this request?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('No')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Yes, cancel')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await SchoolApi.leaveCancel('${r['id']}');
      if (mounted) _load();
    } on ErpException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _item(Map<String, dynamic> r) {
    final st = '${r['status']}';
    final from = '${r['from']}';
    final to = '${r['to']}';
    final note = '${r['decisionNote'] ?? ''}';
    final decided = st == 'approved' || st == 'rejected';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: _cardDeco(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text('${r['studentName']} (${r['className']})', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink))),
              _pill(_statusLabel(st), _statusColor(st)),
            ],
          ),
          const SizedBox(height: 4),
          Text(to == from ? from : '$from to $to', style: const TextStyle(color: _ink, fontWeight: FontWeight.w700, fontSize: 13)),
          const SizedBox(height: 2),
          Text('${r['reason']}', style: const TextStyle(color: Color(0xFF334155), height: 1.35)),
          if (decided) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: _statusColor(st).withAlpha(24), borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${st == 'approved' ? 'Accepted' : 'Rejected'} by ${r['decidedBy']}', style: TextStyle(color: _statusColor(st), fontWeight: FontWeight.w800, fontSize: 12.5)),
                  if (note.isNotEmpty) Text(st == 'rejected' ? 'Reason: $note' : 'Note: $note', style: const TextStyle(color: Color(0xFF334155), height: 1.35)),
                  Text(shortTime(r['decidedAt']), style: const TextStyle(color: _muted, fontSize: 11)),
                ],
              ),
            ),
          ],
          const SizedBox(height: 6),
          Row(
            children: [
              Text('Sent ${shortDate(r['createdAt'])}', style: const TextStyle(color: _muted, fontSize: 11.5)),
              const Spacer(),
              if (st == 'pending') TextButton(onPressed: () => _cancel(r), child: const Text('Cancel request')),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = asMaps(_d?['requests']);
    return Scaffold(
      backgroundColor: _bg,
      floatingActionButton: _d == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _apply,
              backgroundColor: _teal,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Apply for leave'),
            ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(title: 'Leave', subtitle: _d == null ? null : '${numOf(_d!['pending']).round()} pending $_dot sent to class teacher, admin and owner', onBack: () => Navigator.of(context).pop()),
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
              const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('No leave requests yet.', style: TextStyle(color: _muted))))
            else
              for (final r in list) _item(r),
            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }
}

class _ApplyLeavePage extends StatefulWidget {
  const _ApplyLeavePage({required this.children});
  final List<Map<String, dynamic>> children;

  @override
  State<_ApplyLeavePage> createState() => _ApplyLeavePageState();
}

class _ApplyLeavePageState extends State<_ApplyLeavePage> {
  final _reason = TextEditingController();
  late String _child;
  DateTime? _from;
  DateTime? _to;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _child = widget.children.length == 1 ? '${widget.children.first['id']}' : '';
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  String _fmt(DateTime d) {
    String two(int x) => x < 10 ? '0$x' : '$x';
    return '${d.year}-${two(d.month)}-${two(d.day)}';
  }

  Future<void> _pick(bool isFrom) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = isFrom ? today : (_from ?? today);
    var init = isFrom ? (_from ?? today) : (_to ?? _from ?? today);
    if (init.isBefore(first)) init = first;
    final d = await showDatePicker(context: context, initialDate: init, firstDate: first, lastDate: today.add(const Duration(days: 365)));
    if (d == null) return;
    setState(() {
      if (isFrom) {
        _from = d;
        if (_to != null && _to!.isBefore(d)) _to = null;
      } else {
        _to = d;
      }
    });
  }

  Future<void> _send() async {
    if (_child.isEmpty) {
      setState(() => _error = 'Choose the child.');
      return;
    }
    if (_from == null) {
      setState(() => _error = 'Choose the first day of leave.');
      return;
    }
    final reason = _reason.text.trim();
    if (reason.length < 3) {
      setState(() => _error = 'Write the reason for the leave.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await SchoolApi.leaveApply(studentId: _child, from: _fmt(_from!), to: _to == null ? '' : _fmt(_to!), reason: reason);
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
    return Scaffold(
      backgroundColor: _bg,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          ParentHeader(title: 'Apply for leave', subtitle: 'The teacher, admin or owner will accept or reject it', onBack: () => Navigator.of(context).pop()),
          Container(
            margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            padding: const EdgeInsets.all(16),
            decoration: _cardDeco(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _child,
                  decoration: const InputDecoration(labelText: 'Child', border: OutlineInputBorder()),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Choose a child')),
                    for (final k in widget.children) DropdownMenuItem(value: '${k['id']}', child: Text('${k['name']} (${k['className']})')),
                  ],
                  onChanged: (v) => setState(() => _child = v ?? ''),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pick(true),
                        icon: const Icon(Icons.event_rounded),
                        label: Text(_from == null ? 'From date' : _fmt(_from!)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pick(false),
                        icon: const Icon(Icons.event_available_rounded),
                        label: Text(_to == null ? 'To date (optional)' : _fmt(_to!)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text('For a single day, leave the second date empty.', style: TextStyle(color: _muted, fontSize: 11.5)),
                const SizedBox(height: 12),
                TextField(
                  controller: _reason,
                  maxLines: 4,
                  maxLength: 200,
                  decoration: const InputDecoration(labelText: 'Reason for leave', alignLabelWithHint: true, border: OutlineInputBorder()),
                ),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_error!, style: const TextStyle(color: _red))),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _send,
                    style: FilledButton.styleFrom(backgroundColor: _teal, padding: const EdgeInsets.symmetric(vertical: 14)),
                    icon: _busy ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.send_rounded),
                    label: const Text('Send request'),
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