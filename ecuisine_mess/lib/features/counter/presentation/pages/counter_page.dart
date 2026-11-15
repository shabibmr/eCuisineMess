import 'package:ecuisine_mess/core/di/injection.dart';
import 'package:ecuisine_mess/core/router/app_routes.dart';
import 'package:ecuisine_mess/core/shortcuts/counter_shortcuts.dart';
import 'package:ecuisine_mess/core/utils/status.dart';
import 'package:ecuisine_mess/features/counter/presentation/bloc/counter_bloc.dart';
import 'package:ecuisine_mess/features/email/domain/repositories/smtp_settings_repository.dart';
import 'package:ecuisine_mess/features/email/domain/services/email_service.dart';
import 'package:ecuisine_mess/features/reports/presentation/day_close_email.dart';
import 'package:ecuisine_mess/shared/cubit/meal_clock_cubit.dart';
import 'package:ecuisine_mess/shared/services/printer_service.dart';
import 'package:ecuisine_mess/features/counter/presentation/widgets/action_bar.dart';
import 'package:ecuisine_mess/features/counter/presentation/widgets/invoice_grid.dart';
import 'package:ecuisine_mess/features/counter/presentation/widgets/meal_banner.dart';
import 'package:ecuisine_mess/features/counter/presentation/widgets/member_card.dart';
import 'package:ecuisine_mess/features/counter/presentation/widgets/reject_banner.dart';
import 'package:ecuisine_mess/features/counter/presentation/widgets/rfid_input_bar.dart';
import 'package:ecuisine_mess/shared/widgets/counter/supervisor_override_dialog.dart';
import 'package:ecuisine_mess/shared/widgets/print/token_slip_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class CounterPage extends StatelessWidget {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<CounterBloc>()..add(const CounterStarted()),
        ),
        BlocProvider(create: (_) => MealClockCubit()),
      ],
      child: const _CounterView(),
    );
  }
}

class _CounterView extends StatefulWidget {
  const _CounterView();

  @override
  State<_CounterView> createState() => _CounterViewState();
}

