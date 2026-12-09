import 'package:material_ui/material_ui.dart';

import '../data/bill_models.dart';

/// Pay durumu etiketi: Ödendi, Bekliyor ya da Gecikti (BILL-08).
class BillStatusChip extends StatelessWidget {
  const BillStatusChip(this.status, {super.key});

  final BillPaymentStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (status) {
      BillPaymentStatus.paid => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      BillPaymentStatus.overdue => (
        scheme.errorContainer,
        scheme.onErrorContainer,
      ),
      BillPaymentStatus.pending => (
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: foreground),
      ),
    );
  }
}
