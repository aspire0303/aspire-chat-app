import 'package:flutter/material.dart';

import 'erp_api.dart';
import 'parent_common.dart';
import 'parent_fees.dart';
import 'parent_payments.dart';
import 'school_api.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);

class ParentFamilyFeesPage extends StatefulWidget {
  const ParentFamilyFeesPage({super.key});

  @override
  State<ParentFamilyFeesPage> createState() => _ParentFamilyFeesPageState();
}

class _ParentFamilyFeesPageState extends State<ParentFamilyFeesPage> {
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
      final d = await SchoolApi.feesSummary();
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

  Widget _box(Widget child) => Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: const [BoxShadow(color: Color(0x140F172A), blurRadius: 12, offset: Offset(0, 6))],
        ),
        child: child,
      );

  Widget _total() {
    final due = numOf(_d?['totalDue']);
    final owing = numOf(_d?['owing']).round();
    final unpaid = due > 0;
    final color = unpaid ? _red : _green;
    return _box(Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(unpaid ? 'Family fees unpaid' : 'Fee paid', style: const TextStyle(color: _muted, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(unpaid ? rs(due) : 'No dues', style: TextStyle(color: color, fontSize: 28, fontWeight: FontWeight.w800))),
              const SizedBox(height: 6),
              Text(unpaid ? '$owing ${owing == 1 ? 'child owes' : 'children owe'}' : 'All children are paid', style: const TextStyle(color: _muted, fontSize: 12.5)),
            ],
          ),
        ),
        if (unpaid) ...[
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ParentPaymentsPage())),
            style: FilledButton.styleFrom(backgroundColor: _green, foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16), shape: const StadiumBorder(), elevation: 3),
            icon: const Icon(Icons.payments_rounded, size: 22),
            label: const Text('Pay now', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ],
      ],
    ));
  }

  Widget _row(Map<String, dynamic> c) {
    final bal = numOf(c['balance']);
    final unpaid = bal > 0;
    final color = unpaid ? _red : _green;
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ParentFeesPage(studentId: '${c['id']}', studentName: '${c['name']}'))),
      child: _box(Row(
        children: [
          Container(width: 10, height: 10, margin: const EdgeInsets.only(right: 12), decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink)),
                Text('${c['className']}', style: const TextStyle(color: _muted, fontSize: 12)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(unpaid ? rs(bal) : 'Paid', style: TextStyle(fontWeight: FontWeight.w800, color: color)),
              Text(unpaid ? 'Unpaid' : (bal < 0 ? 'Advance ${rs(bal.abs())}' : 'No dues'), style: const TextStyle(color: _muted, fontSize: 11)),
            ],
          ),
          const SizedBox(width: 6),
          const Icon(Icons.chevron_right_rounded, color: _muted),
        ],
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kids = asMaps(_d?['children']);
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4EC),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(title: 'Fees', subtitle: 'All children', onBack: () => Navigator.of(context).pop()),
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
            else ...[
              _total(),
              for (final c in kids) _row(c),
            ],
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}