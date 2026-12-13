import 'package:flutter/material.dart';

import 'erp_api.dart';

String _ymd(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Admin and Owner: mark (or remove) a public holiday for every class on one date.
Future<void> showHolidayDialog(BuildContext context) {
  return showDialog<void>(context: context, builder: (_) => const _HolidayDialog());
}

class _HolidayDialog extends StatefulWidget {
  const _HolidayDialog();

  @override
  State<_HolidayDialog> createState() => _HolidayDialogState();
}

class _HolidayDialogState extends State<_HolidayDialog> {
  DateTime _day = DateTime.now();
  bool _busy = false;
  bool _bad = false;
  String _msg = '';

  Future<void> _pick() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now,
    );
    if (d != null && mounted) {
      setState(() {
        _day = d;
        _msg = '';
      });
    }
  }

  Future<void> _run(bool on) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(on ? 'Mark public holiday?' : 'Remove public holiday?'),
        content: Text(on
            ? 'Every class and section will be marked as a public holiday on ${_ymd(_day)}. Attendance already saved for that date will be replaced.'
            : 'Public holiday marks on ${_ymd(_day)} will be removed for all classes. Normal attendance is not touched.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(on ? 'Mark holiday' : 'Remove')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _msg = '';
    });
    try {
      final d = await ErpApi.postJson('/api/mobile/admin/attendance', {'date': _ymd(_day), 'holiday': on});
      final n = d['sections'];
      if (!mounted) return;
      setState(() {
        _busy = false;
        _bad = false;
        _msg = on ? 'Public holiday marked for $n class section(s).' : 'Public holiday removed for $n class section(s).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _bad = true;
        _msg = e is ErpException ? e.message : 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Public holiday'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Marks every class and section for one date.', style: TextStyle(fontSize: 13)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.calendar_today_rounded, size: 18),
            label: Text(_ymd(_day)),
          ),
          const SizedBox(height: 12),
          if (_busy) const LinearProgressIndicator(),
          if (_msg.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_msg, style: TextStyle(color: _bad ? const Color(0xFFDC2626) : const Color(0xFF16A34A), fontWeight: FontWeight.w600)),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => _run(false), child: const Text('Remove holiday')),
        FilledButton(onPressed: _busy ? null : () => _run(true), child: const Text('Mark holiday')),
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Close')),
      ],
    );
  }
}