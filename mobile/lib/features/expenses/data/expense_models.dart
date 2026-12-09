/// Gider kategorileri. `apiName` sunucuyla konuşulan değerdir, `label` ekranda görünür.
enum ExpenseCategory {
  market('Market'),
  fatura('Fatura'),
  kira('Kira'),
  yemek('Yemek'),
  ulasim('Ulaşım'),
  temizlik('Temizlik'),
  eglence('Eğlence'),
  diger('Diğer');

  const ExpenseCategory(this.label);
  final String label;

  String get apiName => name;

  static ExpenseCategory fromApi(String value) => ExpenseCategory.values
      .firstWhere((c) => c.name == value, orElse: () => ExpenseCategory.diger);
}

/// Bölüşüm tipi: eşit, yüzde ya da tutar.
enum SplitType {
  equal('Eşit'),
  percent('Yüzde'),
  amount('Tutar');

  const SplitType(this.label);
  final String label;

  String get apiName => name;

  static SplitType fromApi(String value) => SplitType.values.firstWhere(
    (t) => t.name == value,
    orElse: () => SplitType.equal,
  );
}

/// Gruptaki bir üye (bölüşüme dahil edilebilecek kişi).
class ExpenseMember {
  const ExpenseMember({required this.userId, required this.displayName});

  factory ExpenseMember.fromJson(Map<String, dynamic> json) => ExpenseMember(
    userId: json['userId'] as String,
    displayName: json['displayName'] as String,
  );

  final String userId;
  final String displayName;
}

/// Bir kişinin giderdeki payı. Tutarlar kuruş (tam sayı) cinsindendir.
/// `percentBp` yalnızca yüzde bölüşümünde dolar (yüzde x 100, ör. %33,5 → 3350).
class ExpenseShare {
  const ExpenseShare({
    required this.userId,
    required this.displayName,
    required this.amountKurus,
    this.percentBp,
  });

  factory ExpenseShare.fromJson(Map<String, dynamic> json) => ExpenseShare(
    userId: json['userId'] as String,
    displayName: json['displayName'] as String,
    amountKurus: json['amountKurus'] as int,
    percentBp: json['percentBp'] as int?,
  );

  final String userId;
  final String displayName;
  final int amountKurus;
  final int? percentBp;
}

/// Kayıtlı gider. Ödeyen kişi, gideri ekleyen kişidir.
class Expense {
  const Expense({
    required this.id,
    required this.description,
    required this.category,
    required this.amountKurus,
    required this.splitType,
    required this.paidById,
    required this.paidByName,
    required this.createdAt,
    required this.shares,
  });

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
    id: json['id'] as String,
    description: json['description'] as String,
    category: ExpenseCategory.fromApi(json['category'] as String),
    amountKurus: json['amountKurus'] as int,
    splitType: SplitType.fromApi(json['splitType'] as String),
    paidById: json['paidById'] as String,
    paidByName: json['paidByName'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    shares: [
      for (final s in json['shares'] as List<dynamic>)
        ExpenseShare.fromJson(s as Map<String, dynamic>),
    ],
  );

  final String id;
  final String description;
  final ExpenseCategory category;
  final int amountKurus;
  final SplitType splitType;
  final String paidById;
  final String paidByName;
  final DateTime createdAt;
  final List<ExpenseShare> shares;
}

/// Formdan çıkan, kaydedilmeye hazır gider (ekleme ve düzenleme için ortak).
/// `shares` bölüşüm kurallarına göre hesaplanmış kullanıcı → kuruş eşlemesidir.
class ExpenseDraft {
  const ExpenseDraft({
    required this.description,
    required this.category,
    required this.amountKurus,
    required this.splitType,
    required this.shares,
    this.percentBp = const {},
  });

  final String description;
  final ExpenseCategory category;
  final int amountKurus;
  final SplitType splitType;
  final Map<String, int> shares;

  /// Yalnızca yüzde bölüşümünde: kullanıcı → yüzde x 100.
  final Map<String, int> percentBp;

  Map<String, dynamic> toJson() => {
    'description': description,
    'category': category.apiName,
    'amountKurus': amountKurus,
    'splitType': splitType.apiName,
    'shares': [
      for (final e in shares.entries)
        {
          'userId': e.key,
          'amountKurus': e.value,
          if (percentBp.containsKey(e.key)) 'percentBp': percentBp[e.key],
        },
    ],
  };
}

/// "Gideri yalnızca ekleyen kişi ya da Yönetici düzenleyebilir veya silebilir."
bool canModifyExpense({
  required Expense expense,
  required String userId,
  required bool isAdmin,
}) => isAdmin || expense.paidById == userId;
