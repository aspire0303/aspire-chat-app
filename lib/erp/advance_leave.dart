import 'package:flutter/material.dart';

import 'erp_api.dart';
import 'school_api.dart' show asMaps;

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _teal = Color(0xFF0F766E);
const _red = Color(0xFFDC2626);
const _amber = Color(0xFFD97706);

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _two(int v) => v < 10 ? '0$v' : '$v';
String _iso(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';
String _nice(dynamic iso) {
  final p = '$iso'.split('-');
  if (p.length != 3) return '$iso';
  final m = int.tryParse(p[1]) ?? 0;
  if (m < 1 || m > 12) return '$iso';
  return '${int.tryParse(p[2]) ?? p[2]} ${_mon[m - 1]} ${p[0]}';
}

String _range(Map<String, dynamic> l) {
  final from = '${l['from']}';
  final to = '${l['to']}';
  return from == to ? _nice(from) : '${_nice(from)} to ${_nice(to)}';
}

String _rosterLabel(Map<String, dynamic> s) {
  final roll = '${s['rollNo'] ?? ''}';
  return roll.isEmpty ? '${s['name']}' : '$roll.  ${s['name']}';
}

/// Mark a student on leave for coming days (Owner, Admin, Teacher).
/// The leave then shows on the attendance screen of those days, like a leave added in the ERP.
class AdvanceLeavePage extends StatefulWidget {
  const AdvanceLeavePage({super.key, required this.className, required this.section, required this.roster});
  final String className;
  final String section;
  final List<Map<String, dynamic>> roster;

  @override
  State<AdvanceLeavePage> createState() => _AdvanceLeavePageState();
}

class _AdvanceLeavePageState extends State<AdvanceLeavePage> {
  List<Map<String, dynamic>> _leaves = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _sid;
  DateTime? _from;
  DateTime? _to;
  final TextEditingController _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _toast(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final d = await ErpApi.getJson('/api/mobile/attendance-leave?cls=${Uri.encodeQueryComponent(widget.className)}&sec=${Uri.encodeQueryComponent(widget.section)}');
      if (!mounted) return;
      setState(() {
        _leaves = asMaps(d['leaves']);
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

  Future<void> _pick(bool isFrom) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = isFrom ? today : (_from ?? today);
    var initial = (isFrom ? _from : _to) ?? first;
    if (initial.isBefore(first)) initial = first;
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _from = d;
        if (_to != null && _to!.isBefore(d)) _to = null;
      } else {
        _to = d;
      }
    });
  }

  Future<void> _save() async {
    if (_sid == null) {
      _toast('Choose the student.');
      return;
    }
    if (_from == null) {
      _toast('Choose the first day of leave.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ErpApi.postJson('/api/mobile/attendance-leave', {
        'studentId': _sid,
        'from': _iso(_from!),
        if (_to != null) 'to': _iso(_to!),
        'reason': _reason.text.trim(),
      });
      if (!mounted) return;
      setState(() {
        _busy = false;
        _sid = null;
        _from = null;
        _to = null;
        _reason.clear();
      });
      _toast('Advance leave saved.');
      await _load();
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(e.message);
    }
  }

  Future<void> _cancel(Map<String, dynamic> l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancel this leave?'),
        content: Text('${l['studentName']}: ${_range(l)}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text('Keep')),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text('Cancel leave')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ErpApi.postJson('/api/mobile/attendance-leave', {'op': 'cancel', 'id': '${l['id']}'});
      _toast('Leave cancelled.');
      await _load();
    } on ErpException catch (e) {
      _toast(e.message);
    }
  }

  BoxDecoration get _card => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 12, offset: Offset(0, 6))],
      );

  Widget _dateButton(String label, DateTime? v, VoidCallback onTap) {
    return Expanded(
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.event_rounded, size: 18),
        label: Text(v == null ? label : _nice(_iso(v)), style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _form() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Mark advance leave', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
          const SizedBox(height: 4),
          const Text('The student will show as on leave on these days in attendance.', style: TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: _sid,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Student', border: OutlineInputBorder()),
            items: [
              for (final s in widget.roster)
                DropdownMenuItem<String>(
                  value: '${s['studentId']}',
                  child: Text(_rosterLabel(s), overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _sid = v),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _dateButton('From date', _from, () => _pick(true)),
              const SizedBox(width: 10),
              _dateButton('To date (optional)', _to, () => _pick(false)),
            ],
          ),
          const SizedBox(height: 4),
          const Text('For a single day, leave the second date empty.', style: TextStyle(fontSize: 11.5, color: _muted)),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLength: 120,
            decoration: const InputDecoration(labelText: 'Reason (optional)', border: OutlineInputBorder()),
          ),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: _teal, padding: const EdgeInsets.symmetric(vertical: 14)),
              onPressed: _busy ? null : _save,
              icon: _busy
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.event_available_rounded),
              label: const Text('Save advance leave', style: TextStyle(fontWeight: FontWeight.w800)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _leaveTile(Map<String, dynamic> l) {
    final reason = '${l['reason'] ?? ''}';
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: _card,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(color: _amber.withAlpha(30), borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.event_busy_rounded, color: _amber),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${l['studentName']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                Text(_range(l), style: const TextStyle(fontSize: 12.5, color: _ink)),
                if (reason.isNotEmpty) Text(reason, style: const TextStyle(fontSize: 12, color: _muted)),
                Text('Added by ${l['addedBy']}', style: const TextStyle(fontSize: 11, color: _muted)),
              ],
            ),
          ),
          if (l['canCancel'] == true)
            IconButton(tooltip: 'Cancel leave', onPressed: () => _cancel(l), icon: const Icon(Icons.delete_outline_rounded, color: _red)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cls = widget.section.isEmpty ? widget.className : '${widget.className} - ${widget.section}';
    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      appBar: AppBar(
        backgroundColor: _teal,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Advance leave', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            Text(cls, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
          ],
        ),
        actions: [IconButton(tooltip: 'Refresh', onPressed: _load, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          _form(),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 20, 16, 0),
            child: Text('Coming leaves of this class', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: _ink)),
          ),
          if (_loading)
            const Padding(padding: EdgeInsets.all(28), child: Center(child: CircularProgressIndicator()))
          else if (_error != null)
            Padding(padding: const EdgeInsets.all(20), child: Text(_error!, style: const TextStyle(color: _red)))
          else if (_leaves.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No advance leaves yet.', style: TextStyle(color: _muted))))
          else
            for (final l in _leaves) _leaveTile(l),
        ],
      ),
    );
  }
}