class _CounterViewState extends State<_CounterView> {
  final _rfidController = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _refocus());
  }

  @override
  void dispose() {
    _rfidController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _refocus() {
    if (mounted) _focusNode.requestFocus();
  }

  void _onScan(String tag) {
    if (tag.trim().isEmpty) return;
    context.read<CounterBloc>().add(CounterRfidScanned(tag.trim()));
    _rfidController.clear();
    _refocus();
  }

  void _clear() {
    context.read<CounterBloc>().add(const CounterCleared());
    _rfidController.clear();
    _refocus();
  }

  Future<void> _openSupervisor() async {
    final bloc = context.read<CounterBloc>();
    final tap = bloc.state.tapResult;
    if (tap == null || !tap.canOverride) return;

    await showDialog<void>(
      context: context,
      builder: (_) => SupervisorOverrideDialog(
        onAuthorized: (supervisor, reason) {
          bloc.add(
            CounterSupervisorOverrideGranted(
              name: supervisor,
              reason: reason,
            ),
          );
        },
      ),
    );
    _refocus();
  }

  Future<void> _saveAndPrint() async {
    final bloc = context.read<CounterBloc>();
    if (!bloc.state.canIssue) return;
    bloc.add(const CounterIssueTokenRequested());
  }

  void _toggleAuto(bool on) {
    context.read<CounterBloc>().add(CounterAutoIssueToggled(on));
    _refocus();
  }

  /// Auto mode: print without a dialog, reset the page and refocus the input.
  /// A print failure never voids the bill — it is reported and can be
  /// reprinted from the register.
  Future<void> _autoPrintIssued(IssuedSlipReady slip) async {
    context.read<CounterBloc>().add(const CounterCleared(keepLastTag: true));
    _rfidController.clear();
    _refocus();
    await _printQuietly(
      () => sl<PrinterService>().printSlip(slip.data),
      'Token ${slip.data.tokenNumber} saved but not printed',
    );
  }

  Future<void> _autoPrintRejection(CounterState state) async {
    final tap = state.tapResult;
    final reason = state.error ?? tap?.message ?? 'Not allowed';
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    final data = RejectionSlipData(
      tag: state.lastTag ?? '',
      reason: reason,
      memberName: tap?.member?.name,
      time: '${now.year}-${two(now.month)}-${two(now.day)} '
          '${two(now.hour)}:${two(now.minute)}',
    );
    _refocus();
    await _printQuietly(
      () => sl<PrinterService>().printRejection(data),
      'Rejection slip not printed',
    );
  }

  Future<void> _printQuietly(
    Future<void> Function() job,
    String failureMessage,
  ) async {
    try {
      await job();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$failureMessage: $e')),
      );
    }
  }

  /// Emails today's reports to the report address after a confirmation.
  Future<void> _closeDay() async {
    final emailService = context.read<EmailService>();
    final smtpSettings = context.read<SmtpSettingsRepository>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Close day'),
        content: const Text(
          "Email today's Attendance, Item Movement, Time Distribution and "
          'Members Register reports?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Send'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      _refocus();
      return;
    }
    final messenger = ScaffoldMessenger.of(context)
      ..showSnackBar(
        const SnackBar(
          content: Text('Sending day close reports…'),
          duration: Duration(seconds: 30),
        ),
      );
    final result = await sendDayCloseEmail(
      emailService: emailService,
      smtpSettings: smtpSettings,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: result.success ? Colors.green : Colors.red,
        ),
      );
    if (mounted) _refocus();
  }

  Future<void> _onIssued(IssuedSlipReady slip) async {
    await showDialog<void>(
      context: context,
      builder: (_) => TokenSlipDialog(slip: slip.data),
    );
    if (!mounted) return;
    context.read<CounterBloc>().add(const CounterCleared());
    _rfidController.clear();
    _refocus();
  }

  /// A rejected tap just arrived while auto mode is on.
  bool _isNewRejection(CounterState prev, CounterState next) {
    final tap = next.tapResult;
    return next.autoIssue &&
        tap != null &&
        !tap.success &&
        prev.tapResult == null;
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: counterCallbackBindings(
        onSavePrint: _saveAndPrint,
        onSupervisorOverride: _openSupervisor,
        onClear: _clear,
        onExit: () => context.go(AppRoutes.members.path),
      ),
      child: Focus(
        autofocus: true,
        child: BlocConsumer<CounterBloc, CounterState>(
          listenWhen: (prev, next) =>
              (next.lastIssuedBill != null &&
                  next.lastIssuedBill != prev.lastIssuedBill) ||
              _isNewRejection(prev, next),
          listener: (context, state) {
            final bill = state.lastIssuedBill;
            if (bill != null) {
              final slip = IssuedSlipReady(bill.toSlipData());
              state.autoIssue ? _autoPrintIssued(slip) : _onIssued(slip);
            } else {
              _autoPrintRejection(state);
            }
          },
          builder: (context, state) {
            final tap = state.tapResult;
            final showReject = state.error != null && !state.showInvoice;
            final busy = state.status == Status.loading ||
                state.status == Status.submitting;

            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  MealBanner(mealWindow: state.mealWindow),
                  const SizedBox(height: 16),
                  RfidInputBar(
                    controller: _rfidController,
                    focusNode: _focusNode,
                    onSubmit: _onScan,
                    onClear: _clear,
                  ),
                  Row(
                    children: [
                      Switch(
                        value: state.autoIssue,
                        onChanged: _toggleAuto,
                      ),
                      const SizedBox(width: 8),
                      const Text('Auto save & print on tap'),
                    ],
                  ),
                  if (busy) ...[
                    const SizedBox(height: 12),
                    const LinearProgressIndicator(minHeight: 3),
                  ],
                  const SizedBox(height: 20),
                  if (showReject)
                    RejectBanner(
                      message: state.error!,
                      showOverride: tap?.canOverride == true,
                      onOverride: _openSupervisor,
                    ),
                  if (state.showInvoice && tap?.member != null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            MemberCard(
                              member: tap!.member!,
                              today: tap.today,
                              isOverride: state.isOverride,
                            ),
                            const Divider(height: 32),
                            InvoiceGrid(
                              items: tap.items,
                              mealType: tap.mealType ??
                                  state.mealWindow?.mealType ??
                                  'LUNCH',
                            ),
                            const Divider(height: 32),
                            CounterActionBar(
                              onSavePrint: _saveAndPrint,
                              onClear: _clear,
                              onSupervisor: _openSupervisor,
                              onCloseDay: _closeDay,
                              lastTokenSummary: state.lastTokenSummary,
                              busy: state.status == Status.submitting,
                              canSave: state.canIssue,
                              canOverride: tap.canOverride && !state.isOverride,
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!state.showInvoice && state.lastTokenSummary != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Last token: ${state.lastTokenSummary}',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class IssuedSlipReady {
  const IssuedSlipReady(this.data);
  final TokenSlipData data;
}
