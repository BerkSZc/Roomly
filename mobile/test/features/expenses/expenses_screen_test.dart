import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roomly/core/auth/session.dart';
import 'package:roomly/core/storage/token_storage.dart';
import 'package:roomly/features/expenses/application/expense_providers.dart';
import 'package:roomly/features/expenses/data/expense_models.dart';
import 'package:roomly/features/expenses/data/expense_repository.dart';
import 'package:roomly/features/expenses/data/mock_expense_repository.dart';

import '../../support/fakes.dart';

/// Mock demo hesabının (gruplu, yönetici) saklı oturumu.
InMemoryTokenStorage _demoSession() => InMemoryTokenStorage(
  const StoredTokens(
    accessToken: 'mock-access:demo@roomly.app',
    refreshToken: 'mock-refresh:demo@roomly.app',
  ),
);

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pumpAndSettle();
}

/// Form uzun; tembel listede her alan oluşsun diye ekranı yükseltir.
void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _navBar(String label) =>
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label));

Finder _field(String label) => find.widgetWithText(TextFormField, label);

final _ayseExpense = Expense(
  id: 'e1',
  description: 'Temizlik malzemesi',
  category: ExpenseCategory.temizlik,
  amountKurus: 8000,
  splitType: SplitType.equal,
  paidById: 'mock-user-ayse',
  paidByName: 'Ayşe',
  createdAt: DateTime(2026, 12, 8),
  shares: const [
    ExpenseShare(
      userId: 'mock-user-ayse',
      displayName: 'Ayşe',
      amountKurus: 4000,
    ),
    ExpenseShare(
      userId: 'mock-user-demo',
      displayName: 'Demo Kullanıcı',
      amountKurus: 4000,
    ),
  ],
);

CurrentUser _demo({required bool isAdmin}) => CurrentUser(
  id: 'mock-user-demo',
  displayName: 'Demo Kullanıcı',
  email: 'demo@roomly.app',
  group: GroupSummary(
    id: 'mock-group-1',
    name: 'Demo Ev',
    type: 'Ev',
    role: isAdmin ? 'Admin' : 'Member',
  ),
);

/// Ayşe'nin gideri kayıtlı; oturumdaki kullanıcı `isAdmin`'e göre yönetici ya da üye.
List _withAyseExpense({required bool isAdmin}) => [
  expenseRepositoryProvider.overrideWithValue(
    MockExpenseRepository(
      currentUser: () => _demo(isAdmin: isAdmin),
      seed: [_ayseExpense],
    ),
  ),
  expenseContextProvider.overrideWithValue(
    ExpenseContext(
      groupId: 'mock-group-1',
      userId: 'mock-user-demo',
      userName: 'Demo Kullanıcı',
      isAdmin: isAdmin,
    ),
  ),
];

Future<void> _openExpenses(
  WidgetTester tester, {
  List overrides = const [],
}) async {
  await tester.pumpWidget(
    mockApp(storage: _demoSession(), overrides: overrides),
  );
  await _settle(tester);
  await tester.tap(_navBar('Giderler'));
  await _settle(tester);
}

void main() {
  testWidgets('gider ekler, kuruş artığı ödeyene yazılır EXP-01 EXP-03', (
    tester,
  ) async {
    _tallScreen(tester);
    await _openExpenses(tester);
    expect(find.text('Henüz gider yok'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await _settle(tester);
    await tester.enterText(_field('Tutar (₺)'), '100');
    await tester.enterText(_field('Açıklama'), 'Market alışverişi');
    await tester.pump();

    // 100 TL üç kişiye: 33,33 / 33,33 ve artan 1 kuruş ödeyen (demo kullanıcı) payında.
    expect(find.text('Demo Kullanıcı: 33,34 ₺'), findsOneWidget);
    expect(find.text('Ayşe: 33,33 ₺'), findsOneWidget);

    await scrollAndTap(
      tester,
      find.widgetWithText(FilledButton, 'GİDERİ KAYDET'),
    );
    await _settle(tester);

    expect(find.text('Market alışverişi'), findsOneWidget);
    expect(find.text('100,00 ₺'), findsOneWidget);
  });

  testWidgets('geçersiz tutar ve yüzde toplamı hata gösterir EXP-01 EXP-02', (
    tester,
  ) async {
    _tallScreen(tester);
    await _openExpenses(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await _settle(tester);

    await tester.enterText(_field('Tutar (₺)'), '0');
    await tester.enterText(_field('Açıklama'), 'Deneme');
    await scrollAndTap(
      tester,
      find.widgetWithText(FilledButton, 'GİDERİ KAYDET'),
    );
    await _settle(tester);
    expect(find.text('Tutar 0\'dan büyük olmalı.'), findsOneWidget);

    await tester.enterText(_field('Tutar (₺)'), '100');
    await tester.tap(find.text('Yüzde'));
    await tester.pump();
    await tester.enterText(_field('Demo Kullanıcı (%)'), '50');
    await tester.enterText(_field('Ayşe (%)'), '30');
    await scrollAndTap(
      tester,
      find.widgetWithText(FilledButton, 'GİDERİ KAYDET'),
    );
    await _settle(tester);
    expect(
      find.text('Yüzdelerin toplamı 100 olmalı (şu an %80).'),
      findsOneWidget,
    );
  });

  testWidgets('ekleyen olmayan üye düzenle ve sil görmez EXP-04', (
    tester,
  ) async {
    await _openExpenses(tester, overrides: _withAyseExpense(isAdmin: false));
    await tester.tap(find.text('Temizlik malzemesi'));
    await _settle(tester);

    expect(find.text('Bölüşüm: Eşit'), findsOneWidget);
    expect(find.text('Düzenle'), findsNothing);
    expect(find.text('Sil'), findsNothing);
  });

  testWidgets('yönetici başkasının giderini siler EXP-04', (tester) async {
    await _openExpenses(tester, overrides: _withAyseExpense(isAdmin: true));
    await tester.tap(find.text('Temizlik malzemesi'));
    await _settle(tester);

    expect(find.text('Düzenle'), findsOneWidget);
    await tester.tap(find.text('Sil'));
    await _settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Sil'));
    await _settle(tester);

    expect(find.text('Temizlik malzemesi'), findsNothing);
    expect(find.text('Henüz gider yok'), findsOneWidget);
  });
}
