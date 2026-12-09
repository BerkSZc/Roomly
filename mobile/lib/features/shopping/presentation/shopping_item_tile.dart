import 'package:material_ui/material_ui.dart';

import '../data/shopping_models.dart';

/// Tek ürün satırı: onay kutusu (alındı), ad ve miktar, ekleyen ve alan, sil
/// düğmesi.
class ShoppingItemTile extends StatelessWidget {
  const ShoppingItemTile({
    super.key,
    required this.item,
    required this.busy,
    required this.onToggle,
    required this.onDelete,
  });

  final ShoppingItem item;
  final bool busy;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final title = item.quantity == null
        ? item.name
        : '${item.name} · ${item.quantity}';
    return ListTile(
      leading: Checkbox(
        value: item.isBought,
        onChanged: busy ? null : (_) => onToggle(),
        semanticLabel: item.isBought
            ? '${item.name} alınmadı olarak işaretle'
            : '${item.name} alındı olarak işaretle',
      ),
      title: Text(
        title,
        style: item.isBought
            ? theme.textTheme.bodyLarge?.copyWith(
                decoration: TextDecoration.lineThrough,
                color: theme.colorScheme.onSurfaceVariant,
              )
            : null,
      ),
      subtitle: Text(
        [
          'Ekleyen: ${item.addedBy.displayName}',
          if (item.boughtBy != null) 'Alan: ${item.boughtBy!.displayName}',
        ].join('\n'),
      ),
      isThreeLine: item.isBought,
      trailing: item.canDelete
          ? IconButton(
              tooltip: '${item.name} sil',
              icon: const Icon(Icons.delete_outline),
              onPressed: busy ? null : onDelete,
            )
          : null,
      onTap: busy ? null : onToggle,
    );
  }
}
