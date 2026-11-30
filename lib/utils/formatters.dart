import 'dart:math';

final _rng = Random.secure();

String formatNumberEsCo(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    if (i > 0 && posFromRight % 3 == 0) buf.write('.');
    buf.write(digits[i]);
  }
  return negative ? '-${buf.toString()}' : buf.toString();
}

String formatCop(int value) => 'COP ${formatNumberEsCo(value)}';

String formatTicketMoney(int value) => '\$ ${formatNumberEsCo(value)}';

String cleanText(String value) {
  const diacritics = {
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', 'ã': 'a',
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', 'õ': 'o',
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
    'ñ': 'n', 'ç': 'c',
  };
  final lower = value.toLowerCase().trim();
  final buf = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    buf.write(diacritics[ch] ?? ch);
  }
  return buf.toString();
}

String slugify(String value) {
  var s = cleanText(value).replaceAll(RegExp(r'[^a-z0-9]+'), '-');
  if (s.length > 65) s = s.substring(0, 65);
  return s.replaceAll(RegExp(r'^-+|-+$'), '');
}

String digitsOnly(String value) => value.replaceAll(RegExp(r'\D'), '');

String formatColombiaDateTime(String isoString) {
  final parsed = DateTime.tryParse(isoString);
  if (parsed == null) return isoString;
  // America/Bogota is UTC-5 year-round (no DST)
  final bogota = parsed.toUtc().subtract(const Duration(hours: 5));
  final d = bogota.day.toString().padLeft(2, '0');
  final m = bogota.month.toString().padLeft(2, '0');
  final y = bogota.year;
  final hour24 = bogota.hour;
  final period = hour24 >= 12 ? 'p. m.' : 'a. m.';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  final min = bogota.minute.toString().padLeft(2, '0');
  return '$d/$m/$y, $hour12:$min $period';
}

String generateRequestId() {
  final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

String generateHexId(int byteLength, {bool upper = false}) {
  final bytes = List<int>.generate(byteLength, (_) => _rng.nextInt(256));
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return upper ? hex.toUpperCase() : hex;
}

bool isValidEmail(String value) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim());

bool isValidTable(String value) =>
    RegExp(r'^[A-Za-zÀ-ÿ0-9][A-Za-zÀ-ÿ0-9 -]{0,11}$').hasMatch(value.trim());

bool isValidPhone(String digits) =>
    RegExp(r'^[1-9]\d{9,14}$').hasMatch(digits);

String normalizePhone(String raw) {
  final d = digitsOnly(raw);
  if (RegExp(r'^3\d{9}$').hasMatch(d)) return '57$d';
  return d;
}

String sanitizeField(String? value, int maxLen) {
  final s = (value ?? '').trim();
  return s.length > maxLen ? s.substring(0, maxLen) : s;
}
