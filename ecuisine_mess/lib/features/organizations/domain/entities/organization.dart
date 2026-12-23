import 'package:equatable/equatable.dart';

class Organization extends Equatable {
  const Organization({
    required this.id,
    required this.orgName,
    this.trn,
    this.address,
    this.addressToPrint,
    this.addressToPrintArabic,
    this.logoRaster,
    this.currency = 'AED',
    this.phone,
    this.email,
    this.reportEmail,
    this.contactPerson,
    this.website,
    this.notes,
    this.isActive = true,
  });

  final String id;
  final String orgName;
  final String? trn;
  final String? address;
  final String? addressToPrint;
  final String? addressToPrintArabic;
  final String? logoRaster;
  final String currency;
  final String? phone;
  final String? email;

  /// Default To address(es), comma-separated, when emailing reports.
  final String? reportEmail;
  final String? contactPerson;
  final String? website;
  final String? notes;
  final bool isActive;

  @override
  List<Object?> get props => [
        id,
        orgName,
        trn,
        address,
        addressToPrint,
        addressToPrintArabic,
        logoRaster,
        currency,
        phone,
        email,
        reportEmail,
        contactPerson,
        website,
        notes,
        isActive,
      ];
}
