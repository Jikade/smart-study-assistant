import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../core/tokens.dart';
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
      decoration: InputDecoration(labelText: widget.required ? 'Môn học' : 'Môn học (không bắt buộc)', helperMaxLines: 3, helperText: snap.hasError ? 'Chưa tải được danh sách môn. ${serverMessage(snap.error!)}' : snap.hasData && list.isEmpty && widget.required ? 'Bạn chưa có môn học nào. Hãy tạo môn ở mục Môn học trước.' : null),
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

/// Kiểm tra form, còn lỗi thì cuộn tới ô sai trên cùng. Trả về true nếu hợp lệ.
bool checkForm(GlobalKey<FormState> form) {
  final wrong = form.currentState!.validateGranularly();
  if (wrong.isEmpty) return true;
  double top(FormFieldState<Object?> f) =>
      (f.context.findRenderObject() as RenderBox).localToGlobal(Offset.zero).dy;
  final first = wrong.reduce((a, b) => top(a) <= top(b) ? a : b);
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (first.mounted) _scrollTo(first.context, .15);
  });
  return false;
}

/// Cuộn tới widget mang [key] sau khi màn hình vẽ xong.
void showKey(GlobalKey key, {double alignment = .15}) =>
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = key.currentContext;
      if (context != null && context.mounted) _scrollTo(context, alignment);
    });

void _scrollTo(BuildContext context, double alignment) =>
    Scrollable.ensureVisible(
      context,
      alignment: alignment,
      duration: motion(context, StudyMotion.lift),
      curve: StudyMotion.ease,
    );

/// Bộ đếm ký tự chỉ hiện khi gần chạm giới hạn.
Widget? lateCounter(
  BuildContext context, {
  required int currentLength,
  required bool isFocused,
  required int? maxLength,
}) => maxLength != null && currentLength > maxLength * .8
    ? Text('$currentLength/$maxLength')
    : null;

String? minutesProblem(String? v) {
  if (v == null || v.trim().isEmpty) return null;
  final n = int.tryParse(v.trim());
  return n == null || n < 1 ? 'Nhập số phút từ 1 trở lên, hoặc để trống' : null;
}

String? _required(String? v) =>
    v == null || v.trim().isEmpty ? 'Không được để trống' : null;

