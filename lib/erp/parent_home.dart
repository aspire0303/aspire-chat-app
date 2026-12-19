import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'parent_trips.dart';

import 'change_password.dart';
import 'charts.dart' show lighten, darken;
import 'erp_api.dart';
import 'parent_attendance.dart';
import 'parent_common.dart';
import 'parent_complaints.dart';
import 'parent_diary.dart';
import 'academics.dart';
import 'parent_family_fees.dart';
import 'parent_fees.dart';
import 'parent_leave.dart';
import 'parent_notices.dart';
import '../widgets/blink_alert.dart';
import '../widgets/card_style.dart';
import 'notice_seen.dart';
import 'parent_results.dart';
import 'school_api.dart';
import 'student_photo.dart';

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _green = Color(0xFF16A34A);
const _red = Color(0xFFDC2626);
const _blue = Color(0xFF2563EB);
const _amber = Color(0xFFF59E0B);
const _purple = Color(0xFF9333EA);
const _teal = Color(0xFF0F766E);
const _slate = Color(0xFF64748B);
const _orange = Color(0xFFEA580C);
const _dash = '\u2014';
const _dot = '\u00B7';

int _n(dynamic v) => v is num ? v.round() : (int.tryParse('${v ?? ''}') ?? 0);

class ParentHomePage extends StatefulWidget {
  const ParentHomePage({super.key, required this.name, required this.onChat, required this.onLogout});
  final String name;
  final VoidCallback onChat;
  final VoidCallback onLogout;

  @override
  State<ParentHomePage> createState() => _ParentHomePageState();
}

class _ParentHomePageState extends State<ParentHomePage> {
  Map<String, dynamic>? _data;
  Map<String, dynamic>? _att;
  Map<String, dynamic>? _fees;
  int _unread = 0;
  int _newComplaints = 0;
  int _leavePending = 0;
  int _leaveNew = 0;
  List<String> _leaveDecided = <String>[];
  int _sel = -1; // -1 = all children
  String? _error;
  bool _loading = true;

  List<Map<String, dynamic>> get _kids => asMaps(_data?['children']);
  List<Map<String, dynamic>> get _feeKids => asMaps(_fees?['children']);

  Map<String, dynamic>? _feeOf(dynamic id) {
    for (final f in _feeKids) {
      if ('${f['id']}' == '$id') return f;
    }
    return null;
  }

  int get _owing => _feeKids.where((f) => numOf(f['balance']) > 0).length;
  num get _totalDue => _feeKids.fold<num>(0, (s, f) => numOf(f['balance']) > 0 ? s + numOf(f['balance']) : s);

