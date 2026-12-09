import 'package:material_ui/material_ui.dart';

import '../../core/modules/app_module.dart';
import 'presentation/shopping_list_screen.dart';

Widget _shoppingScreen(BuildContext context) => const ShoppingListScreen();

/// UC8 · Ortak alışveriş listesi · Sorumlu: Başak (spec 0007).
const shoppingModule = AppModule(
  id: 'shopping',
  title: 'Alışveriş',
  ucCode: 'UC8',
  owner: 'Başak',
  icon: Icons.shopping_cart_outlined,
  placement: ModulePlacement.more,
  screenBuilder: _shoppingScreen,
);
