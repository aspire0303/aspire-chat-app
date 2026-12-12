import 'package:flutter/material.dart';
import 'academics_upload.dart';
import 'erp_api.dart';
import 'parent_common.dart';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'erp_config.dart';

const Color _ink = Color(0xFF1B2540);
const Color _muted = Color(0xFF6B7690);
const Color _bg = Color(0xFFF4F6FB);
const Color _line = Color(0xFFE3E8F2);

class _KindStyle {
  const _KindStyle(this.label, this.color, this.soft);
  final String label;
  final Color color;
  final Color soft;
}

const Map<String, _KindStyle> _kinds = {
  'scheme': _KindStyle('Scheme', Color(0xFF1E6BFF), Color(0xFFE6EFFF)),
  'syllabus': _KindStyle('Syllabus', Color(0xFF1FA64A), Color(0xFFE3F6EA)),
  'pattern': _KindStyle('Paper pattern', Color(0xFFE08A00), Color(0xFFFFF1D6)),
};

String _size(dynamic v) {
  final double n = (v is num) ? v.toDouble() : (double.tryParse('$v') ?? 0);
  if (n >= 1024 * 1024) return '${(n / 1024 / 1024).toStringAsFixed(1)} MB';
  if (n >= 1024) return '${(n / 1024).round()} KB';
  return '${n.round()} B';
}

IconData _iconFor(String ext) {
  switch (ext) {
    case 'pdf':
      return Icons.picture_as_pdf_rounded;
    case 'doc':
    case 'docx':
      return Icons.description_rounded;
    case 'ppt':
    case 'pptx':
      return Icons.slideshow_rounded;
    case 'xls':
    case 'xlsx':
      return Icons.table_chart_rounded;
    case 'jpg':
    case 'jpeg':
    case 'png':
    case 'webp':
      return Icons.image_rounded;
    default:
      return Icons.insert_drive_file_rounded;
  }
}

// Academics: the same scheme / syllabus / paper-pattern files as the ERP website (Academics menu).
class AcademicsListPage extends StatefulWidget {
  const AcademicsListPage({super.key, this.studentId, this.studentName});
  final String? studentId;
  final String? studentName;

  @override
  State<AcademicsListPage> createState() => _AcademicsPageState();
}

class _AcademicsPageState extends State<AcademicsListPage> {
  bool _loading = true;
  String? _error;
  bool _staff = false;
  List<Map<String, dynamic>> _items = [];
  List<String> _classes = [];
  String _kind = '';
  String _class = '';
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => _load(quiet: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet && mounted) setState(() { _loading = true; _error = null; });
    try {
      final q = <String>['action=list'];
      final sid = widget.studentId ?? '';
      if (sid.isNotEmpty) q.add('studentId=${Uri.encodeQueryComponent(sid)}');
      final dynamic d = await ErpApi.getJson('/api/mobile/academics?${q.join('&')}');
      if (!mounted) return;
      final Map m = d is Map ? d : {};
      if (m['error'] != null) {
        if (!quiet) setState(() { _loading = false; _error = '${m['error']}'; });
        return;
      }
      final List raw = m['items'] is List ? m['items'] as List : [];
      final List rawClasses = m['classes'] is List ? m['classes'] as List : [];
      final Map me = m['me'] is Map ? m['me'] as Map : {};
      setState(() {
        _items = raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _classes = rawClasses.map((e) => '$e').toList();
        _staff = me['staff'] == true;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted || quiet) return;
      setState(() { _loading = false; _error = 'Could not load Academics. Pull down to try again. ($e)'; });
    }
  }

