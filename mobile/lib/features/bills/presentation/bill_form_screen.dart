import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/state_views.dart';
import '../../expenses/data/money.dart';
import '../application/bill_providers.dart';
import '../data/bill_models.dart';

/// Fatura tanımı ekleme ve düzenleme (BILL-01, BILL-02). Yalnızca yönetici açar.
class BillFormScreen extends ConsumerWidget {
  const BillFormScreen({super.key, this.billId});

  final String? billId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bills = ref.watch(billContextProvider);
    if (bills == null) return const SizedBox.shrink();
    final title = billId == null ? 'Fatura ekle' : 'Faturayı düzenle';
    Widget scaffold(Widget body) => Scaffold(
      appBar: AppBar(
        title: Text(title),
        leading: BackButton(onPressed: () => context.go('/more/bills/manage')),
      ),
      body: SafeArea(child: body),
    );

    if (billId == null) return scaffold(_BillForm(context: bills));
    return scaffold(
      ref
          .watch(billsProvider(bills.groupId))
          .when(
            loading: () => const LoadingView(),
            error: (error, _) => ErrorView(
              message: error is ApiException
                  ? error.message
                  : 'Fatura alınamadı.',
            ),
            data: (list) {
              final bill = list.where((b) => b.id == billId).firstOrNull;
              return bill == null
                  ? const EmptyView(
                      icon: Icons.search_off,
                      title: 'Fatura bulunamadı',
                    )
                  : _BillForm(context: bills, initial: bill);
            },
          ),
    );
  }
}

class _BillForm extends ConsumerStatefulWidget {
  const _BillForm({required this.context, this.initial});

  final BillContext context;
  final Bill? initial;

  @override
  ConsumerState<_BillForm> createState() => _BillFormState();
}

class _BillFormState extends ConsumerState<_BillForm> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _amount = TextEditingController(
    text: widget.initial?.amountKurus == null
        ? ''
        : toInputText(widget.initial!.amountKurus!),
  );
  late final List<BillType> _types = BillType.allowedFor(
    widget.context.groupType,
  );
  late BillType _type = widget.initial?.type ?? _types.first;
  late int _dueDay = widget.initial?.dueDay ?? 5;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  /// Kira ve aidat her ay aynıdır, tutar zorunlu; faturalar değişken olabilir.
  bool get _amountRequired => _type == BillType.kira || _type == BillType.aidat;

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final text = _amount.text.trim();
    final draft = BillDraft(
      name: _name.text.trim(),
      type: _type,
      amountKurus: text.isEmpty ? null : parseFixed2(text),
      dueDay: _dueDay,
    );
    try {
      await saveBill(ref, widget.context.groupId, widget.initial?.id, draft);
      if (!mounted) return;
      showAppSnackBar(context, '${draft.name} kaydedildi.');
      context.go('/more/bills/manage');
    } on ApiException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          DropdownButtonFormField<BillType>(
            initialValue: _type,
            decoration: const InputDecoration(labelText: 'Tür'),
            items: [
              for (final type in _types)
                DropdownMenuItem(value: type, child: Text(type.label)),
            ],
            onChanged: (type) => setState(() {
              final previous = _type;
              _type = type!;
              if (_name.text.trim().isEmpty ||
                  _name.text.trim() == previous.label) {
                _name.text = _type.label;
              }
            }),
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: 'Ad',
            hint: 'ör. Ev kirası',
            controller: _name,
            prefixIcon: Icons.label_outline,
            textCapitalization: TextCapitalization.sentences,
            maxLength: Bill.nameMaxLength,
            validator: validateBillName,
          ),
          const SizedBox(height: AppSpacing.lg),
          AppTextField(
            label: _type.perPerson ? 'Kişi başı tutar (₺)' : 'Toplam tutar (₺)',
            hint: _amountRequired
                ? 'ör. 15000'
                : 'Boş bırakırsan her ay girilir',
            controller: _amount,
            prefixIcon: Icons.payments_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) => validateBillAmount(v, required: _amountRequired),
          ),
          const SizedBox(height: AppSpacing.lg),
          DropdownButtonFormField<int>(
            initialValue: _dueDay,
            decoration: const InputDecoration(
              labelText: 'Son ödeme günü (her ay)',
            ),
            items: [
              for (var day = 1; day <= Bill.dueDayMax; day++)
                DropdownMenuItem(value: day, child: Text('$day')),
            ],
            onChanged: (day) => setState(() => _dueDay = day!),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _type.perPerson ? 'Her üye bu tutarı kendisi öder.' : 'Tutar üyeler arasında eşit bölünür, herkes kendi payını öder.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'KAYDET',
            isLoading: _saving,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
