/// Ürünü ekleyen ya da alan kişi.
class ShoppingPerson {
  const ShoppingPerson({required this.id, required this.displayName});

  factory ShoppingPerson.fromJson(Map<String, dynamic> json) => ShoppingPerson(
    id: json['id'] as String,
    displayName: json['displayName'] as String,
  );

  final String id;
  final String displayName;
}

/// Ortak alışveriş listesindeki bir ürün (spec 0007, SHOP-01).
class ShoppingItem {
  const ShoppingItem({
    required this.id,
    required this.name,
    required this.addedBy,
    required this.addedAt,
    required this.canDelete,
    this.quantity,
    this.boughtBy,
    this.boughtAt,
  });

  factory ShoppingItem.fromJson(Map<String, dynamic> json) => ShoppingItem(
    id: json['id'] as String,
    name: json['name'] as String,
    quantity: json['quantity'] as String?,
    addedBy: ShoppingPerson.fromJson(json['addedBy'] as Map<String, dynamic>),
    addedAt: DateTime.parse(json['addedAt'] as String),
    boughtBy: json['boughtBy'] == null
        ? null
        : ShoppingPerson.fromJson(json['boughtBy'] as Map<String, dynamic>),
    boughtAt: json['boughtAt'] == null
        ? null
        : DateTime.parse(json['boughtAt'] as String),
    canDelete: json['canDelete'] as bool,
  );

  static const nameMaxLength = 100;
  static const quantityMaxLength = 50;

  final String id;
  final String name;
  final String? quantity;
  final ShoppingPerson addedBy;
  final DateTime addedAt;
  final ShoppingPerson? boughtBy;
  final DateTime? boughtAt;

  /// Ekleyen ya da yönetici (SHOP-06).
  final bool canDelete;

  bool get isBought => boughtBy != null;

  ShoppingItem copyWith({
    ShoppingPerson? Function()? boughtBy,
    DateTime? Function()? boughtAt,
    bool? canDelete,
  }) => ShoppingItem(
    id: id,
    name: name,
    quantity: quantity,
    addedBy: addedBy,
    addedAt: addedAt,
    boughtBy: boughtBy == null ? this.boughtBy : boughtBy(),
    boughtAt: boughtAt == null ? this.boughtAt : boughtAt(),
    canDelete: canDelete ?? this.canDelete,
  );
}

/// SHOP-01 sırası: önce alınmamışlar (eskiden yeniye), sonra alınanlar
/// (yeniden eskiye).
int compareShoppingItems(ShoppingItem a, ShoppingItem b) {
  if (a.isBought != b.isBought) return a.isBought ? 1 : -1;
  if (a.isBought) return b.boughtAt!.compareTo(a.boughtAt!);
  return a.addedAt.compareTo(b.addedAt);
}

/// İstemci tarafı doğrulama (SHOP-03); sunucu da aynı kuralları uygular.
String? validateItemName(String? value) {
  final name = value?.trim() ?? '';
  if (name.isEmpty || name.length > ShoppingItem.nameMaxLength) {
    return 'Ürün adı 1–${ShoppingItem.nameMaxLength} karakter olmalı.';
  }
  return null;
}

String? validateItemQuantity(String? value) {
  if ((value?.trim().length ?? 0) > ShoppingItem.quantityMaxLength) {
    return 'Miktar en fazla ${ShoppingItem.quantityMaxLength} karakter olmalı.';
  }
  return null;
}
