import 'dart:io';

import 'package:ecuisine_mess/core/config/app_config.dart';
import 'package:ecuisine_mess/core/di/injection.dart';
import 'package:ecuisine_mess/core/error/failures.dart';
import 'package:ecuisine_mess/core/utils/status.dart';
import 'package:ecuisine_mess/features/organizations/domain/entities/organization.dart';
import 'package:ecuisine_mess/features/organizations/domain/repositories/organization_repository.dart';
import 'package:ecuisine_mess/features/organizations/domain/usecases/save_organization.dart';
import 'package:ecuisine_mess/shared/services/org_logo_cache.dart';
import 'package:ecuisine_mess/features/organizations/presentation/bloc/organization_list_bloc.dart';
import 'package:ecuisine_mess/shared/widgets/buttons/app_refresh_button.dart';
import 'package:ecuisine_mess/shared/widgets/buttons/app_save_button.dart';
import 'package:ecuisine_mess/shared/widgets/inputs/app_switch_tile.dart';
import 'package:ecuisine_mess/shared/widgets/layout/master_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Singleton organization editor. There is no list: the route opens the
/// empty form or the only stored record.
class OrganizationPage extends StatelessWidget {
  const OrganizationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<OrganizationListBloc>()
        ..add(const OrganizationListStarted()),
      child: const _OrganizationView(),
    );
  }
}

class _OrganizationView extends StatefulWidget {
  const _OrganizationView();

  @override
  State<_OrganizationView> createState() => _OrganizationViewState();
}

