import 'package:material_ui/material_ui.dart';

import '../../core/modules/app_module.dart';
import 'presentation/rules_screen.dart';

Widget _rulesScreen(BuildContext context) => const RulesScreen();

/// UC9 · Kural önerme ve oylama · Sorumlu: Başak (spec 0008).
const rulesModule = AppModule(
  id: 'rules',
  title: 'Kurallar',
  ucCode: 'UC9',
  owner: 'Başak',
  icon: Icons.gavel_outlined,
  placement: ModulePlacement.more,
  screenBuilder: _rulesScreen,
);
