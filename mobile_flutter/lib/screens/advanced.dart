import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import '../core/api.dart';
import '../core/tokens.dart';
import '../core/vi.dart';
import '../widgets/common.dart';
import 'library.dart';

/// Các tính năng nâng cao của web được đưa sang mobile: analytics, xuất file,
/// sửa hồ sơ, tạo quiz/flashcard thủ công, xem trước quiz V5.

/// Chọn môn học (tuỳ chọn). Dữ liệu lấy từ backend, không nhập ID thủ công.
class SubjectField extends StatefulWidget {
  const SubjectField({
    super.key,
    required this.api,
    required this.onChanged,
    this.required = false,
    this.value,
    this.none = 'Không gắn môn học',
    this.limit = 100,
  });
  final Api api;
  final ValueChanged<int?> onChanged;
  final bool required;
  final int? value;

  /// Tên của lựa chọn không có môn.
  final String none;
  final int limit;
  @override
  State<SubjectField> createState() => _SubjectFieldState();
}

class _SubjectFieldState extends State<SubjectField> {
  late final Future<dynamic> future = widget.api.get(
    '/subjects?limit=${widget.limit}',
  );
  late int? value = widget.value;

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
        future: future,
        builder: (context, snap) {
          final list = snap.hasData ? rows(snap.data) : <Json>[];
          return DropdownButtonFormField<int?>(
            value: list.any((s) => s['id'] == value) ? value : null,
            isExpanded: true,
            decoration: InputDecoration(
              labelText:
                  widget.required ? 'Môn học' : 'Môn học (không bắt buộc)',
              helperMaxLines: 3,
              helperText: snap.hasError
                  ? 'Chưa tải được danh sách môn. ${serverMessage(snap.error!)}'
                  : snap.hasData && list.isEmpty && widget.required
                      ? 'Bạn chưa có môn học nào. Hãy tạo môn ở mục Môn học trước.'
                      : null,
            ),
            items: [
              if (!widget.required)
                DropdownMenuItem<int?>(value: null, child: Text(widget.none)),
              for (final s in list)
                DropdownMenuItem<int?>(
                  value: s['id'] as int,
                  child: Text('${s['name']}', overflow: TextOverflow.ellipsis),
                ),
            ],
            validator: (v) =>
                widget.required && v == null ? 'Chọn môn học' : null,
            onChanged: (v) {
              setState(() => value = v);
              widget.onChanged(v);
            },
          );
        },
      );
}

EdgeInsets _pagePadding(BuildContext context) => EdgeInsets.fromLTRB(
      20,
      4,
      20,
      MediaQuery.paddingOf(context).bottom + 24,
    );

Widget _lead(BuildContext context, String text) => Text(
      text,
      style: Theme.of(
        context,
      ).textTheme.bodyLarge!.copyWith(color: StudyColors.of(context).inkSoft),
    );

// ---------------------------------------------------------------- Analytics

double _score(Json t) =>
    ((t['mastery_score'] as num?) ?? 0).clamp(0, 100).toDouble();

String _percent(num v) =>
    '${v.toStringAsFixed(1).replaceFirst('.0', '').replaceFirst('.', ',')}%';

/// Câu của máy chủ là tiếng Anh nên dựng lại từ trạng thái,
/// theo recommendReason() trong frontend/src/views.js.
String _reason(Json r) => switch ('${r['status']}') {
      'WEAK' => 'Dưới 60%, nên ôn phần này trước.',
      'DEVELOPING' => 'Đang ở ${_percent(_score(r))}, từ 80% là nắm vững.',
      'NOT_ENOUGH_DATA' => ((r['attempts'] as num?) ?? 0) > 0
          ? 'Mới trả lời ${r['attempts']} lượt, cần thêm để chấm chính xác.'
          : 'Chưa luyện lần nào.',
      _ => 'Nên luyện thêm phần này.',
    };

/// Hiện trước [max] mục, phần còn lại mở bằng "Xem thêm".
class _More extends StatefulWidget {
  const _More(this.items, this.max, this.unit);
  final List<Widget> items;
  final int max;
  final String unit;
  @override
  State<_More> createState() => _MoreState();
}

