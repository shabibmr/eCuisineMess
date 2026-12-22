import 'package:ecuisine_mess/features/email/domain/entities/smtp_settings.dart';
import 'package:ecuisine_mess/features/email/domain/repositories/smtp_settings_repository.dart';
import 'package:ecuisine_mess/features/email/domain/services/report_recipient_service.dart';
import 'package:ecuisine_mess/features/organizations/domain/entities/organization.dart';
import 'package:ecuisine_mess/features/organizations/domain/repositories/organization_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Organizations extends Mock implements OrganizationRepository {}
class _Smtp extends Mock implements SmtpSettingsRepository {}

void main() {
  const configured = Organization(
    id: 'org-1',
    orgName: 'Canteen',
    reportEmail: 'reports@example.com, manager@example.com',
  );
  const empty = Organization(id: 'org-1', orgName: 'Canteen');
  const fallback = SmtpSettings(
    supervisorEmails: ['legacy@example.com'],
  );

  late _Organizations organizations;
  late _Smtp smtp;
  late ReportRecipientService service;

  setUp(() {
    organizations = _Organizations();
    smtp = _Smtp();
    when(() => smtp.currentSettings).thenReturn(fallback);
    when(() => smtp.getSettings()).thenAnswer((_) async => fallback);
    service = ReportRecipientService(
      organizations: organizations,
      smtpSettings: smtp,
    );
  });

  test('organization recipients take precedence over legacy defaults', () async {
    when(() => organizations.getOrganizations(includeInactive: false))
        .thenAnswer((_) async => [configured]);
    final selection = await service.load();
    expect(selection.addresses, [
      'reports@example.com',
      'manager@example.com',
    ]);
    expect(selection.canEdit, isTrue);
    expect(selection.usingFallback, isFalse);
    verifyNever(() => smtp.getSettings());
  });

  test('legacy defaults are displayed and can become organization recipients',
      () async {
    when(() => organizations.getOrganizations(includeInactive: false))
        .thenAnswer((_) async => [empty]);
    when(() => organizations.updateReportEmail(any(), any()))
        .thenAnswer((_) async {});
    final selection = await service.load();
    expect(selection.addresses, ['legacy@example.com']);
    expect(selection.usingFallback, isTrue);

    final updated = await service.save(
      selection,
      ' manager@example.com, MANAGER@example.com, reports@example.com ',
    );
    expect(updated.addresses, ['manager@example.com', 'reports@example.com']);
    verify(() => organizations.updateReportEmail(
      'org-1',
      'manager@example.com, reports@example.com',
    )).called(1);
    // The service has no path that saves SMTP configuration.
    verify(() => smtp.getSettings()).called(1);
  });

  test('no active organization results in read-only fallback recipients',
      () async {
    when(() => organizations.getOrganizations(includeInactive: false))
        .thenAnswer((_) async => []);
    final selection = await service.load();
    expect(selection.addresses, ['legacy@example.com']);
    expect(selection.canEdit, isFalse);
    await expectLater(
      service.save(selection, 'new@example.com'),
      throwsStateError,
    );
    verifyNever(() => organizations.updateReportEmail(any(), any()));
  });

  test('organization lookup failure is explicitly identified', () async {
    when(() => organizations.getOrganizations(includeInactive: false))
        .thenThrow(StateError('offline'));
    final selection = await service.load();
    expect(selection.organizationUnavailable, isTrue);
    expect(selection.canEdit, isFalse);
    expect(selection.addresses, ['legacy@example.com']);
  });

  test('invalid and oversized recipient lists cannot be saved', () async {
    expect(validateReportRecipients('bad-address'), isNotNull);
    expect(validateReportRecipients(' , '), isNotNull);
    expect(validateReportRecipients('one@example.com, two@example.com'), isNull);
    final oversized = List.generate(20, (i) => 'recipient$i@example.com').join(', ');
    expect(validateReportRecipients(oversized, forSettings: true), isNotNull);
    when(() => organizations.getOrganizations(includeInactive: false))
        .thenAnswer((_) async => [configured]);
    final selection = await service.load();
    await expectLater(service.save(selection, 'bad-address'), throwsArgumentError);
    verifyNever(() => organizations.updateReportEmail(any(), any()));
  });

  test('save cannot target a different active organization', () async {
    var calls = 0;
    when(() => organizations.getOrganizations(includeInactive: false))
        .thenAnswer((_) async => ++calls == 1
            ? [configured]
            : [const Organization(id: 'org-2', orgName: 'Other')]);
    final selection = await service.load();
    await expectLater(service.save(selection, 'new@example.com'), throwsStateError);
    verifyNever(() => organizations.updateReportEmail(any(), any()));
  });
}
