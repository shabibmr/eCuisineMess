import 'package:ecuisine_mess/shared/widgets/layout/user_account_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('opens account menu and reports selected action', (tester) async {
    UserAccountMenuAction? selected;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: [
              UserAccountMenu(
                displayName: 'Administrator',
                onSelected: (action) => selected = action,
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byTooltip('Email & SMTP Settings'), findsNothing);
    expect(find.byTooltip('Logout'), findsNothing);

    await tester.tap(find.text('Administrator'));
    await tester.pumpAndSettle();

    expect(find.text('ADMINISTRATOR'), findsOneWidget);
    expect(find.text('Organization'), findsOneWidget);
    expect(find.text('Meal Times'), findsOneWidget);
    expect(find.text('Item Categories'), findsOneWidget);
    expect(find.text('Check for Updates'), findsOneWidget);
    expect(find.text('Printer Settings'), findsOneWidget);
    expect(find.text('Email Settings'), findsOneWidget);
    expect(find.text('Email & SMTP Settings'), findsNothing);
    expect(find.text('Server Connection'), findsOneWidget);
    expect(find.text('Logout'), findsOneWidget);

    await tester.tap(find.text('Email Settings'));
    await tester.pumpAndSettle();

    expect(selected, UserAccountMenuAction.email);
  });

  for (final isAdmin in [true, false]) {
    testWidgets('mail server settings shown only to admin: $isAdmin',
        (tester) async {
      UserAccountMenuAction? selected;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            appBar: AppBar(
              actions: [
                UserAccountMenu(
                  displayName: 'Someone',
                  isAdmin: isAdmin,
                  onSelected: (action) => selected = action,
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text('Someone'));
      await tester.pumpAndSettle();

      final item = find.text('Mail Server Settings');
      expect(item, isAdmin ? findsOneWidget : findsNothing);
      if (isAdmin) {
        await tester.tap(item);
        await tester.pumpAndSettle();
        expect(selected, UserAccountMenuAction.mailServer);
      }
    });
  }
}
