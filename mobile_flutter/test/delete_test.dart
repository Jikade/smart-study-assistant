import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_study_mobile/core/api.dart';
import 'package:smart_study_mobile/core/theme.dart';
import 'package:smart_study_mobile/screens/chat.dart';
import 'package:smart_study_mobile/screens/extras.dart';
import 'package:smart_study_mobile/screens/learning.dart';
import 'package:smart_study_mobile/screens/plans.dart';
import 'package:smart_study_mobile/screens/shell.dart';

class DeletingApi extends Api {
  DeletingApi() {
    user = {'id': 1, 'full_name': 'Minh Anh', 'email': 'minhanh@example.com'};
  }
  final List<(String, Json?)> deletes = [];
  final plan = {
    'id': 9, 'title': 'Ôn thi', 'status': 'ACTIVE', 'start_date': '2026-12-01',
    'exam_date': '2026-12-31', 'daily_minutes': 30, 'tasks': [],
  };
  @override
  Future<dynamic> get(String path) async => switch (path) {
        '/community/posts' => [
            for (final owner in [1, 2])
              {'post_id': owner, 'owner_id': owner, 'quiz_id': 5, 'title': 'Bài $owner', 'published_at': '2026-12-01T00:00:00Z'}
          ],
        '/study-plans/9' => plan,
        _ => [],
      };
  @override
  Future<dynamic> delete(String path, [Json? body]) async => deletes.add((path, body));
}

Future<void> _show(WidgetTester tester, Widget screen) async {
  tester.view.physicalSize = const Size(400, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
      theme: studyTheme(),
      home: Builder(
          builder: (context) => TextButton(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => screen)),
              child: const Text('mở')))));
  await tester.tap(find.text('mở'));
  await tester.pumpAndSettle();
}

void main() {
  final api = DeletingApi();
  final screens = {
    '/quizzes/5': LearningDetail(api: api, deck: false, item: const {'id': 5, 'owner_id': 1, 'title': 'Quiz', 'status': 'PUBLISHED'}),
    '/flashcards/decks/6': LearningDetail(api: api, deck: true, item: const {'id': 6, 'owner_id': 1, 'title': 'Thẻ'}),
    '/study-plans/9': PlanDetail(api: api, plan: api.plan),
    '/chat/conversations/7': ChatScreen(api: api, conversation: const {'id': 7, 'title': 'Hỏi'}),
  };
  for (final MapEntry(key: path, value: screen) in screens.entries) {
    testWidgets('delete asks first, then removes $path and leaves the screen', (tester) async {
      api.deletes.clear();
      await _show(tester, screen);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Giữ lại'));
      await tester.pumpAndSettle();
      expect(api.deletes, isEmpty);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
      await tester.pumpAndSettle();
      expect(api.deletes.single.$1, path);
      expect(find.text('mở'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('only my own community post can be deleted', (tester) async {
    await _show(tester, CommunityScreen(api: api));
    expect(find.text('Bài 2'), findsOneWidget);
    expect(find.byIcon(Icons.delete_outline), findsOneWidget);
  });

  testWidgets('a quiz of someone else has no delete button', (tester) async {
    await _show(tester, LearningDetail(api: api, deck: false, item: const {'id': 5, 'owner_id': 2, 'title': 'Q'}));
    expect(find.byIcon(Icons.delete_outline), findsNothing);
  });

  testWidgets('deleting the account sends the password unchanged', (tester) async {
    api.deletes.clear();
    FlutterSecureStorage.setMockInitialValues({});
    await _show(tester, Scaffold(body: SingleChildScrollView(child: ProfileScreen(api: api))));
    // The button shows a spinner while the dialogs are open, so pumpAndSettle never ends here.
    await tester.tap(find.text('Xóa tài khoản'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Tiếp tục'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(tester.widget<EditableText>(find.byType(EditableText)).obscureText, isTrue);
    await tester.enterText(find.byType(TextFormField), ' mật khẩu ');
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa tài khoản'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(api.deletes.single.$1, '/users/me');
    expect(api.user, isNull);
    expect(api.deletes.single.$2, {'password': ' mật khẩu '});
  });
}
