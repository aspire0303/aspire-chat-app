import 'dart:convert';
import 'dart:math';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'class_order.dart';
import 'erp_api.dart';

const int _maxBytes = 5 * 1024 * 1024;
const int _chunkBytes = 1024 * 1024;
const List<String> _exts = ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'jpg', 'jpeg', 'png', 'webp', 'txt'];
const List<List<String>> _kinds = [
  ['scheme', 'Scheme of Studies'],
  ['syllabus', 'Solved Syllabus'],
  ['pattern', 'Pattern Paper'],
];

String _err(Object e) {
  try {
    final m = (e as dynamic).message;
    if (m != null && '$m'.isNotEmpty) return '$m';
  } catch (_) {}
  return '$e';
}

String _sizeText(int n) => n >= 1048576 ? '${(n / 1048576).toStringAsFixed(1)} MB' : '${max(1, (n / 1024).round())} KB';

/// Staff upload a scheme, syllabus or pattern paper (max 5 MB), sent in 1 MB pieces.
class AcademicsUploadPage extends StatefulWidget {
  const AcademicsUploadPage({super.key});

  @override
  State<AcademicsUploadPage> createState() => _AcademicsUploadPageState();
}

class _AcademicsUploadPageState extends State<AcademicsUploadPage> {
  final _subject = TextEditingController();
  final _title = TextEditingController();
  String _kind = 'scheme';
  String? _cls;
  List<String> _classes = [];
  String? _name;
  int _size = 0;
  List<int>? _bytes;
  bool _busy = false;
  double _pct = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadClasses();
  }

  @override
  void dispose() {
    _subject.dispose();
    _title.dispose();
    super.dispose();
  }

  Future<void> _loadClasses() async {
    try {
      final d = await ErpApi.getJson('/api/mobile/academics?action=list');
      final l = ((d['classes'] as List?) ?? []).map((e) => '$e').toList()..sort(classCompare);
      if (mounted) setState(() => _classes = l);
    } catch (e) {
      if (mounted) setState(() => _error = _err(e));
    }
  }

  Future<void> _pick() async {
    setState(() => _error = null);
    try {
      final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: _exts, withData: true);
      if (r == null || r.files.isEmpty) return;
      final f = r.files.first;
      final b = f.bytes;
      if (b == null) {
        setState(() => _error = 'Could not read this file. Try another one.');
        return;
      }
      if (b.isEmpty) {
        setState(() => _error = 'This file is empty.');
        return;
      }
      if (b.length > _maxBytes) {
        setState(() => _error = 'This file is ${_sizeText(b.length)}. The maximum is 5 MB.');
        return;
      }
      setState(() {
        _name = f.name;
        _size = b.length;
        _bytes = b;
      });
    } catch (e) {
      setState(() => _error = 'Could not open the file chooser. ${_err(e)}');
    }
  }

  Future<void> _sendChunk(String uid, int i, String data) async {
    Object? last;
    for (var t = 0; t < 3; t++) {
      try {
        await ErpApi.postAuth('/api/mobile/academics', {'op': 'chunk', 'uid': uid, 'i': i, 'data': data});
        return;
      } catch (e) {
        last = e;
        await Future<void>.delayed(const Duration(milliseconds: 800));
      }
    }
    throw last ?? 'Upload failed.';
  }

  Future<void> _upload() async {
    final bytes = _bytes;
    final name = _name;
    if (bytes == null || name == null) {
      setState(() => _error = 'Choose a file first.');
      return;
    }
    if (_cls == null) {
      setState(() => _error = 'Choose the class.');
      return;
    }
    final subject = _subject.text.trim();
    if (subject.isEmpty) {
      setState(() => _error = 'Enter the subject.');
      return;
    }
    final rnd = Random();
    final uid = 'a${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${List.generate(6, (_) => rnd.nextInt(36).toRadixString(36)).join()}';
    final total = (bytes.length + _chunkBytes - 1) ~/ _chunkBytes;
    setState(() {
      _busy = true;
      _pct = 0;
      _error = null;
    });
    try {
      for (var i = 0; i < total; i++) {
        final end = min(bytes.length, (i + 1) * _chunkBytes);
        await _sendChunk(uid, i, base64Encode(bytes.sublist(i * _chunkBytes, end)));
        if (mounted) setState(() => _pct = (i + 1) / (total + 1));
      }
      await ErpApi.postAuth('/api/mobile/academics', {
        'op': 'finish',
        'uid': uid,
        'chunks': total,
        'kind': _kind,
        'className': _cls,
        'subject': subject,
        'title': _title.text.trim(),
        'fileName': name,
      });
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      try {
        await ErpApi.postAuth('/api/mobile/academics', {'op': 'abort', 'uid': uid});
      } catch (_) {}
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _err(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Upload a file')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          DropdownButtonFormField<String>(
            value: _kind,
            decoration: const InputDecoration(labelText: 'What are you uploading?', border: OutlineInputBorder()),
            items: [for (final k in _kinds) DropdownMenuItem(value: k[0], child: Text(k[1]))],
            onChanged: _busy ? null : (v) => setState(() => _kind = v ?? _kind),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _cls,
            decoration: const InputDecoration(labelText: 'Class', border: OutlineInputBorder()),
            items: [for (final c in _classes) DropdownMenuItem(value: c, child: Text(c))],
            onChanged: _busy ? null : (v) => setState(() => _cls = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subject,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'Subject', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            enabled: !_busy,
            decoration: const InputDecoration(labelText: 'Title (optional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : _pick,
            icon: const Icon(Icons.attach_file_rounded),
            label: Text(_name == null ? 'Choose file (max 5 MB)' : '$_name  (${_sizeText(_size)})', overflow: TextOverflow.ellipsis),
          ),
          const SizedBox(height: 6),
          const Text('PDF, Word, PowerPoint, Excel, image or text file, up to 5 MB.', style: TextStyle(fontSize: 12, color: Colors.black54)),
          if (_busy) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _pct),
            const SizedBox(height: 4),
            Text('Uploading ${(_pct * 100).round()}%'),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _upload,
            icon: const Icon(Icons.cloud_upload_rounded),
            label: Text(_busy ? 'Uploading...' : 'Upload'),
          ),
        ],
      ),
    );
  }
}