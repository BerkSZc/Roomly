import 'package:material_ui/material_ui.dart';

import '../../core/modules/app_module.dart';
import 'presentation/leave_space_screen.dart';
import 'presentation/space_details_screen.dart';

Widget _spaceScreen(BuildContext context) => const SpaceDetailsScreen();
Widget _leaveScreen(BuildContext context) => const LeaveSpaceScreen();
Widget _spaceCard(BuildContext context) =>
    const Text('Alan adı, üyeler ve davet kodu');
Widget _leaveCard(BuildContext context) =>
    const Text('Ayrılma ya da alanı kapatma');

/// UC2 · Yaşam alanı bilgileri · Sorumlu: Berat.
const spaceModule = AppModule(
  id: 'space',
  title: 'Alan Bilgileri',
  ucCode: 'UC2',
  owner: 'Berat',
  icon: Icons.home_outlined,
  placement: ModulePlacement.more,
  screenBuilder: _spaceScreen,
  dashboardCardBuilder: _spaceCard,
);

/// UC10 · Alandan ayrılma ve alanı kapatma · Sorumlu: Berat.
const leaveModule = AppModule(
  id: 'leave',
  title: 'Alandan Ayrıl',
  ucCode: 'UC10',
  owner: 'Berat',
  icon: Icons.logout_outlined,
  placement: ModulePlacement.more,
  screenBuilder: _leaveScreen,
  dashboardCardBuilder: _leaveCard,
);
