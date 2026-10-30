import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

/// Các tính năng nâng cao của web được đưa sang mobile: analytics, xuất file,
/// sửa hồ sơ, tạo quiz/flashcard thủ công, xem trước quiz V5.

Color statusColor(String? s) => switch (s) { 'STRONG' || 'READY' || 'COMPLETED' => Colors.teal, 'WEAK' || 'FAILED' => Colors.redAccent, 'DEVELOPING' || 'PROCESSING' => Colors.orange, _ => muted };

/// Chọn môn học (tuỳ chọn). Dữ liệu lấy từ backend, không nhập ID thủ công.
class SubjectField extends StatefulWidget {
  const SubjectField({super.key, required this.api, required this.onChanged, this.required = false, this.value});
  final Api api;
  final ValueChanged<int?> onChanged;
  final bool required;
  final int? value;
  @override
  State<SubjectField> createState() => _SubjectFieldState();
}
class _SubjectFieldState extends State<SubjectField> {
  late final Future<dynamic> future = widget.api.get('/subjects?limit=100');
  late int? value = widget.value;
  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(future: future, builder: (context, snap) {
    final list = snap.hasData ? rows(snap.data) : <Json>[];
    return DropdownButtonFormField<int?>(
      value: list.any((s) => s['id'] == value) ? value : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: widget.required ? 'Môn học' : 'Môn học (tuỳ chọn)', helperText: snap.hasError ? 'Không tải được môn học: ${snap.error}' : null),
      items: [if (!widget.required) const DropdownMenuItem<int?>(value: null, child: Text('Không gắn môn học')), for (final s in list) DropdownMenuItem<int?>(value: s['id'] as int, child: Text('${s['name']}', overflow: TextOverflow.ellipsis))],
      validator: (v) => widget.required && v == null ? 'Chọn môn học' : null,
      onChanged: (v) { setState(() => value = v); widget.onChanged(v); },
    );
  });
}

// ---------------------------------------------------------------- Analytics
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key, required this.api});
  final Api api;
  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}
