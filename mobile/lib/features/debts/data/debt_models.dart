/// Borcun tarafı ya da alandaki bir üye.
class DebtPerson {
  const DebtPerson({required this.id, required this.displayName});

  factory DebtPerson.fromJson(Map<String, dynamic> json) => DebtPerson(
    id: json['id'] as String,
    displayName: json['displayName'] as String,
  );

  final String id;
  final String displayName;
}

/// Borcun durumu (spec 0009). Sunucu metin olarak döner.
enum DebtStatus {
  open('Open'),
  pendingConfirmation('PendingConfirmation'),
  settled('Settled');

  const DebtStatus(this.wireName);

  final String wireName;

  static DebtStatus fromJson(String value) =>
      DebtStatus.values.firstWhere((status) => status.wireName == value);

  String get label => switch (this) {
    DebtStatus.open => 'Açık',
    DebtStatus.pendingConfirmation => 'Onay bekliyor',
    DebtStatus.settled => 'Kapandı',
  };
}

/// Tek borç kaydı (DEBT-01).
class Debt {
  const Debt({
    required this.id,
    required this.amount,
    required this.description,
    required this.status,
    required this.debtor,
    required this.creditor,
    required this.createdBy,
    required this.createdAt,
    required this.canRequestSettlement,
    required this.canConfirm,
    required this.canReject,
    required this.canDelete,
    this.settlementRequestedAt,
    this.settledAt,
  });

  factory Debt.fromJson(Map<String, dynamic> json) => Debt(
    id: json['id'] as String,
    amount: (json['amount'] as num).toDouble(),
    description: json['description'] as String,
    status: DebtStatus.fromJson(json['status'] as String),
    debtor: DebtPerson.fromJson(json['debtor'] as Map<String, dynamic>),
    creditor: DebtPerson.fromJson(json['creditor'] as Map<String, dynamic>),
    createdBy: DebtPerson.fromJson(json['createdBy'] as Map<String, dynamic>),
    createdAt: DateTime.parse(json['createdAt'] as String),
    settlementRequestedAt: json['settlementRequestedAt'] == null
        ? null
        : DateTime.parse(json['settlementRequestedAt'] as String),
    settledAt: json['settledAt'] == null
        ? null
        : DateTime.parse(json['settledAt'] as String),
    canRequestSettlement: json['canRequestSettlement'] as bool,
    canConfirm: json['canConfirm'] as bool,
    canReject: json['canReject'] as bool,
    canDelete: json['canDelete'] as bool,
  );

  static const descriptionMaxLength = 100;
  static const minAmount = 0.01;
  static const maxAmount = 999999.99;

  final String id;
  final double amount;
  final String description;
  final DebtStatus status;
  final DebtPerson debtor;
  final DebtPerson creditor;
  final DebtPerson createdBy;
  final DateTime createdAt;
  final DateTime? settlementRequestedAt;
  final DateTime? settledAt;
  final bool canRequestSettlement;
  final bool canConfirm;
  final bool canReject;
  final bool canDelete;

  bool get isSettled => status == DebtStatus.settled;
}

/// İstek sahibinin bir üyeyle net bakiyesi: artı alacak, eksi borç (DEBT-08).
class DebtBalance {
  const DebtBalance({required this.user, required this.net});

  factory DebtBalance.fromJson(Map<String, dynamic> json) => DebtBalance(
    user: DebtPerson.fromJson(json['user'] as Map<String, dynamic>),
    net: (json['net'] as num).toDouble(),
  );

  final DebtPerson user;
  final double net;
}

/// Borçlar ekranının tek istekte aldığı her şey (DEBT-01).
class DebtOverview {
  const DebtOverview({
    required this.members,
    required this.balances,
    required this.debts,
  });

  factory DebtOverview.fromJson(Map<String, dynamic> json) => DebtOverview(
    members: [
      for (final member in json['members'] as List<dynamic>)
        DebtPerson.fromJson(member as Map<String, dynamic>),
    ],
    balances: [
      for (final balance in json['balances'] as List<dynamic>)
        DebtBalance.fromJson(balance as Map<String, dynamic>),
    ],
    debts: [
      for (final debt in json['debts'] as List<dynamic>)
        Debt.fromJson(debt as Map<String, dynamic>),
    ],
  );

  final List<DebtPerson> members;
  final List<DebtBalance> balances;
  final List<Debt> debts;

