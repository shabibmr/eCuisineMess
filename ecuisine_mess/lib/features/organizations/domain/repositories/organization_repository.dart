import 'package:ecuisine_mess/features/organizations/domain/entities/organization.dart';

abstract interface class OrganizationRepository {
  Future<List<Organization>> getOrganizations({
    String? search,
    bool includeInactive = false,
  });

  Future<Organization> getOrganization(String id);

  Future<String> createOrganization(Organization organization);

  Future<void> updateOrganization(Organization organization);

  /// Update only the default report recipients, keeping other fields unchanged.
  Future<void> updateReportEmail(String id, String reportEmail);

  Future<void> deleteOrganization(String id);

  Future<String> uploadLogo(String id, String filePath);
}
