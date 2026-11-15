import 'package:ecuisine_mess/core/di/injection.dart';
import 'package:ecuisine_mess/features/daily_menu/domain/usecases/get_day_menu.dart';
import 'package:ecuisine_mess/features/email/domain/entities/email_attachment.dart';
import 'package:ecuisine_mess/features/email/domain/repositories/smtp_settings_repository.dart';
import 'package:ecuisine_mess/features/email/domain/services/email_service.dart';
import 'package:ecuisine_mess/features/organizations/domain/usecases/get_organizations.dart';
import 'package:ecuisine_mess/features/reports/domain/entities/report_entities.dart';
import 'package:ecuisine_mess/features/reports/domain/usecases/reports_usecases.dart';
import 'package:ecuisine_mess/shared/services/report_table_files.dart';
import 'package:ecuisine_mess/shared/widgets/reports/report_filter_fields.dart';
import 'package:intl/intl.dart';

/// Outcome of [sendDayCloseEmail]; [message] is ready to show to the user.
class DayCloseEmailResult {
  const DayCloseEmailResult.sent(this.message) : success = true;
  const DayCloseEmailResult.failed(this.message) : success = false;

  final bool success;
  final String message;
}

/// Emails today's four reports to the organization's report address, falling
/// back to the SMTP supervisor list when none is set.
Future<DayCloseEmailResult> sendDayCloseEmail({
  required EmailService emailService,
  required SmtpSettingsRepository smtpSettings,
  DateTime? day,
}) async {
  try {
    final date = day ?? DateTime.now();
    final recipients = await _recipients(smtpSettings);
    if (recipients.isEmpty) {
      return const DayCloseEmailResult.failed(
        'No report email set. Add one under Organization → Report Email.',
      );
    }

    final today = formatReportDate(date);
    final period = ReportQuery({'from_date': today, 'to_date': today});
    final queries = <ReportKind, ReportQuery>{
      ReportKind.attendance: period,
      ReportKind.itemMovement: period,
      ReportKind.timeDistribution: ReportQuery({
        ...period.params,
        'interval': '60',
      }),
      ReportKind.members: const ReportQuery(),
    };

    final export = sl<ExportReportCsv>();
    final stamp = DateFormat('yyyyMMdd').format(date);
    final sheets = <({String name, List<List<String>> rows})>[
      (name: "Today's Menu", rows: await _menuRows(today)),
    ];
    for (final entry in queries.entries) {
      final bytes = await export.getCsvBytes(
        ExportReportCsvParams(entry.key, entry.value),
      );
      sheets.add((
        name: entry.key.displayName,
        rows: ReportTableFiles.parsePipeCsv(bytes),
      ));
    }
    final attachments = [
      EmailAttachment.fromBytes(
        fileName: 'day_close_$stamp.xlsx',
        bytes: ReportTableFiles.workbookFromRows(sheets),
        mimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ),
    ];

    final result = await emailService.sendReportEmail(
      recipients: recipients,
      reportTitle: 'Day Close Report',
      periodDescription: today,
      attachments: attachments,
    );
    return result.success
        ? DayCloseEmailResult.sent(
            'Day close reports sent to ${recipients.join(', ')}',
          )
        : DayCloseEmailResult.failed(
            'Failed to send email: ${result.errorMessage}',
          );
  } catch (e) {
    return DayCloseEmailResult.failed('Day close email failed: $e');
  }
}

/// Every menu slot for [date] (yyyy-MM-dd) flattened to one row per item.
Future<List<List<String>>> _menuRows(String date) async {
  const mealOrder = ['BREAKFAST', 'LUNCH', 'DINNER'];
  int mealRank(String m) {
    final i = mealOrder.indexOf(m.toUpperCase());
    return i < 0 ? mealOrder.length : i;
  }

  String qty(double v) => v == v.roundToDouble() ? v.toInt().toString() : '$v';

  final loaded = await sl<GetDayMenu>()(GetDayMenuParams(menuDate: date));
  final menus = List.of(loaded)
    ..sort((a, b) {
      final byCuisine = (a.cuisineName ?? '').compareTo(b.cuisineName ?? '');
      return byCuisine != 0
          ? byCuisine
          : mealRank(a.mealType).compareTo(mealRank(b.mealType));
    });

  return [
    ['Cuisine', 'Meal', 'Category', 'Item', 'Quantity', 'Unit', 'Notes'],
    for (final m in menus)
      for (final i in m.items)
        [
          m.cuisineName ?? '',
          m.mealType,
          i.category ?? '',
          i.itemName,
          qty(i.quantity),
          i.unit,
          i.notes ?? '',
        ],
  ];
}

Future<List<String>> _recipients(SmtpSettingsRepository smtpSettings) async {
  List<String> split(String s) =>
      s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  try {
    final orgs = await sl<GetOrganizations>()(
      const GetOrganizationsParams(includeInactive: false),
    );
    final reportEmail = orgs.isEmpty ? null : orgs.first.reportEmail;
    if (reportEmail != null && split(reportEmail).isNotEmpty) {
      return split(reportEmail);
    }
  } catch (_) {
    // Fall back to the SMTP supervisor list.
  }
  return smtpSettings.currentSettings.supervisorEmails;
}