class _MoreState extends State<_More> {
  bool all = false;
  @override
  Widget build(BuildContext context) {
    final rest = widget.items.length - widget.max;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...all ? widget.items : widget.items.take(widget.max),
        if (rest > 0 && !all)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => setState(() => all = true),
              child: Text('Xem thêm $rest ${widget.unit}'),
            ),
          ),
      ],
    );
  }
}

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
    try {
      return Map<String, dynamic>.from(await widget.api.get(path) as Map);
    } catch (_) {
      return null;
    }
  }

  Future<List<Object?>> _load(int id) async {
    // Mastery là dữ liệu chính (lỗi sẽ hiện); các phần còn lại lỗi độc lập như web.
    final mastery = Map<String, dynamic>.from(
      await widget.api.get('/analytics/subjects/$id/topic-mastery') as Map,
    );
    final rest = await Future.wait([
      _optional('/analytics/subjects/$id/weak-topics'),
      _optional('/analytics/subjects/$id/practice-recommendations'),
      _optional('/analytics/subjects/$id/study-plan?horizon_days=7'),
    ]);
    return [mastery, ...rest];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Phân tích học tập')),
        body: ListView(
          padding: _pagePadding(context),
          children: [
            _lead(
              context,
              'Xem phần nào đã vững, phần nào cần ôn, tính từ các câu quiz bạn đã trả lời.',
            ),
            const SizedBox(height: 20),
            AsyncView(
              load: () => widget.api.get('/subjects?limit=100'),
              builder: (data) {
                final subjects = rows(data);
                if (subjects.isEmpty) {
                  return const EmptyState(
                    title: 'Chưa có môn học nào',
                    message:
                        'Tạo một môn, tải tài liệu lên rồi làm quiz. Kết quả từng chủ đề sẽ hiện ở đây.',
                    icon: Icons.insights_outlined,
                  );
                }
                final id = subjectId ?? subjects.first['id'] as int;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int>(
                      value: id,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Môn học'),
                      items: [
                        for (final s in subjects)
                          DropdownMenuItem(
                            value: s['id'] as int,
                            child: Text(
                              '${s['name']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) => setState(() {
                        subjectId = v;
                        revision++;
                      }),
                    ),
                    const SizedBox(height: 24),
                    AsyncView(
                      key: ValueKey('$id/$revision'),
                      load: () => _load(id),
                      builder: (data) =>
                          _report(context, data as List<Object?>),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      );

  Widget _report(BuildContext context, List<Object?> data) {
    final text = Theme.of(context).textTheme;
    final [mastery, weak, recs, plan] = data.cast<Json?>();
    final topics = rows(mastery!['topics']);
    final done = (mastery['quizzes_completed'] as num?)?.toInt() ?? 0;
    final average = (mastery['average_score'] as num?)?.toDouble() ?? 0;
    final total =
        'Đã làm $done lượt quiz của môn này, điểm trung bình ${_percent(average)}.';
    if (topics.isEmpty) {
      const empty = EmptyState(
        title: 'Môn này chưa có chủ đề nào',
        message:
            'Chủ đề được lấy từ các phần trong tài liệu. Tải tài liệu của môn lên và xử lý xong là có.',
        icon: Icons.insights_outlined,
      );
      return done == 0
          ? empty
          : Column(children: [_lead(context, total), empty]);
    }
    final started = topics.any((t) => ((t['attempts'] as num?) ?? 0) > 0);
    // Phần phụ nào lỗi thì báo ngay tại chỗ của phần đó
    Widget failed(String what) =>
        ErrorNote('Chưa tải được $what. Mở lại trang này để thử lại.');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (done > 0) ...[
          Text('Kết quả cả môn', style: text.headlineSmall),
          const SizedBox(height: 4),
          _lead(
            context,
            started
                ? total
                : '$total Các câu đã làm chưa gắn chủ đề nên sổ bên dưới còn trống.',
          ),
          const SizedBox(height: 20),
        ] else if (!started) ...[
          Text('Chưa có điểm nào cho môn này', style: text.headlineSmall),
          const SizedBox(height: 4),
          _lead(
            context,
            'Làm vài bài quiz của môn này, kết quả từng chủ đề sẽ được ghi vào sổ bên dưới.',
          ),
          const SizedBox(height: 20),
        ],
        _gradebook(context, mastery, topics),
        const SizedBox(height: 24),
        if (started) ...[
          weak == null
              ? failed('danh sách chủ đề yếu')
              : _weakNote(context, rows(weak['topics'])),
          const SizedBox(height: 24),
        ],
        recs == null ? failed('đề xuất luyện tập') : _recommend(context, recs),
        const SizedBox(height: 32),
        Text('Lịch ôn 7 ngày', style: text.headlineMedium),
        const SizedBox(height: 8),
        plan == null ? failed('lịch ôn') : _week(context, plan),
      ],
    );
  }

  /// Sổ điểm: thanh chia tỉ lệ, chú thích, rồi từng chủ đề một dòng.
  Widget _gradebook(BuildContext context, Json mastery, List<Json> topics) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final summary = Map<String, dynamic>.from(mastery['summary'] as Map? ?? {});
    final parts = [
      for (final (key, status) in const [
        ('strong_topics', 'STRONG'),
        ('developing_topics', 'DEVELOPING'),
        ('weak_topics', 'WEAK'),
        ('not_enough_data_topics', 'NOT_ENOUGH_DATA'),
      ])
        (
          (summary[key] as num?)?.toInt() ?? 0,
          labelOf(status),
          _toneColor(c, statusTone(status)),
        ),
    ];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sổ điểm theo chủ đề', style: text.headlineMedium),
          Text(
            '${topics.length} chủ đề',
            style: text.bodyMedium!.copyWith(color: c.inkSoft),
          ),
          const SizedBox(height: 14),
          if (parts.any((p) => p.$1 > 0))
            ExcludeSemantics(
              child: SizedBox(
                height: 14,
                child: Row(
                  spacing: 3,
                  children: [
                    for (final (n, _, color) in parts)
                      if (n > 0)
                        Expanded(
                          flex: n,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: color,
                              borderRadius: StudyRadius.paper,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 18,
            runSpacing: 4,
            children: [
              for (final (n, name, color) in parts)
                MergeSemantics(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: StudyRadius.paper,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text('$n ', style: text.titleSmall),
                      Flexible(child: Text(name, style: text.bodyMedium)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _More([for (final t in topics) _topic(context, t)], 10, 'chủ đề'),
        ],
      ),
    );
  }

  static Color _toneColor(StudyColors c, Tone tone) => switch (tone) {
        Tone.good => c.sage,
        Tone.warn => c.honey,
        Tone.bad => c.brick,
        Tone.idle => c.lineStrong,
      };

  Widget _topic(BuildContext context, Json t) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final attempts = (t['attempts'] as num?)?.toInt() ?? 0;
    final tone = statusTone(t['status']),
        last = dateText(t['last_practiced_at']);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(topicTitle(t['title']), style: text.titleMedium),
              ),
              const SizedBox(width: 12),
              Text(
                attempts > 0 ? _percent(_score(t)) : '—',
                semanticsLabel: attempts > 0 ? null : 'Chưa có điểm',
                style: text.headlineSmall,
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            attempts > 0
                ? 'Đúng ${t['correct_answers']} trên $attempts lượt trả lời${last.isEmpty ? '' : ', gần nhất $last'}'
                : 'Chưa trả lời câu nào',
            style: text.bodyMedium!.copyWith(color: c.inkSoft),
          ),
          if (t['kt_probability'] != null)
            Text(
              'Dự đoán đúng câu tiếp theo ${((t['kt_probability'] as num) * 100).round()}%, độ tin cậy ${const {'LOW': 'thấp', 'MEDIUM': 'trung bình', 'HIGH': 'cao'}[t['kt_confidence']]}',
              style: text.bodyMedium!.copyWith(color: c.inkSoft),
            ),
          const SizedBox(height: 10),
          ExcludeSemantics(
            child: LinearProgressIndicator(
              value: attempts > 0 ? _score(t) / 100 : 0,
              minHeight: 8,
              borderRadius: StudyRadius.pill,
              color: _toneColor(c, tone),
            ),
          ),
          const SizedBox(height: 10),
          StatusBadge(labelOf(t['status']), tone: tone),
        ],
      ),
    );
  }

  /// Tờ note ghi các chủ đề yếu, dán dưới sổ điểm.
  Widget _weakNote(BuildContext context, List<Json> topics) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final calm = topics.isEmpty;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: calm ? c.noteSage : c.notePeach,
        image: grainImage,
        borderRadius: StudyRadius.paper,
        boxShadow: c.paperShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            calm ? 'Không có chủ đề yếu' : '${topics.length} chủ đề yếu',
            style: text.headlineSmall!.copyWith(color: c.noteInk),
          ),
          const SizedBox(height: 6),
          if (calm)
            Text(
              'Chưa có chủ đề nào dưới 60% sau ít nhất hai lượt trả lời.',
              style: text.bodyLarge!.copyWith(color: c.noteInk),
            )
          else
            _More(
              [
                for (final t in topics)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            topicTitle(t['title']),
                            style: text.bodyLarge!.copyWith(color: c.noteInk),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _percent(_score(t)),
                          style: text.titleMedium!.copyWith(color: c.noteInk),
                        ),
                      ],
                    ),
                  ),
              ],
              4,
              'chủ đề',
            ),
        ],
      ),
    );
  }

  Widget _recommend(BuildContext context, Json recs) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final items = rows(recs['recommendations']);
    // Tên chiến lược là thông số nội bộ: chỉ viết thành câu khi nhận ra
    final weakFirst = RegExp(
      r'^WEAK(EST_FIRST| > DEVELOPING)',
    ).hasMatch('${recs['strategy'] ?? ''}');
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Đề xuất luyện tập', style: text.headlineMedium),
          const SizedBox(height: 4),
          if (items.isEmpty)
            _lead(context, 'Mọi chủ đề của môn này đều đã nắm vững.')
          else if (weakFirst)
            _lead(
              context,
              'Phần yếu nhất xếp trước, phần đã nắm vững được bỏ qua.',
            ),
          if (items.isNotEmpty) ...[
            const SizedBox(height: 10),
            _More(
              [
                for (final r in items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(minWidth: 30),
                          child: Text(
                            '${r['rank']}',
                            style: text.headlineSmall!.copyWith(color: c.link),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                topicTitle(r['title']),
                                style: text.titleMedium,
                              ),
                              Text(
                                _reason(r),
                                style: text.bodyMedium!.copyWith(
                                  color: c.inkSoft,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
              5,
              'đề xuất',
            ),
          ],
        ],
      ),
    );
  }

  /// Tờ lịch tuần: cột trái là thứ và ngày, cột phải là các phần cần ôn.
  Widget _week(BuildContext context, Json plan) {
    final c = StudyColors.of(context);
    final days = rows(plan['days']), today = isoDay(DateTime.now());
    if (days.every((d) => rows(d['items']).isEmpty)) {
      return _lead(context, 'Tuần này chưa có phần nào cần ôn.');
    }
    final note = switch (plan['algorithm']) {
      'SSA-REC-WEEK-V1' =>
        'Các phần được đề xuất chia đều trong tuần, phần cần ôn nhất xếp trước.',
      'SPACED_REPETITION_V1' =>
        'Ôn lặp lại ngắt quãng: phần càng vững thì càng lâu mới phải ôn lại.',
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (note != null) _lead(context, note),
        const SizedBox(height: 16),
        Container(
          decoration: paperDecoration(context),
          child: Material(
            type: MaterialType.transparency,
            child: Column(
              children: [
                for (final (i, d) in days.indexed)
                  Container(
                    decoration: BoxDecoration(
                      color: d['date'] == today ? c.noteHoney : null,
                      border: i == 0
                          ? null
                          : Border(top: BorderSide(color: c.line)),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: _weekDay(context, d, d['date'] == today),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _weekDay(BuildContext context, Json d, bool today) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final ink = today ? c.noteInk : c.ink,
        soft = today ? c.noteAccent : c.inkSoft;
    final date = DateTime.tryParse('${d['date']}') ?? DateTime.now();
    final items = rows(d['items']);
    String interval(Object? v) {
      final n = (v as num?)?.toInt() ?? 0;
      return n <= 0 ? '' : ', ôn lại mỗi ${n > 1 ? '$n ' : ''}ngày';
    }

    final head = MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            today ? 'Hôm nay' : weekdayOf(date),
            style: text.titleSmall!.copyWith(color: soft),
          ),
          Text(
            '${date.day}',
            style: text.headlineLarge!.copyWith(color: ink, height: 1.2),
          ),
        ],
      ),
    );
    final list = items.isEmpty
        ? Text(
            'Không có phần cần ôn',
            style: text.bodyMedium!.copyWith(color: soft),
          )
        : _More(
            [
              for (final i in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        topicTitle(i['title']),
                        style: text.titleMedium!.copyWith(color: ink),
                      ),
                      Text(
                        '${labelOf(i['due_status'])}${interval(i['interval_days'])}',
                        style: text.bodyMedium!.copyWith(color: soft),
                      ),
                    ],
                  ),
                ),
            ],
            3,
            'phần',
          );
    // Chữ lớn thì xếp dọc để tên chủ đề không bị ép hẹp
    return MediaQuery.textScalerOf(context).scale(16) > 20
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [head, const SizedBox(height: 8), list],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 78, child: head),
              const SizedBox(width: 12),
              Expanded(child: list),
            ],
          );
  }
}

