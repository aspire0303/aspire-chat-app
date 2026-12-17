import 'package:flutter/material.dart';
import 'staff_payments.dart' show StaffPaymentsPage, PendingPaymentsBlink;
import 'trip_attendance.dart';
import 'academics.dart';
import 'results_hub.dart';
import 'admin_attendance.dart' show AdminAttendancePage;

import 'change_password.dart';
import 'charts.dart' show lighten, darken;
import 'erp_api.dart';
import 'school_api.dart';
import 'owner_dashboard.dart' show OwnerDashboardPage;
import 'staff_inbox.dart';
import 'admin_fees.dart' show AdminFeesPage;
import 'admin_students.dart' show AdminStudentsPage;

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);
const _red = Color(0xFFDC2626);
const _blue = Color(0xFF2563EB);
const _amber = Color(0xFFF59E0B);
const _purple = Color(0xFF9333EA);
const _green = Color(0xFF16A34A);
const _teal = Color(0xFF0F766E);

int _n(dynamic v) => v is num ? v.round() : (int.tryParse('${v ?? ''}') ?? 0);

class AdminHomePage extends StatefulWidget {
  const AdminHomePage({super.key, required this.role, required this.name, required this.campusName, required this.onChat, required this.onLogout});
  final String role;
  final String name;
  final String campusName;
  final VoidCallback onChat;
  final VoidCallback onLogout;

  @override
  State<AdminHomePage> createState() => _AdminHomePageState();
}

class _AdminHomePageState extends State<AdminHomePage> {
  bool _loading = true;
  String? _error;
  int _leave = 0;
  int _fromParents = 0;
  int _unseen = 0;
  int _resolved = 0;
  int _tick = 0;

  String get _title => widget.role == 'PRINCIPAL' ? 'Principal' : 'Admin';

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
      final c = await SchoolApi.complaints();
      final l = await SchoolApi.leave();
      final list = asMaps(c['complaints']);
      if (!mounted) return;
      setState(() {
        _leave = _n(l['pending']);
        _fromParents = list.where((x) => '${x['status']}' == 'open' && '${x['direction']}' == 'in' && '${x['byRole']}' == 'PARENT').length;
        _unseen = list.where((x) => '${x['direction']}' == 'out' && '${x['seenByParentAt'] ?? ''}'.isEmpty && '${x['status']}' != 'resolved').length;
        _resolved = list.where((x) => '${x['status']}' == 'resolved').length;
        _tick++;
        _loading = false;
      });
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

    void _openCampusData() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (ctx) => OwnerDashboardPage(
        onBack: widget.onChat,
        onLogout: () {
          Navigator.of(ctx).popUntil((r) => r.isFirst);
          widget.onLogout();
        },
      ),
    ));
  }

  Widget _header(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, top + 12, 8, 20),
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF064E48), _teal, Color(0xFF2DD4BF)]),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        boxShadow: [BoxShadow(color: Color(0x550F766E), blurRadius: 24, offset: Offset(0, 12))],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(color: Colors.white.withAlpha(45), borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.admin_panel_settings_rounded, color: Colors.white),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Welcome, ${widget.name}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                Text('$_title${widget.campusName.isEmpty ? '' : ' \u00B7 ${widget.campusName}'}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(215), fontSize: 12)),
              ],
            ),
          ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      _Stat('Leave waiting', '$_leave', Icons.event_busy_rounded, _teal, sub: 'for a decision'),
      _Stat('Parent complaints', '$_fromParents', Icons.report_problem_rounded, _amber, sub: 'open'),
      _Stat('Not seen yet', '$_unseen', Icons.visibility_off_rounded, _purple, sub: 'sent to parents'),
      _Stat('Resolved', '$_resolved', Icons.task_alt_rounded, _green, sub: 'complaints'),
    ];
    return Scaffold(
      backgroundColor: const Color(0xFFEFF3F4),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: EdgeInsets.zero,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            _header(context),
            if (_error != null) Padding(padding: const EdgeInsets.fromLTRB(16, 12, 16, 0), child: Text('Could not refresh. $_error', style: const TextStyle(color: _red, fontSize: 12))),
            if (_loading && _tick == 0)
              const SizedBox(height: 120, child: Center(child: CircularProgressIndicator()))
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final w = (box.maxWidth - 10) / 2;
                    return Wrap(spacing: 10, runSpacing: 10, children: [for (final c in cards) SizedBox(width: w, child: c)]);
                  },
                ),
              ),
            Padding(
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
                    const Text('Menu', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _ink)),
                    const Padding(padding: EdgeInsets.only(top: 2), child: Text('Parent complaints and leave requests', style: TextStyle(fontSize: 12, color: _muted))),
                    const SizedBox(height: 14),
                    LayoutBuilder(
                      builder: (context, box) {
                        final w = (box.maxWidth - 12) / 2;
                        final items = <Widget>[
                          StaffInboxTile(key: ValueKey('c$_tick'), kind: 'complaints'),
                          StaffInboxTile(key: ValueKey('l$_tick'), kind: 'leave'),
                          _Menu('Campus data', 'Students, staff, fees, attendance', Icons.insights_rounded, _purple, onTap: _openCampusData),
                            _Menu('Fee collection', 'Collect, receipts, reports', Icons.payments_rounded, _green, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminFeesPage()))),
PendingPaymentsBlink(child: _Menu('Payments', 'Approve parent payments', Icons.payments_rounded, _green, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const StaffPaymentsPage())))),
_Menu('Academics', 'View, add, edit', Icons.school_rounded, _amber, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AcademicsPage()))),
_Menu('Trip attendance', 'Track trip students', Icons.directions_bus_rounded, _teal, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const TripsPage()))),
                          _Menu('Results', 'Weekly, monthly, semester', Icons.workspace_premium_rounded, _green, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ResultsHubPage()))),
                          _Menu('Attendance', 'Mark and advance leave', Icons.fact_check_rounded, _purple, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminAttendancePage()))),
                          _Menu('Students', 'Search, profile, fees', Icons.school_rounded, _blue, onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AdminStudentsPage()))),
                          _Menu('Chat', 'Message parents', Icons.forum_rounded, _blue, onTap: widget.onChat),
                        ];
                        return Wrap(spacing: 12, runSpacing: 12, children: [for (final c in items) SizedBox(width: w, child: c)]);
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}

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
                if (sub != null && sub!.isNotEmpty) Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white.withAlpha(190), fontSize: 9.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu(this.label, this.sub, this.icon, this.color, {required this.onTap});
  final String label;
  final String sub;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [lighten(color, 0.22), color, darken(color, 0.22)]),
          boxShadow: [BoxShadow(color: color.withAlpha(110), blurRadius: 16, offset: const Offset(0, 9))],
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
                    Icon(icon, color: Colors.white, size: 26),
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
    );
  }
}
