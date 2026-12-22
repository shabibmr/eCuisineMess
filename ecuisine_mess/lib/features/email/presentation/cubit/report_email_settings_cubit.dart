import 'package:ecuisine_mess/features/email/domain/services/report_recipient_service.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ReportEmailSettingsState {
  const ReportEmailSettingsState({
    this.selection,
    this.loading = false,
    this.saving = false,
    this.saved = false,
    this.error,
  });

  final ReportRecipientSelection? selection;
  final bool loading;
  final bool saving;
  final bool saved;
  final String? error;
}

class ReportEmailSettingsCubit extends Cubit<ReportEmailSettingsState> {
  ReportEmailSettingsCubit(this._service)
      : super(const ReportEmailSettingsState());

  final ReportRecipientService _service;

  Future<void> load() async {
    if (state.loading || state.saving) return;
    emit(const ReportEmailSettingsState(loading: true));
    try {
      final selection = await _service.load();
      if (isClosed) return;
      emit(ReportEmailSettingsState(selection: selection));
    } catch (_) {
      if (isClosed) return;
      emit(const ReportEmailSettingsState(
        error: 'Unable to load report recipients. Please retry.',
      ));
    }
  }

  Future<void> save(String input) async {
    final selection = state.selection;
    if (state.loading || state.saving || selection == null ||
        !selection.canEdit) return;
    emit(ReportEmailSettingsState(selection: selection, saving: true));
    try {
      final updated = await _service.save(selection, input);
      if (isClosed) return;
      emit(ReportEmailSettingsState(selection: updated, saved: true));
    } catch (_) {
      if (isClosed) return;
      emit(ReportEmailSettingsState(
        selection: selection,
        error: 'Unable to save recipients. Check the connection or reload settings.',
      ));
    }
  }
}
