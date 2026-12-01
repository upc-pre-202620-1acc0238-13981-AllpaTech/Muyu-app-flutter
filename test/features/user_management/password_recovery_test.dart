import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muyu_app/core/i18n/app_language.dart';
import 'package:muyu_app/core/theme/muyu_theme.dart';
import 'package:muyu_app/features/user_management/presentation/password/reset_password_screen.dart';
import 'package:muyu_app/l10n/app_localizations.dart';

Future<void> showRecovery(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1000, 2000);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: buildMuyuTheme(),
        locale: AppLanguage.english.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const ResetPasswordScreen(initialEmail: 'ana@gmail.com'),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('recovery asks for a valid email before the next step', (tester) async {
    await showRecovery(tester);

    await tester.enterText(find.byType(TextField), 'ana');
    await tapText(tester, 'Continue');

    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(find.text('Check your email'), findsNothing);
  });

  testWidgets('recovery walks through the safety PIN and the new password', (tester) async {
    await showRecovery(tester);

    await tapText(tester, 'Continue');
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.textContaining('a***@gmail.com'), findsOneWidget);

    await tapText(tester, 'Continue');
    expect(find.text('Enter your 4-digit PIN'), findsOneWidget);
    FilledButton accept() =>
        tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Accept'));
    final pinFields = find.byType(TextField);
    for (var i = 0; i < 3; i++) {
      await tester.enterText(pinFields.at(i), '${i + 1}');
    }
    await tester.pump();
    expect(accept().onPressed, isNull);

    await tester.enterText(pinFields.at(3), '4');
    await tester.pump();
    await tapText(tester, 'Accept');

    expect(find.text('New password'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Temporal1');
    await tester.enterText(fields.at(1), 'Nueva2026');
    await tester.enterText(fields.at(2), 'Distinta2026');
    await tester.pump();
    await tapText(tester, 'Change password');
    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.enterText(fields.at(2), 'Nueva2026');
    await tester.pump();
    await tapText(tester, 'Change password');

    expect(find.text('Back to sign in'), findsOneWidget);
  });
}
