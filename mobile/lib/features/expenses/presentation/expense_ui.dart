import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../data/expense_models.dart';

IconData categoryIcon(ExpenseCategory category) => switch (category) {
  ExpenseCategory.market => Icons.shopping_cart_outlined,
  ExpenseCategory.fatura => Icons.bolt_outlined,
  ExpenseCategory.kira => Icons.home_outlined,
  ExpenseCategory.yemek => Icons.restaurant_outlined,
  ExpenseCategory.ulasim => Icons.directions_bus_outlined,
  ExpenseCategory.temizlik => Icons.cleaning_services_outlined,
  ExpenseCategory.eglence => Icons.celebration_outlined,
  ExpenseCategory.diger => Icons.receipt_long_outlined,
};

/// 9 Aralık 2026 → "09.12.2026".
String formatDate(DateTime date) {
  final local = date.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return '$day.$month.${local.year}';
}

/// Sunucu kodlarının Türkçe karşılığı; bilinmeyen kodda sunucunun mesajı.
String expenseErrorMessage(ApiException error) => switch (error.code) {
  'EXPENSE_FORBIDDEN' =>
    'Bu gideri yalnızca ekleyen kişi ya da yönetici değiştirebilir.',
  'EXPENSE_NOT_FOUND' => 'Gider bulunamadı. Silinmiş olabilir.',
  _ => error.message,
};
