import 'package:ecuisine_mess/core/error/exception_mapper.dart';
import 'package:ecuisine_mess/features/organizations/data/datasources/organization_remote_datasource.dart';
import 'package:ecuisine_mess/features/organizations/data/models/organization_model.dart';
import 'package:ecuisine_mess/features/organizations/domain/entities/organization.dart';
import 'package:ecuisine_mess/features/organizations/domain/repositories/organization_repository.dart';

class OrganizationRepositoryImpl implements OrganizationRepository {
  OrganizationRepositoryImpl(this._remote);

  final OrganizationRemoteDataSource _remote;

  @override
  Future<List<Organization>> getOrganizations({
    String? search,
    bool includeInactive = false,
  }) async {
    try {
      final list = await _remote.getOrganizations(
        search: search,
        includeInactive: includeInactive,
      );
      return list.map((m) => m.toEntity()).toList();
    } on Object catch (e) {
      throw mapException(e);
    }
  }

  @override
  Future<Organization> getOrganization(String id) async {
    try {
      final model = await _remote.getOrganization(id);
      return model.toEntity();
    } on Object catch (e) {
      throw mapException(e);
    }
  }

  @override
  Future<String> createOrganization(Organization organization) async {
    try {
      return await _remote.createOrganization(
        OrganizationModel.fromEntity(organization),
      );
    } on Object catch (e) {
      throw mapException(e);
    }
  }

  @override
  Future<void> updateOrganization(Organization organization) async {
    try {
      await _remote.updateOrganization(
        OrganizationModel.fromEntity(organization),
      );
    } on Object catch (e) {
      throw mapException(e);
    }
  }

  @override
  Future<void> updateReportEmail(String id, String reportEmail) async {
    try {
      await _remote.updateReportEmail(id, reportEmail);
    } on Object catch (e) {
      throw mapException(e);
    }
  }

  @override
  @override
  Future<String> uploadLogo(String id, String filePath) async {
    try {
      return await _remote.uploadLogo(id, filePath);
    } on Object catch (e) {
      throw mapException(e);
    }
  }

  @override
  Future<String> seedSampleData() async {
    try {
      final result = await _remote.seedSampleData();
      return 'Added ${_counts(result['added'])}.';
    } on Object catch (e) {
      throw mapException(e);
    }
  }

  @override
  Future<String> resetSampleData() async {
    try {
      final result = await _remote.resetSampleData();
      final kept = _counts(result['kept']);
      return 'Removed ${_counts(result['removed'])}.'
          '${kept == 'nothing' ? '' : ' Kept because changed or in use: $kept.'}';
    } on Object catch (e) {
      throw mapException(e);
    }
  }

  /// `{"members": 2, "bills": 0}` -> `2 members`.
  String _counts(Object? counts) {
    final parts = [
      if (counts is Map)
        for (final e in counts.entries)
          if (e.value != 0) '${e.value} ${e.key == 'bills' ? 'tokens' : e.key}',
    ];
    return parts.isEmpty ? 'nothing' : parts.join(', ');
  }

  @override
  Future<void> deleteOrganization(String id) async {
    try {
      await _remote.deleteOrganization(id);
    } on Object catch (e) {
      throw mapException(e);
    }
  }
}
