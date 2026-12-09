import '../data/expense_models.dart';
import '../data/money.dart';
import '../data/split_calculator.dart';

/// Formdaki ham değerler (metinler olduğu gibi).
class ExpenseFormInput {
  const ExpenseFormInput({
    required this.amountText,
    required this.description,
    required this.category,
    required this.splitType,
    required this.participantIds,
    required this.payerId,
    this.valueTexts = const {},
  });

  final String amountText;
  final String description;
  final ExpenseCategory category;
  final SplitType splitType;

  /// Bölüşüme dahil edilenler (üye listesi sırasıyla).
  final List<String> participantIds;

  /// Ödeyen = gideri ekleyen kişi; kuruş artığı buna yazılır.
  final String payerId;

  /// Yüzde ya da tutar bölüşümünde kullanıcı → girilen metin.
  final Map<String, String> valueTexts;
}

/// Doğrulama sonucu: ya `draft` ya da alan bazlı hata mesajları.
class DraftResult {
  const DraftResult({
    this.draft,
    this.descriptionError,
    this.amountError,
    this.splitError,
  });

  final ExpenseDraft? draft;
  final String? descriptionError;
  final String? amountError;
  final String? splitError;

  bool get isOk => draft != null;
}

abstract final class ExpenseDraftBuilder {
  static DraftResult build(ExpenseFormInput input) {
    final description = input.description.trim();
    final descriptionError = description.isEmpty ? 'Açıklama gir.' : null;

    final amount = parseFixed2(input.amountText);
    final String? amountError;
    if (input.amountText.trim().isEmpty || amount == null) {
      amountError = 'Geçerli bir tutar gir (ör. 125,50).';
    } else if (amount <= 0) {
      amountError = 'Tutar 0\'dan büyük olmalı.';
    } else {
      amountError = null;
    }

    if (amount == null || amount <= 0) {
      return DraftResult(
        descriptionError: descriptionError,
        amountError: amountError,
      );
    }

    final parsed = <String, int>{};
    if (input.splitType != SplitType.equal) {
      for (final id in input.participantIds) {
        final text = input.valueTexts[id]?.trim() ?? '';
        if (text.isEmpty) continue;
        final value = parseFixed2(text);
        if (value == null) {
          return DraftResult(
            descriptionError: descriptionError,
            splitError:
                'Geçersiz değer girdin, sayı ve en çok 2 ondalık kullan.',
          );
        }
        parsed[id] = value;
      }
    }

    final result = SplitCalculator.calculate(
      totalKurus: amount,
      type: input.splitType,
      participantIds: input.participantIds,
      payerId: input.payerId,
      values: parsed,
    );
    if (descriptionError != null || !result.isOk) {
      return DraftResult(
        descriptionError: descriptionError,
        splitError: result.error,
      );
    }
    return DraftResult(
      draft: ExpenseDraft(
        description: description,
        category: input.category,
        amountKurus: amount,
        splitType: input.splitType,
        shares: result.shares!,
        percentBp: input.splitType == SplitType.percent
            ? {for (final id in input.participantIds) id: parsed[id] ?? 0}
            : const {},
      ),
    );
  }
}