class _AnalyticsScreenState extends State<AnalyticsScreen> {
  int? subjectId;
  int revision = 0;
  Future<Json?> _optional(String path) async {
    try { return Map<String, dynamic>.from(await widget.api.get(path) as Map); } catch (_) { return null; }
  }
  Future<List<Object?>> _load(int id) async {
    // Mastery là dữ liệu chính (lỗi sẽ hiện); các phần còn lại lỗi độc lập như web.
    final mastery = Map<String, dynamic>.from(await widget.api.get('/analytics/subjects/$id/topic-mastery') as Map);
    final rest = await Future.wait([_optional('/analytics/subjects/$id/weak-topics'), _optional('/analytics/subjects/$id/practice-recommendations'), _optional('/analytics/subjects/$id/study-plan?horizon_days=7')]);
    return [mastery, ...rest];
  }
  Widget _stat(String label, Object? value, Color color) => Expanded(child: Panel(padding: 12, child: Column(children: [Text('${value ?? 0}', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: color)), Text(label, style: const TextStyle(fontSize: 11, color: muted))])));
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Phân tích học tập')), body: ListView(padding: const EdgeInsets.all(20), children: [
    const Heading('Bạn đang nắm vững gì?', subtitle: 'Mức độ nắm vững và đề xuất học tập được chia đều cho 7 ngày.'),
    AsyncView(load: () => widget.api.get('/subjects?limit=100'), builder: (data) {
      final subjects = rows(data);
      if (subjects.isEmpty) return const EmptyState(title: 'Cần ít nhất một môn học', message: 'Tạo môn học và luyện quiz để có dữ liệu phân tích.', icon: Icons.bar_chart_rounded);
      final id = subjectId ?? subjects.first['id'] as int;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<int>(value: id, isExpanded: true, decoration: const InputDecoration(labelText: 'Môn học'), items: [for (final s in subjects) DropdownMenuItem(value: s['id'] as int, child: Text('${s['name']}', overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() { subjectId = v; revision++; })),
        const SizedBox(height: 20),
        AsyncView(key: ValueKey('$id/$revision'), load: () => _load(id), builder: (data) {
          final list = data as List<Object?>;
          final mastery = list[0] as Json, weak = list[1] as Json?, recs = list[2] as Json?, plan = list[3] as Json?;
          final summary = Map<String, dynamic>.from(mastery['summary'] as Map? ?? {});
          final topics = rows(mastery['topics']);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [_stat('Chủ đề', summary['total_topics'], brand), const SizedBox(width: 8), _stat('Yếu', summary['weak_topics'], Colors.redAccent), const SizedBox(width: 8), _stat('Đang tiến bộ', summary['developing_topics'], Colors.orange), const SizedBox(width: 8), _stat('Vững', summary['strong_topics'], Colors.teal)]),
            if (weak == null || recs == null || plan == null) Padding(padding: const EdgeInsets.only(top: 12), child: Text('Một phần phân tích tạm thời không tải được (${[if (weak == null) 'chủ đề yếu', if (recs == null) 'đề xuất', if (plan == null) 'lịch ôn'].join(', ')}). Mức độ nắm vững vẫn hiển thị.', style: const TextStyle(color: Colors.orange))),
            const SizedBox(height: 24), const Heading('Mức độ nắm vững'),
            if (topics.isEmpty) const EmptyState(title: 'Chưa có dữ liệu chủ đề', message: 'Làm quiz để hệ thống đánh giá từng chủ đề.', icon: Icons.insights_outlined),
            for (final t in topics) Padding(padding: const EdgeInsets.only(bottom: 10), child: Panel(padding: 14, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [Expanded(child: Text('${t['title']}', style: const TextStyle(fontWeight: FontWeight.w700))), Chip(label: Text('${t['status']}', style: TextStyle(fontSize: 11, color: statusColor(t['status'] as String?))), visualDensity: VisualDensity.compact)]),
              const SizedBox(height: 8),
              LinearProgressIndicator(value: ((t['mastery_score'] as num?) ?? 0).clamp(0, 100) / 100, minHeight: 8, borderRadius: BorderRadius.circular(8), color: statusColor(t['status'] as String?)),
              const SizedBox(height: 6),
              Text('${t['attempts']} lượt • ${t['correct_answers']} đúng • ${((t['mastery_score'] as num?) ?? 0).toStringAsFixed(1)}%', style: const TextStyle(fontSize: 12, color: muted)),
            ]))),
            const SizedBox(height: 16), Heading('Đề xuất luyện tập', subtitle: '${recs?['strategy'] ?? ''}'),
            if (recs != null && rows(recs['recommendations']).isEmpty) const Text('Chưa có đề xuất.', style: TextStyle(color: muted)),
            for (final r in rows(recs?['recommendations'])) ItemTile(title: '#${r['rank']} ${r['title']}', subtitle: '${r['reason']}', icon: Icons.flag_outlined),
            const SizedBox(height: 16), Heading('Chủ đề cần củng cố', subtitle: '${weak?['count'] ?? 0} chủ đề dưới ngưỡng'),
            for (final t in rows(weak?['topics'])) ItemTile(title: '${t['title']}', subtitle: '${t['attempts']} lượt • ${((t['mastery_score'] as num?) ?? 0).toStringAsFixed(1)}%', icon: Icons.trending_down, color: Colors.redAccent),
            const SizedBox(height: 16), Heading('7 ngày tới', subtitle: '${plan?['scheduled_topics'] ?? 0} đề xuất được chia theo mức độ ưu tiên'),
            if (plan != null && rows(plan['days']).every((d) => rows(d['items']).isEmpty)) const Text('Chưa có đề xuất học tập cho 7 ngày tới.', style: TextStyle(color: muted)),
            for (final d in rows(plan?['days'])) Padding(padding: const EdgeInsets.only(bottom: 10), child: Panel(padding: 14, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${d['date']} • ${d['item_count']} đề xuất', style: const TextStyle(fontWeight: FontWeight.w700, color: brand)),
              if (rows(d['items']).isEmpty) const Text('Không có chủ đề', style: TextStyle(color: muted)),
              for (final i in rows(d['items'])) Padding(padding: const EdgeInsets.only(top: 6), child: Text('#${i['recommendation_rank']} ${i['title']} — ${i['interval_days']} ngày • ${i['due_status']}')),
            ]))),
          ]);
        }),
      ]);
    }),
  ]));
}