  Color? _dotOf(Map<String, dynamic> kid) {
    final f = _feeOf(kid['id']);
    if (f == null) return null;
    return numOf(f['balance']) > 0 ? _red : _green;
  }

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
      final d = await ParentApi.children();
      var unread = 0;
      try {
        final inbox = await ParentApi.inbox();
        final msgs = asMaps(inbox['messages']);
        unread = msgs.isEmpty ? _n(inbox['unread']) : await NoticeSeen.unreadCount(msgs);
      } on ErpException catch (_) {
        unread = 0;
      }
      Map<String, dynamic>? fees;
      try {
        fees = await SchoolApi.feesSummary();
      } on ErpException catch (_) {
        fees = null;
      }
      var newComplaints = 0;
      try {
        final c = await SchoolApi.complaints();
        newComplaints = _n((c['counts'] as Map?)?['unseen']);
      } on ErpException catch (_) {
        newComplaints = 0;
      }
      var leavePending = 0;
      var leaveNew = 0;
      var leaveDecided = <String>[];
      try {
        final l = await SchoolApi.leave();
        leavePending = _n(l['pending']);
        leaveDecided = asMaps(l['requests']).where((r) => '${r['status']}' == 'approved' || '${r['status']}' == 'rejected').map((r) => '${r['id']}:${r['status']}').toList();
        final prefs = await SharedPreferences.getInstance();
        final seenList = prefs.getStringList('parent_leave_seen');
        if (seenList == null) { await prefs.setStringList('parent_leave_seen', leaveDecided); } else { leaveNew = leaveDecided.where((k) => !seenList.contains(k)).length; }
      } on ErpException catch (_) {
        leavePending = 0;
      }
      if (!mounted) return;
      final count = asMaps(d['children']).length;
      setState(() {
        _data = d;
        _fees = fees;
        _unread = unread;
        _newComplaints = newComplaints;
        _leavePending = leavePending;
        _leaveNew = leaveNew;
        _leaveDecided = leaveDecided;
        _loading = false;
        if (count == 0) {
          _sel = -1;
        } else if (count == 1) {
          _sel = 0;
        } else if (_sel >= count) {
          _sel = -1;
        }
      });
      if (_sel >= 0) _loadAtt();
    } on ErpException catch (e) {
      if (e.unauthorized) {
        await ErpApi.logout();
        if (mounted) widget.onLogout();
        return;
      }
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadAtt() async {
    final kids = _kids;
    if (kids.isEmpty || _sel < 0 || _sel >= kids.length) return;
    final id = '${kids[_sel]['id']}';
    try {
      final a = await ParentApi.attendance(id);
      if (!mounted || _sel < 0 || _sel >= _kids.length || '${_kids[_sel]['id']}' != id) return;
      setState(() => _att = a);
    } on ErpException catch (_) {
      // the attendance card simply stays empty
    }
  }

  void _pick(int i) {
    setState(() {
      _sel = i;
      _att = null;
    });
    if (i >= 0) _loadAtt();
  }

  void _soon(String what) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$what is coming soon.')));
  }

  Future<void> _openNotices() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ParentNoticesPage()));
    if (mounted) _load();
  }

  Future<void> _openComplaints() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ParentComplaintsPage()));
    if (mounted) _load();
  }

  Future<void> _openLeave() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('parent_leave_seen', _leaveDecided);
    if (mounted) setState(() => _leaveNew = 0);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ParentLeavePage()));
    if (mounted) _load();
  }

  void _openAttendance(Map<String, dynamic> k) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ParentAttendancePage(studentId: '${k['id']}', studentName: '${k['name']}')),
    );
  }

  void _openFees() {
    if (_sel >= 0 && _sel < _kids.length) {
      final k = _kids[_sel];
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => ParentFeesPage(studentId: '${k['id']}', studentName: '${k['name']}')));
    } else {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ParentFamilyFeesPage()));
    }
  }

  Future<Map<String, dynamic>?> _chooseChild() {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Text('Which child?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
            ),
            for (final k in _kids)
              ListTile(
                leading: StudentPhoto(studentId: '${k['id']}', name: '${k['name']}', size: 40),
                title: Text('${k['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${k['className']}'),
                onTap: () => Navigator.of(ctx).pop(k),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // Attendance, Results and Diary belong to one child: ask which one when "All children" is selected.
  Future<void> _withChild(void Function(Map<String, dynamic>) go) async {
    if (_sel >= 0 && _sel < _kids.length) {
      go(_kids[_sel]);
      return;
    }
    final k = await _chooseChild();
    if (k != null && mounted) go(k);
  }

  Widget _chip(String label, bool on, Color? dot, VoidCallback onTap, {String? photoId}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: on ? Colors.white : Colors.white.withAlpha(40),
          borderRadius: BorderRadius.circular(20),
          boxShadow: on ? const [BoxShadow(color: Color(0x33000000), blurRadius: 10, offset: Offset(0, 4))] : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot != null)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(right: 7),
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 1)),
              ),
            if (photoId != null) Padding(padding: const EdgeInsets.only(right: 7), child: StudentPhoto(studentId: photoId, name: label, size: 24)),
            Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? _orange : Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _chips() {
    final kids = _kids;
    if (kids.length < 2) return const SizedBox.shrink();
    final dotAll = _fees == null ? null : (_owing > 0 ? _red : _green);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _chip('All children', _sel < 0, dotAll, () => _pick(-1)),
          for (var i = 0; i < kids.length; i++) _chip('${kids[i]['name']}', _sel == i, _dotOf(kids[i]), () => _pick(i), photoId: '${kids[i]['id']}'),
        ],
      ),
    );
  }

  Widget _headerBottom() {
    final kids = _kids;
    final chips = _chips();
    if (kids.length < 2 || _sel < 0 || _sel >= kids.length) return chips;
    final k = kids[_sel];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        chips,
        const SizedBox(height: 10),
        GestureDetector(
          onTap: () => StudentPhoto.show(context, '${k['id']}', '${k['name']}'),
          child: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: Colors.white.withAlpha(40), borderRadius: BorderRadius.circular(16)),
            child: Row(
              children: [
                StudentPhoto(studentId: '${k['id']}', name: '${k['name']}', size: 54, ring: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${k['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                      Text('${k['className']}', style: TextStyle(color: Colors.white.withAlpha(220), fontSize: 12)),
                    ],
                  ),
                ),
                const Icon(Icons.zoom_in_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _banner() {
    final bool unpaid = _fees != null && _kids.isNotEmpty && (_sel < 0 ? _owing > 0 : numOf(_feeOf(_kids[_sel]['id'])?['balance']) > 0);
    return _Blink(active: unpaid, child: _bannerCard());
  }

  Widget _bannerCard() {
    if (_fees == null || _kids.isEmpty) return const SizedBox.shrink();
    bool unpaid;
    String title;
    String amount;
    String sub;
    if (_sel < 0) {
      unpaid = _owing > 0;
      title = unpaid ? 'Family fees unpaid' : 'Fee paid';
      amount = unpaid ? rs(_totalDue) : 'All clear';
      sub = unpaid ? '$_owing of ${_feeKids.length} ${_owing == 1 ? 'child owes' : 'children owe'}' : 'All children are paid';
    } else {
      final kid = _kids[_sel];
      final bal = numOf(_feeOf(kid['id'])?['balance']);
      unpaid = bal > 0;
      title = unpaid ? 'Fee unpaid' : 'Fee paid';
      amount = unpaid ? rs(bal) : 'No dues';
      sub = '${kid['name']}';
    }
    final c = unpaid ? _red : _green;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: GestureDetector(
        onTap: _openFees,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighten(c, 0.12), c, darken(c, 0.15)]),
            boxShadow: [BoxShadow(color: c.withAlpha(90), blurRadius: 14, offset: const Offset(0, 7))],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white.withAlpha(50), borderRadius: BorderRadius.circular(12)),
                child: Icon(unpaid ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: TextStyle(color: Colors.white.withAlpha(235), fontSize: 12, fontWeight: FontWeight.w700)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(amount, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                    ),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 11)),
                  ],
                ),
              ),
              if (unpaid) GestureDetector(onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ParentFamilyFeesPage())), child: Container(margin: const EdgeInsets.only(right: 6), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: Text('Pay now', style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: 12)))),
              const Icon(Icons.chevron_right_rounded, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _body() {
    if (_loading && _data == null) {
      return [const SizedBox(height: 260, child: Center(child: CircularProgressIndicator()))];
    }
    if (_data == null) {
      return [
        _Card(
          title: 'Could not load your children',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_error ?? 'Unknown error', style: const TextStyle(color: _muted)),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
            ],
          ),
        ),
      ];
    }
    final kids = _kids;
    if (kids.isEmpty) {
      return [const _Card(title: 'No children linked', child: Text('No active student is linked to this account. Please contact the school.', style: TextStyle(color: _muted)))];
    }
    final kid = (_sel >= 0 && _sel < kids.length) ? kids[_sel] : null;
    final ov = (_att?['overall'] as Map?) ?? {};
    final ms = (_att?['monthSummary'] as Map?) ?? {};
    final pct = ov['percentPresent'];
    final haveFees = _fees != null;
    final cards = kid == null
        ? <Widget>[
            _Stat('Children', '${kids.length}', Icons.groups_rounded, _blue, sub: 'linked'),
            _Stat('Fees due', haveFees ? rs(_totalDue) : _dash, Icons.payments_rounded, _amber, sub: 'family total'),
            _Stat('Children unpaid', haveFees ? '$_owing' : _dash, Icons.warning_amber_rounded, _purple, sub: 'with dues'),
            _Stat('Notices', '$_unread', Icons.notifications_rounded, AppCards.notices, sub: 'unread'),
          ]
        : <Widget>[
            _Stat('Class', '${kid['className']}', Icons.class_rounded, _blue, sub: '${kid['name']}'),
            _Stat('Attendance', pct == null ? _dash : '$pct%', Icons.fact_check_rounded, _green, sub: 'overall'),
            _Stat('This month', 'P ${_n(ms['present'])} $_dot A ${_n(ms['absent'])}', Icons.calendar_month_rounded, _purple, sub: 'present $_dot absent'),
            _Stat('Notices', '$_unread', Icons.notifications_rounded, AppCards.notices, sub: 'unread'),
          ];
    final teacher = kid == null ? '' : '${kid['classTeacher'] ?? ''}';
    final menuSub = kid == null ? 'For all children' : (teacher.isEmpty ? 'For ${kid['name']}' : 'For ${kid['name']} - Teacher: $teacher');
    return [
      _banner(),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - 10) / 2;
            return Wrap(spacing: 10, runSpacing: 10, children: [for (final c in cards) SizedBox(width: w, child: c)]);
          },
        ),
      ),
      _Card(
        title: 'Menu',
        subtitle: menuSub,
        child: LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - 12) / 2;
            final items = <Widget>[
              _Menu('Attendance', 'Calendar and counts', Icons.fact_check_rounded, AppCards.attendance, onTap: () => _withChild(_openAttendance)),
              _Menu('Notices', _unread > 0 ? '$_unread unread' : 'From the school', Icons.notifications_rounded, AppCards.notices, badge: _unread, blinkCard: _unread > 0, onTap: _openNotices),
              _Menu('Fees', kid == null ? 'All children' : 'Balance and payments', Icons.payments_rounded, AppCards.fees, onTap: _openFees),
              _Menu('Results', 'Published exams', Icons.workspace_premium_rounded, AppCards.results,
                  onTap: () => _withChild((k) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ParentResultsPage(studentId: '${k['id']}', studentName: '${k['name']}'))))),
              _Menu('Chat', 'Message the school', Icons.forum_rounded, AppCards.chat, onTap: widget.onChat),
