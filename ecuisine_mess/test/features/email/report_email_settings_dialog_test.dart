import 'package:ecuisine_mess/features/email/domain/entities/email_send_result.dart';
import 'package:ecuisine_mess/features/email/domain/repositories/smtp_settings_repository.dart';
import 'package:ecuisine_mess/features/email/domain/services/email_service.dart';
import 'package:ecuisine_mess/features/email/domain/services/report_recipient_service.dart';
import 'package:ecuisine_mess/features/email/presentation/widgets/report_email_settings_dialog.dart';
import 'package:ecuisine_mess/features/organizations/domain/entities/organization.dart';
import 'package:ecuisine_mess/features/organizations/domain/repositories/organization_repository.dart';
import 'package:ecuisine_mess/features/reports/presentation/widgets/email_report_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Organizations extends Mock implements OrganizationRepository {}
class _Smtp extends Mock implements SmtpSettingsRepository {}
class _Email extends Mock implements EmailService {}

void main() {
  testWidgets('settings edits the same default recipients used by reports',
      (tester) async {
    final organizations = _Organizations();
    final smtp = _Smtp();
    final email = _Email();
    when(() => email.sendReportEmail(
      recipients: any(named: 'recipients'),
      reportTitle: any(named: 'reportTitle'),
      periodDescription: any(named: 'periodDescription'),
      attachments: any(named: 'attachments'),
      customNotes: any(named: 'customNotes'),
    )).thenAnswer((_) async => EmailSendResult.success());
    var recipients = 'reports@example.com, manager@example.com';
    when(() => organizations.getOrganizations(includeInactive: false))
        .thenAnswer((_) async => [
          Organization(id: 'org-1', orgName: 'Canteen', reportEmail: recipients),
        ]);
    when(() => organizations.updateReportEmail('org-1', any()))
        .thenAnswer((invocation) async {
      recipients = invocation.positionalArguments[1] as String;
    });
    final service = ReportRecipientService(
      organizations: organizations,
      smtpSettings: smtp,
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ReportRecipientService>.value(value: service),
          RepositoryProvider<EmailService>.value(value: email),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => showReportEmailSettingsDialog(context),
                    child: const Text('Open settings'),
                  ),
                  TextButton(
                    onPressed: () => showEmailReportDialog(
                      context: context,
                      reportTitle: 'Attendance',
                      periodDescription: 'Today',
                      fetchCsvBytes: () async => [65, 10],
                      suggestedFileName: 'attendance.csv',
                    ),
                    child: const Text('Open report'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(find.text('Email Settings'), findsOneWidget);
    expect(find.text('SMTP Host'), findsNothing);
    expect(find.text('SMTP Username / Login'), findsNothing);
    expect(find.text('Sender Email (From)'), findsNothing);

    final field = find.byType(TextFormField);
    expect(field, findsOneWidget);
    expect(tester.widget<TextFormField>(field).controller!.text, recipients);
    await tester.enterText(field, 'finance@example.com, ops@example.com');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(recipients, 'finance@example.com, ops@example.com');
    verify(() => organizations.updateReportEmail(
      'org-1',
      'finance@example.com, ops@example.com',
    )).called(1);

    await tester.tap(find.text('Open report'));
    await tester.pumpAndSettle();
    final reportField = find.byType(TextFormField).first;
    expect(tester.widget<TextFormField>(reportField).controller!.text, recipients);
    // Dispatch is entirely mocked: no actual email or external request.
    await tester.tap(find.text('Send Email'));
    await tester.pumpAndSettle();
    verify(() => email.sendReportEmail(
      recipients: ['finance@example.com', 'ops@example.com'],
      reportTitle: 'Attendance',
      periodDescription: 'Today',
      attachments: any(named: 'attachments'),
      customNotes: null,
    )).called(1);
    verifyNever(() => smtp.getSettings());
  });
}