// ------------------------------------------------------------------ Exports
class ExportsScreen extends StatefulWidget {
  const ExportsScreen({super.key, required this.api});
  final Api api;
  @override
  State<ExportsScreen> createState() => _ExportsScreenState();
}
class _ExportsScreenState extends State<ExportsScreen> {
  int revision = 0;
  Future<void> create() async {
    final made = await open<bool>(context, CreateExportScreen(api: widget.api));
    if (made == true && mounted) setState(() => revision++);
  }
  Future<void> download(Json job) async {
    final name = '${'${job['resource_type']}'.toLowerCase()}_${job['resource_id']}.${'${job['file_format']}'.toLowerCase()}';
    final data = await widget.api.bytes('/exports/${job['id']}/download');
    final saved = await FilePicker.platform.saveFile(dialogTitle: 'Lưu tệp xuất', fileName: name, bytes: data);
    if (mounted) toast(context, saved == null ? 'Đã huỷ lưu tệp' : 'Đã lưu $name');
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Xuất tệp')), body: ListView(padding: const EdgeInsets.all(20), children: [
    const Heading('Mang nội dung ra ngoài', subtitle: 'Xuất quiz, flashcard hoặc kế hoạch học sang PDF/DOCX.'),
    ActionButton(label: 'Tạo bản xuất mới', icon: Icons.file_download_outlined, action: create), const SizedBox(height: 20),
    AsyncView(key: ValueKey(revision), load: () => widget.api.get('/exports'), builder: (data) {
      final list = rows(data);
      return list.isEmpty ? const EmptyState(title: 'Chưa có bản xuất', message: 'Tạo bản xuất đầu tiên từ quiz, flashcard hoặc kế hoạch.', icon: Icons.description_outlined) : Column(children: [
        for (final j in list) ItemTile(title: '${j['resource_type']} #${j['resource_id']} • ${j['file_format']}', subtitle: '${j['status']}${j['error_message'] != null ? ' — ${j['error_message']}' : ''}', icon: Icons.insert_drive_file_outlined, color: statusColor(j['status'] as String?),
          trailing: j['status'] == 'COMPLETED' && j['file_url'] != null ? IconButton(tooltip: 'Tải xuống', icon: const Icon(Icons.download_rounded), onPressed: () async { try { await download(j); } catch (e) { if (context.mounted) toast(context, e); } }) : null),
      ]);
    }),
  ]));
}
class CreateExportScreen extends StatefulWidget {
  const CreateExportScreen({super.key, required this.api});
  final Api api;
  @override
  State<CreateExportScreen> createState() => _CreateExportScreenState();
}
class _CreateExportScreenState extends State<CreateExportScreen> {
  String? choice; // "TYPE:id"
  String format = 'DOCX';
  Future<List<Json>> _resources() async {
    final r = await Future.wait([widget.api.get('/quizzes?limit=100'), widget.api.get('/flashcards/decks?limit=100'), widget.api.get('/study-plans')]);
    return [
      for (final q in rows(r[0])) {'type': 'QUIZ', 'id': q['id'], 'label': '[Quiz] ${q['title']}'},
      for (final d in rows(r[1])) {'type': 'FLASHCARD_DECK', 'id': d['id'], 'label': '[Flashcard] ${d['title']}'},
      for (final p in rows(r[2])) {'type': 'STUDY_PLAN', 'id': p['id'], 'label': '[Kế hoạch] ${p['title']}'},
    ];
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Tạo bản xuất')), body: ListView(padding: const EdgeInsets.all(20), children: [
    AsyncView(load: _resources, builder: (data) {
      final items = (data as List).cast<Json>();
      if (items.isEmpty) return const EmptyState(title: 'Chưa có nội dung để xuất', message: 'Hãy tạo quiz, flashcard hoặc kế hoạch trước.');
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DropdownButtonFormField<String>(value: choice, isExpanded: true, decoration: const InputDecoration(labelText: 'Nội dung cần xuất'), items: [for (final i in items) DropdownMenuItem(value: '${i['type']}:${i['id']}', child: Text('${i['label']}', overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() => choice = v)),
        const SizedBox(height: 16),
        SegmentedButton<String>(segments: const [ButtonSegment(value: 'DOCX', label: Text('DOCX')), ButtonSegment(value: 'PDF', label: Text('PDF'))], selected: {format}, onSelectionChanged: (v) => setState(() => format = v.first)),
        const SizedBox(height: 24),
        ActionButton(label: 'Xuất tệp', icon: Icons.file_download_outlined, action: () async {
          if (choice == null) throw ApiException('Chọn nội dung cần xuất.');
          final parts = choice!.split(':');
          await widget.api.post('/exports', {'resource_type': parts[0], 'resource_id': int.parse(parts[1]), 'file_format': format});
          if (context.mounted) Navigator.pop(context, true);
        }),
      ]);
    }),
  ]));
}

