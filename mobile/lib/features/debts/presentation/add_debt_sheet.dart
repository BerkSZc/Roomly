import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/app_text_field.dart';
import '../data/debt_models.dart';

typedef AddDebtCallback =
    Future<void> Function({
      required String debtorUserId,
      required String creditorUserId,
      required double amount,
      required String description,
    });

/// Yön, kişi, tutar ve açıklama soran alt sayfa (DEBT-10). Eklenince kapanır.
Future<void> showAddDebtSheet(
  BuildContext context, {
  required List<DebtPerson> members,
  required String currentUserId,
  required AddDebtCallback onAdd,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => AddDebtSheet(
    members: members,
    currentUserId: currentUserId,
    onAdd: onAdd,
  ),
);

class AddDebtSheet extends StatefulWidget {
  const AddDebtSheet({
    super.key,
    required this.members,
    required this.currentUserId,
    required this.onAdd,
  });

  final List<DebtPerson> members;
  final String currentUserId;
  final AddDebtCallback onAdd;

  @override
  State<AddDebtSheet> createState() => _AddDebtSheetState();
}

class _AddDebtSheetState extends State<AddDebtSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _description = TextEditingController();
  late String _otherUserId = widget.members.first.id;

  /// `true`: parayı ben alacağım (karşı taraf borçlu).
  bool _iAmCreditor = true;
  Map<String, String> _serverErrors = const {};
  bool _submitting = false;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _serverErrors = const {});
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await widget.onAdd(
        debtorUserId: _iAmCreditor ? _otherUserId : widget.currentUserId,
        creditorUserId: _iAmCreditor ? widget.currentUserId : _otherUserId,
        amount: parseAmount(_amount.text)!,
        description: _description.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.fieldErrors.isNotEmpty) {
        setState(() => _serverErrors = error.fieldErrors);
      } else {
        showAppSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        MediaQuery.viewInsetsOf(context).bottom + AppSpacing.xl,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Borç ekle', style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: AppSpacing.lg),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Bana borçlu')),
                  ButtonSegment(value: false, label: Text('Ben borçluyum')),
                ],
                selected: {_iAmCreditor},
                onSelectionChanged: (selection) =>
                    setState(() => _iAmCreditor = selection.first),
              ),
              const SizedBox(height: AppSpacing.lg),
              DropdownButtonFormField<String>(
                initialValue: _otherUserId,
                decoration: const InputDecoration(labelText: 'Kişi'),
                items: [
                  for (final member in widget.members)
                    DropdownMenuItem(
                      value: member.id,
                      child: Text(member.displayName),
                    ),
                ],
                onChanged: (value) =>
                    setState(() => _otherUserId = value ?? _otherUserId),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Tutar (₺)',
                hint: 'ör. 150,00',
                controller: _amount,
                prefixIcon: Icons.payments_outlined,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.next,
                validator: validateDebtAmount,
                errorText: _serverErrors['amount'],
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Açıklama',
                hint: 'ör. Ortak market alışverişi',
                controller: _description,
                prefixIcon: Icons.notes_outlined,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                maxLength: Debt.descriptionMaxLength,
                validator: validateDebtDescription,
                errorText: _serverErrors['description'],
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: 'EKLE',
                isLoading: _submitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
