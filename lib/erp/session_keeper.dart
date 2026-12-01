import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'erp_api.dart';
import 'erp_config.dart';

enum RenewResult { renewed, rejected, skipped }

// Swaps the saved token for a fresh one each time the app opens.
// Only a 401 (account no longer valid) signs the person out.
// Slow server, no internet or any other error keeps the session as it is.
class SessionKeeper {
  static const _kToken = 'erp_token';

  static Future<RenewResult> renew() async {
    try {
      final p = await SharedPreferences.getInstance();
      final t = p.getString(_kToken);
      if (t == null || t.isEmpty) return RenewResult.skipped;
      final r = await http
          .post(Uri.parse('$erpBaseUrl/api/mobile/refresh'), headers: {'Authorization': 'Bearer $t'})
          .timeout(const Duration(seconds: 25));
      if (r.statusCode == 401) {
        await ErpApi.logout();
        return RenewResult.rejected;
      }
      if (r.statusCode != 200) return RenewResult.skipped;
      final j = jsonDecode(r.body);
      final nt = j is Map ? j['token'] : null;
      if (nt is String && nt.length > 20 && p.getString(_kToken) == t) {
        await p.setString(_kToken, nt);
        return RenewResult.renewed;
      }
      return RenewResult.skipped;
    } catch (_) {
      return RenewResult.skipped;
    }
  }
}