// ------------------------------------------------------------------ Profile
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.api});
  final Api api;
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}
class _EditProfileScreenState extends State<EditProfileScreen> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: '${widget.api.user?['full_name'] ?? ''}');
  late final avatar = TextEditingController(text: '${widget.api.user?['avatar_url'] ?? ''}');
  late final timezone = TextEditingController(text: '${widget.api.user?['timezone'] ?? 'UTC'}');
  late final locale = TextEditingController(text: '${widget.api.user?['locale'] ?? 'vi-VN'}');
  @override
  void dispose() { name.dispose(); avatar.dispose(); timezone.dispose(); locale.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Hồ sơ')), body: Form(key: form, child: ListView(padding: const EdgeInsets.all(20), children: [
    const Heading('Thông tin cá nhân', subtitle: 'Cập nhật danh tính học tập của bạn.'),
    TextFormField(initialValue: '${widget.api.user?['email'] ?? ''}', enabled: false, decoration: const InputDecoration(labelText: 'Email')), const SizedBox(height: 16),
    TextFormField(controller: name, maxLength: 150, decoration: const InputDecoration(labelText: 'Họ tên'), validator: (v) => v == null || v.trim().length < 2 ? 'Họ tên tối thiểu 2 ký tự' : null),
    TextFormField(controller: avatar, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'Avatar URL', hintText: 'https://...')), const SizedBox(height: 16),
    TextFormField(controller: timezone, maxLength: 64, decoration: const InputDecoration(labelText: 'Múi giờ')),
    TextFormField(controller: locale, maxLength: 20, decoration: const InputDecoration(labelText: 'Ngôn ngữ')), const SizedBox(height: 16),
    ActionButton(label: 'Lưu thay đổi', icon: Icons.save_outlined, action: () async {
      if (!form.currentState!.validate()) return;
      await widget.api.updateProfile({'full_name': name.text.trim(), 'avatar_url': avatar.text.trim().isEmpty ? null : avatar.text.trim(), if (timezone.text.trim().isNotEmpty) 'timezone': timezone.text.trim(), if (locale.text.trim().isNotEmpty) 'locale': locale.text.trim()});
      if (context.mounted) { toast(context, 'Đã lưu hồ sơ'); Navigator.pop(context, true); }
    }),
  ])));
}

// ---------------------------------------------------- Manual quiz / flashcard
const _visibilities = {'PRIVATE': 'Riêng tư', 'UNLISTED': 'Không công khai', 'PUBLIC': 'Công khai'};

