import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smart_study_mobile/core/api.dart';

void main() {
  test('reads both paged and array responses used by the existing backend', () {
    expect(rows({'items': [{'id': 1}], 'total': 1}).single['id'], 1);
    expect(rows([{'id': 2}]).single['id'], 2);
    expect(rows(null), isEmpty);
  });
  test('sends quiz answers using backend question and option identifiers', () async {
    final api = Api(client: MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/v1/quizzes/attempts/7/submit');
      expect(jsonDecode(request.body), {'answers': [{'question_id': 42, 'selected_option_id': 96}]});
      return http.Response('{"correct_count":1,"percentage":"100.00"}', 200);
    }));
    final result = await api.post('/quizzes/attempts/7/submit', {'answers': [{'question_id': 42, 'selected_option_id': 96}]});
    expect(result['correct_count'], 1);
  });
  test('preserves validation details from FastAPI', () async {
    final api = Api(client: MockClient((_) async => http.Response('{"detail":[{"msg":"Too many questions"}]}', 422)));
    await expectLater(api.post('/quizzes/generate-v5'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 422).having((e) => e.message, 'message', 'Too many questions')));
  });
  test('network failure is visible and does not become an empty successful list', () async {
    final api = Api(client: MockClient((_) async => throw http.ClientException('offline')));
    await expectLater(api.get('/documents'), throwsA(isA<ApiException>()));
  });
  test('downloads export bytes and surfaces backend errors', () async {
    final ok = Api(client: MockClient((r) async { expect(r.url.path, '/api/v1/exports/3/download'); return http.Response.bytes([1, 2, 3], 200); }));
    expect(await ok.bytes('/exports/3/download'), [1, 2, 3]);
    final bad = Api(client: MockClient((_) async => http.Response('{"detail":"Export is not ready"}', 409)));
    await expectLater(bad.bytes('/exports/3/download'), throwsA(isA<ApiException>().having((e) => e.status, 'status', 409)));
  });
}
