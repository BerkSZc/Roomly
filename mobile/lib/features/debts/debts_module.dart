import 'package:material_ui/material_ui.dart';

import '../../core/modules/app_module.dart';
import 'presentation/debts_screen.dart';

Widget _debtsScreen(BuildContext context) => const DebtsScreen();

/// UC5 · Borç görüntüleme ve hesaplaşma · Sorumlu: Mehmet (spec 0009).
const debtsModule = AppModule(
  id: 'debts',
  title: 'Borçlar',
  ucCode: 'UC5',
  owner: 'Mehmet',
  icon: Icons.account_balance_wallet_outlined,
  placement: ModulePlacement.tab,
  screenBuilder: _debtsScreen,
);