  /// Sana borçlu olanların toplamı (DEBT-08). Farklı kişilerin borçları
  /// birbirini mahsup etmez: netleşme yalnızca aynı kişiyle olan borçlarda
  /// yapılır, bu toplam o netlerin artı olanlarını toplar.
  double get totalOwedToMe =>
      balances.where((b) => b.net > 0).fold(0, (total, b) => total + b.net);

  /// Senin borçlarının toplamı, artı değer olarak.
  double get totalIOwe =>
      balances.where((b) => b.net < 0).fold(0, (total, b) => total - b.net);

  /// İki yönde de açık hesap yok.
  bool get isSettledUp => totalOwedToMe == 0 && totalIOwe == 0;
}

/// DEBT-01 sırası: önce kapanmamışlar (yeniden eskiye), sonra kapanmışlar.
int compareDebts(Debt a, Debt b) {
  if (a.isSettled != b.isSettled) return a.isSettled ? 1 : -1;
  if (a.isSettled) return b.settledAt!.compareTo(a.settledAt!);
  return b.createdAt.compareTo(a.createdAt);
}

/// `1234.5` → `1.234,50 ₺`. Negatif değer `-` ile yazılır.
String formatAmount(double amount) {
  final parts = amount.abs().toStringAsFixed(2).split('.');
  final digits = parts[0];
  final grouped = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) grouped.write('.');
    grouped.write(digits[i]);
  }
  final sign = amount < 0 ? '-' : '';
  return '$sign$grouped,${parts[1]} ₺';
}

/// Türkçe ya da düz yazılmış tutarı okur; belirsiz ya da geçersiz girdide `null`
/// döner (DEBT-03). Kural: son ayıraçtan sonra 1–2 basamak varsa o ayıraç
/// ondalık ayıracıdır (`150,50` ve `150.50` → 150.50), tam 3 basamak varsa
/// binlik ayıraçtır (`1.250` → 1250, `1.250,75` → 1250.75,
/// `999.999,99` → 999999.99). Binlik gruplar tek tip ayıraçla ve üçerli olmalı;
/// `1.2.3`, `150,`, `0,005`, `12,3456` gibi girdiler yanlış tutara dönüşmez.
double? parseAmount(String? value) {
  final text = value?.trim() ?? '';
  if (!RegExp(r'^[0-9][0-9.,]*$').hasMatch(text)) return null;

  final comma = text.lastIndexOf(',');
  final dot = text.lastIndexOf('.');
  final separator = comma > dot ? comma : dot;
  var whole = text;
  var fraction = '0';
  if (separator >= 0) {
    final tail = text.substring(separator + 1);
    if (tail.length == 1 || tail.length == 2) {
      whole = text.substring(0, separator);
      fraction = tail;
    } else if (tail.length != 3) {
      // Boş ya da 4+ basamak: ne ondalık ne binlik.
      return null;
    }
  }
  if (!_isValidWholePart(whole)) return null;
  return double.tryParse(
    '${whole.replaceAll('.', '').replaceAll(',', '')}.$fraction',
  );
}

/// Tam kısım ya düz basamaktır (`1250`) ya da tek tip ayıraçla üçerli
/// gruplardır (`1.250`, `999.999`); gruplu yazımda baştaki grup 0 olamaz.
bool _isValidWholePart(String whole) =>
    RegExp(r'^[0-9]+$').hasMatch(whole) ||
    RegExp(r'^[1-9][0-9]{0,2}(\.[0-9]{3})+$').hasMatch(whole) ||
    RegExp(r'^[1-9][0-9]{0,2}(,[0-9]{3})+$').hasMatch(whole);

/// İstemci tarafı doğrulama (DEBT-03); sunucu da aynı kuralları uygular.
String? validateDebtAmount(String? value) {
  final amount = parseAmount(value);
  if (amount == null) return 'Tutarı 150,50 gibi yaz.';
  if (amount < Debt.minAmount || amount > Debt.maxAmount) {
    return 'Tutar 0,01 ile 999.999,99 arasında olmalı.';
  }
  return null;
}

String? validateDebtDescription(String? value) {
  final description = value?.trim() ?? '';
  if (description.isEmpty || description.length > Debt.descriptionMaxLength) {
    return 'Açıklama 1–${Debt.descriptionMaxLength} karakter olmalı.';
  }
  return null;
}
