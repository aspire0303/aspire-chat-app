// Finds the transaction ID, amount and payment method in the text of a payment screenshot.
// The text is read on the phone. These values are only suggestions: the parent checks them
// and the school (Owner or Admin) still approves every payment.

class ReceiptFields {
  const ReceiptFields({this.txnId, this.amount, this.methodHint});
  final String? txnId;
  final double? amount;
  final String? methodHint;
  bool get found => txnId != null || amount != null;
}

final RegExp _idLabel1 = RegExp(r'(transaction|txn|trx|trans)\s*(id|no|number|#)|\btid\b|payment\s*id|raast\s*id|\bstan\b|\brrn\b', caseSensitive: false);
final RegExp _idLabel2 = RegExp(r'\b(reference|ref)\b\.?\s*(id|no|number|#)?|receipt\s*(no|number|#)', caseSensitive: false);
final RegExp _idToken = RegExp(r'[A-Za-z0-9]{6,32}');
final RegExp _digit = RegExp(r'[0-9]');
final RegExp _number = RegExp(r'[0-9][0-9,]*(?:\.[0-9]{1,2})?');
final RegExp _skipLine = RegExp(r'fee|charge|balance|tax|\bfed\b|bonus|cashback|limit|available', caseSensitive: false);
final RegExp _amountLabel = RegExp(r'\b(amount|total)\b', caseSensitive: false);
final RegExp _currency = RegExp(r'(?:rs\.?|pkr|\u20A8)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)|([0-9][0-9,]*(?:\.[0-9]{1,2})?)\s*(?:rs\b\.?|pkr)', caseSensitive: false);

String? _tokenFrom(String s) {
  for (final m in _idToken.allMatches(s)) {
    final t = m.group(0)!;
    if (_digit.allMatches(t).length >= 4) return t;
  }
  return null;
}

String? _findId(List<String> lines, RegExp label) {
  for (var i = 0; i < lines.length; i++) {
    final m = label.firstMatch(lines[i]);
    if (m == null) continue;
    var t = _tokenFrom(lines[i].substring(m.end));
    if (t == null && i + 1 < lines.length) t = _tokenFrom(lines[i + 1]);
    if (t != null) return t;
  }
  return null;
}

double? _parseNum(String s) => double.tryParse(s.replaceAll(',', ''));

double? _firstAmount(String s) {
  for (final m in _number.allMatches(s)) {
    final raw = m.group(0)!;
    if (raw.replaceAll(RegExp(r'[^0-9]'), '').length > 8) continue; // too long: an ID or phone number
    final v = _parseNum(raw);
    if (v != null && v >= 1 && v <= 10000000) return v;
  }
  return null;
}

double? _findAmount(List<String> lines) {
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_skipLine.hasMatch(line) || _idLabel1.hasMatch(line)) continue;
    final m = _amountLabel.firstMatch(line);
    if (m == null) continue;
    var v = _firstAmount(line.substring(m.end));
    if (v == null && i + 1 < lines.length && !_skipLine.hasMatch(lines[i + 1])) v = _firstAmount(lines[i + 1]);
    if (v != null) return v;
  }
  double? best;
  for (final line in lines) {
    if (_skipLine.hasMatch(line)) continue;
    for (final m in _currency.allMatches(line)) {
      final v = _parseNum(m.group(1) ?? m.group(2) ?? '');
      if (v != null && v >= 1 && v <= 10000000 && (best == null || v > best)) best = v;
    }
  }
  return best;
}

String? _hint(String text) {
  final t = text.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  if (t.contains('easypaisa')) return 'easypaisa';
  if (t.contains('jazzcash')) return 'jazzcash';
  return null;
}

ReceiptFields readReceipt(String text) {
  final lines = text.split(RegExp(r'[\r\n]+')).map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final id = _findId(lines, _idLabel1) ?? _findId(lines, _idLabel2);
  return ReceiptFields(txnId: id, amount: _findAmount(lines), methodHint: _hint(text));
}

// True when the school's account number (phone number or IBAN digits) appears in the screenshot text.
bool receiptMentionsAccount(String text, String number) {
  var n = number.replaceAll(RegExp(r'[^0-9]'), '');
  if (n.length < 7) return false;
  if (n.length > 10) n = n.substring(n.length - 10);
  return text.replaceAll(RegExp(r'[^0-9]'), '').contains(n);
}
