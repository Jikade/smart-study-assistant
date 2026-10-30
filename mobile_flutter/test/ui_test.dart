import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_study_mobile/core/api.dart';
import 'package:smart_study_mobile/core/theme.dart';
import 'package:smart_study_mobile/screens/auth.dart';
import 'package:smart_study_mobile/screens/shell.dart';
import 'package:smart_study_mobile/screens/learning.dart';

class FakeApi extends Api {
  FakeApi() { user = {'full_name': 'Minh Anh', 'email': 'minhanh@example.com'}; }
  final List<Json> reviews = [];
  @override
  Future<dynamic> get(String path) async => path == '/gamification/me' ? {'current_streak': 7, 'xp_total': 1250} : [];
  @override
  Future<dynamic> post(String path, [Json? body]) async {
    reviews.add({'path': path, 'body': body}); return {};
  }
}
void main() {
  testWidgets('home layout fits narrow phones with increased text scale', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: studyTheme(), home: MediaQuery(data: const MediaQueryData(size: Size(320, 700), textScaler: TextScaler.linear(1.3)), child: StudyShell(api: FakeApi()))));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Không gian học tập'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('authentication validates fields before calling API', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(theme: studyTheme(), home: AuthScreen(api: FakeApi())));
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng nhập'));
    await tester.pumpAndSettle();
    expect(find.text('Email không hợp lệ'), findsOneWidget);
    expect(find.text('Nhập mật khẩu'), findsOneWidget);
  });
  testWidgets('flashcard reveals answer and sends the server rating', (tester) async {
    final api = FakeApi();
    await tester.pumpWidget(MaterialApp(theme: studyTheme(), home: ReviewScreen(api: api, cards: [{'id': 12, 'front_text': 'Question', 'back_text': 'Answer'}], title: 'Deck')));
    expect(find.text('Answer'), findsNothing);
    await tester.tap(find.text('Lật thẻ xem đáp án'));
    await tester.pumpAndSettle();
    expect(find.text('Answer'), findsOneWidget);
    await tester.ensureVisible(find.text('Nhớ'));
    await tester.tap(find.text('Nhớ'));
    await tester.pumpAndSettle();
    expect(api.reviews.single['path'], '/flashcards/12/review');
    expect(api.reviews.single['body']['rating'], 2);
    expect(find.text('Hoàn thành buổi ôn tập!'), findsOneWidget);
  });
}
