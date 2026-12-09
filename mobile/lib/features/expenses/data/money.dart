/// "125,50", "125.5" ya da "125" biçimindeki metni iki ondalıklı sabit sayıya çevirir
/// (kuruş ya da yüzde x 100). Geçersizse (boş, harf, 2'den fazla ondalık, eksi) `null`.
int? parseFixed2(String input) {
  final text = input.trim().replaceAll(' ', '').replaceAll(',', '.');
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(text);
  if (match == null) return null;
  final whole = int.tryParse(match.group(1)!);
  if (whole == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  return whole * 100 + int.parse(fraction);
}

/// 12550 → "125,50 ₺", 123456789 → "1.234.567,89 ₺".
String formatKurus(int kurus) {
  final negative = kurus < 0;
  final abs = kurus.abs();
  final whole = (abs ~/ 100).toString();
  final grouped = whole.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  final fraction = (abs % 100).toString().padLeft(2, '0');
  return '${negative ? '-' : ''}$grouped,$fraction ₺';
}

/// 3350 → "%33,5", 10000 → "%100".
String formatPercentBp(int bp) {
  final whole = bp ~/ 100;
  final fraction = bp % 100;
  if (fraction == 0) return '%$whole';
  final digits = fraction
      .toString()
      .padLeft(2, '0')
      .replaceFirst(RegExp(r'0$'), '');
  return '%$whole,$digits';
}

/// Düzenleme formunu doldurmak için: 12550 → "125,50", 3350 → "33,50".
String toInputText(int fixed2) =>
    '${fixed2 ~/ 100},${(fixed2 % 100).toString().padLeft(2, '0')}';