/// Ô chọn quyền xem.
class VisibilityField extends StatelessWidget {
  const VisibilityField({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final String value;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    value: value,
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Quyền xem'),
    items: [
      for (final v in const ['PRIVATE', 'UNLISTED', 'PUBLIC'])
        DropdownMenuItem(value: v, child: Text(labelOf(v))),
    ],
    onChanged: (v) => onChanged(v!),
  );
}

/// Khung chung của hai form nhập tay: hỏi lại trước khi bỏ những gì đã nhập.
class _ManualForm extends StatelessWidget {
  const _ManualForm({
    required this.form,
    required this.title,
    required this.dirty,
    required this.checked,
    required this.onEdit,
    required this.children,
  });
  final GlobalKey<FormState> form;
  final String title;
  final bool dirty, checked;
  final VoidCallback onEdit;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !dirty,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      if (await confirm(
            context,
            'Những gì đã nhập sẽ mất.',
            title: 'Thoát mà chưa tạo?',
            ok: 'Thoát, bỏ nội dung',
            cancel: 'Nhập tiếp',
            danger: true,
          ) &&
          context.mounted) {
        Navigator.pop(context);
      }
    },
    child: Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Form(
        key: form,
        onChanged: onEdit,
        autovalidateMode: checked
            ? AutovalidateMode.onUserInteraction
            : AutovalidateMode.disabled,
        // Không dùng ListView: ô đã cuộn khỏi màn hình sẽ không được kiểm tra
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            12,
            20,
            MediaQuery.paddingOf(context).bottom + 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

/// Đầu mỗi tờ câu hỏi hoặc thẻ: số thứ tự và nút xóa.
Widget _draftHead(
  BuildContext context,
  String name,
  String removeTip,
  VoidCallback? onRemove,
) => ConstrainedBox(
  constraints: const BoxConstraints(minHeight: 48),
  child: Row(
    children: [
      Expanded(
        child: Text(name, style: Theme.of(context).textTheme.headlineSmall),
      ),
      if (onRemove != null)
        IconButton(
          tooltip: removeTip,
          color: StudyColors.of(context).brickDeep,
          icon: const Icon(Icons.delete_outline),
          onPressed: onRemove,
        ),
    ],
  ),
);

class _QuestionDraft {
  final text = TextEditingController(), explanation = TextEditingController();
  final options = List.generate(4, (_) => TextEditingController());
  int correct = 0;
  void dispose() {
    text.dispose();
    explanation.dispose();
    for (final o in options) {
      o.dispose();
    }
  }
}

class ManualQuizScreen extends StatefulWidget {
  const ManualQuizScreen({super.key, required this.api});
  final Api api;
  @override
  State<ManualQuizScreen> createState() => _ManualQuizScreenState();
}

class _ManualQuizScreenState extends State<ManualQuizScreen> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(),
      description = TextEditingController(),
      duration = TextEditingController();
  final questions = [_QuestionDraft()];
  String visibility = 'PRIVATE';
  int? subjectId;
  bool dirty = false, checked = false;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    duration.dispose();
    for (final q in questions) {
      q.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    setState(() => checked = true);
    if (!checkForm(form)) return;
    await widget.api.post('/quizzes', {
      'title': title.text.trim(),
      if (description.text.trim().isNotEmpty)
        'description': description.text.trim(),
      'subject_id': subjectId,
      'visibility': visibility,
      if (duration.text.trim().isNotEmpty)
        'duration_minutes': int.parse(duration.text.trim()),
      'document_ids': <int>[],
      'questions': [
        for (final q in questions)
          {
            'question_text': q.text.text.trim(),
            'points': 1,
            if (q.explanation.text.trim().isNotEmpty)
              'explanation': q.explanation.text.trim(),
            'options': [
              for (var i = 0; i < 4; i++)
                {
                  'option_key': 'ABCD'[i],
                  'option_text': q.options[i].text.trim(),
                  'is_correct': q.correct == i,
                  'position': i + 1,
                },
            ],
          },
      ],
    });
    if (mounted) {
      toast(context, 'Đã tạo quiz');
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const gap = SizedBox(height: 16);
    return _ManualForm(
      form: form,
      title: 'Tạo quiz thủ công',
      dirty: dirty,
      checked: checked,
      onEdit: () => setState(() => dirty = true),
      children: [
        TextFormField(
          controller: title,
          maxLength: 300,
          buildCounter: lateCounter,
          decoration: const InputDecoration(labelText: 'Tên quiz'),
          validator: _required,
        ),
        gap,
        TextFormField(
          controller: description,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Mô tả (không bắt buộc)',
          ),
        ),
        gap,
        SubjectField(api: widget.api, onChanged: (v) => subjectId = v),
        gap,
        VisibilityField(
          value: visibility,
          onChanged: (v) => setState(() => visibility = v),
        ),
        gap,
        TextFormField(
          controller: duration,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Thời lượng (phút)',
            helperText: 'Để trống là không giới hạn.',
          ),
          validator: minutesProblem,
        ),
        const SizedBox(height: 28),
        Text('Câu hỏi', style: text.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Bấm vào chữ cái để chọn đáp án đúng.',
          style: text.bodyMedium!.copyWith(
            color: StudyColors.of(context).inkSoft,
          ),
        ),
        const SizedBox(height: 12),
        for (final (i, q) in questions.indexed)
          Padding(
            key: ObjectKey(q),
            padding: const EdgeInsets.only(bottom: 18),
            child: _question(context, q, i),
          ),
        OutlinedButton.icon(
          onPressed: () => setState(() {
            questions.add(_QuestionDraft());
            dirty = true;
          }),
          icon: const Icon(Icons.add),
          label: const Text('Thêm câu hỏi'),
        ),
        const SizedBox(height: 24),
        ActionButton(
          label: 'Tạo quiz',
          icon: Icons.check,
          errorText: (e) => serverMessage(e, const {
            404: 'Môn học này không còn nữa. Hãy chọn môn khác.',
            422: 'Có câu hỏi chưa hợp lệ. Mỗi câu cần nội dung, đủ 4 đáp án và một đáp án đúng.',
          }),
          action: _create,
        ),
      ],
    );
  }