_Menu('Trips', 'Trip details of your children', Icons.directions_bus_rounded, AppCards.trips, onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ParentTripsPage()))),
              _Menu('Academics', 'Homework, syllabus and notes', Icons.school_rounded, AppCards.academics,
                  onTap: () => _withChild((k) => Navigator.of(context).push(MaterialPageRoute(builder: (_) => AcademicsPage(studentId: '${k['id']}', studentName: '${k['name']}'))))),
              _Menu('Complaints', _newComplaints > 0 ? '$_newComplaints new from school' : 'Send or view', Icons.report_problem_rounded, AppCards.complaints, badge: _newComplaints, onTap: _openComplaints),
              _Menu('Leave', _leaveNew > 0 ? '$_leaveNew new decision' : (_leavePending > 0 ? '$_leavePending pending' : 'Apply for leave'), Icons.event_busy_rounded, AppCards.leave, badge: _leaveNew, blinkCard: _leaveNew > 0, onTap: _openLeave),
            ];
            return Wrap(spacing: 12, runSpacing: 12, children: [for (final c in items) SizedBox(width: w, child: c)]);
          },
        ),
      ),
    ];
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
            ParentHeader(
              title: 'Welcome, ${widget.name}',
              subtitle: 'Parent',
              bottom: _data == null ? null : _headerBottom(),
              actions: [
                IconButton(tooltip: 'Refresh', onPressed: _load, icon: const Icon(Icons.refresh_rounded, color: Colors.white)),
                IconButton(tooltip: 'Chat', onPressed: widget.onChat, icon: const Icon(Icons.chat_bubble_rounded, color: Colors.white)),
                IconButton(tooltip: 'Change password', onPressed: () => showChangePasswordDialog(context), icon: const Icon(Icons.lock_reset_rounded, color: Colors.white)),
                IconButton(
                  tooltip: 'Sign out',
                  onPressed: () async {
                    await ErpApi.logout();
                    widget.onLogout();
                  },
                  icon: const Icon(Icons.logout_rounded, color: Colors.white),
                ),
              ],
            ),
            ..._body(),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}

