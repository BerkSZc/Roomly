import 'package:material_ui/material_ui.dart';

import '../../expenses/data/money.dart';

/// Tanım türü (spec 0009, BILL-02). `apiName` sunucuyla konuşulan değerdir.
enum BillType {
  kira('Kira', 'Kira', Icons.home_outlined),
  aidat('Aidat', 'Aidat', Icons.apartment_outlined),
  elektrik('Elektrik', 'Elektrik', Icons.bolt_outlined),
  su('Su', 'Su', Icons.water_drop_outlined),
  dogalgaz('Dogalgaz', 'Doğalgaz', Icons.local_fire_department_outlined),
  internet('Internet', 'İnternet', Icons.wifi),
  diger('Diger', 'Diğer', Icons.receipt_outlined);

  const BillType(this.apiName, this.label, this.icon);

  final String apiName;
  final String label;
  final IconData icon;

  /// BILL-05: aidat kişi başıdır, diğerleri bölünür.
  bool get perPerson => this == BillType.aidat;

  static BillType fromApi(String value) => BillType.values.firstWhere(
    (t) => t.apiName == value,
    orElse: () => BillType.diger,
  );

  /// BILL-02: Ev kira ve faturalar, Yurt yalnızca aidat.
  static List<BillType> allowedFor(String groupType) => groupType == 'Yurt'
      ? const [BillType.aidat]
      : const [
          BillType.kira,
          BillType.elektrik,
          BillType.su,
          BillType.dogalgaz,
          BillType.internet,
          BillType.diger,
        ];
}

/// Kişi payının durumu (BILL-08).
enum BillPaymentStatus {
  pending('Pending', 'Bekliyor'),
  overdue('Overdue', 'Gecikti'),
  paid('Paid', 'Ödendi');

  const BillPaymentStatus(this.apiName, this.label);

  final String apiName;
  final String label;

  static BillPaymentStatus fromApi(String value) => BillPaymentStatus.values
      .firstWhere((s) => s.apiName == value, orElse: () => pending);
}

class BillPerson {
  const BillPerson({required this.id, required this.displayName});

  factory BillPerson.fromJson(Map<String, dynamic> json) => BillPerson(
    id: json['id'] as String,
    displayName: json['displayName'] as String,
  );

  final String id;
  final String displayName;
}

/// Tekrarlayan ödeme tanımı. `amountKurus` boşsa tutar her ay girilir.
class Bill {
  const Bill({
    required this.id,
    required this.name,
    required this.type,
    required this.dueDay,
    required this.firstMonth,
    this.amountKurus,
  });

  factory Bill.fromJson(Map<String, dynamic> json) => Bill(
    id: json['id'] as String,
    name: json['name'] as String,
    type: BillType.fromApi(json['type'] as String),
    amountKurus: json['amountKurus'] as int?,
    dueDay: json['dueDay'] as int,
    firstMonth: json['firstMonth'] as String,
  );

  static const nameMaxLength = 50;
  static const dueDayMax = 28;
  static const amountMaxKurus = 100000000;

  final String id;
  final String name;
  final BillType type;
  final int? amountKurus;
  final int dueDay;

  /// `YYYY-MM`.
  final String firstMonth;
}

/// Formdan çıkan tanım (ekleme ve düzenleme).
class BillDraft {
  const BillDraft({
    required this.name,
    required this.type,
    required this.dueDay,
    this.amountKurus,
  });

  final String name;
  final BillType type;
  final int? amountKurus;
  final int dueDay;

  Map<String, dynamic> toJson() => {
    'name': name,
    'type': type.apiName,
    'amountKurus': amountKurus,
    'dueDay': dueDay,
  };
}

class BillPayment {
  const BillPayment({
    required this.user,
    required this.status,
    required this.canToggle,
    this.shareKurus,
    this.paidAt,
    this.markedBy,
  });

  factory BillPayment.fromJson(Map<String, dynamic> json) => BillPayment(
    user: BillPerson.fromJson(json['user'] as Map<String, dynamic>),
    shareKurus: json['shareKurus'] as int?,
    status: BillPaymentStatus.fromApi(json['status'] as String),
    paidAt: json['paidAt'] == null
        ? null
        : DateTime.parse(json['paidAt'] as String),
    markedBy: json['markedBy'] == null
        ? null
        : BillPerson.fromJson(json['markedBy'] as Map<String, dynamic>),
    canToggle: json['canToggle'] as bool,
  );

  final BillPerson user;
  final int? shareKurus;
  final BillPaymentStatus status;
  final DateTime? paidAt;
  final BillPerson? markedBy;

  /// Payın sahibi ya da yönetici (BILL-07).
  final bool canToggle;

  bool get isPaid => status == BillPaymentStatus.paid;
}

/// Bir tanımın bir aylık kaydı ve kişilerin payları.
class BillPeriod {
  const BillPeriod({
    required this.id,
    required this.billId,
    required this.billName,
    required this.billType,
    required this.month,
    required this.dueDate,
    required this.locked,
    required this.payments,
    this.amountKurus,
  });

  factory BillPeriod.fromJson(Map<String, dynamic> json) {
    final bill = json['bill'] as Map<String, dynamic>;
    return BillPeriod(
      id: json['id'] as String,
      billId: bill['id'] as String,
      billName: bill['name'] as String,
      billType: BillType.fromApi(bill['type'] as String),
      month: json['month'] as String,
      dueDate: DateTime.parse(json['dueDate'] as String),
      amountKurus: json['amountKurus'] as int?,
      locked: json['locked'] as bool,
      payments: [
        for (final p in json['payments'] as List<dynamic>)
          BillPayment.fromJson(p as Map<String, dynamic>),
      ],
    );
  }

  final String id;
  final String billId;
  final String billName;
  final BillType billType;

  /// `YYYY-MM`.
  final String month;

  /// Yalnızca tarih (saat 00:00).
  final DateTime dueDate;
  final int? amountKurus;

  /// Ödenmiş pay varsa tutar değişmez (BILL-06).
  final bool locked;
  final List<BillPayment> payments;

  BillPayment? paymentOf(String userId) {
    for (final p in payments) {
      if (p.user.id == userId) return p;
    }
    return null;
  }

  int get paidCount => payments.where((p) => p.isPaid).length;
}

/// İstemci tarafı doğrulama (BILL-01); sunucu da aynı kuralları uygular.
String? validateBillName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty || name.length > Bill.nameMaxLength) {
    return 'Ad 1–${Bill.nameMaxLength} karakter olmalı.';
  }
  return null;
}

/// Boş metin, `required` değilse değişken tutar demektir.
String? validateBillAmount(String? value, {required bool required}) {
  final text = value?.trim() ?? '';
  if (text.isEmpty) return required ? 'Tutar gir.' : null;
  final kurus = parseFixed2(text);
  if (kurus == null || kurus <= 0 || kurus > Bill.amountMaxKurus) {
    return 'Tutar 0,01 ile 1.000.000 TL arasında olmalı.';
  }
  return null;
}