  Widget _question(BuildContext context, _QuestionDraft q, int index) {
    const gap = SizedBox(height: 14);
    return Panel(
      padding: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _draftHead(
            context,
            'Câu ${index + 1}',
            'Xóa câu này',
            questions.length > 1
                ? () => setState(() {
                    questions.remove(q);
                    q.dispose();
                  })
                : null,
          ),
          TextFormField(
            controller: q.text,
            minLines: 2,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Nội dung câu hỏi',
              alignLabelWithHint: true,
            ),
            validator: _required,
          ),
          gap,
          for (var i = 0; i < 4; i++) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _CorrectButton(
                  letter: 'ABCD'[i],
                  selected: q.correct == i,
                  onTap: () => setState(() {
                    q.correct = i;
                    dirty = true;
                  }),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: q.options[i],
                    minLines: 1,
                    maxLines: 4,
                    decoration: InputDecoration(
                      labelText:
                          'Đáp án ${'ABCD'[i]}${q.correct == i ? ' (đúng)' : ''}',
                    ),
                    validator: _required,
                  ),
                ),
              ],
            ),
            gap,
          ],
          TextFormField(
            controller: q.explanation,
            minLines: 1,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Giải thích (không bắt buộc)',
            ),
          ),
        ],
      ),
    );
  }
}