  Future<void> _open(Map<String, dynamic> it) async {
    try {
      final q = 'action=link&id=${Uri.encodeQueryComponent('${it['id']}')}';
      final sid = widget.studentId ?? '';
      final extra = sid.isEmpty ? '' : '&studentId=${Uri.encodeQueryComponent(sid)}';
      final dynamic d = await ErpApi.getJson('/api/mobile/academics?$q$extra');
      final Map m = d is Map ? d : {};
      final String path = '${m['url'] ?? ''}';
      if (path.isEmpty) {
        _toast('${m['error'] ?? 'Could not open this file.'}');
        return;
      }
      final ok = await launchUrl(Uri.parse('$erpBaseUrl$path'), mode: LaunchMode.externalApplication);
      if (!ok) _toast('No app found to open this file.');
    } catch (e) {
      _toast('Could not open this file. ($e)');
    }
  }

  // Downloads the file (a PDF stays a PDF). Other file types download in their original format.
  Future<void> _download(Map<String, dynamic> it) async {
    final ext = '${it['ext'] ?? ''}'.toLowerCase();
    try {
      final q = 'action=link&id=${Uri.encodeQueryComponent('${it['id']}')}';
      final sid = widget.studentId ?? '';
      final extra = sid.isEmpty ? '' : '&studentId=${Uri.encodeQueryComponent(sid)}';
      final dynamic d = await ErpApi.getJson('/api/mobile/academics?$q$extra');
      final Map m = d is Map ? d : {};
      final String path = '${m['url'] ?? ''}';
      if (path.isEmpty) {
        _toast('${m['error'] ?? 'Could not download this file.'}');
        return;
      }
      if (ext != 'pdf') {
        _toast('This syllabus is a ${ext.toUpperCase()} file, so it downloads in its original format. Upload it as a PDF to get a PDF.');
      }
      final ok = await launchUrl(Uri.parse('$erpBaseUrl$path&dl=1'), mode: LaunchMode.externalApplication);
      if (!ok) _toast('No app found to download this file.');
    } catch (e) {
      _toast('Could not download this file. ($e)');
    }
  }

  Future<void> _delete(Map<String, dynamic> it) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this file?'),
        content: Text('${it['title']}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    final id = '${it['id']}';
    try {
      await ErpApi.postAuth('/api/mobile/academics', {'op': 'delete', 'id': id});
    } catch (e) {
      _toast('Could not delete. ($e)');
      return;
    }
    await _load(quiet: true);
    if (_items.any((e) => '${e['id']}' == id)) {
      _toast('Could not delete. You can delete only files you uploaded.');
    } else {
      _toast('Deleted.');
    }
  }