// ------------------------------------------------------------------ Exports

const _exportKinds = {
  'QUIZ': 'Quiz',
  'FLASHCARD_DECK': 'Bộ thẻ',
  'STUDY_PLAN': 'Kế hoạch học',
};

/// Nội dung tệp theo đúng những gì backend ghi ra, giữ khớp với EXPORT_CONTENT của web.
const _exportContent = {
  'QUIZ':
      'Tệp gồm câu hỏi, các lựa chọn, lời giải thích. Đáp án đúng có dấu * ở cuối.',
  'FLASHCARD_DECK': 'Tệp gồm mặt trước và mặt sau của từng thẻ.',
  'STUDY_PLAN': 'Tệp gồm ngày, tên nhiệm vụ và số phút của từng việc.',
};

(String, Tone) _exportStatus(Object? status) =>
    switch ('$status'.toUpperCase()) {
      'PENDING' => ('Đang chờ', Tone.idle),
      'PROCESSING' => ('Đang tạo tệp', Tone.warn),
      'COMPLETED' => ('Sẵn sàng tải', Tone.good),
      'FAILED' => ('Không tạo được', Tone.bad),
      _ => ('Chưa rõ', Tone.idle),
    };

/// Bản chép của exportErrorText() trong frontend/src/views.js; sửa một bên thì sửa cả bên kia.
String _exportError(Object? raw) {
  final text = '${raw ?? ''}';
  bool has(String pattern) =>
      RegExp(pattern, caseSensitive: false).hasMatch(text);
  if (has('(quiz|deck|plan) not found')) {
    return 'Nội dung gốc không còn nữa nên không xuất được.';
  }
  if (has('font')) {
    return 'Máy chủ chưa cài phông chữ để tạo PDF. Hãy chọn DOCX, hoặc báo người quản trị.';
  }
  return isVietnamese(text)
      ? text
      : 'Không tạo được tệp này. Hãy thử tạo lại, hoặc chọn định dạng khác.';
}

