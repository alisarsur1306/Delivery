import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('כניסה אמיתית: הזנת אימייל וסיסמה ולחיצה על Sign in', (tester) async {
    await tester.pumpAndSettle(const Duration(seconds: 15));

    Finder textFields = find.byType(TextField);
    if (textFields.evaluate().length < 2) {
      textFields = find.byType(EditableText);
    }
    if (textFields.evaluate().length < 2) {
      final logout = find.byIcon(Icons.logout);
      if (logout.evaluate().isNotEmpty) {
        await tester.tap(logout.first);
        await tester.pumpAndSettle(const Duration(seconds: 5));
        textFields = find.byType(TextField);
        if (textFields.evaluate().length < 2) textFields = find.byType(EditableText);
      }
    }
    expect(textFields.evaluate().length, greaterThanOrEqualTo(2), reason: 'צריך מסך התחברות עם אימייל וסיסמה');
    await tester.enterText(textFields.at(0), 'testflow-1771158424241@gmail.com');
    await tester.enterText(textFields.at(1), 'TestPass123!');

    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pumpAndSettle(const Duration(seconds: 10));

    expect(find.text('Sign in'), findsNothing);
    expect(find.byType(AppBar), findsWidgets);
  });
}
