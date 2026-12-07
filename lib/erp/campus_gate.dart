import 'package:flutter/material.dart';
import 'erp_api.dart';

/// The owner picks a campus before the screen opens. Everyone else goes straight in.
class CampusGate extends StatefulWidget {
  const CampusGate({super.key, required this.child});
  final Widget child;

  @override
  State<CampusGate> createState() => _CampusGateState();
}

class _CampusGateState extends State<CampusGate> {
  bool _loading = true;
  bool _owner = false;
  bool _setHere = false;
  String? _prev;
  String? _error;
  String? _id;
  String _name = '';
  List<Map<String, dynamic>> _list = [];

  @override
  void initState() {
    super.initState();
    _prev = ErpApi.campus;
    _start();
  }

  @override
  void dispose() {
    if (_setHere) ErpApi.campus = _prev;
    super.dispose();
  }

  Future<void> _start() async {
    if (ErpApi.campus != null) {
      setState(() => _loading = false);
      return;
    }
    var owner = false;
    try {
      final ses = await ErpApi.session();
      owner = ses != null && ses.role == 'OWNER';
      if (!owner) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final all = await ErpApi.campuses();
      final list = all.where((c) {
        final id = '${c['id'] ?? ''}';
        return id.isNotEmpty && !id.startsWith('__') && c['active'] != false;
      }).toList();
      if (!mounted) return;
      setState(() {
        _owner = true;
        _list = list;
        _loading = false;
      });
      if (list.length == 1) _pick(list.first);
    } catch (e) {
      if (mounted) {
        setState(() {
          _owner = owner;
          _loading = false;
          _error = 'Could not load campuses. $e';
        });
      }
    }
  }

  void _pick(Map<String, dynamic> c) {
    setState(() {
      _id = '${c['id']}';
      _name = '${c['name'] ?? c['id']}';
      _setHere = true;
      ErpApi.campus = _id;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (!_owner) return widget.child;
    if (_id != null) {
      return Column(
        children: [
          Material(
            color: const Color(0xFF4F46E5),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                child: Row(
                  children: [
                    const Icon(Icons.apartment_rounded, color: Colors.white, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Campus: $_name', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600))),
                    if (_list.length > 1)
                      TextButton(
                        onPressed: () => setState(() {
                          _id = null;
                          ErpApi.campus = _prev;
                        }),
                        child: const Text('Change', style: TextStyle(color: Colors.white)),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: KeyedSubtree(key: ValueKey(_id), child: widget.child),
            ),
          ),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Choose campus')),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        _loading = true;
                        _error = null;
                      });
                      _start();
                    },
                    child: const Text('Try again'),
                  ),
                ]),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Choose the campus to open', style: TextStyle(fontSize: 14, color: Colors.black54)),
                ),
                for (final c in _list)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.apartment_rounded, color: Color(0xFF4F46E5)),
                      title: Text('${c['name'] ?? c['id']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: '${c['type'] ?? ''}'.isEmpty ? null : Text('${c['type']}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _pick(c),
                    ),
                  ),
                if (_list.isEmpty) const Text('No campuses found.'),
              ],
            ),
    );
  }
}