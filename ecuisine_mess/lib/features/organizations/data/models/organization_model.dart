import 'package:ecuisine_mess/features/organizations/domain/entities/organization.dart';

String? _blankToNull(String? value) {
  if (value == null) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

class OrganizationModel {
  const OrganizationModel({
    required this.id,
    required this.orgName,
    this.trn,
    this.address,
    this.addressToPrint,
    this.addressToPrintArabic,
    this.currency = 'AED',
    this.phone,
    this.email,
    this.reportEmail,
    this.contactPerson,
    this.website,
    this.notes,
    this.logoUrl,
    this.isActive = true,
  });

  final String id;
  final String orgName;
  final String? trn;
  final String? address;
  final String? addressToPrint;
  final String? addressToPrintArabic;
  final String currency;
  final String? phone;
  final String? email;
  final String? reportEmail;
  final String? contactPerson;
  final String? website;
  final String? notes;
  final String? logoUrl;
  final bool isActive;

  factory OrganizationModel.fromJson(Map<String, dynamic> json) {
    return OrganizationModel(
      id: json['id']?.toString() ?? '',
      orgName: json['org_name']?.toString() ?? '',
      trn: json['trn']?.toString(),
      address: json['address']?.toString(),
      addressToPrint: json['address_to_print']?.toString(),
      addressToPrintArabic: json['address_to_print_arabic']?.toString(),
      currency: json['currency']?.toString() ?? 'AED',
      phone: json['phone']?.toString(),
      email: json['email']?.toString(),
      reportEmail: json['report_email']?.toString(),
      contactPerson: json['contact_person']?.toString(),
      website: json['website']?.toString(),
      notes: json['notes']?.toString(),
      logoUrl: _blankToNull(json['logo_url']?.toString()),
      isActive: json['is_active'] == 1 || json['is_active'] == true,
    );
  }

  Map<String, dynamic> toCreateJson() => {
        'org_name': orgName,
        'trn': trn,
        'address': address,
        'address_to_print': addressToPrint,
        'address_to_print_arabic': addressToPrintArabic,
        'currency': currency,
        'phone': phone,
        'email': email,
        'report_email': reportEmail,
        'contact_person': contactPerson,
        'website': website,
        'notes': notes,
        'is_active': isActive ? 1 : 0,
      };

  Map<String, dynamic> toUpdateJson() => {
        'org_name': orgName,
        'trn': trn,
        'address': address,
        'address_to_print': addressToPrint,
        'address_to_print_arabic': addressToPrintArabic,
        'currency': currency,
        'phone': phone,
        'email': email,
        'report_email': reportEmail,
        'contact_person': contactPerson,
        'website': website,
        'notes': notes,
        'is_active': isActive ? 1 : 0,
      };

  Organization toEntity() => Organization(
        id: id,
        orgName: orgName,
        trn: trn,
        address: address,
        addressToPrint: addressToPrint,
        addressToPrintArabic: addressToPrintArabic,
        currency: currency,
        phone: phone,
        email: email,
        reportEmail: reportEmail,
        contactPerson: contactPerson,
        website: website,
        notes: notes,
        logoUrl: logoUrl,
        isActive: isActive,
      );

  factory OrganizationModel.fromEntity(Organization entity) =>
      OrganizationModel(
        id: entity.id,
        orgName: entity.orgName,
        trn: entity.trn,
        address: entity.address,
        addressToPrint: entity.addressToPrint,
        addressToPrintArabic: entity.addressToPrintArabic,
        currency: entity.currency,
        phone: entity.phone,
        email: entity.email,
        reportEmail: entity.reportEmail,
        contactPerson: entity.contactPerson,
        website: entity.website,
        notes: entity.notes,
        logoUrl: entity.logoUrl,
        isActive: entity.isActive,
      );
}