class ExportsScreen extends StatefulWidget {
  const ExportsScreen({super.key, required this.api});
  final Api api;
  @override
  State<ExportsScreen> createState() => _ExportsScreenState();
}

class _ExportsScreenState extends State<ExportsScreen> {
  int revision = 0;

  Future<void> create() async {
    await open<bool>(context, CreateExportScreen(api: widget.api));
    // Tạo hỏng thì backend vẫn lưu một bản ghi lỗi nên lúc nào cũng tải lại
    if (mounted) setState(() => revision++);
  }

  Future<void> download(Json job) async {
    final name =
        '${'${job['resource_type']}'.toLowerCase()}_${job['resource_id']}.${'${job['file_format']}'.toLowerCase()}';
    final data = await widget.api.bytes('/exports/${job['id']}/download');
    final saved = await FilePicker.platform.saveFile(
      dialogTitle: 'Lưu tệp xuất',
      fileName: name,
      bytes: data,
    );
    if (mounted) {
      toast(
        context,
        saved == null ? 'Chưa lưu tệp' : 'Đã lưu $name',
      );
    }
  }

  /// API chỉ trả loại và mã. Tên lấy từ ba danh sách, không tải được thì ghi loại và số.
  Future<List<Object>> _load() async {
    final names = <String, String>{};
    Future<void> keep(String type, String path) async {
      try {
        for (final x in rows(await widget.api.get(path))) {
          names['$type:${x['id']}'] = '${x['title']}';
        }
      } catch (_) {}
    }

    final extra = Future.wait([
      keep('QUIZ', '/quizzes?limit=100'),
      keep('FLASHCARD_DECK', '/flashcards/decks?limit=100'),
      keep('STUDY_PLAN', '/study-plans'),
    ]);
    final jobs = rows(await widget.api.get('/exports'));
    await extra;
    return [jobs, names];
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Xuất tệp')),
        body: ListView(
          padding: _pagePadding(context),
          children: [
            _lead(
              context,
              'Lưu quiz, bộ thẻ hoặc kế hoạch học thành tệp PDF hay DOCX để in hoặc xem ngoại tuyến.',
            ),
            const SizedBox(height: 20),
            ActionButton(
              label: 'Tạo bản xuất mới',
              icon: Icons.add,
              action: create,
            ),
            const SizedBox(height: 28),
            AsyncView(
              key: ValueKey(revision),
              load: _load,
              builder: (data) {
                final [jobs, names] = data as List<Object>;
                final list = jobs as List<Json>;
                if (list.isEmpty) {
                  return const EmptyState(
                    title: 'Khay giấy còn trống',
                    message:
                        'Tạo bản xuất đầu tiên, tệp sẽ nằm ở đây để bạn tải về bất cứ lúc nào.',
                    icon: Icons.inbox_outlined,
                  );
                }
                return _tray(context, list, names as Map<String, String>);
              },
            ),
          ],
        ),
      );