class _OrganizationViewState extends State<_OrganizationView> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _trnCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _addressPrintEnCtrl;
  late final TextEditingController _addressPrintArCtrl;
  late final TextEditingController _currencyCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _reportEmailCtrl;
  late final TextEditingController _contactCtrl;
  late final TextEditingController _websiteCtrl;
  late final TextEditingController _notesCtrl;
  bool _isActive = true;
  bool _uploadingLogo = false;
  bool _sampleBusy = false;
  String? _boundId;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController();
    _trnCtrl = TextEditingController();
    _addressCtrl = TextEditingController();
    _addressPrintEnCtrl = TextEditingController();
    _addressPrintArCtrl = TextEditingController();
    _currencyCtrl = TextEditingController(text: 'AED');
    _phoneCtrl = TextEditingController();
    _emailCtrl = TextEditingController();
    _reportEmailCtrl = TextEditingController();
    _contactCtrl = TextEditingController();
    _websiteCtrl = TextEditingController();
    _notesCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _trnCtrl.dispose();
    _addressCtrl.dispose();
    _addressPrintEnCtrl.dispose();
    _addressPrintArCtrl.dispose();
    _currencyCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _reportEmailCtrl.dispose();
    _contactCtrl.dispose();
    _websiteCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _bind(Organization? org) {
    _boundId = org?.id;
    _nameCtrl.text = org?.orgName ?? '';
    _trnCtrl.text = org?.trn ?? '';
    _addressCtrl.text = org?.address ?? '';
    _addressPrintEnCtrl.text = org?.addressToPrint ?? '';
    _addressPrintArCtrl.text = org?.addressToPrintArabic ?? '';
    _currencyCtrl.text = org?.currency ?? 'AED';
    _phoneCtrl.text = org?.phone ?? '';
    _emailCtrl.text = org?.email ?? '';
    _reportEmailCtrl.text = org?.reportEmail ?? '';
    _contactCtrl.text = org?.contactPerson ?? '';
    _websiteCtrl.text = org?.website ?? '';
    _notesCtrl.text = org?.notes ?? '';
    _isActive = org?.isActive ?? true;
  }

  Future<String?> _pickLogoFile() async {
    final result = await Process.run('powershell', [
      '-NoProfile',
      '-STA',
      '-Command',
      r'''
Add-Type -AssemblyName System.Windows.Forms
$dialog = New-Object System.Windows.Forms.OpenFileDialog
$dialog.Filter = "Images (*.png;*.jpg;*.jpeg)|*.png;*.jpg;*.jpeg"
$dialog.Title = "Organization logo"
if ($dialog.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
  Write-Output $dialog.FileName
}
''',
    ]);
    final path = (result.stdout as String).toString().trim();
    if (path.isEmpty) return null;
    return path;
  }

  Future<void> _uploadLogo() async {
    final id = context.read<OrganizationListBloc>().state.organization?.id;
    if (id == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Save the organization before uploading a logo')),
      );
      return;
    }
    final path = await _pickLogoFile();
    if (path == null || !mounted) return;
    setState(() => _uploadingLogo = true);
    try {
      await sl<OrganizationRepository>().uploadLogo(id, path);
      sl<OrgLogoCache>().invalidate();
      if (!mounted) return;
      context
          .read<OrganizationListBloc>()
          .add(const OrganizationListRefreshed());
    } on Failure catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _uploadingLogo = false);
    }
  }

  Future<void> _runSampleData({required bool reset}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(reset ? 'Remove sample data?' : 'Add sample data?'),
        content: Text(
          reset
              ? 'Removes the sample members, items, cuisines, menus and tokens. '
                  'Records you added, changed or are using are kept.'
              : 'Adds made-up members, items, cuisines, menus and two tokens '
                  'dated today. They appear in reports until you press Reset.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(reset ? 'Reset' : 'Add Sample Data'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sampleBusy = true);
    String message;
    try {
      final repository = sl<OrganizationRepository>();
      message = reset
          ? await repository.resetSampleData()
          : await repository.seedSampleData();
    } on Failure catch (e) {
      message = e.message;
    } catch (e) {
      message = e.toString();
    }
    if (!mounted) return;
    setState(() => _sampleBusy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _save() {
    if (_formKey.currentState?.validate() != true) return;
    final existingId =
        context.read<OrganizationListBloc>().state.organization?.id;
    context.read<OrganizationListBloc>().add(
          OrganizationSaveRequested(
            SaveOrganizationParams(
              id: existingId,
              orgName: _nameCtrl.text.trim(),
              trn: _trnCtrl.text.trim().isEmpty ? null : _trnCtrl.text.trim(),
              address: _addressCtrl.text.trim().isEmpty
                  ? null
                  : _addressCtrl.text.trim(),
              addressToPrint: _addressPrintEnCtrl.text.trim().isEmpty
                  ? null
                  : _addressPrintEnCtrl.text.trim(),
              addressToPrintArabic: _addressPrintArCtrl.text.trim().isEmpty
                  ? null
                  : _addressPrintArCtrl.text.trim(),
              currency: _currencyCtrl.text.trim().isEmpty
                  ? 'AED'
                  : _currencyCtrl.text.trim().toUpperCase(),
              phone:
                  _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
              email:
                  _emailCtrl.text.trim().isEmpty ? null : _emailCtrl.text.trim(),
              reportEmail: _reportEmailCtrl.text.trim().isEmpty
                  ? null
                  : _reportEmailCtrl.text.trim(),
              contactPerson: _contactCtrl.text.trim().isEmpty
                  ? null
                  : _contactCtrl.text.trim(),
              website: _websiteCtrl.text.trim().isEmpty
                  ? null
                  : _websiteCtrl.text.trim(),
              notes:
                  _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
              isActive: _isActive,
            ),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<OrganizationListBloc, OrganizationListState>(
      listenWhen: (previous, current) =>
          (current.status == Status.success &&
              (previous.status == Status.loading ||
                  previous.status == Status.submitting)) ||
          current.notice != null ||
          (current.error != null && current.status == Status.failure),
      listener: (context, state) {
        if (state.status == Status.success) {
          _bind(state.organization);
          setState(() {});
        }
        if (state.notice != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.notice!)),
          );
          context
              .read<OrganizationListBloc>()
              .add(const OrganizationListNoticeConsumed());
        }
        if (state.error != null && state.status == Status.failure) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.error!),
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
          );
        }
      },
      builder: (context, state) {
        final submitting = state.status == Status.submitting;
        final initialLoad = state.status == Status.loading &&
            state.organization == null &&
            _boundId == null;
        final awaitingBind = state.organization != null &&
            _boundId != state.organization?.id;
        return MasterPage(
          title: 'Organization',
          subtitle: 'Company details, TRN, and report print headers',
          loading: initialLoad || awaitingBind,
          error: state.status == Status.failure && state.organization == null
              ? state.error
              : null,
          onRetry: () => context
              .read<OrganizationListBloc>()
              .add(const OrganizationListStarted()),
          actions: [
            AppRefreshButton(
              onPressed: submitting
                  ? null
                  : () => context
                      .read<OrganizationListBloc>()
                      .add(const OrganizationListRefreshed()),
            ),
            const SizedBox(width: 8),
            AppSaveButton(
              label: state.organization == null ? 'Create' : 'Save',
              isLoading: submitting,
              onPressed: submitting || initialLoad ? null : _save,
            ),
          ],
          child: initialLoad || awaitingBind
              ? const SizedBox.shrink()
              : Form(
                  key: _formKey,
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                              TextFormField(
                                controller: _nameCtrl,
                                enabled: !submitting,
                                autofocus: state.organization == null,
                                decoration: const InputDecoration(
                                  labelText: 'Organization Name *',
                                  hintText: 'e.g. DIT UAE',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (v) => (v == null || v.trim().isEmpty)
                                    ? 'Required'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                              _LogoUpload(
                                logoUrl: state.organization?.logoUrl,
                                enabled: state.organization != null &&
                                    !submitting &&
                                    !_uploadingLogo,
                                uploading: _uploadingLogo,
                                onUpload: _uploadLogo,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 2,
                                    child: TextFormField(
                                      controller: _trnCtrl,
                                      enabled: !submitting,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Tax Registration Number (TRN)',
                                        hintText: '100200300400003',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 1,
                                    child: TextFormField(
                                      controller: _currencyCtrl,
                                      enabled: !submitting,
                                      decoration: const InputDecoration(
                                        labelText: 'Currency *',
                                        hintText: 'AED',
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (v) =>
                                          (v == null || v.trim().isEmpty)
                                              ? 'Required'
                                              : null,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _addressPrintEnCtrl,
                                enabled: !submitting,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Print Header Address (English)',
                                  hintText:
                                      'Header address printed on reports & slips',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _addressPrintArCtrl,
                                enabled: !submitting,
                                maxLines: 2,
                                textDirection: TextDirection.rtl,
                                decoration: const InputDecoration(
                                  labelText: 'Print Header Address (Arabic)',
                                  hintText:
                                      'عنوان الترويسة للتقارير والإيصالات',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _phoneCtrl,
                                      enabled: !submitting,
                                      decoration: const InputDecoration(
                                        labelText: 'Phone',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _emailCtrl,
                                      enabled: !submitting,
                                      decoration: const InputDecoration(
                                        labelText: 'Email',
                                        border: OutlineInputBorder(),
                                      ),
                                      validator: (v) {
                                        if (v == null || v.trim().isEmpty) {
                                          return null;
                                        }
                                        if (!v.contains('@')) {
                                          return 'Enter a valid email';
                                        }
                                        return null;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _reportEmailCtrl,
                                enabled: !submitting,
                                decoration: const InputDecoration(
                                  labelText: 'Report Email (To)',
                                  hintText:
                                      'Default recipients when emailing a report, comma-separated',
                                  border: OutlineInputBorder(),
                                ),
                                validator: (v) {
                                  final bad = (v ?? '')
                                      .split(',')
                                      .map((e) => e.trim())
                                      .where((e) => e.isNotEmpty)
                                      .any((e) => !e.contains('@'));
                                  return bad ? 'Enter valid email(s)' : null;
                                },
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _contactCtrl,
                                      enabled: !submitting,
                                      decoration: const InputDecoration(
                                        labelText: 'Contact Person',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: TextFormField(
                                      controller: _websiteCtrl,
                                      enabled: !submitting,
                                      decoration: const InputDecoration(
                                        labelText: 'Website',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _addressCtrl,
                                enabled: !submitting,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Physical Address',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _notesCtrl,
                                enabled: !submitting,
                                decoration: const InputDecoration(
                                  labelText: 'Notes',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 8),
                              AppSwitchTile(
                                title: 'Active',
                                value: _isActive,
                                onChanged: submitting
                                    ? null
                                    : (v) => setState(() => _isActive = v),
                              ),
                            ],
                            ),
                          ),
                        ),
                        _SampleDataCard(
                          busy: _sampleBusy,
                          onSeed: () => _runSampleData(reset: false),
                          onReset: () => _runSampleData(reset: true),
                        ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _SampleDataCard extends StatelessWidget {
  const _SampleDataCard({
    required this.busy,
    required this.onSeed,
    required this.onReset,
  });

  final bool busy;
  final VoidCallback onSeed;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        title: const Text('Sample data'),
        subtitle: const Text('Demo records for trying out the app'),
        trailing: Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: busy ? null : onSeed,
              icon: const Icon(Icons.playlist_add),
              label: const Text('Add Sample Data'),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : onReset,
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('Reset'),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogoUpload extends StatelessWidget {
  const _LogoUpload({
    required this.logoUrl,
    required this.enabled,
    required this.uploading,
    required this.onUpload,
  });

  final String? logoUrl;
  final bool enabled;
  final bool uploading;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final url = logoUrl;
    final absolute = url == null
        ? null
        : (url.startsWith('http') ? url : '${sl<AppConfig>().baseUrl}$url');
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 96,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.black26),
            borderRadius: BorderRadius.circular(8),
          ),
          child: absolute == null
              ? const Text('No logo', style: TextStyle(fontSize: 12))
              : Image.network(
                  absolute,
                  key: ValueKey(absolute),
                  height: 56,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) =>
                      const Icon(Icons.broken_image_outlined),
                ),
        ),
        const SizedBox(width: 12),
        OutlinedButton.icon(
          onPressed: enabled ? onUpload : null,
          icon: uploading
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.upload_outlined),
          label: Text(uploading ? 'Uploading…' : 'Upload logo'),
        ),
      ],
    );
  }
}
