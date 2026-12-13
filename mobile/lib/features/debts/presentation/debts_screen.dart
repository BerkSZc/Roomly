import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/roomly_pressable.dart';
import '../../../core/widgets/roomly_surfaces.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/application/session_controller.dart';
import '../application/debts_controller.dart';
import '../data/debt_models.dart';
import 'add_debt_sheet.dart';
import 'debt_summary_card.dart';
import 'debt_tile.dart';

/// UC5 · Borç görüntüleme ve hesaplaşma (spec 0009, DEBT-10).
class DebtsScreen extends ConsumerStatefulWidget {
  const DebtsScreen({super.key});

  @override
  ConsumerState<DebtsScreen> createState() => _DebtsScreenState();
}

class _DebtsScreenState extends ConsumerState<DebtsScreen> {
  final _busy = <String>{};

  Future<void> _run(String? debtId, Future<void> Function() action) async {
    if (debtId != null) setState(() => _busy.add(debtId));
    try {
      await action();
    } on ApiException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, isError: true);
      if (error.code == 'SPACE_NOT_FOUND') {
        await ref.read(sessionControllerProvider.notifier).restore();
      }
    } finally {
      if (debtId != null && mounted) setState(() => _busy.remove(debtId));
    }
  }

  Future<void> _confirmDelete(DebtsController debts, Debt debt) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Borcu sil'),
        content: Text('"${debt.description}" kaydı silinecek.'),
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
    await _run(debt.id, () async {
      await debts.delete(debt);
      if (mounted) showAppSnackBar(context, '${debt.description} silindi.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    if (session is! SessionAuthenticated) return const SizedBox.shrink();
    final user = session.user;
    final group = user.group;
    if (group == null) return const SizedBox.shrink();
    final provider = debtsProvider(group.id);
    final debts = ref.read(provider.notifier);

    void add() {
      final overview = ref.read(provider).value;
      if (overview == null) return;
      if (overview.members.isEmpty) {
        showAppSnackBar(context, 'Alanda başka üye yok.', isError: true);
        return;
      }
      showAddDebtSheet(
        context,
        members: overview.members,
        currentUserId: user.id,
        onAdd:
            ({
              required debtorUserId,
              required creditorUserId,
              required amount,
              required description,
            }) => debts.add(
              debtorUserId: debtorUserId,
              creditorUserId: creditorUserId,
              amount: amount,
              description: description,
            ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Borçlar')),
      floatingActionButton: FloatingActionButton.extended(
        // Sekmeler aynı ağaçta durur; varsayılan hero etiketi çakışır.
        heroTag: null,
        onPressed: add,
        icon: const Icon(Icons.add),
        label: const Text('Borç ekle'),
      ),
      body: SafeArea(
        child: ref
            .watch(provider)
            .when(
              loading: () => const LoadingView(),
              error: (error, _) => ErrorView(
                message: error is ApiException
                    ? error.message
                    : 'Borçlar alınamadı.',
                onRetry: () => ref.invalidate(provider),
              ),
              // Borç olmasa da net durum özeti gösterilir (DEBT-10).
              data: (overview) => RefreshIndicator(
                onRefresh: () => _run(null, debts.refresh),
                child: _DebtList(
                  overview: overview,
                  currentUserId: user.id,
                  busy: _busy,
                  onAdd: add,
                  onRequestSettlement: (debt) =>
                      _run(debt.id, () => debts.requestSettlement(debt)),
                  onConfirm: (debt) => _run(debt.id, () => debts.confirm(debt)),
                  onReject: (debt) => _run(debt.id, () => debts.reject(debt)),
                  onDelete: (debt) => _confirmDelete(debts, debt),
                ),
              ),
            ),
      ),
    );
  }
}

class _DebtList extends StatelessWidget {
  const _DebtList({
    required this.overview,
    required this.currentUserId,
    required this.busy,
    required this.onAdd,
    required this.onRequestSettlement,
    required this.onConfirm,
    required this.onReject,
    required this.onDelete,
  });

  final DebtOverview overview;
  final String currentUserId;
  final Set<String> busy;
  final VoidCallback onAdd;
  final ValueChanged<Debt> onRequestSettlement;
  final ValueChanged<Debt> onConfirm;
  final ValueChanged<Debt> onReject;
  final ValueChanged<Debt> onDelete;

  @override
  Widget build(BuildContext context) {
    final open = overview.debts.where((d) => !d.isSettled).toList();
    final settled = overview.debts.where((d) => d.isSettled).toList();
    Widget tile(Debt debt) => DebtTile(
      key: ValueKey(debt.id),
      debt: debt,
      currentUserId: currentUserId,
      busy: busy.contains(debt.id),
      onRequestSettlement: () => onRequestSettlement(debt),
      onConfirm: () => onConfirm(debt),
      onReject: () => onReject(debt),
      onDelete: () => onDelete(debt),
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // FAB son satırı örtmesin.
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        FadeSlideIn(child: DebtSummaryCard(overview: overview)),
        if (overview.debts.isEmpty)
          _EmptyDebts(onAdd: onAdd)
        else ...[
          _SectionHeader('Açık borçlar (${open.length})'),
          for (final (i, debt) in open.indexed)
            FadeSlideIn(index: i + 1, child: tile(debt)),
          if (settled.isNotEmpty) ...[
            _SectionHeader('Kapanmış (${settled.length})'),
            ...settled.map(tile),
          ],
        ],
      ],
    );
  }
}

/// Borç yokken özet kartının altında duran boş liste bloğu (DEBT-10).
/// Ortak [EmptyView] kaydırılabilir liste içine konmadığı için aynı görsel dil
/// (illüstrasyon rozeti, başlık, açıklama) burada sabit bir sütunla kurulur.
class _EmptyDebts extends StatelessWidget {
  const _EmptyDebts({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.xl,
        AppSpacing.xl,
        0,
      ),
      child: Column(
        children: [
          const EmptyIllustration(icon: Icons.account_balance_wallet_outlined),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Borç yok',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Aranızda açık hesap yok. Yeni borcu buradan ekle.',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.muted),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpacing.xl),
          RoomlyPressable(
            child: FilledButton(
              onPressed: onAdd,
              child: const Text('Borç ekle'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return SectionLabel(
      title,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.md,
        AppSpacing.screen,
        AppSpacing.xs,
      ),
    );
  }
}
