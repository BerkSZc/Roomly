import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/state_views.dart';
import '../application/expense_draft_builder.dart';
import '../application/expense_providers.dart';
import '../data/expense_models.dart';
import '../data/expense_repository.dart';
import '../data/money.dart';
import 'expense_ui.dart';
import 'split_editor.dart';

/// Gider ekleme (`/expenses/new`) ve düzenleme (`/expenses/:id/edit`) ekranı.
class ExpenseFormScreen extends ConsumerWidget {
  const ExpenseFormScreen({super.key, this.expenseId});

  /// `null` ise yeni gider.
  final String? expenseId;

  bool get _isEdit => expenseId != null;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final expenseContext = ref.watch(expenseContextProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Gideri Düzenle' : 'Gider Ekle')),
      body: SafeArea(
        child: expenseContext == null
            ? const LoadingView()
            : _body(context, ref, expenseContext),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    ExpenseContext expenseContext,
  ) {
    final groupId = expenseContext.groupId;
    final members = ref.watch(expenseMembersProvider(groupId));
    return members.when(
      loading: () => const LoadingView(),
      error: (error, _) => ErrorView(
        message: error is ApiException ? error.message : 'Üyeler yüklenemedi.',
        onRetry: () => ref.invalidate(expenseMembersProvider(groupId)),
      ),
      data: (memberList) {
        if (!_isEdit) {
          return ExpenseForm(
            expenseContext: expenseContext,
            members: memberList,
          );
        }
        return ref
            .watch(expenseListProvider(groupId))
            .when(
              loading: () => const LoadingView(),
              error: (error, _) => ErrorView(
                message: error is ApiException
                    ? expenseErrorMessage(error)
                    : 'Gider yüklenemedi.',
                onRetry: () => ref.invalidate(expenseListProvider(groupId)),
              ),
              data: (items) {
                final matches = items.where((e) => e.id == expenseId);
                if (matches.isEmpty) {
                  return const ErrorView(message: 'Gider bulunamadı.');
                }
                final expense = matches.first;
                if (!expenseContext.canModify(expense)) {
                  return const ErrorView(
                    message:
                        'Bu gideri yalnızca ekleyen kişi ya da yönetici değiştirebilir.',
                  );
                }
                return ExpenseForm(
                  expenseContext: expenseContext,
                  members: memberList,
                  initial: expense,
                );
              },
            );
      },
    );
  }
}

/// Form gövdesi. `initial` verilirse düzenleme, verilmezse ekleme.
class ExpenseForm extends ConsumerStatefulWidget {
  const ExpenseForm({
    super.key,
    required this.expenseContext,
    required this.members,
    this.initial,
  });

  final ExpenseContext expenseContext;
  final List<ExpenseMember> members;
  final Expense? initial;

  @override
  ConsumerState<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends ConsumerState<ExpenseForm> {
  late final _amount = TextEditingController(
    text: widget.initial == null
        ? ''
        : toInputText(widget.initial!.amountKurus),
  );
  late final _description = TextEditingController(
    text: widget.initial?.description ?? '',
  );
  late final Map<String, TextEditingController> _values = {
    for (final m in widget.members)
      m.userId: TextEditingController(text: _initialValueText(m.userId)),
  };
  late ExpenseCategory _category =
      widget.initial?.category ?? ExpenseCategory.market;
  late SplitType _splitType = widget.initial?.splitType ?? SplitType.equal;
  late final Set<String> _selected = {
    for (final m in widget.members)
      if (widget.initial == null ||
          widget.initial!.shares.any((s) => s.userId == m.userId))
        m.userId,
  };
  bool _submitted = false;
  bool _submitting = false;

  String _initialValueText(String userId) {
    final share = widget.initial?.shares.where((s) => s.userId == userId);
    if (share == null || share.isEmpty) return '';
    final s = share.first;
    return switch (widget.initial!.splitType) {
      SplitType.percent when s.percentBp != null => toInputText(s.percentBp!),
      SplitType.amount => toInputText(s.amountKurus),
      _ => '',
    };
  }

  /// Ödeyen: gideri ekleyen kişi. Düzenlemede ilk ekleyen korunur (artık ona yazılır).
  String get _payerId =>
      widget.initial?.paidById ?? widget.expenseContext.userId;

  DraftResult _evaluate() => ExpenseDraftBuilder.build(
    ExpenseFormInput(
      amountText: _amount.text,
      description: _description.text,
      category: _category,
      splitType: _splitType,
      participantIds: [
        for (final m in widget.members)
          if (_selected.contains(m.userId)) m.userId,
      ],
      payerId: _payerId,
      valueTexts: {for (final e in _values.entries) e.key: e.value.text},
    ),
  );

  Future<void> _submit() async {
    setState(() => _submitted = true);
    final draft = _evaluate().draft;
    if (draft == null || _submitting) return;
    setState(() => _submitting = true);
    final groupId = widget.expenseContext.groupId;
    final repository = ref.read(expenseRepositoryProvider);
    try {
      if (widget.initial == null) {
        await repository.create(groupId, draft);
      } else {
        await repository.update(groupId, widget.initial!.id, draft);
      }
      ref.invalidate(expenseListProvider(groupId));
      if (!mounted) return;
      showAppSnackBar(
        context,
        widget.initial == null ? 'Gider eklendi.' : 'Gider güncellendi.',
      );
      context.go('/expenses');
    } on ApiException catch (error) {
      if (mounted) {
        showAppSnackBar(context, expenseErrorMessage(error), isError: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    for (final controller in _values.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final result = _evaluate();
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.screen),
      children: [
        AppTextField(
          label: 'Tutar (₺)',
          prefixIcon: Icons.payments_outlined,
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textInputAction: TextInputAction.next,
          errorText: _submitted ? result.amountError : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppTextField(
          label: 'Açıklama',
          prefixIcon: Icons.notes_outlined,
          controller: _description,
          maxLength: 120,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          errorText: _submitted ? result.descriptionError : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Kategori', style: theme.textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final category in ExpenseCategory.values)
              ChoiceChip(
                avatar: Icon(categoryIcon(category), size: 18),
                label: Text(category.label),
                selected: _category == category,
                onSelected: (_) => setState(() => _category = category),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        SplitEditor(
          members: widget.members,
          selected: _selected,
          splitType: _splitType,
          controllers: _values,
          preview: result.draft?.shares,
          error: _submitted ? result.splitError : null,
          onToggle: (id, value) =>
              setState(() => value ? _selected.add(id) : _selected.remove(id)),
          onSplitType: (type) => setState(() => _splitType = type),
          onChanged: () => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: widget.initial == null
              ? 'GİDERİ KAYDET'
              : 'DEĞİŞİKLİKLERİ KAYDET',
          isLoading: _submitting,
          onPressed: _submit,
        ),
      ],
    );
  }
}
