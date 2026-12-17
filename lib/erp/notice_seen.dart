import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which notices this parent has already opened, so the Notices card
/// shows a number only for notices that arrived after the last visit.
class NoticeSeen {
  NoticeSeen._();

  static const _key = 'seen_notice_ids';

  static String idOf(Map<String, dynamic> m) => '${m['id'] ?? '${m['at']}|${m['title']}'}';

  static Future<Set<String>> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      return (p.getStringList(_key) ?? const <String>[]).toSet();
    } catch (_) {
      return <String>{};
    }
  }

  /// Notices the server calls unread and the parent has not opened yet.
  static Future<int> unreadCount(List<Map<String, dynamic>> items) async {
    final seen = await _load();
    return items.where((m) => m['read'] != true && !seen.contains(idOf(m))).length;
  }

  static Future<void> markAllSeen(List<Map<String, dynamic>> items) async {
    try {
      final seen = await _load();
      seen.addAll(items.map(idOf));
      final list = seen.toList();
      final keep = list.length > 600 ? list.sublist(list.length - 600) : list;
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_key, keep);
    } catch (_) {
      // not being able to save only means the number may show once more
    }
  }
}
