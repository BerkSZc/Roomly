import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../application/bill_providers.dart';
import '../data/bill_calendar.dart';
import '../data/bill_models.dart';

/// Ana Sayfa kartı: bu ayın ödenmemiş payları ve en yakın son ödeme (BILL-11).
class BillsDashboardCard extends ConsumerWidget {
  const BillsDashboardCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(billContextProvider);
    final month = BillCalendar.monthKey(BillCalendar.today());
    final periods = bills == null
        ? null
        : ref.watch(billPeriodsProvider((bills.groupId, month)));
    final subtitle = switch (periods) {
      AsyncData(:final value) => summarize(value, bills!.userId),
      AsyncError() => 'Faturalar alınamadı',
      _ => 'Yükleniyor…',
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.request_quote_outlined),
      title: const Text('Faturalar'),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
    );
  }

  static String summarize(List<BillPeriod> periods, String userId) {
    final unpaid = [
      for (final p in periods)
        if (p.paymentOf(userId) case final pay? when !pay.isPaid) p,
    ]..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    if (periods.isEmpty) return 'Bu ay fatura yok';
    if (unpaid.isEmpty) return 'Bu ayın tüm payları ödendi';
    final next = unpaid.first;
    return '${unpaid.length} ödenmemiş pay · ${next.billName}, '
        '${BillCalendar.dayLabel(next.dueDate)}';
  }
}