class _QuestionDraft {
  final text = TextEditingController(), explanation = TextEditingController();
  final options = List.generate(4, (_) => TextEditingController());
  int correct = 0;
  void dispose() { text.dispose(); explanation.dispose(); for (final o in options) { o.dispose(); } }
}
class ManualQuizScreen extends StatefulWidget {
  const ManualQuizScreen({super.key, required this.api});
  final Api api;
  @override
  State<ManualQuizScreen> createState() => _ManualQuizScreenState();
}
class _ManualQuizScreenState extends State<ManualQuizScreen> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(), description = TextEditingController(), duration = TextEditingController();
  final questions = [_QuestionDraft()];
  String visibility = 'PRIVATE';
  int? subjectId;
  @override
  void dispose() { title.dispose(); description.dispose(); duration.dispose(); for (final q in questions) { q.dispose(); } super.dispose(); }
  String? _required(String? v) => v == null || v.trim().isEmpty ? 'Không được để trống' : null;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Tạo quiz thủ công')), body: Form(key: form, child: ListView(padding: const EdgeInsets.all(20), children: [
    TextFormField(controller: title, maxLength: 300, decoration: const InputDecoration(labelText: 'Tiêu đề'), validator: _required),
    TextFormField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Mô tả (tuỳ chọn)')), const SizedBox(height: 16),
    SubjectField(api: widget.api, onChanged: (v) => subjectId = v), const SizedBox(height: 16),
    DropdownButtonFormField<String>(value: visibility, decoration: const InputDecoration(labelText: 'Quyền xem'), items: [for (final e in _visibilities.entries) DropdownMenuItem(value: e.key, child: Text(e.value))], onChanged: (v) => setState(() => visibility = v!)), const SizedBox(height: 16),
    TextFormField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Thời lượng (phút, tuỳ chọn)'), validator: (v) { if (v == null || v.trim().isEmpty) return null; final n = int.tryParse(v); return n == null || n < 1 ? 'Nhập số phút ≥ 1' : null; }),
    const SizedBox(height: 24), const Heading('Câu hỏi'),
    for (final e in questions.indexed) Padding(padding: const EdgeInsets.only(bottom: 16), child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Text('Câu ${e.$1 + 1}', style: const TextStyle(color: brand, fontWeight: FontWeight.w700)), const Spacer(), if (questions.length > 1) IconButton(tooltip: 'Xoá câu', icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => questions.removeAt(e.$1).dispose()))]),
      TextFormField(controller: e.$2.text, maxLines: 2, decoration: const InputDecoration(labelText: 'Nội dung câu hỏi'), validator: _required),
      for (final i in List.generate(4, (i) => i)) Row(children: [
        Radio<int>(value: i, groupValue: e.$2.correct, onChanged: (v) => setState(() => e.$2.correct = v!)),
        Expanded(child: TextFormField(controller: e.$2.options[i], decoration: InputDecoration(labelText: 'Đáp án ${'ABCD'[i]}${e.$2.correct == i ? ' (đúng)' : ''}'), validator: _required)),
      ]),
      TextFormField(controller: e.$2.explanation, maxLines: 2, decoration: const InputDecoration(labelText: 'Giải thích (tuỳ chọn)')),
    ]))),
    OutlinedButton.icon(onPressed: () => setState(() => questions.add(_QuestionDraft())), icon: const Icon(Icons.add), label: const Text('Thêm câu hỏi')), const SizedBox(height: 20),
    ActionButton(label: 'Tạo quiz', icon: Icons.check, action: () async {
      if (!form.currentState!.validate()) return;
      await widget.api.post('/quizzes', {
        'title': title.text.trim(), if (description.text.trim().isNotEmpty) 'description': description.text.trim(),
        'subject_id': subjectId, 'visibility': visibility,
        if (duration.text.trim().isNotEmpty) 'duration_minutes': int.parse(duration.text.trim()),
        'document_ids': <int>[],
        'questions': [for (final q in questions) {
          'question_text': q.text.text.trim(), 'points': 1,
          if (q.explanation.text.trim().isNotEmpty) 'explanation': q.explanation.text.trim(),
          'options': [for (var i = 0; i < 4; i++) {'option_key': 'ABCD'[i], 'option_text': q.options[i].text.trim(), 'is_correct': q.correct == i, 'position': i + 1}],
        }],
      });
      if (context.mounted) { toast(context, 'Đã tạo quiz'); Navigator.pop(context, true); }
    }),
  ])));
}

