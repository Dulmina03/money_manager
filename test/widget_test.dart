import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/app/app.dart';
import 'package:money_manager/core/constants/app_constants.dart';

void main() {
  testWidgets('app launches dashboard shell', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: MoneyManagerApp()));
    await tester.pumpAndSettle();

    expect(find.text(AppConstants.appName), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('More'), findsOneWidget);
  });
}
