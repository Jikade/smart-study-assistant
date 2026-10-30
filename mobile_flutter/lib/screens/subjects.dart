import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'library.dart';

class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key, required this.api});
  final Api api;
  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}
class _SubjectsScreenState extends State<SubjectsScreen> {
  int revision = 0;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Môn học')), body: ListView(padding: const EdgeInsets.all(20), children: [const Heading('Học có tổ chức', subtitle: 'Mỗi môn học, một không gian riêng.'), ActionButton(label: 'Thêm môn học', action: () async {
    final body = await fieldsDialog(context, 'Môn học mới', {'name': 'Tên môn học'});
    if (body == null) return;
    await widget.api.post('/subjects', {...body, 'color_hex': '#6654D9'});
    if (mounted) setState(() => revision++);
  }), const SizedBox(height: 20), AsyncView(key: ValueKey(revision), load: () => widget.api.get('/subjects?limit=200'), builder: (data) {
    final list = rows(data);
    return list.isEmpty ? const EmptyState() : Column(children: [for (final item in list) ItemTile(title: '${item['name']}', subtitle: item['description'] as String?, icon: Icons.auto_stories_outlined, onTap: () async { await open(context, SubjectDetail(api: widget.api, subject: item)); if (mounted) setState(() => revision++); })]);
  })]));
}
class SubjectDetail extends StatefulWidget {
  const SubjectDetail({super.key, required this.api, required this.subject});
  final Api api;
  final Json subject;
  @override
  State<SubjectDetail> createState() => _SubjectDetailState();
}
class _SubjectDetailState extends State<SubjectDetail> {
  late Json subject = Map.of(widget.subject);
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text('${subject['name']}')), body: ListView(padding: const EdgeInsets.all(20), children: [
    ItemTile(title: 'Tài liệu môn học', icon: Icons.folder_open, onTap: () => open(context, Scaffold(appBar: AppBar(title: Text('${subject['name']}')), body: ListView(padding: const EdgeInsets.all(20), children: [LibraryScreen(api: widget.api, subjectId: subject['id'] as int)])))),
    const Heading('Mức độ nắm vững', subtitle: 'Kết quả được tính từ lịch sử luyện tập.'),
    AsyncView(load: () => widget.api.get('/analytics/subjects/${subject['id']}/topic-mastery'), builder: (data) {
      final topics = rows(data['topics']);
      return topics.isEmpty ? const EmptyState(title: 'Chưa có dữ liệu tiến độ', message: 'Hãy thêm tài liệu và làm quiz để theo dõi từng chủ đề.', icon: Icons.insights) : Column(children: [for (final t in topics) Padding(padding: const EdgeInsets.only(bottom: 12), child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${t['title']}', style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 12), LinearProgressIndicator(value: ((t['mastery_score'] as num?)?.toDouble() ?? 0).clamp(0, 100) / 100, borderRadius: BorderRadius.circular(8), minHeight: 7), const SizedBox(height: 8), Text('${t['mastery_score']}% • ${t['attempts']} lượt làm', style: const TextStyle(color: muted))])))]);
    }), const SizedBox(height: 24),
    ActionButton(label: 'Đổi tên môn học', icon: Icons.edit_outlined, secondary: true, action: () async { final body = await fieldsDialog(context, 'Sửa môn học', {'name': 'Tên môn học'}, initial: subject); if (body != null) { final result = await widget.api.patch('/subjects/${subject['id']}', body); if (mounted) setState(() => subject = Map<String, dynamic>.from(result as Map)); } }),
    ActionButton(label: 'Xóa môn học', icon: Icons.delete_outline, secondary: true, action: () async { if (!await confirm(context, 'Xóa môn học này? Thao tác có thể ảnh hưởng dữ liệu liên quan.')) return; await widget.api.delete('/subjects/${subject['id']}'); if (context.mounted) Navigator.pop(context); }),
  ]));
}
