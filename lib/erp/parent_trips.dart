import 'dart:async';

import 'package:flutter/material.dart';

import 'erp_api.dart';
import 'parent_common.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _orange = Color(0xFFEA580C);
const _green = Color(0xFF16A34A);

const _titles = <String>['Left school', 'Reached destination', 'Left destination', 'Reached school'];

List<Map<String, dynamic>> _asMaps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

String _time(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return '';
  String two(int x) => x < 10 ? '0$x' : '$x';
  return '${two(d.hour)}:${two(d.minute)}';
}

// Parents see the trips their own children were selected for, and where each child is now.
class ParentTripsPage extends StatefulWidget {
  const ParentTripsPage({super.key});

  @override
  State<ParentTripsPage> createState() => _ParentTripsPageState();
}

class _ParentTripsPageState extends State<ParentTripsPage> {
  List<Map<String, dynamic>> _trips = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) _load(silent: true);
    });
  }

  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool silent = false}) async {
    setState(() {
      if (!silent) {
        _loading = true;
        _error = null;
      }
    });
    try {
      final d = await ErpApi.getJson('/api/mobile/parent/trips');
      if (!mounted) return;
      setState(() {
        _trips = _asMaps(d['trips']);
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

  Widget _child(Map<String, dynamic> c) {
    final steps = _asMaps(c['steps']);
    var last = -1;
    for (var k = 0; k < steps.length; k++) {
      if (steps[k]['done'] == true) last = k;
    }
    const words = ['On the bus - left school', 'Reached the destination', 'On the way back', 'Back at school safely'];
    final status = last < 0 ? 'Not boarded yet' : words[last];
    final color = last == 3 ? _green : (last < 0 ? _muted : _orange);
    final sec = '${c['section'] ?? ''}'.trim();
    final rows = <Widget>[];
    for (var k = 0; k < 4; k++) {
      final done = k < steps.length && steps[k]['done'] == true;
      rows.add(Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Icon(done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 18, color: done ? _green : _muted),
            const SizedBox(width: 8),
            Expanded(child: Text(_titles[k], style: TextStyle(fontSize: 13, color: done ? _ink : _muted, fontWeight: done ? FontWeight.w700 : FontWeight.w500))),
            Text(done ? _time(steps[k]['at']) : '', style: const TextStyle(fontSize: 12, color: _muted)),
          ],
        ),
      ));
    }
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${c['name']}  |  Class ${c['className']}${sec.isEmpty ? '' : ' - $sec'}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 14)),
          const SizedBox(height: 4),
          Text(status, style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 13)),
          ...rows,
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> t) {
    final closed = '${t['status']}' == 'closed';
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
              Expanded(child: Text('${t['name']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _ink, fontSize: 15))),
              Text(closed ? 'Closed' : 'Active', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: closed ? _muted : _orange)),
            ],
          ),
          const SizedBox(height: 2),
          Text('${t['destination']}  |  ${t['date']}', style: const TextStyle(fontSize: 12, color: _muted)),
          ..._asMaps(t['children']).map(_child),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF4EC),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            ParentHeader(title: 'Trips', subtitle: 'Trip details of your children', onBack: () => Navigator.of(context).pop()),
            if (_loading && _trips.isEmpty)
              const SizedBox(height: 220, child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _trips.isEmpty)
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
            else if (_trips.isEmpty)
              const Padding(padding: EdgeInsets.all(28), child: Center(child: Text('Your children are not on any trip.', style: TextStyle(color: _muted))))
            else
              ..._trips.map(_card),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}