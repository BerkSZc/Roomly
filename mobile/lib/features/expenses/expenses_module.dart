import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/modules/app_module.dart';
import 'presentation/expense_form_screen.dart';
import 'presentation/expenses_screen.dart';

/// UC4 · Gider ekleme ve bölüşme · Sorumlu: Eda.
///
/// Rotalar: `/expenses` (liste), `/expenses/new` (ekle), `/expenses/:id/edit` (düzenle).
final expensesModule = AppModule(
  id: 'expenses',
  title: 'Giderler',
  ucCode: 'UC4',
  owner: 'Eda',
  icon: Icons.receipt_long_outlined,
  placement: ModulePlacement.tab,
  screenBuilder: (context) => const ExpensesScreen(),
  dashboardCardBuilder: (context) => const ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(Icons.receipt_long_outlined),
    title: Text('Giderler'),
    subtitle: Text('Ortak harcamaları ekle ve böl'),
    trailing: Icon(Icons.chevron_right),
  ),
  routes: [
    GoRoute(
      path: 'new',
      builder: (context, state) => const ExpenseFormScreen(),
    ),
    GoRoute(
      path: ':id/edit',
      builder: (context, state) =>
          ExpenseFormScreen(expenseId: state.pathParameters['id']),
    ),
  ],
);
