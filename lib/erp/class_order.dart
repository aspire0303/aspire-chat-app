// PG, Nursery, KG, One ... Seven, Pre-9th, 9th, 10th, then anything else.
int classRank(String raw) {
  var s = raw.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  s = s.replaceFirst(RegExp(r'^(class|grade)(?=.)'), '');
  if (RegExp(r'^(pg|playgroup|play)').hasMatch(s)) return 0;
  if (RegExp(r'^(nur|nursery)').hasMatch(s)) return 10;
  if (RegExp(r'^(kg|kinder|prep)').hasMatch(s)) return 20;
  final pre = RegExp(r'^pre(\d{1,2})').firstMatch(s);
  if (pre != null) return 100 + int.parse(pre.group(1)!) * 10 - 5;
  final m = RegExp(r'^(\d{1,2})').firstMatch(s);
  if (m != null) return 100 + int.parse(m.group(1)!) * 10;
  const words = ['one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten'];
  for (var i = 0; i < words.length; i++) {
    if (s.startsWith(words[i])) return 110 + i * 10;
  }
  return 10000;
}

int classCompare(String a, String b) {
  final d = classRank(a) - classRank(b);
  return d != 0 ? d : a.compareTo(b);
}