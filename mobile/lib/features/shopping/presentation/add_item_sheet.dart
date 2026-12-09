import 'package:material_ui/material_ui.dart';

import '../../../core/errors/api_exception.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_buttons.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/app_snack_bar.dart';
import '../data/shopping_models.dart';

typedef AddItemCallback = Future<void> Function(String name, String? quantity);

/// Ürün adı ve isteğe bağlı miktar soran alt sayfa. Eklenince kapanır.
Future<void> showAddItemSheet(BuildContext context, AddItemCallback onAdd) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => AddItemSheet(onAdd: onAdd),
    );

class AddItemSheet extends StatefulWidget {
  const AddItemSheet({super.key, required this.onAdd});

  final AddItemCallback onAdd;

  @override
  State<AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<AddItemSheet> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _quantity = TextEditingController();
  Map<String, String> _serverErrors = const {};
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _serverErrors = const {});
    if (_submitting || !_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final quantity = _quantity.text.trim();
      await widget.onAdd(_name.text.trim(), quantity.isEmpty ? null : quantity);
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
              Text(
                'Ürün ekle',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Ürün adı',
                controller: _name,
                prefixIcon: Icons.shopping_basket_outlined,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                maxLength: ShoppingItem.nameMaxLength,
                validator: validateItemName,
                errorText: _serverErrors['name'],
              ),
              const SizedBox(height: AppSpacing.lg),
              AppTextField(
                label: 'Miktar (isteğe bağlı)',
                hint: 'ör. 2 litre',
                controller: _quantity,
                prefixIcon: Icons.straighten_outlined,
                textInputAction: TextInputAction.done,
                maxLength: ShoppingItem.quantityMaxLength,
                validator: validateItemQuantity,
                errorText: _serverErrors['quantity'],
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
