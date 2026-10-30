import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_study_mobile/core/api.dart';
import 'package:smart_study_mobile/core/theme.dart';
import 'package:smart_study_mobile/screens/advanced.dart';

class RecordingApi extends Api {
  final List<Json> posts = [];
  @override
  Future<dynamic> get(String path) async => path.startsWith('/subjects') ? {'items': [{'id': 1, 'name': 'Toán'}]} : [];
  @override
  Future<dynamic> post(String path, [Json? body]) async { posts.add({'path': path, 'body': body}); return {}; }
}

void main() {
  testWidgets('manual quiz validates, then posts one correct option per question', (tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = RecordingApi();
    await tester.pumpWidget(MaterialApp(theme: studyTheme(), home: ManualQuizScreen(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tạo quiz'));
    await tester.pumpAndSettle();
    expect(api.posts, isEmpty);
    expect(find.text('Không được để trống'), findsWidgets);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Đại số');
    // question text + 4 options sit after the 5 header fields (title, description, duration…)
    final texts = ['Câu 1?', 'A1', 'B1', 'C1', 'D1'];
    final start = tester.widgetList(fields).length - 6; // explanation is last
    for (var i = 0; i < 5; i++) { await tester.enterText(fields.at(start + i), texts[i]); }
    await tester.tap(find.text('Tạo quiz'));
    await tester.pumpAndSettle();
    expect(api.posts.single['path'], '/quizzes');
    final q = (api.posts.single['body']['questions'] as List).single;
    expect((q['options'] as List).where((o) => o['is_correct'] == true).length, 1);
    expect((q['options'] as List).map((o) => o['option_key']), ['A', 'B', 'C', 'D']);
  });
}