  /// Khay gỗ, mỗi bản xuất là một tờ trong khay.
  Widget _tray(
    BuildContext context,
    List<Json> list,
    Map<String, String> names,
  ) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final failed =
        list.where((j) => '${j['status']}'.toUpperCase() == 'FAILED').length;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: StudyRadius.card,
        boxShadow: c.paperShadow,
      ),
      child: ClipRRect(
        borderRadius: StudyRadius.card,
        child: CustomPaint(
          painter: WoodPainter(c.wood),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final j in list)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _sheet(context, j, names),
                  ),
                Align(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: c.noteCream,
                      borderRadius: StudyRadius.paper,
                    ),
                    child: Text(
                      '${list.length} bản xuất${failed > 0 ? ', $failed không tạo được' : ''}',
                      style: text.titleSmall!.copyWith(color: c.noteInk),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sheet(BuildContext context, Json j, Map<String, String> names) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final kind = _exportKinds[j['resource_type']] ?? 'Nội dung';
    final name = names['${j['resource_type']}:${j['resource_id']}'];
    final format = '${j['file_format']}'.toUpperCase();
    final (status, tone) = _exportStatus(j['status']);
    final when = dateText(j['created_at'], time: true);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        image: grainImage,
        borderRadius: StudyRadius.paper,
        boxShadow: c.lift2,
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FileChip({'file_extension': format}),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name ?? '$kind số ${j['resource_id']}',
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium,
                    ),
                    Text(
                      when.isEmpty
                          ? kind
                          : '${name == null ? 'Tạo' : '$kind, tạo'} lúc $when',
                      style: text.bodyMedium!.copyWith(color: c.inkSoft),
                    ),
                    const SizedBox(height: 8),
                    StatusBadge(status, tone: tone),
                    if (tone == Tone.bad || j['error_message'] != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _exportError(j['error_message']),
                        style: text.bodyMedium!.copyWith(color: c.brickDeep),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (j['status'] == 'COMPLETED' && j['file_url'] != null) ...[
            const SizedBox(height: 12),
            ActionButton(
              label: 'Tải $format',
              icon: Icons.download_rounded,
              secondary: true,
              errorText: (e) => e is UnimplementedError
                  ? 'Trình duyệt chưa lưu được tệp từ ứng dụng này. Hãy dùng bản web, hoặc ứng dụng trên điện thoại.'
                  : serverMessage(e, const {
                      404:
                          'Tệp này không còn trên máy chủ. Hãy tạo lại bản xuất.',
                      409: 'Tệp chưa tạo xong. Chờ một lát rồi thử lại.',
                    }),
              action: () => download(j),
            ),
          ],
        ],
      ),
    );
  }
}

