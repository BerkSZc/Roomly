import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../../../core/widgets/app_text_field.dart';
import '../data/rules_models.dart';

typedef ProposeCallback = Future<void> Function(String text);

/// Kural metni soran alt sayfa. Önerilince kapanır.
Future<void> showProposeRuleSheet(
  BuildContext context,
  ProposeCallback onPropose,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => ProposeRuleSheet(onPropose: onPropose),
);

class ProposeRuleSheet extends StatefulWidget {
  const ProposeRuleSheet({super.key, required this.onPropose});

  final ProposeCallback onPropose;

  @override
  State<ProposeRuleSheet> createState() => _ProposeRuleSheetState();
}

class _ProposeRuleSheetState extends State<ProposeRuleSheet> {
  final _formKey = GlobalKey<FormState>();
  final _text = TextEditingController();
  String? _serverError;
  bool _submitting = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _serverError = null);
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      await widget.onPropose(_text.text.trim());
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (!mounted) return;
      final fieldError = error.fieldErrors['text'];
      if (fieldError != null) {
        setState(() => _serverError = fieldError);
      } else {
        showAppSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
              Text('Kural öner', style: theme.textTheme.titleMedium),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Önerin oylamaya açılır; senin oyun otomatik olarak "evet" '
                'sayılır.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Kural',
                hint: "ör. 22:00'den sonra sessizlik",
                controller: _text,
                prefixIcon: Icons.gavel_outlined,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                maxLength: RuleProposal.textMaxLength,
                validator: validateRuleText,
                errorText: _serverError,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                label: 'ÖNER',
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
