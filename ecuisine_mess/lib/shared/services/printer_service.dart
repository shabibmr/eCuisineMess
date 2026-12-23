import 'dart:typed_data';

import 'package:ecuisine_mess/core/config/constants.dart';
import 'package:ecuisine_mess/features/organizations/domain/repositories/organization_repository.dart';
import 'package:ecuisine_mess/shared/models/thermal_logo.dart';
import 'package:ecuisine_mess/shared/services/escpos_slip_builder.dart';
import 'package:ecuisine_mess/shared/services/printer_settings.dart';
import 'package:ecuisine_mess/shared/services/windows_raw_printer.dart';
import 'package:ecuisine_mess/shared/models/token_slip_data.dart';
import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

/// Prints the meal entitlement slip. A failure must never void the bill —
/// callers show Retry / Skip and the slip can be reprinted from the register.
abstract interface class PrinterService {
  Future<void> printSlip(TokenSlipData data, {bool duplicate = false});

  /// Prints a short "tap rejected" slip telling the member to see a supervisor.
  Future<void> printRejection(RejectionSlipData data);
}

class PrinterException implements Exception {
  const PrinterException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Picks the configured printer, or the system default when none is set.
Future<Printer> resolvePrinter(String wanted) async {
  final printers = await Printing.listPrinters();
  if (printers.isEmpty) {
    throw const PrinterException('No printers installed');
  }
  if (wanted.isNotEmpty) {
    for (final p in printers) {
      if (p.name == wanted) return p;
    }
    throw PrinterException('Printer "$wanted" not found');
  }
  for (final p in printers) {
    if (p.isDefault) return p;
  }
  return printers.first;
}

/// Delegates to the implementation chosen in [PrinterSettings] at print time,
/// so changing the mode in settings takes effect immediately.
class ConfiguredPrinterService implements PrinterService {
  ConfiguredPrinterService(this.settings, {OrganizationRepository? organizations})
      : _organizations = organizations,
        _escPos = EscPosPrinterService(settings),
        _pdf = SpoolerPrinterService(settings);

  final PrinterSettings settings;
  final OrganizationRepository? _organizations;
  final EscPosPrinterService _escPos;
  final SpoolerPrinterService _pdf;

  /// Resolve the current logo at print time; replacing or removing it takes
  /// effect on the next receipt without restarting the counter.
  Future<ThermalLogo?> loadLogo() async {
    final repository = _organizations;
    if (repository == null) return null;
    try {
      final organizations = await repository
          .getOrganizations(includeInactive: false)
          .timeout(const Duration(seconds: 2));
      if (organizations.isEmpty) return null;
      final raster = organizations.first.logoRaster;
      final logo = ThermalLogo.tryParse(raster);
      if (raster != null && logo == null) {
        debugPrint('Invalid organization logo; printing the text-only slip.');
      }
      return logo;
    } catch (_) {
      // A logo lookup failure must never prevent an already-issued receipt.
      // Do not reuse cached branding from a different organization/server.
      debugPrint('Organization logo unavailable; printing the text-only slip.');
      return null;
    }
  }

  @override
  Future<void> printSlip(TokenSlipData data, {bool duplicate = false}) async {
    final logo = await loadLogo();
    if (settings.mode == PrintMode.escPos) {
      await _escPos.printSlip(data, duplicate: duplicate, logo: logo);
    } else {
      await _pdf.printSlip(data, duplicate: duplicate, logo: logo);
    }
  }

  @override
  Future<void> printRejection(RejectionSlipData data) async {
    final logo = await loadLogo();
    if (settings.mode == PrintMode.escPos) {
      await _escPos.printRejection(data, logo: logo);
    } else {
      await _pdf.printRejection(data, logo: logo);
    }
  }
}

/// Raw ESC/POS to a thermal printer through its Windows queue (USB).
class EscPosPrinterService implements PrinterService {
  EscPosPrinterService(this._settings);

  final PrinterSettings _settings;

  @override
  Future<void> printSlip(TokenSlipData data, {bool duplicate = false, ThermalLogo? logo}) async {
    final printer = await resolvePrinter(_settings.printerName);
    final bytes = EscPosSlipBuilder(widthMm: _settings.widthMm)
        .build(data, duplicate: duplicate, logo: logo);
    writeRawToPrinter(printer.name, bytes, 'Token ${data.tokenNumber}');
  }

  @override
  Future<void> printRejection(RejectionSlipData data, {ThermalLogo? logo}) async {
    final printer = await resolvePrinter(_settings.printerName);
    final bytes =
        EscPosSlipBuilder(widthMm: _settings.widthMm).buildRejection(data, logo: logo);
    writeRawToPrinter(printer.name, bytes, 'Rejected ${data.tag}');
  }
}

/// Windows driver path: renders the slip to a roll-sized PDF and sends it to
/// the configured (or default) printer.
class SpoolerPrinterService implements PrinterService {
  SpoolerPrinterService(this._settings);

