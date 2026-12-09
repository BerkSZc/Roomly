import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/modules/app_module.dart';
import 'presentation/bill_form_screen.dart';
import 'presentation/bills_dashboard_card.dart';
import 'presentation/bills_manage_screen.dart';
import 'presentation/bills_screen.dart';

/// UC6 · Kira, aidat ve fatura yönetimi · Sorumlu: Yusuf (spec 0009).
///
/// Rotalar: `/more/bills` (bu ay), `/more/bills/manage` (yönetici), `/more/bills/new`,
/// `/more/bills/:id/edit`.
final billsModule = AppModule(
  id: 'bills',
  title: 'Faturalar',
  ucCode: 'UC6',
  owner: 'Yusuf',
  icon: Icons.request_quote_outlined,
  placement: ModulePlacement.more,
  screenBuilder: (context) => const BillsScreen(),
  dashboardCardBuilder: (context) => const BillsDashboardCard(),
  routes: [
    GoRoute(
      path: 'manage',
      builder: (context, state) => const BillsManageScreen(),
    ),
    GoRoute(path: 'new', builder: (context, state) => const BillFormScreen()),
    GoRoute(
      path: ':id/edit',
      builder: (context, state) =>
          BillFormScreen(billId: state.pathParameters['id']),
    ),
  ],
);
