import 'package:dio/dio.dart';
import 'package:ecuisine_mess/core/network/api_client.dart';
import 'package:ecuisine_mess/features/members/data/datasources/member_remote_datasource.dart';
import 'package:ecuisine_mess/features/members/data/repositories/member_repository_impl.dart';
import 'package:ecuisine_mess/features/members/domain/entities/member.dart';
import 'package:ecuisine_mess/features/members/domain/usecases/save_member.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockApiClient extends Mock implements ApiClient {}

void main() {
  late Dio dio;
  late SaveMember save;
  late List<Map<String, dynamic>> bodies;

  setUp(() {
    bodies = [];
    dio = Dio(BaseOptions(baseUrl: 'http://example.invalid/api/v1'));
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (request, handler) {
          bodies.add(Map<String, dynamic>.from(request.data as Map));
          handler.resolve(
            Response(
              requestOptions: request,
              statusCode: 200,
              data: request.method == 'POST' ? {'id': 'member-1'} : null,
            ),
          );
        },
      ),
    );
    final client = _MockApiClient();
    when(() => client.dio).thenReturn(dio);
    save = SaveMember(MemberRepositoryImpl(MemberRemoteDataSourceImpl(client)));
  });

  tearDown(() => dio.close());

  const start = '2026-01-01';
  const end = '2026-12-31';

  test('create and edit send company and member type through every layer', () async {
    await save(const SaveMemberParams(
      name: 'Ali',
      rfidTag: 'R1',
      companyName: 'Example Company',
      memberType: MemberType.senior,
      validityStart: start,
      validityEnd: end,
    ));
    await save(const SaveMemberParams(
      id: 'member-1',
      name: 'Ali',
      rfidTag: 'R1',
      companyName: 'New Company',
      memberType: MemberType.junior,
      writeCompanyDetails: true,
      validityStart: start,
      validityEnd: end,
    ));
    expect(bodies[0]['company_name'], 'Example Company');
    expect(bodies[0]['member_type'], 'SENIOR');
    expect(bodies[1]['company_name'], 'New Company');
    expect(bodies[1]['member_type'], 'JUNIOR');
  });

  test('clear writes null while legacy save omits both keys', () async {
    await save(const SaveMemberParams(
      id: 'member-1',
      name: 'Ali',
      rfidTag: 'R1',
      writeCompanyDetails: true,
      validityStart: start,
      validityEnd: end,
    ));
    await save(const SaveMemberParams(
      id: 'member-1',
      name: 'Ali',
      rfidTag: 'R1',
      validityStart: start,
      validityEnd: end,
    ));
    expect(bodies[0], containsPair('company_name', null));
    expect(bodies[0], containsPair('member_type', null));
    expect(bodies[1].containsKey('company_name'), isFalse);
    expect(bodies[1].containsKey('member_type'), isFalse);
  });
}
