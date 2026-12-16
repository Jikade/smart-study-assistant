import 'package:flutter_test/flutter_test.dart';
import 'package:smart_study_mobile/screens/plans.dart';

void main() {
  test('the priority reason is not part of the document name', () {
    String source(String description) =>
        taskSource({'task_type': 'STUDY', 'description': description}, 'Sử');
    expect(source('Tài liệu: lich_su.pdf'), 'lich su');
    expect(
        source(
            'Tài liệu: lich_su.pdf · Ưu tiên 67/100 · dự đoán trả lời đúng 44% · sai 3/4 câu'),
        'lich su');
  });
}
