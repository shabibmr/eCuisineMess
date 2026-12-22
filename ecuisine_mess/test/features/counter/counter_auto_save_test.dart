import 'package:ecuisine_mess/features/counter/domain/entities/counter_member_snapshot.dart';
import 'package:ecuisine_mess/features/counter/domain/entities/counter_tap_result.dart';
import 'package:ecuisine_mess/features/counter/domain/entities/issued_bill.dart';
import 'package:ecuisine_mess/features/counter/domain/repositories/counter_repository.dart';
import 'package:ecuisine_mess/features/counter/domain/usecases/get_current_meal_window.dart';
import 'package:ecuisine_mess/features/counter/domain/usecases/issue_token.dart';
import 'package:ecuisine_mess/features/counter/domain/usecases/tap_rfid.dart';
import 'package:ecuisine_mess/features/counter/presentation/bloc/counter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _CounterRepository extends Mock implements CounterRepository {}

void main() {
  const tap = CounterTapResult(
    success: true,
    member: CounterMemberSnapshot(id: 'member-1', name: 'Member'),
    mealType: 'LUNCH',
  );
  const bill = IssuedBill(
    tokenNumber: 'L-0001',
    date: '2026-01-01',
    time: '12:30:00',
    memberName: 'Member',
    cuisine: 'Canteen',
    mealType: 'LUNCH',
  );

  late _CounterRepository repository;
  late CounterBloc bloc;

  setUp(() {
    repository = _CounterRepository();
    when(() => repository.getCurrentMealWindow(
      cuisineId: any(named: 'cuisineId'),
    )).thenAnswer((_) async => null);
    when(() => repository.tapRfid('card-1')).thenAnswer((_) async => tap);
    when(() => repository.issueToken(
      memberId: 'member-1',
      mealType: 'LUNCH',
      isOverride: false,
      overrideBy: null,
      overrideReason: null,
    )).thenAnswer((_) async => bill);
    bloc = CounterBloc(
      getCurrentMealWindow: GetCurrentMealWindow(repository),
      tapRfid: TapRfid(repository),
      issueToken: IssueToken(repository),
    );
  });

  tearDown(() async => bloc.close());

  test('fresh Counter state automatically issues the first successful tap',
      () async {
    expect(bloc.state.autoIssue, isTrue);
    final issued = bloc.stream.firstWhere((state) => state.lastIssuedBill != null);
    bloc.add(const CounterRfidScanned('card-1'));
    expect((await issued).lastIssuedBill, bill);
    verify(() => repository.issueToken(
      memberId: 'member-1',
      mealType: 'LUNCH',
      isOverride: false,
      overrideBy: null,
      overrideReason: null,
    )).called(1);
  });

  test('operator can turn auto save off for manual issuance', () async {
    final disabled = bloc.stream.firstWhere((state) => !state.autoIssue);
    bloc.add(const CounterAutoIssueToggled(false));
    await disabled;

    final loaded = bloc.stream.firstWhere((state) => state.tapResult == tap);
    bloc.add(const CounterRfidScanned('card-1'));
    await loaded;
    await Future<void>.delayed(Duration.zero);
    verifyNever(() => repository.issueToken(
      memberId: 'member-1',
      mealType: 'LUNCH',
      isOverride: false,
      overrideBy: null,
      overrideReason: null,
    ));
  });
}
