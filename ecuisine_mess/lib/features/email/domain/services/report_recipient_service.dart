import 'package:ecuisine_mess/features/email/domain/repositories/smtp_settings_repository.dart';
import 'package:ecuisine_mess/features/organizations/domain/entities/organization.dart';
import 'package:ecuisine_mess/features/organizations/domain/repositories/organization_repository.dart';

/// Effective default recipients of the report Email action.
class ReportRecipientSelection {
  const ReportRecipientSelection({
    required this.addresses,
    this.organization,
    this.organizationUnavailable = false,
    this.usingFallback = false,
  });

  final List<String> addresses;
  final Organization? organization;
  final bool organizationUnavailable;
  final bool usingFallback;

  bool get canEdit => organization != null && !organizationUnavailable;
}

List<String> parseReportRecipients(String input) {
  final seen = <String>{};
  return [
    for (final address in input.split(',').map((value) => value.trim()))
      if (address.isNotEmpty && seen.add(address.toLowerCase())) address,
  ];
}

String? validateReportRecipients(String input, {bool forSettings = false}) {
  final addresses = parseReportRecipients(input);
  if (addresses.isEmpty) return 'Enter at least one recipient email address.';
  final emailPattern = RegExp(r'^[^@\s,;<>]+@[^@\s,;<>]+\.[^@\s,;<>]+$');
  if (addresses.any((address) => !emailPattern.hasMatch(address))) {
    return 'Enter valid email addresses separated by commas.';
  }
  if (forSettings && addresses.join(', ').length > 255) {
    return 'The recipient list must not exceed 255 characters.';
  }
  return null;
}

/// The organization report email remains the authoritative recipient list.
/// Existing cloud defaults are used only when no organization list is set.
class ReportRecipientService {
  ReportRecipientService({
    required OrganizationRepository organizations,
    required SmtpSettingsRepository smtpSettings,
  }) : _organizations = organizations,
       _smtpSettings = smtpSettings;

  final OrganizationRepository _organizations;
  final SmtpSettingsRepository _smtpSettings;

  Future<ReportRecipientSelection> load() async {
    Organization? organization;
    var organizationUnavailable = false;
    try {
      final organizations = await _organizations.getOrganizations(includeInactive: false);
      if (organizations.isNotEmpty) organization = organizations.first;
    } catch (_) {
      organizationUnavailable = true;
    }
    final configured = parseReportRecipients(organization?.reportEmail ?? '');
    if (configured.isNotEmpty) {
      return ReportRecipientSelection(
        addresses: configured,
        organization: organization,
      );
    }

    // Only read existing delivery defaults. Never rewrite cloud mail settings.
    var settings = _smtpSettings.currentSettings;
    try {
      settings = await _smtpSettings.getSettings();
    } catch (_) {
      // Preserve the existing cached delivery defaults when offline.
    }
    return ReportRecipientSelection(
      addresses: parseReportRecipients(settings.supervisorEmails.join(', ')),
      organization: organization,
      organizationUnavailable: organizationUnavailable,
      usingFallback: true,
    );
  }

  Future<ReportRecipientSelection> save(
    ReportRecipientSelection selection,
    String input,
  ) async {
    final error = validateReportRecipients(input, forSettings: true);
    if (error != null) throw ArgumentError(error);
    if (!selection.canEdit) {
      throw StateError('No active organization is available.');
    }
    // Recheck the active recipient owner before changing it.
    final organizations = await _organizations.getOrganizations(includeInactive: false);
    if (organizations.isEmpty ||
        organizations.first.id != selection.organization!.id) {
      throw StateError('The active organization changed. Reload settings.');
    }
    final addresses = parseReportRecipients(input);
    await _organizations.updateReportEmail(
      organizations.first.id,
      addresses.join(', '),
    );
    return ReportRecipientSelection(
      addresses: addresses,
      organization: organizations.first,
    );
  }
}
