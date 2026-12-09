import 'expense_models.dart';
import 'money.dart';

/// Bölüşüm hesabının sonucu: ya `shares` (kullanıcı → kuruş) ya da kullanıcıya gösterilecek `error`.
class SplitResult {
  const SplitResult.ok(Map<String, int> this.shares) : error = null;
  const SplitResult.error(String this.error) : shares = null;

  final Map<String, int>? shares;
  final String? error;

  bool get isOk => shares != null;
}

/// Gider bölüşüm kuralları. Bütün hesap kuruş (tam sayı) üzerinden yapılır; kayan nokta yok.
///
/// - Tutar 0'dan büyük olmalı.
/// - Yüzdelerin toplamı 100, tutarların toplamı gider tutarı olmalı.
/// - Kuruş artığı ödeyen kişinin payına yazılır. Ödeyen bölüşüme dahil değilse payı yalnızca
///   artıktan oluşur (artık yoksa listede yer almaz).
abstract final class SplitCalculator {
  static SplitResult calculate({
    required int totalKurus,
    required SplitType type,
    required List<String> participantIds,
    required String payerId,
    Map<String, int> values = const {},
  }) {
    if (totalKurus <= 0) {
      return const SplitResult.error('Tutar 0\'dan büyük olmalı.');
    }
    if (participantIds.isEmpty) {
      return const SplitResult.error('Bölüşüme en az bir kişi dahil et.');
    }
    return switch (type) {
      SplitType.equal => _equal(totalKurus, participantIds, payerId),
      SplitType.percent => _percent(
        totalKurus,
        participantIds,
        payerId,
        values,
      ),
      SplitType.amount => _amount(totalKurus, participantIds, values),
    };
  }

  static SplitResult _equal(int total, List<String> ids, String payerId) {
    final base = total ~/ ids.length;
    final shares = {for (final id in ids) id: base};
    return SplitResult.ok(_giveRemainderToPayer(shares, total, payerId));
  }

  static SplitResult _percent(
    int total,
    List<String> ids,
    String payerId,
    Map<String, int> bp,
  ) {
    final sum = ids.fold<int>(0, (s, id) => s + (bp[id] ?? 0));
    if (sum != 10000) {
      return SplitResult.error(
        'Yüzdelerin toplamı 100 olmalı (şu an ${formatPercentBp(sum)}).',
      );
    }
    final shares = {for (final id in ids) id: total * (bp[id] ?? 0) ~/ 10000};
    return SplitResult.ok(_giveRemainderToPayer(shares, total, payerId));
  }

  static SplitResult _amount(int total, List<String> ids, Map<String, int> v) {
    final sum = ids.fold<int>(0, (s, id) => s + (v[id] ?? 0));
    if (sum != total) {
      return SplitResult.error(
        'Tutarların toplamı ${formatKurus(total)} olmalı (şu an ${formatKurus(sum)}).',
      );
    }
    return SplitResult.ok({for (final id in ids) id: v[id] ?? 0});
  }

  /// Taban payların toplamı ile gider tutarı arasındaki kuruş farkını ödeyene ekler.
  static Map<String, int> _giveRemainderToPayer(
    Map<String, int> shares,
    int total,
    String payerId,
  ) {
    final remainder = total - shares.values.fold<int>(0, (s, v) => s + v);
    if (remainder == 0) return shares;
    return {...shares, payerId: (shares[payerId] ?? 0) + remainder};
  }
}
