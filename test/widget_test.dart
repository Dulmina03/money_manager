import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/app/app.dart';
import 'package:money_manager/core/constants/app_constants.dart';
import 'package:money_manager/core/database/app_database.dart';
import 'package:money_manager/core/database/database_provider.dart';
import 'package:money_manager/core/utilities/money.dart';
import 'package:money_manager/features/transactions/data/transaction_providers.dart';

void main() {
  testWidgets('app launches dashboard shell', (tester) async {
    final now = DateTime.now();
    final db = AppDatabase.memory();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          monthSummaryProvider((year: now.year, month: now.month)).overrideWith(
            (ref) async => MonthSummary(
              income: Money.fromMinorUnits(0),
              expense: Money.fromMinorUnits(0),
            ),
          ),
          recentTransactionsProvider.overrideWith(
            (ref) => Stream<List<Transaction>>.value(const []),
          ),
        ],
        child: const MoneyManagerApp(),
      ),
    );

    await tester.pump();
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);

    await db.close();
  });
}
