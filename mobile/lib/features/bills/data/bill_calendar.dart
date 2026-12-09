/// Ay ve tarih yardımcıları (spec 0009). Sunucuyla aynı: "bugün" Türkiye saatiyle (UTC+3).
abstract final class BillCalendar {
  static const _months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  /// Türkiye saatiyle bugünün tarihi.
  static DateTime today([DateTime? utcNow]) {
    final tr = (utcNow ?? DateTime.now().toUtc()).add(const Duration(hours: 3));
    return DateTime(tr.year, tr.month, tr.day);
  }

  /// `YYYY-MM`.
  static String monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  static DateTime parseMonth(String key) {
    final parts = key.split('-');
    return DateTime(int.parse(parts[0]), int.parse(parts[1]));
  }

  static String shiftMonth(String key, int delta) {
    final month = parseMonth(key);
    return monthKey(DateTime(month.year, month.month + delta));
  }

  /// "2026-12" → "Aralık 2026".
  static String monthLabel(String key) {
    final month = parseMonth(key);
    return '${_months[month.month - 1]} ${month.year}';
  }

  /// 5 Aralık.
  static String dayLabel(DateTime date) =>
      '${date.day} ${_months[date.month - 1]}';
}
