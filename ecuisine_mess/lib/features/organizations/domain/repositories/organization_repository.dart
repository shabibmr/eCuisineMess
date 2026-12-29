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

  /// Adds the demo records. Returns a summary to show the user.
  Future<String> seedSampleData();

  /// Removes demo records that are unchanged and unused. Returns a summary.
  Future<String> resetSampleData();
}
