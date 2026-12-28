import 'package:ecuisine_mess/core/utils/status.dart';
import 'package:ecuisine_mess/features/members/domain/entities/member.dart';
import 'package:ecuisine_mess/features/members/domain/entities/member_delete_result.dart';
import 'package:ecuisine_mess/features/members/domain/usecases/check_rfid_available.dart';
import 'package:ecuisine_mess/features/members/domain/usecases/delete_member.dart';
import 'package:ecuisine_mess/features/members/domain/usecases/get_cuisine_options.dart';
import 'package:ecuisine_mess/features/members/domain/usecases/get_members.dart';
import 'package:ecuisine_mess/features/members/domain/usecases/save_member.dart';
import 'package:ecuisine_mess/features/members/presentation/bloc/member_list_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockGetMembers extends Mock implements GetMembers {}

class _MockGetCuisineOptions extends Mock implements GetCuisineOptions {}

class _MockSaveMember extends Mock implements SaveMember {}

class _MockCheckRfidAvailable extends Mock implements CheckRfidAvailable {}

class _MockDeleteMember extends Mock implements DeleteMember {}

Member _member(String id) {
  return Member(
    id: id,
    name: 'Ada',
    rfidTag: 'RFID-1',
    validityStart: '2026-01-01',
    validityEnd: '2026-12-31',
  );
}

void main() {
  setUpAll(() {
    registerFallbackValue(const GetMembersParams());
    registerFallbackValue(const DeleteMemberParams('id'));
  });

  late _MockGetMembers getMembers;
  late _MockDeleteMember deleteMember;

  setUp(() {
    getMembers = _MockGetMembers();
    deleteMember = _MockDeleteMember();
  });

  MemberListBloc buildBloc() {
    return MemberListBloc(
      getMembers: getMembers,
      getCuisineOptions: _MockGetCuisineOptions(),
      saveMember: _MockSaveMember(),
      checkRfidAvailable: _MockCheckRfidAvailable(),
      deleteMember: deleteMember,
    );
  }

  test('deletes an unused member and reloads the list', () async {
    when(() => deleteMember(any())).thenAnswer(
      (_) async => const MemberDeleteResult(
        action: 'deleted',
        message: 'Member deleted successfully',
      ),
    );
    when(() => getMembers(any())).thenAnswer((_) async => const []);

    final bloc = buildBloc();
    addTearDown(bloc.close);

    bloc.add(const MemberDeleteRequested('m1'));
    await bloc.stream.firstWhere((state) => state.status == Status.success);

    expect(bloc.state.members, isEmpty);
    expect(bloc.state.notice, 'Member deleted successfully');
    verify(() => deleteMember(const DeleteMemberParams('m1'))).called(1);
  });

  test('keeps a billed member and reports the suspend message', () async {
    when(() => deleteMember(any())).thenAnswer(
      (_) async => const MemberDeleteResult(
        action: 'suspended',
        message:
            'Member has billing history. Status marked as SUSPENDED.',
      ),
    );
    when(() => getMembers(any())).thenAnswer((_) async => [_member('m1')]);

    final bloc = buildBloc();
    addTearDown(bloc.close);

    bloc.add(const MemberDeleteRequested('m1'));
    await bloc.stream.firstWhere((state) => state.status == Status.success);

    expect(bloc.state.members, hasLength(1));
    expect(
      bloc.state.notice,
      'Member has billing history. Status marked as SUSPENDED.',
    );
  });
}