// Compact info card: icon beside the figures, so it takes much less height than before.
class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.icon, this.color, {this.sub});
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighten(color, 0.22), color, darken(color, 0.22)]),
        boxShadow: [BoxShadow(color: color.withAlpha(90), blurRadius: 12, offset: const Offset(0, 6))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(color: Colors.white.withAlpha(50), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                ),
                Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(230), fontSize: 11.5, fontWeight: FontWeight.w600)),
                if (sub != null && sub!.isNotEmpty)
                  Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(190), fontSize: 9.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.child, this.subtitle});
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: const [BoxShadow(color: Color(0x1A0F172A), blurRadius: 18, offset: Offset(0, 8))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
            if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, style: const TextStyle(fontSize: 12, color: _muted))),
            const SizedBox(height: 14),
            child,
          ],
        ),
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu(this.label, this.sub, this.icon, this.color, {required this.onTap, this.badge = 0, this.tag, this.blinkCard = false, this.onTag});
  final bool blinkCard; final VoidCallback? onTag;
  final String label;
  final String sub;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final int badge;
  final String? tag;

  @override
  Widget build(BuildContext context) {
    final pill = tag ?? (badge > 0 ? '$badge' : null);
    return _Blink(active: blinkCard, child: GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: cardGradient(color),
          border: cardEdge(),
          boxShadow: cardShadows(color),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            children: [
              Positioned(right: -16, top: -16, child: Container(width: 74, height: 74, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withAlpha(36)))),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(icon, color: Colors.white, size: 26),
                        if (pill != null) _Blink(active: badge > 0 || onTag != null, child: GestureDetector(onTap: onTag, child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                            child: Text(pill, style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11)),
                          ))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}


class _Blink extends StatelessWidget {
  const _Blink({required this.active, required this.child});
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) => BlinkAlert(active: active, child: child);
}
