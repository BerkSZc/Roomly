import 'package:flutter_test/flutter_test.dart';
import 'package:roomly/core/auth/session.dart';
import 'package:roomly/core/errors/api_exception.dart';
import 'package:roomly/features/expenses/application/expense_draft_builder.dart';
import 'package:roomly/features/expenses/data/expense_models.dart';
import 'package:roomly/features/expenses/data/mock_expense_repository.dart';
import 'package:roomly/features/expenses/data/money.dart';
import 'package:roomly/features/expenses/data/split_calculator.dart';

const _admin = GroupSummary(id: 'g', name: 'Ev', type: 'Ev', role: 'Admin');
const _member = GroupSummary(id: 'g', name: 'Ev', type: 'Ev', role: 'Member');

CurrentUser _user(String id, GroupSummary group) =>
    CurrentUser(id: id, displayName: id, email: '$id@test.local', group: group);

ExpenseFormInput _input({
  String amount = '100',
  String description = 'Market',
  SplitType type = SplitType.equal,
  List<String> participants = const ['a', 'b', 'c'],
  String payer = 'a',
  Map<String, String> values = const {},
}) => ExpenseFormInput(
  amountText: amount,
  description: description,
  category: ExpenseCategory.market,
  splitType: type,
  participantIds: participants,
  payerId: payer,
  valueTexts: values,
);

ExpenseDraft _draft({int amountKurus = 10000}) => ExpenseDraft(
  description: 'Su',
  category: ExpenseCategory.fatura,
  amountKurus: amountKurus,
  splitType: SplitType.equal,
  shares: {'a': amountKurus},
);

Future<ApiException?> _failure(Future<Object?> call) async {
  try {
    await call;
  } on ApiException catch (error) {
    return error;
  }
  return null;
}