class CreateExportScreen extends StatefulWidget {
  const CreateExportScreen({super.key, required this.api});
  final Api api;
  @override
  State<CreateExportScreen> createState() => _CreateExportScreenState();
}

class _CreateExportScreenState extends State<CreateExportScreen> {
  final form = GlobalKey<FormState>(), errorKey = GlobalKey();
  String? choice; // "TYPE:id"
  String format = 'DOCX';
  String? error;

  Future<List<Json>> _resources() async {
    final r = await Future.wait([
      widget.api.get('/quizzes?limit=100'),
      widget.api.get('/flashcards/decks?limit=100'),
      widget.api.get('/study-plans'),
    ]);
    final items = <Json>[
      for (final (i, type) in _exportKinds.keys.indexed)
        for (final x in rows(r[i]))
          {
            'type': type,
            'id': x['id'],
            'label': '${_exportKinds[type]}: ${x['title']}',
          },
    ];
    // Tên trùng nhau thì thêm số để phân biệt
    final count = <Object?, int>{};
    for (final i in items) {
      count[i['label']] = (count[i['label']] ?? 0) + 1;
    }
    return [
      for (final i in items)
        {
          ...i,
          if (count[i['label']]! > 1) 'label': '${i['label']} (số ${i['id']})',
        },
    ];
  }

