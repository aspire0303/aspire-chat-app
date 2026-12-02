import 'erp_api.dart';

List<Map<String, dynamic>> asMaps(dynamic v) =>
    ((v as List?) ?? const []).map((e) => Map<String, dynamic>.from(e as Map)).toList();

num numOf(dynamic v) => v is num ? v : (num.tryParse('${v ?? ''}') ?? 0);

String rs(dynamic v) => 'Rs ${numOf(v).round()}';

String shortDate(dynamic iso) {
  final s = '${iso ?? ''}';
  return s.length >= 10 ? s.substring(0, 10) : s;
}

String shortTime(dynamic iso) {
  final d = DateTime.tryParse('${iso ?? ''}')?.toLocal();
  if (d == null) return '';
  String two(int x) => x < 10 ? '0$x' : '$x';
  return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
}

class SchoolApi {
  static Future<Map<String, dynamic>> feesSummary() => ErpApi.getJson('/api/mobile/parent/fees-summary');

  static Future<Map<String, dynamic>> complaints() => ErpApi.getJson('/api/mobile/complaints');
  static Future<Map<String, dynamic>> findStudents(String q) =>
      ErpApi.getJson('/api/mobile/complaints?findStudent=${Uri.encodeQueryComponent(q)}');
  static Future<Map<String, dynamic>> complaintCreate(Map<String, dynamic> body) =>
      ErpApi.postJson('/api/mobile/complaints', body);
  static Future<Map<String, dynamic>> complaintAction(String id, String action, {String note = '', String rating = ''}) =>
      ErpApi.postJson('/api/mobile/complaints/action', {
        'id': id,
        'action': action,
        if (note.isNotEmpty) 'note': note,
        if (rating.isNotEmpty) 'rating': rating,
      });

  static Future<Map<String, dynamic>> leave() => ErpApi.getJson('/api/mobile/leave');
  static Future<Map<String, dynamic>> leaveApply({required String studentId, required String from, String to = '', required String reason}) =>
      ErpApi.postJson('/api/mobile/leave', {
        'op': 'apply',
        'studentId': studentId,
        'from': from,
        if (to.isNotEmpty) 'to': to,
        'reason': reason,
      });
  static Future<Map<String, dynamic>> leaveDecide(String id, bool approve, String note) =>
      ErpApi.postJson('/api/mobile/leave', {'op': 'decide', 'id': id, 'decision': approve ? 'approved' : 'rejected', 'note': note});
  static Future<Map<String, dynamic>> leaveCancel(String id) => ErpApi.postJson('/api/mobile/leave', {'op': 'cancel', 'id': id});
}