/// Chữ cái đáp án, bấm để đánh dấu là đáp án đúng.
class _CorrectButton extends StatelessWidget {
  const _CorrectButton({
    required this.letter,
    required this.selected,
    required this.onTap,
  });
  final String letter;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: true,
      label: '$letter là đáp án đúng',
      excludeSemantics: true,
      onTap: onTap,
      child: InkResponse(
        radius: 26,
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 52,
          child: Center(
            child: AnimatedContainer(
              duration: motion(context, StudyMotion.fast),
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? c.sageDeep : null,
                shape: BoxShape.circle,
                border: Border.all(
                  width: 1.5,
                  color: selected ? c.sageDeep : c.lineStrong,
                ),
              ),
              child: selected
                  ? Icon(Icons.check_rounded, color: c.surface)
                  : Text(
                      letter,
                      textScaler: MediaQuery.textScalerOf(context)
                          .clamp(maxScaleFactor: 1.3),
                      style: Theme.of(context).textTheme.titleMedium!
                          .copyWith(height: 1.2),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardDraft {
  final front = TextEditingController(),
      back = TextEditingController(),
      hint = TextEditingController();
  void dispose() {
    front.dispose();
    back.dispose();
    hint.dispose();
  }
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
  bool dirty = false, checked = false;

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    for (final c in cards) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _create() async {
    setState(() => checked = true);
    if (!checkForm(form)) return;
    await widget.api.post('/flashcards/decks', {
      'title': title.text.trim(),
      if (description.text.trim().isNotEmpty)
        'description': description.text.trim(),
      'subject_id': subjectId,
      'visibility': visibility,
      'document_ids': <int>[],
      'cards': [
        for (final c in cards)
          {
            'front_text': c.front.text.trim(),
            'back_text': c.back.text.trim(),
            if (c.hint.text.trim().isNotEmpty) 'hint': c.hint.text.trim(),
          },
      ],
    });
    if (mounted) {
      toast(context, 'Đã tạo bộ thẻ');
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const gap = SizedBox(height: 16);
    return _ManualForm(
      form: form,
      title: 'Tạo bộ thẻ thủ công',
      dirty: dirty,
      checked: checked,
      onEdit: () => setState(() => dirty = true),
      children: [
        TextFormField(
          controller: title,
          maxLength: 300,
          buildCounter: lateCounter,
          decoration: const InputDecoration(labelText: 'Tên bộ thẻ'),
          validator: _required,
        ),
        gap,
        TextFormField(
          controller: description,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Mô tả (không bắt buộc)',
          ),
        ),
        gap,
        SubjectField(api: widget.api, onChanged: (v) => subjectId = v),
        gap,
        VisibilityField(
          value: visibility,
          onChanged: (v) => setState(() => visibility = v),
        ),
        const SizedBox(height: 28),
        Text('Thẻ', style: text.headlineMedium),
        const SizedBox(height: 12),
        for (final (i, card) in cards.indexed)
          Padding(
            key: ObjectKey(card),
            padding: const EdgeInsets.only(bottom: 18),
            child: Panel(
              padding: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _draftHead(
                    context,
                    'Thẻ ${i + 1}',
                    'Xóa thẻ này',
                    cards.length > 1
                        ? () => setState(() {
                            cards.remove(card);
                            card.dispose();
                          })
                        : null,
                  ),
                  TextFormField(
                    controller: card.front,
                    minLines: 1,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Mặt trước (câu hỏi)',
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: card.back,
                    minLines: 1,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Mặt sau (đáp án)',
                    ),
                    validator: _required,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: card.hint,
                    decoration: const InputDecoration(
                      labelText: 'Gợi ý (không bắt buộc)',
                    ),
                  ),
                ],
              ),
            ),
          ),
        OutlinedButton.icon(
          onPressed: () => setState(() {
            cards.add(_CardDraft());
            dirty = true;
          }),
          icon: const Icon(Icons.add),
          label: const Text('Thêm thẻ'),
        ),
        const SizedBox(height: 24),
        ActionButton(
          label: 'Tạo bộ thẻ',
          icon: Icons.check,
          errorText: (e) => serverMessage(e, const {
            404: 'Môn học này không còn nữa. Hãy chọn môn khác.',
            422: 'Có thẻ chưa hợp lệ. Mỗi thẻ cần đủ mặt trước và mặt sau.',
          }),
          action: _create,
        ),
      ],
    );
  }
}

// ------------------------------------------------------------- V5 preview
class QuizPreviewScreen extends StatelessWidget {
  const QuizPreviewScreen({super.key, required this.data});
  final Json data;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final questions = rows(data['questions']);
    final soft = text.bodyMedium!.copyWith(color: c.inkSoft);
    return Scaffold(
      appBar: AppBar(title: const Text('Xem trước quiz')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          20,
          8,
          20,
          MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          Wrap(
            children: [
              StatusBadge(
                'Soạn được ${data['generated']} trên ${data['requested']} câu',
                tone: data['exact'] == true ? Tone.good : Tone.warn,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            data['exact'] == true
                ? 'Bản này chưa được lưu. Quay lại và bấm Tạo quiz để lưu, câu hỏi lúc đó có thể khác.'
                : 'Chưa đủ số câu nên chưa tạo được quiz. Quay lại, giảm số câu hoặc chọn thêm tài liệu.',
            style: text.bodyLarge!.copyWith(color: c.inkSoft),
          ),
          const SizedBox(height: 20),
          if (questions.isEmpty)
            const EmptyState(
              title: 'Không soạn được câu hỏi',
              message: 'Thử tài liệu khác có nhiều nội dung hơn.',
              icon: Icons.quiz_outlined,
            ),
          for (final q in questions)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Câu ${q['order']}',
                      style: text.titleSmall!.copyWith(color: c.link),
                    ),
                    const SizedBox(height: 6),
                    Text('${q['stem']}', style: text.titleMedium),
                    const SizedBox(height: 12),
                    _option(context, '${q['correct_answer']}', true),
                    for (final d in q['distractors'] as List? ?? [])
                      _option(context, '$d', false),
                    if ('${q['evidence'] ?? ''}'.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text('Trích từ tài liệu', style: text.titleSmall),
                      const SizedBox(height: 2),
                      Text('${q['evidence']}', style: soft),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _option(BuildContext context, String value, bool correct) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: correct ? c.sageTint : null,
        borderRadius: StudyRadius.control,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Icon(
              correct ? Icons.check_rounded : Icons.circle_outlined,
              size: 18,
              semanticLabel: correct ? 'Đáp án đúng' : 'Đáp án sai',
              color: correct ? c.sageDeep : c.lineStrong,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: text.bodyLarge!.copyWith(
                color: correct ? c.sageDeep : c.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