class _CardDraft {
  final front = TextEditingController(), back = TextEditingController(), hint = TextEditingController();
  void dispose() { front.dispose(); back.dispose(); hint.dispose(); }
}
class ManualDeckScreen extends StatefulWidget {
  const ManualDeckScreen({super.key, required this.api});
  final Api api;
  @override
  State<ManualDeckScreen> createState() => _ManualDeckScreenState();
}
class _ManualDeckScreenState extends State<ManualDeckScreen> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(), description = TextEditingController();
  final cards = [_CardDraft()];
  String visibility = 'PRIVATE';
  int? subjectId;
  @override
  void dispose() { title.dispose(); description.dispose(); for (final c in cards) { c.dispose(); } super.dispose(); }
  String? _required(String? v) => v == null || v.trim().isEmpty ? 'Không được để trống' : null;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Tạo bộ thẻ thủ công')), body: Form(key: form, child: ListView(padding: const EdgeInsets.all(20), children: [
    TextFormField(controller: title, maxLength: 300, decoration: const InputDecoration(labelText: 'Tiêu đề'), validator: _required),
    TextFormField(controller: description, maxLines: 2, decoration: const InputDecoration(labelText: 'Mô tả (tuỳ chọn)')), const SizedBox(height: 16),
    SubjectField(api: widget.api, onChanged: (v) => subjectId = v), const SizedBox(height: 16),
    DropdownButtonFormField<String>(value: visibility, decoration: const InputDecoration(labelText: 'Quyền xem'), items: [for (final e in _visibilities.entries) DropdownMenuItem(value: e.key, child: Text(e.value))], onChanged: (v) => setState(() => visibility = v!)),
    const SizedBox(height: 24), const Heading('Thẻ'),
    for (final e in cards.indexed) Padding(padding: const EdgeInsets.only(bottom: 16), child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [Text('Thẻ ${e.$1 + 1}', style: const TextStyle(color: brand, fontWeight: FontWeight.w700)), const Spacer(), if (cards.length > 1) IconButton(tooltip: 'Xoá thẻ', icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => cards.removeAt(e.$1).dispose()))]),
      TextFormField(controller: e.$2.front, maxLines: 2, decoration: const InputDecoration(labelText: 'Mặt trước'), validator: _required),
      TextFormField(controller: e.$2.back, maxLines: 2, decoration: const InputDecoration(labelText: 'Mặt sau'), validator: _required),
      TextFormField(controller: e.$2.hint, decoration: const InputDecoration(labelText: 'Gợi ý (tuỳ chọn)')),
    ]))),
    OutlinedButton.icon(onPressed: () => setState(() => cards.add(_CardDraft())), icon: const Icon(Icons.add), label: const Text('Thêm thẻ')), const SizedBox(height: 20),
    ActionButton(label: 'Tạo bộ thẻ', icon: Icons.check, action: () async {
      if (!form.currentState!.validate()) return;
      await widget.api.post('/flashcards/decks', {
        'title': title.text.trim(), if (description.text.trim().isNotEmpty) 'description': description.text.trim(),
        'subject_id': subjectId, 'visibility': visibility, 'document_ids': <int>[],
        'cards': [for (final c in cards) {'front_text': c.front.text.trim(), 'back_text': c.back.text.trim(), if (c.hint.text.trim().isNotEmpty) 'hint': c.hint.text.trim()}],
      });
      if (context.mounted) { toast(context, 'Đã tạo bộ thẻ'); Navigator.pop(context, true); }
    }),
  ])));
}

// ------------------------------------------------------------- V5 preview
class QuizPreviewScreen extends StatelessWidget {
  const QuizPreviewScreen({super.key, required this.data});
  final Json data;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Xem trước quiz V5')), body: ListView(padding: const EdgeInsets.all(20), children: [
    Panel(color: brand.withOpacity(.10), child: Text('Engine ${data['engine_version']} • yêu cầu ${data['requested']} • tạo được ${data['generated']}${data['exact'] == true ? ' (đủ số câu)' : ' (chưa đủ số câu)'}\nKiến thức: ${data['knowledge_count']} • Blueprint: ${data['blueprint_count']}')),
    const SizedBox(height: 8), const Text('Bản xem trước chưa được lưu. Hãy bấm "Tạo nội dung" để lưu quiz.', style: TextStyle(color: muted)), const SizedBox(height: 16),
    if (rows(data['questions']).isEmpty) const EmptyState(title: 'Không tạo được câu hỏi', message: 'Thử tài liệu READY khác hoặc giảm số câu.'),
    for (final q in rows(data['questions'])) Padding(padding: const EdgeInsets.only(bottom: 14), child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${q['order']}. ${q['stem']}', style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 10),
      Text('Đáp án: ${q['correct_answer']}', style: const TextStyle(color: Colors.teal)),
      for (final d in (q['distractors'] as List? ?? [])) Text('• $d'),
      if (q['evidence'] != null) ...[const Divider(), Text('${q['evidence']}', style: const TextStyle(fontSize: 12, color: muted))],
    ]))),
  ]));
}
