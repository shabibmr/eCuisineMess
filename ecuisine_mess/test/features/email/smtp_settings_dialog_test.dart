import 'package:ecuisine_mess/features/email/domain/entities/smtp_settings.dart';
import 'package:ecuisine_mess/features/email/domain/repositories/smtp_settings_repository.dart';
import 'package:ecuisine_mess/features/email/domain/services/email_service.dart';
import 'package:ecuisine_mess/features/email/presentation/cubit/smtp_settings_cubit.dart';
import 'package:ecuisine_mess/features/email/presentation/widgets/smtp_settings_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Repository extends Mock implements SmtpSettingsRepository {}

class _EmailService extends Mock implements EmailService {}

void main() {
  testWidgets('a known sender address fills the server fields', (tester) async {
    final repository = _Repository();
    when(() => repository.currentSettings).thenReturn(const SmtpSettings());

    await tester.pumpWidget(
      BlocProvider(
        create: (_) => SmtpSettingsCubit(
          repository: repository,
          emailService: _EmailService(),
        ),
        child: const MaterialApp(home: Scaffold(body: SmtpSettingsDialog())),
      ),
    );

    final sender = find.widgetWithText(TextFormField, 'Sender Email (From)');
    String text(String label) => tester
        .widget<TextFormField>(find.widgetWithText(TextFormField, label))
        .controller!
        .text;

    await tester.enterText(sender, 'reports@gmail.com');
    await tester.pump();
    expect(text('SMTP Host'), 'smtp.gmail.com');
    expect(text('Port'), '587');
    expect(text('SMTP Username / Login'), 'reports@gmail.com');

    // A server typed by hand is not replaced.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'SMTP Host'),
      'mail.example.com',
    );
    await tester.enterText(sender, 'reports@yahoo.com');
    await tester.pump();
    expect(text('SMTP Host'), 'mail.example.com');
  });

  testWidgets('opens with the saved sender address', (tester) async {
    final repository = _Repository();
    when(() => repository.currentSettings).thenReturn(
      const SmtpSettings(
        host: 'smtp.example.com',
        fromEmail: 'reports@example.com',
      ),
    );

    await tester.pumpWidget(
      BlocProvider(
        create: (_) => SmtpSettingsCubit(
          repository: repository,
          emailService: _EmailService(),
        ),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSmtpSettingsDialog(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('reports@example.com'), findsOneWidget);

    when(repository.getSettings).thenAnswer(
      (_) async => const SmtpSettings(
        host: 'smtp.example.com',
        fromEmail: 'changed@example.com',
      ),
    );
    await tester.tap(find.byTooltip('Reload from Firestore'));
    await tester.pumpAndSettle();

    expect(find.text('changed@example.com'), findsOneWidget);
    expect(find.text('reports@example.com'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
