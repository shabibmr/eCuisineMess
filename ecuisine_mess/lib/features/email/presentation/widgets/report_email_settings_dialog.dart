import 'package:ecuisine_mess/features/email/domain/services/report_recipient_service.dart';
import 'package:ecuisine_mess/features/email/presentation/cubit/report_email_settings_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

Future<void> showReportEmailSettingsDialog(BuildContext context) {
  final service = context.read<ReportRecipientService>();
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => BlocProvider(
      create: (_) => ReportEmailSettingsCubit(service)..load(),
      child: const ReportEmailSettingsDialog(),
    ),
  );
}

class ReportEmailSettingsDialog extends StatefulWidget {
  const ReportEmailSettingsDialog({super.key});

  @override
  State<ReportEmailSettingsDialog> createState() =>
      _ReportEmailSettingsDialogState();
}

class _ReportEmailSettingsDialogState extends State<ReportEmailSettingsDialog> {
  final _formKey = GlobalKey<FormState>();
  final _recipients = TextEditingController();

  @override
  void dispose() {
    _recipients.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ReportEmailSettingsCubit, ReportEmailSettingsState>(
      listener: (context, state) {
        if (state.saved) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Report email recipients saved.')),
          );
        } else if (state.selection != null && !state.saving &&
            state.error == null) {
          _recipients.text = state.selection!.addresses.join(', ');
        }
      },
      builder: (context, state) {
        final selection = state.selection;
        final busy = state.loading || state.saving;
        final canEdit = selection?.canEdit ?? false;
        return AlertDialog(
          title: const Text('Email Settings'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Default recipients for the Email Report action.',
                    ),
                    const SizedBox(height: 16),
                    if (state.loading)
                      const Center(child: CircularProgressIndicator())
                    else if (selection != null) ...[
                      if (selection.organization != null)
                        Text(selection.organization!.orgName),
                      if (selection.organizationUnavailable)
                        const Text(
                          'Organization details are unavailable. '
                          'Showing fallback recipients. Reload before editing.',
                        )
                      else if (!canEdit)
                        const Text(
                          'Create an active organization to change the default recipients.',
                        )
                      else if (selection.usingFallback)
                        const Text(
                          'These are the existing default recipients. '
                          'Save to set the organization report email list.',
                        ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _recipients,
                        enabled: !busy && canEdit,
                        keyboardType: TextInputType.emailAddress,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          labelText: 'Recipient email addresses',
                          helperText: 'Separate multiple addresses with commas.',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) => validateReportRecipients(
                          value ?? '',
                          forSettings: true,
                        ),
                      ),
                    ],
                    if (state.error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        state.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: busy
                  ? null
                  : () => context.read<ReportEmailSettingsCubit>().load(),
              child: const Text('Reload'),
            ),
            TextButton(
              onPressed: state.saving ? null : () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            FilledButton(
              onPressed: busy || !canEdit
                  ? null
                  : () {
                      if (_formKey.currentState!.validate()) {
                        context.read<ReportEmailSettingsCubit>().save(
                          _recipients.text,
                        );
                      }
                    },
              child: Text(state.saving ? 'Saving…' : 'Save'),
            ),
          ],
        );
      },
    );
  }
}
