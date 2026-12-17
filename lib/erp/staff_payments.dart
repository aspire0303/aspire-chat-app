import 'package:flutter/material.dart';

import 'dart:async';

import '../widgets/blink_alert.dart';
import 'erp_api.dart';
import 'parent_common.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _orange = Color(0xFFEA580C);
const _green = Color(0xFF16A34A);
const _redC = Color(0xFFDC2626);

List<Map<String, dynamic>> _asMaps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

String _day(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return '';
  String two(int x) => x < 10 ? '0$x' : '$x';
  return '${two(d.day)}-${two(d.month)}-${d.year}  ${two(d.hour)}:${two(d.minute)}';
}

// Owner, Admin and Principal check the fee payments that parents sent from the app.
class StaffPaymentsPage extends StatefulWidget {
  const StaffPaymentsPage({super.key, this.campusId = ''});
  final String campusId;

  @override
  State<StaffPaymentsPage> createState() => _StaffPaymentsPageState();
}

class _StaffPaymentsPageState extends State<StaffPaymentsPage> {
  List<Map<String, dynamic>> _list = [];
  bool _loading = true;
  String? _error;
  String? _busyId;

  String get _q => widget.campusId.isEmpty ? '' : '?campus=${Uri.encodeQueryComponent(widget.campusId)}';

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
      final d = await ErpApi.getJson('/api/mobile/payments$_q');
      if (!mounted) return;
      setState(() {
        _list = _asMaps(d['payments']);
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

  Future<String?> _askNote(String title) async {
    final c = TextEditingController();
    final r = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, decoration: const InputDecoration(labelText: 'Note for the parent (optional)')),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(c.text.trim()), child: const Text('Confirm')),
        ],
      ),
    );
    c.dispose();
    return r;
  }

  Future<void> _review(Map<String, dynamic> p, String decision) async {
    final note = await _askNote(decision == 'approved' ? 'Approve this payment?' : 'Reject this payment?');
    if (note == null) return;
    setState(() {
      _busyId = '${p['id']}';
      _error = null;
    });
    try {
      await ErpApi.postAuth('/api/mobile/payments', {
        'op': 'review',
        'id': p['id'],
        'decision': decision,
        'note': note,
        if (widget.campusId.isNotEmpty) 'campus': widget.campusId,
      });
      if (!mounted) return;
      setState(() => _busyId = null);
      await _load();
    } on ErpException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _busyId = null;
      });
    }
  }

  Widget _card(Map<String, dynamic> p) {
    final st = '${p['status']}';
    final color = st == 'approved' ? _green : (st == 'rejected' ? _redC : _orange);
    final label = st == 'approved' ? 'Approved' : (st == 'rejected' ? 'Rejected' : 'Waiting');
    final busy = _busyId == '${p['id']}';
    final rc = '${p['receiptNo'] ?? ''}'.trim();
    final note = '${p['note'] ?? ''}'.trim();
    final rn = '${p['reviewNote'] ?? ''}'.trim();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(14),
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
              Expanded(child: Text('Rs ${p['amount']}  |  ${p['method']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 15))),
              Text(label, style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 12)),
            ],
          ),
          const SizedBox(height: 4),
          Text('${p['studentName']}  |  Class ${p['className']}', style: const TextStyle(fontWeight: FontWeight.w700, color: _ink, fontSize: 13)),
          Text('Transaction ID: ${p['txnId']}', style: const TextStyle(fontSize: 12, color: _muted)),
          Text(_day(p['createdAt']), style: const TextStyle(fontSize: 12, color: _muted)),
          if (note.isNotEmpty) Text('Parent note: $note', style: const TextStyle(fontSize: 12, color: _muted)),
          if (rc.isNotEmpty) Text('Receipt: $rc', style: const TextStyle(fontSize: 12, color: _green, fontWeight: FontWeight.w700)),
          if (rn.isNotEmpty) Text('Your note: $rn', style: const TextStyle(fontSize: 12, color: _muted)),
          if (st == 'pending')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: busy
                  ? const Center(child: SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2)))
                  : Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _review(p, 'rejected'),
                            style: OutlinedButton.styleFrom(foregroundColor: _redC),
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _review(p, 'approved'),
                            style: FilledButton.styleFrom(backgroundColor: _green),
                            child: const Text('Approve'),
                          ),
                        ),
                      ],
                    ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _list.where((p) => '${p['status']}' == 'pending').length;
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4EC),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(title: 'Payments', subtitle: _loading ? 'Loading...' : '$waiting waiting for approval', onBack: () => Navigator.of(context).pop()),
            if (_error != null)
              Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text(_error!, style: const TextStyle(color: _redC))),
            if (_loading && _list.isEmpty)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_list.isEmpty && _error == null)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('No payments yet.', style: TextStyle(color: _muted))))
            else
              ..._list.map(_card),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

/// Wrap the Payments tile: it blinks (shared blink speed) while any parent payment waits for approval.
class PendingPaymentsBlink extends StatefulWidget {
  const PendingPaymentsBlink({super.key, required this.child, this.campusId = ''});
  final Widget child;
  final String campusId;

  @override
  State<PendingPaymentsBlink> createState() => _PendingPaymentsBlinkState();
}

class _PendingPaymentsBlinkState extends State<PendingPaymentsBlink> {
  Timer? _timer;
  bool _pending = false;

  @override
  void initState() {
    super.initState();
    _check();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _check());
  }

  @override
  void didUpdateWidget(covariant PendingPaymentsBlink old) {
    super.didUpdateWidget(old);
    if (old.campusId != widget.campusId) _check();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    try {
      final q = widget.campusId.isEmpty ? '' : '?campus=${Uri.encodeQueryComponent(widget.campusId)}';
      final d = await ErpApi.getJson('/api/mobile/payments$q');
      final any = _asMaps(d['payments']).any((p) => '${p['status']}' != 'approved' && '${p['status']}' != 'rejected');
      if (mounted && any != _pending) setState(() => _pending = any);
    } catch (_) {
      // silent: the next check tries again
    }
  }

  @override
  Widget build(BuildContext context) => BlinkAlert(active: _pending, child: widget.child);
}
