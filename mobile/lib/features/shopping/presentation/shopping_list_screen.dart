import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/application/session_controller.dart';
import '../application/shopping_list_controller.dart';
import '../data/shopping_models.dart';
import 'add_item_sheet.dart';
import 'shopping_item_tile.dart';

/// UC8 · Ortak alışveriş listesi (spec 0007, SHOP-08).
class ShoppingListScreen extends ConsumerStatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  ConsumerState<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends ConsumerState<ShoppingListScreen> {
  final _busy = <String>{};

  Future<void> _run(String? itemId, Future<void> Function() action) async {
    if (itemId != null) setState(() => _busy.add(itemId));
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, isError: true);
      if (error.code == 'SPACE_NOT_FOUND') {
        await ref.read(sessionControllerProvider.notifier).restore();
      }
    } finally {
      if (itemId != null && mounted) setState(() => _busy.remove(itemId));
    }
  }

  Future<void> _confirmDelete(
    ShoppingListController list,
    ShoppingItem item,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ürünü sil'),
        content: Text('"${item.name}" listeden silinecek.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(item.id, () async {
      await list.delete(item);
      if (mounted) showAppSnackBar(context, '${item.name} silindi.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    final group = session is SessionAuthenticated ? session.user.group : null;
    if (group == null) return const SizedBox.shrink();
    final provider = shoppingListProvider(group.id);
    final list = ref.read(provider.notifier);
    void add() => showAddItemSheet(context, list.add);

    return Scaffold(
      appBar: AppBar(title: const Text('Alışveriş Listesi')),
      floatingActionButton: FloatingActionButton.extended(
        // Sekmeler aynı ağaçta durur; varsayılan hero etiketi çakışır.
        heroTag: null,
        onPressed: add,
        icon: const Icon(Icons.add),
        label: const Text('Ürün ekle'),
      ),
      body: SafeArea(
        child: ref
            .watch(provider)
            .when(
              loading: () => const LoadingView(),
              error: (error, _) => ErrorView(
                message: error is ApiException
                    ? error.message
                    : 'Alışveriş listesi alınamadı.',
                onRetry: () => ref.invalidate(provider),
              ),
              data: (items) => items.isEmpty
                  ? EmptyView(
                      icon: Icons.shopping_cart_outlined,
                      title: 'Liste boş',
                      message:
                          'Eksik olanları ekle, alışverişe çıkan işaretlesin.',
                      actionLabel: 'Ürün ekle',
                      onAction: add,
                    )
                  : RefreshIndicator(
                      onRefresh: () => _run(null, list.refresh),
                      child: _ItemList(
                        items: items,
                        busy: _busy,
                        onToggle: (item) =>
                            _run(item.id, () => list.toggleBought(item)),
                        onDelete: (item) => _confirmDelete(list, item),
                      ),
                    ),
            ),
      ),
    );
  }
}

class _ItemList extends StatelessWidget {
  const _ItemList({
    required this.items,
    required this.busy,
    required this.onToggle,
    required this.onDelete,
  });

  final List<ShoppingItem> items;
  final Set<String> busy;
  final ValueChanged<ShoppingItem> onToggle;
  final ValueChanged<ShoppingItem> onDelete;

  @override
  Widget build(BuildContext context) {
    final pending = items.where((i) => !i.isBought).toList();
    final bought = items.where((i) => i.isBought).toList();
    Widget tile(ShoppingItem item) => ShoppingItemTile(
      key: ValueKey(item.id),
      item: item,
      busy: busy.contains(item.id),
      onToggle: () => onToggle(item),
      onDelete: () => onDelete(item),
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // FAB son satırı örtmesin.
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        _SectionHeader('Alınacaklar (${pending.length})'),
        ...pending.map(tile),
        if (bought.isNotEmpty) ...[
          _SectionHeader('Alınanlar (${bought.length})'),
          ...bought.map(tile),
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.lg,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}