  Future<void> _create() async {
    setState(() => error = null);
    if (!checkForm(form)) return;
    final parts = choice!.split(':');
    try {
      await widget.api.post('/exports', {
        'resource_type': parts[0],
        'resource_id': int.parse(parts[1]),
        'file_format': format,
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => error = e is ApiException && e.status == 422
            ? _exportError(e)
            : serverMessage(e),
      );
      showKey(errorKey, alignment: .6);
      return;
    }
    if (mounted) {
      toast(context, 'Đã tạo xong, tệp nằm trên cùng trong khay');
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Tạo bản xuất')),
        body: SingleChildScrollView(
          padding: _pagePadding(context).copyWith(top: 12),
          child: AsyncView(
            load: _resources,
            builder: (data) {
              final items = (data as List).cast<Json>();
              if (items.isEmpty) {
                return const EmptyState(
                  title: 'Chưa có gì để xuất',
                  message:
                      'Hãy tạo một quiz, bộ thẻ hoặc kế hoạch học trước rồi quay lại đây.',
                  icon: Icons.inbox_outlined,
                );
              }
              final c = StudyColors.of(context);
              final text = Theme.of(context).textTheme;
              final note = text.bodyMedium!.copyWith(color: c.inkSoft);
              return Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      value: choice,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Nội dung cần xuất',
                        helperMaxLines: 4,
                        helperText: _exportContent[choice?.split(':').first],
                      ),
                      items: [
                        for (final i in items)
                          DropdownMenuItem(
                            value: '${i['type']}:${i['id']}',
                            child: Text(
                              '${i['label']}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      validator: (v) =>
                          v == null ? 'Chọn nội dung cần xuất' : null,
                      onChanged: (v) => setState(() {
                        choice = v;
                        error = null;
                      }),
                    ),
                    const SizedBox(height: 24),
                    Text('Định dạng', style: text.titleMedium),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'DOCX', label: Text('DOCX')),
                        ButtonSegment(value: 'PDF', label: Text('PDF')),
                      ],
                      selected: {format},
                      onSelectionChanged: (v) =>
                          setState(() => format = v.first),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      format == 'DOCX'
                          ? 'Mở bằng Word, sửa lại được.'
                          : 'Hợp để in và gửi cho người khác.',
                      style: note,
                    ),
                    const SizedBox(height: 24),
                    if (error != null) ...[
                      ErrorNote(error!, key: errorKey),
                      const SizedBox(height: 16),
                    ],
                    ActionButton(
                      label: 'Tạo tệp',
                      icon: Icons.file_download_outlined,
                      action: _create,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      );
}

// ------------------------------------------------------------------ Profile
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key, required this.api});
  final Api api;
  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final form = GlobalKey<FormState>(), errorKey = GlobalKey();
  late final name = TextEditingController(
    text: '${widget.api.user?['full_name'] ?? ''}',
  );
  late final avatar = TextEditingController(
    text: '${widget.api.user?['avatar_url'] ?? ''}',
  );
  late final timezone = TextEditingController(
    text: '${widget.api.user?['timezone'] ?? 'UTC'}',
  );
  late final locale = TextEditingController(
    text: '${widget.api.user?['locale'] ?? 'vi-VN'}',
  );
  bool checked = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    avatar.dispose();
    timezone.dispose();
    locale.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() {
      checked = true;
      error = null;
    });
    if (!checkForm(form)) return;
    String value(TextEditingController c) => c.text.trim();
    try {
      await widget.api.updateProfile({
        'full_name': value(name),
        'avatar_url': value(avatar).isEmpty ? null : value(avatar),
        if (value(timezone).isNotEmpty) 'timezone': value(timezone),
        if (value(locale).isNotEmpty) 'locale': value(locale),
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => error = serverMessage(e, const {
          422: 'Có thông tin chưa hợp lệ. Múi giờ phải viết như Asia/Ho_Chi_Minh.',
        }),
      );
      showKey(errorKey, alignment: .6);
      return;
    }
    if (mounted) {
      toast(context, 'Đã lưu hồ sơ');
      Navigator.pop(context, true);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String hint, {
    int? max,
    TextInputType? type,
    String? placeholder,
    String? Function(String?)? check,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: TextFormField(
          controller: controller,
          maxLength: max,
          buildCounter: lateCounter,
          keyboardType: type,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            labelText: label,
            hintText: placeholder,
            helperText: hint,
            helperMaxLines: 3,
          ),
          validator: check,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Hồ sơ')),
        body: Form(
          key: form,
          autovalidateMode: checked
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: SingleChildScrollView(
            padding: _pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _lead(
                  context,
                  'Tên và ảnh hiện trên thẻ sinh viên. Bài bạn chia sẻ với cộng đồng cũng ghi tên này.',
                ),
                const SizedBox(height: 24),
                _field(
                  name,
                  'Họ và tên',
                  'Ít nhất 2 ký tự.',
                  max: 150,
                  type: TextInputType.name,
                  check: (v) => v == null || v.trim().length < 2
                      ? 'Họ và tên cần ít nhất 2 ký tự'
                      : null,
                ),
                TextFormField(
                  initialValue: '${widget.api.user?['email'] ?? ''}',
                  enabled: false,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    helperText: 'Email dùng để đăng nhập, không đổi được.',
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: 20),
                _field(
                  avatar,
                  'Liên kết ảnh đại diện',
                  'Dán địa chỉ của một ảnh trên mạng. Để trống thì hiện chữ cái đầu của tên.',
                  type: TextInputType.url,
                  placeholder: 'https://...',
                  check: (v) => v == null ||
                          v.trim().isEmpty ||
                          RegExp('^https?://').hasMatch(v.trim())
                      ? null
                      : 'Địa chỉ ảnh phải bắt đầu bằng http:// hoặc https://',
                ),
                _field(timezone, 'Múi giờ', 'Ví dụ: Asia/Ho_Chi_Minh', max: 64),
                _field(locale, 'Ngôn ngữ và vùng', 'Ví dụ: vi-VN', max: 20),
                if (error != null) ...[
                  ErrorNote(error!, key: errorKey),
                  const SizedBox(height: 16),
                ],
                ActionButton(
                  label: 'Lưu thay đổi',
                  icon: Icons.save_outlined,
                  action: _save,
                ),
              ],
            ),
          ),
        ),
      );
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
}) =>
    maxLength != null && currentLength > maxLength * .8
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
) =>
    ConstrainedBox(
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
            422:
                'Có câu hỏi chưa hợp lệ. Mỗi câu cần nội dung, 4 đáp án khác nhau và một đáp án đúng.',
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
                    validator: (v) =>
                        _required(v) ??
                        (q.options
                                .take(i)
                                .any((o) => o.text.trim() == v!.trim())
                            ? 'Trùng với đáp án ở trên'
                            : null),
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
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium!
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
