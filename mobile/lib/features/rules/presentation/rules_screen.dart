import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/auth/session.dart';
import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/state_views.dart';
import '../../auth/application/session_controller.dart';
import '../application/rules_controller.dart';
import '../data/rules_models.dart';
import 'propose_rule_sheet.dart';
import 'rule_card.dart';

/// UC9 · Kural önerme ve oylama (spec 0008, RULE-09).
class RulesScreen extends ConsumerStatefulWidget {
  const RulesScreen({super.key});

  @override
  ConsumerState<RulesScreen> createState() => _RulesScreenState();
}

class _RulesScreenState extends ConsumerState<RulesScreen> {
  final _busy = <String>{};

  Future<void> _vote(
    RulesController rules,
    RuleProposal rule,
    bool approve,
  ) async {
    setState(() => _busy.add(rule.id));
    try {
      final updated = await rules.vote(rule, approve);
      if (mounted) showAppSnackBar(context, _voteMessage(updated));
    } on ApiException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, isError: true);
      if (error.code == 'SPACE_NOT_FOUND') {
        await ref.read(sessionControllerProvider.notifier).restore();
      } else if (error.code == 'ALREADY_VOTED' ||
          error.code == 'RULE_NOT_PENDING') {
        await rules.refresh();
      }
    } finally {
      if (mounted) setState(() => _busy.remove(rule.id));
    }
  }

  static String _voteMessage(RuleProposal rule) => switch (rule.status) {
    RuleStatus.accepted => 'Öneri kabul edildi.',
    RuleStatus.rejected => 'Öneri reddedildi.',
    RuleStatus.pending => 'Oyun kaydedildi.',
  };

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionControllerProvider);
    final group = session is SessionAuthenticated ? session.user.group : null;
    if (group == null) return const SizedBox.shrink();
    final provider = rulesProvider(group.id);
    final rules = ref.read(provider.notifier);
    void propose() => showProposeRuleSheet(context, rules.propose);

    return Scaffold(
      appBar: AppBar(title: const Text('Kurallar')),
      floatingActionButton: FloatingActionButton.extended(
        // Sekmeler aynı ağaçta durur; varsayılan hero etiketi çakışır.
        heroTag: null,
        onPressed: propose,
        icon: const Icon(Icons.add),
        label: const Text('Kural öner'),
      ),
      body: SafeArea(
        child: ref
            .watch(provider)
            .when(
              loading: () => const LoadingView(),
              error: (error, _) => ErrorView(
                message: error is ApiException
                    ? error.message
                    : 'Kurallar alınamadı.',
                onRetry: () => ref.invalidate(provider),
              ),
              data: (list) => list.isEmpty
                  ? EmptyView(
                      icon: Icons.gavel_outlined,
                      title: 'Henüz kural yok',
                      message:
                          'Evde uyulmasını istediğin bir kuralı öner, '
                          'arkadaşların oylasın.',
                      actionLabel: 'Kural öner',
                      onAction: propose,
                    )
                  : RefreshIndicator(
                      onRefresh: rules.refresh,
                      child: _RuleList(
                        rules: list,
                        busy: _busy,
                        onVote: (rule, approve) => _vote(rules, rule, approve),
                      ),
                    ),
            ),
      ),
    );
  }
}

class _RuleList extends StatelessWidget {
  const _RuleList({
    required this.rules,
    required this.busy,
    required this.onVote,
  });

  final List<RuleProposal> rules;
  final Set<String> busy;
  final void Function(RuleProposal rule, bool approve) onVote;

  @override
  Widget build(BuildContext context) {
    final pending = rules.where((r) => r.isPending).toList();
    final decided = rules.where((r) => !r.isPending).toList();
    Widget card(RuleProposal rule) => RuleCard(
      key: ValueKey(rule.id),
      rule: rule,
      busy: busy.contains(rule.id),
      onVote: (approve) => onVote(rule, approve),
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      // FAB son kartı örtmesin.
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        if (pending.isNotEmpty) ...[
          _SectionHeader('Oylamada (${pending.length})'),
          ...pending.map(card),
        ],
        if (decided.isNotEmpty) ...[
          _SectionHeader('Sonuçlananlar (${decided.length})'),
          ...decided.map(card),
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
