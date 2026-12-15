import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'erp_api.dart';
import 'erp_config.dart';

/// Round student picture. Shows the initial letter when the student has no photo.
/// Photos are loaded once and kept in memory.
class StudentPhoto extends StatefulWidget {
  const StudentPhoto({super.key, required this.studentId, required this.name, this.size = 40, this.ring});
  final String studentId;
  final String name;
  final double size;
  final Color? ring;

  static final Map<String, Uint8List?> _cache = {};

  /// Opens the picture of one student in a large dialog.
  static void show(BuildContext context, String studentId, String name) {
    showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              StudentPhoto(studentId: studentId, name: name, size: 220),
              const SizedBox(height: 14),
              Text(name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
              const SizedBox(height: 10),
              TextButton(onPressed: () => Navigator.of(c).pop(), child: const Text('Close')),
            ],
          ),
        ),
      ),
    );
  }

  @override
  State<StudentPhoto> createState() => _StudentPhotoState();
}

class _StudentPhotoState extends State<StudentPhoto> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant StudentPhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentId != widget.studentId) {
      _bytes = null;
      _load();
    }
  }

  Future<void> _load() async {
    final id = widget.studentId;
    if (id.isEmpty) return;
    if (StudentPhoto._cache.containsKey(id)) {
      if (mounted) setState(() => _bytes = StudentPhoto._cache[id]);
      return;
    }
    Uint8List? out;
    try {
      final t = await ErpApi.token();
      if (t != null) {
        final r = await http
            .get(Uri.parse('$erpBaseUrl/api/mobile/photo?id=${Uri.encodeQueryComponent(id)}'), headers: {'Authorization': 'Bearer $t'})
            .timeout(const Duration(seconds: 20));
        if (r.statusCode == 200 && r.bodyBytes.isNotEmpty) out = r.bodyBytes;
        if (r.statusCode == 200 || r.statusCode == 404) StudentPhoto._cache[id] = out;
      }
    } catch (_) {}
    if (!mounted || widget.studentId != id) return;
    setState(() => _bytes = out);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    final n = widget.name.trim();
    final initial = n.isEmpty ? '?' : n.substring(0, 1).toUpperCase();
    final Widget face = _bytes != null
        ? ClipOval(child: Image.memory(_bytes!, width: s, height: s, fit: BoxFit.cover, gaplessPlayback: true))
        : Container(
            width: s,
            height: s,
            alignment: Alignment.center,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFE2E8F0)),
            child: Text(initial, style: TextStyle(fontSize: s * 0.42, fontWeight: FontWeight.w800, color: const Color(0xFF475569))),
          );
    final ring = widget.ring;
    if (ring == null) return SizedBox(width: s, height: s, child: face);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: ring, width: 2)),
      child: SizedBox(width: s, height: s, child: face),
    );
  }
}