  Widget _chip(String label, bool on, VoidCallback tap, Color color) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: on,
        showCheckmark: false,
        onSelected: (_) => tap(),
        selectedColor: color,
        backgroundColor: Colors.white,
        side: const BorderSide(color: _line),
        labelStyle: TextStyle(color: on ? Colors.white : _ink, fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
    );
  }

  Widget _filters() {
    final kindChips = <Widget>[
      _chip('All', _kind.isEmpty, () => setState(() => _kind = ''), _ink),
      for (final e in _kinds.entries) _chip(e.value.label, _kind == e.key, () => setState(() => _kind = e.key), e.value.color),
    ];
    final classChips = <Widget>[];
    if (_staff) {
      classChips.add(_chip('All classes', _class.isEmpty, () => setState(() => _class = ''), _ink));
      for (final c in _classes) {
        classChips.add(_chip(c, _class == c, () => setState(() => _class = c), _ink));
      }
    }
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: kindChips)),
          if (classChips.isNotEmpty) const SizedBox(height: 6),
          if (classChips.isNotEmpty) SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: classChips)),
        ],
      ),
    );
  }

  Widget _card(Map<String, dynamic> it) {
    final st = _kinds['${it['kind']}'] ?? _kinds['syllabus']!;
    final ext = '${it['ext'] ?? ''}'.toLowerCase();
    final date = '${it['uploadedAt'] ?? ''}';
    final day = date.length >= 10 ? date.substring(0, 10) : date;
    final by = '${it['uploadedByName'] ?? ''}'.trim();
    final canDel = it['canDelete'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _open(it),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(color: st.soft, borderRadius: BorderRadius.circular(12)),
                child: Icon(_iconFor(ext), color: st.color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${it['title']}', maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: _ink)),
                    const SizedBox(height: 3),
                    Text('${it['className']}  \u2022  ${it['subject']}',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: _muted)),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(color: st.soft, borderRadius: BorderRadius.circular(20)),
                          child: Text(st.label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: st.color)),
                        ),
                        Text('${ext.toUpperCase()}  \u2022  ${_size(it['size'])}',
                            style: const TextStyle(fontSize: 11.5, color: _muted)),
                        Text(by.isEmpty ? day : '$day  \u2022  $by', style: const TextStyle(fontSize: 11.5, color: _muted)),
                      ],
                    ),
                  ],
                ),
              ),
              if (_staff && '${it['kind']}' == 'syllabus')
                IconButton(
                  tooltip: ext == 'pdf' ? 'Download PDF' : 'Download file',
                  onPressed: () => _download(it),
                  icon: Icon(ext == 'pdf' ? Icons.download_rounded : Icons.file_download_outlined, color: st.color),
                ),
              if (canDel)
                IconButton(
                  tooltip: 'Delete',
                  onPressed: () => _delete(it),
                  icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFD64545)),
                )
              else
                const Icon(Icons.open_in_new_rounded, color: _muted, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = (widget.studentName ?? '').trim();
    final shown = _items
        .where((e) => (_kind.isEmpty || e['kind'] == _kind) && (_class.isEmpty || e['className'] == _class))
        .toList();
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else {
      body = RefreshIndicator(
        onRefresh: () => _load(quiet: true),
        child: shown.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      children: [
                        const Icon(Icons.folder_open_rounded, size: 46, color: _muted),
                        const SizedBox(height: 10),
                        Text(_error ?? 'Nothing uploaded here yet.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 14, color: _muted, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ],
              )
            : ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
                itemCount: shown.length,
                itemBuilder: (_, i) => _card(shown[i]),
              ),
      );
    }
    return Scaffold(
      backgroundColor: _bg,
      body: Column(
        children: [
          ParentHeader(
            title: 'Academics',
            subtitle: name.isEmpty ? 'Scheme, syllabus and paper pattern' : name,
            onBack: () => Navigator.of(context).pop(),
          ),
          _filters(),
          Expanded(child: body),
        ],
      ),
    );
  }
}

// Staff (owner, admin, principal, teacher) get an Upload button on the Academics list.
class AcademicsPage extends StatefulWidget {
  const AcademicsPage({super.key, this.studentId, this.studentName});
  final String? studentId;
  final String? studentName;

  @override
  State<AcademicsPage> createState() => _AcademicsHostState();
}

class _AcademicsHostState extends State<AcademicsPage> {
  int _n = 0;
  bool _staff = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    try {
      final s = await ErpApi.session();
      final r = (s?.role ?? '').toString().toUpperCase();
      if (mounted && (r == 'OWNER' || r == 'ADMIN' || r == 'PRINCIPAL' || r == 'TEACHER')) setState(() => _staff = true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: KeyedSubtree(
            key: ValueKey(_n),
            child: AcademicsListPage(studentId: widget.studentId, studentName: widget.studentName),
          ),
        ),
        if (_staff)
          Positioned(
            right: 16,
            bottom: 16 + MediaQuery.of(context).padding.bottom,
            child: FloatingActionButton.extended(
              heroTag: 'academics_upload_fab',
              onPressed: () async {
                final messenger = ScaffoldMessenger.maybeOf(context);
                final ok = await Navigator.of(context).push<bool>(MaterialPageRoute<bool>(builder: (_) => const AcademicsUploadPage()));
                if (ok == true && mounted) {
                  setState(() => _n++);
                  messenger?.showSnackBar(const SnackBar(content: Text('File uploaded.')));
                }
              },
              icon: const Icon(Icons.upload_file_rounded),
              label: const Text('Upload'),
            ),
          ),
      ],
    );
  }
}