  final PrinterSettings _settings;

  int get widthMm => _settings.widthMm;

  @override
  Future<void> printSlip(TokenSlipData data, {bool duplicate = false, ThermalLogo? logo}) async {
    final printer = await resolvePrinter(_settings.printerName);
    final bytes = await buildSlipPdf(data, duplicate: duplicate, logo: logo);
    final ok = await Printing.directPrintPdf(
      printer: printer,
      onLayout: (_) async => bytes,
      name: 'Token ${data.tokenNumber}',
      format: _format,
      usePrinterSettings: true,
    );
    if (!ok) {
      throw PrinterException('Printer "${printer.name}" rejected the job');
    }
  }

  @override
  Future<void> printRejection(RejectionSlipData data, {ThermalLogo? logo}) async {
    final printer = await resolvePrinter(_settings.printerName);
    final bytes = await buildRejectionPdf(data, logo: logo);
    final ok = await Printing.directPrintPdf(
      printer: printer,
      onLayout: (_) async => bytes,
      name: 'Rejected ${data.tag}',
      format: _format,
      usePrinterSettings: true,
    );
    if (!ok) {
      throw PrinterException('Printer "${printer.name}" rejected the job');
    }
  }

  Future<Uint8List> buildRejectionPdf(RejectionSlipData data, {ThermalLogo? logo}) async {
    final doc = pw.Document();
    const small = pw.TextStyle(fontSize: 8);
    const bold = pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold);

    doc.addPage(
      pw.Page(
        pageFormat: _format,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (logo != null) _logoHeader(logo),
            pw.Center(
              child: pw.Text(
                AppConstants.appName,
                style: const pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Center(child: pw.Text('TOKEN NOT ISSUED', style: bold)),
            pw.Divider(),
            if (data.memberName != null)
              pw.Center(child: pw.Text(data.memberName!, style: bold)),
            pw.Center(child: pw.Text('Card: ${data.tag}', style: small)),
            pw.Center(child: pw.Text(data.time, style: small)),
            pw.SizedBox(height: 6),
            pw.Center(child: pw.Text(data.reason, style: bold)),
            pw.SizedBox(height: 6),
            pw.Center(
              child: pw.Text(
                RejectionSlipData.action.toUpperCase(),
                style: const pw.TextStyle(
                  fontSize: 12,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 8),
          ],
        ),
      ),
    );
    return doc.save();
  }

  pw.Widget _logoHeader(ThermalLogo logo) {
    final fitted = logo.forPaper(widthMm);
    // The raster is 203 dpi; use matching physical dimensions in the driver path.
    const dotsPerMm = 203 / 25.4;
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Center(
        child: pw.Image(
          pw.MemoryImage(fitted.toPng()),
          width: fitted.width / dotsPerMm * PdfPageFormat.mm,
          height: fitted.height / dotsPerMm * PdfPageFormat.mm,
          fit: pw.BoxFit.contain,
        ),
      ),
    );
  }

  PdfPageFormat get _format => PdfPageFormat(
        widthMm * PdfPageFormat.mm,
        double.infinity,
        marginAll: 3 * PdfPageFormat.mm,
      );

  Future<Uint8List> buildSlipPdf(
    TokenSlipData data, {
    bool duplicate = false,
    ThermalLogo? logo,
  }) async {
    final doc = pw.Document();
    const small = pw.TextStyle(fontSize: 8);
    const bold = pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold);

    pw.Widget row(String l, String r) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [pw.Text(l, style: small), pw.Text(r, style: bold)],
        );

    doc.addPage(
      pw.Page(
        pageFormat: _format,
        build: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            if (logo != null) _logoHeader(logo),
            pw.Center(
              child: pw.Text(
                AppConstants.appName,
                style: const pw.TextStyle(
                  fontSize: 11,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.Center(child: pw.Text('MEAL ENTITLEMENT TOKEN', style: small)),
            if (duplicate)
              pw.Center(
                child: pw.Text('*** DUPLICATE REPRINT ***', style: bold),
              ),
            pw.Divider(),
            pw.Center(
              child: pw.Text(
                data.tokenNumber,
                style: const pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ),
            pw.SizedBox(height: 4),
            row('Member', data.memberName),
            row('Meal', '${data.mealType} - ${data.cuisine}'),
            row('Date', '${data.date} ${data.time}'),
            pw.Divider(),
            for (final i in data.items) row(i.name, 'x${i.quantity}'),
            pw.SizedBox(height: 8),
          ],
        ),
      ),
    );
    return doc.save();
  }
}