void main() {
  group('tutar', () {
    test('0 ve negatif tutar reddedilir EXP-01', () {
      for (final amount in ['0', '0,00', '-5', '']) {
        final result = ExpenseDraftBuilder.build(_input(amount: amount));
        expect(result.isOk, isFalse, reason: 'tutar: "$amount"');
        expect(result.amountError, isNotNull);
      }
      final calc = SplitCalculator.calculate(
        totalKurus: 0,
        type: SplitType.equal,
        participantIds: ['a'],
        payerId: 'a',
      );
      expect(calc.error, 'Tutar 0\'dan büyük olmalı.');
    });

    test('virgüllü ve noktalı tutar kuruşa çevrilir EXP-01', () {
      expect(parseFixed2('125,50'), 12550);
      expect(parseFixed2('125.5'), 12550);
      expect(parseFixed2('125'), 12500);
      expect(parseFixed2('1,234'), isNull);
      expect(parseFixed2('abc'), isNull);
    });
  });

  group('bölüşüm toplamları', () {
    test('yüzdelerin toplamı 100 değilse reddedilir EXP-02', () {
      final result = ExpenseDraftBuilder.build(
        _input(
          type: SplitType.percent,
          values: {'a': '50', 'b': '30', 'c': '10'},
        ),
      );
      expect(result.isOk, isFalse);
      expect(result.splitError, 'Yüzdelerin toplamı 100 olmalı (şu an %90).');
    });

    test('yüzdelerin toplamı 100 ise kabul edilir EXP-02', () {
      final result = ExpenseDraftBuilder.build(
        _input(
          type: SplitType.percent,
          values: {'a': '50', 'b': '30', 'c': '20'},
        ),
      );
      expect(result.draft!.shares, {'a': 5000, 'b': 3000, 'c': 2000});
      expect(result.draft!.percentBp, {'a': 5000, 'b': 3000, 'c': 2000});
    });

    test('tutarların toplamı gider tutarına eşit olmalı EXP-02', () {
      final bad = ExpenseDraftBuilder.build(
        _input(
          type: SplitType.amount,
          participants: ['a', 'b'],
          values: {'a': '60', 'b': '39,99'},
        ),
      );
      expect(bad.isOk, isFalse);
      expect(
        bad.splitError,
        'Tutarların toplamı 100,00 ₺ olmalı (şu an 99,99 ₺).',
      );

      final good = ExpenseDraftBuilder.build(
        _input(
          type: SplitType.amount,
          participants: ['a', 'b'],
          values: {'a': '60', 'b': '40'},
        ),
      );
      expect(good.draft!.shares, {'a': 6000, 'b': 4000});
    });

    test('kimse seçilmezse reddedilir EXP-02', () {
      final result = ExpenseDraftBuilder.build(_input(participants: []));
      expect(result.isOk, isFalse);
    });
  });

  group('kuruş artığı', () {
    test('eşit bölüşümde artık ödeyene yazılır EXP-03', () {
      final result = SplitCalculator.calculate(
        totalKurus: 10000,
        type: SplitType.equal,
        participantIds: ['a', 'b', 'c'],
        payerId: 'b',
      );
      expect(result.shares, {'a': 3333, 'b': 3334, 'c': 3333});
    });

    test('yüzde bölüşümünde artık ödeyene yazılır EXP-03', () {
      final result = SplitCalculator.calculate(
        totalKurus: 1001,
        type: SplitType.percent,
        participantIds: ['a', 'b'],
        payerId: 'b',
        values: {'a': 5000, 'b': 5000},
      );
      expect(result.shares, {'a': 500, 'b': 501});
    });

    test('ödeyen bölüşümde yoksa payı yalnızca artıktır EXP-03', () {
      final result = SplitCalculator.calculate(
        totalKurus: 10001,
        type: SplitType.equal,
        participantIds: ['a', 'b'],
        payerId: 'z',
      );
      expect(result.shares, {'a': 5000, 'b': 5000, 'z': 1});
    });

    test('paylar her zaman gider tutarına eşittir EXP-03', () {
      for (var total = 1; total <= 500; total++) {
        for (final n in [1, 2, 3, 7]) {
          final ids = [for (var i = 0; i < n; i++) 'u$i'];
          final result = SplitCalculator.calculate(
            totalKurus: total,
            type: SplitType.equal,
            participantIds: ids,
            payerId: 'u0',
          );
          final sum = result.shares!.values.fold<int>(0, (s, v) => s + v);
          expect(sum, total, reason: '$total / $n');
        }
      }
    });
  });

  group('yetki', () {
    final expense = Expense(
      id: 'e1',
      description: 'Market',
      category: ExpenseCategory.market,
      amountKurus: 10000,
      splitType: SplitType.equal,
      paidById: 'ayse',
      paidByName: 'Ayşe',
      createdAt: DateTime(2026, 12, 9),
      shares: const [
        ExpenseShare(userId: 'ayse', displayName: 'Ayşe', amountKurus: 10000),
      ],
    );

    test('yalnızca ekleyen kişi ya da yönetici değiştirebilir EXP-04', () {
      bool can(String user, {required bool admin}) =>
          canModifyExpense(expense: expense, userId: user, isAdmin: admin);
      expect(can('ayse', admin: false), isTrue);
      expect(can('can', admin: true), isTrue);
      expect(can('can', admin: false), isFalse);
    });

    test('mock: ekleyen olmayan üye düzenleyemez ve silemez EXP-04', () async {
      final repository = MockExpenseRepository(
        currentUser: () => _user('can', _member),
        seed: [expense],
      );
      final update = await _failure(repository.update('g', 'e1', _draft()));
      final delete = await _failure(repository.delete('g', 'e1'));
      expect(update?.code, 'EXPENSE_FORBIDDEN');
      expect(delete?.code, 'EXPENSE_FORBIDDEN');
      expect((await repository.list('g')).length, 1);
    });

    test(
      'mock: yönetici başkasının giderini düzenler ve siler EXP-04',
      () async {
        final repository = MockExpenseRepository(
          currentUser: () => _user('can', _admin),
          seed: [expense],
        );
        final updated = await repository.update(
          'g',
          'e1',
          _draft(amountKurus: 20000),
        );
        expect(updated.amountKurus, 20000);
        expect(updated.paidById, 'ayse');
        await repository.delete('g', 'e1');
        expect(await repository.list('g'), isEmpty);
      },
    );

    test('mock: ekleyen kendi giderini düzenler ve siler EXP-04', () async {
      final repository = MockExpenseRepository(
        currentUser: () => _user('ayse', _member),
        seed: [expense],
      );
      await repository.update('g', 'e1', _draft(amountKurus: 15000));
      await repository.delete('g', 'e1');
      expect(await repository.list('g'), isEmpty);
    });
  });
}
