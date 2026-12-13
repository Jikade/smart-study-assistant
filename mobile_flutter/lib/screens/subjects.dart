import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/tokens.dart';
import '../widgets/common.dart';
import '../widgets/desk.dart';
import 'library.dart';

String _subjectError(Object e) => serverMessage(e, const {
      404: 'Môn học này không còn nữa. Quay lại danh sách để cập nhật.',
      409: 'Bạn đã có môn học trùng tên này. Hãy đặt tên khác.',
      422: 'Tên môn học chưa hợp lệ. Nhập từ 1 đến 150 ký tự.',
    });

class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key, required this.api});
  final Api api;
  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  int revision = 0;

  Future<void> _create() async {
    final body = await fieldsDialog(
        context, 'Môn học mới', {'name': 'Tên môn học'},
        ok: 'Tạo môn học', maxLength: 150);
    if (body == null) return;
    await widget.api.post('/subjects', {...body, 'color_hex': '#C8643B'});
    if (mounted) setState(() => revision++);
  }

  Future<void> _open(Json item) async {
    await open(context, SubjectDetail(api: widget.api, subject: item));
    if (mounted) setState(() => revision++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Môn học')),
      body: ListView(
          padding: EdgeInsets.fromLTRB(
              20, 4, 20, MediaQuery.paddingOf(context).bottom + 24),
          children: [
            Text('Gom tài liệu, quiz và kế hoạch học theo từng môn.',
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge!
                    .copyWith(color: StudyColors.of(context).inkSoft)),
            const SizedBox(height: 20),
            ActionButton(
                label: 'Thêm môn học',
                action: _create,
                errorText: _subjectError),
            const SizedBox(height: 28),
            AsyncView(
                key: ValueKey(revision),
                load: () => widget.api.get('/subjects?limit=200'),
                builder: (data) {
                  final list = rows(data);
                  if (list.isEmpty) {
                    return const EmptyState(
                        title: 'Chưa có môn học nào',
                        message:
                            'Thêm môn đầu tiên, sau đó gắn tài liệu vào môn đó.');
                  }
                  return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in list)
                          Padding(
                              padding: const EdgeInsets.only(bottom: 26),
                              child: Pressable(
                                  child: _Notebook(item,
                                      onTap: () => _open(item)))),
                      ]);
                }),
          ]));
}

/// Cuốn vở bọc bìa theo màu môn, thông tin nằm trên nhãn vở.
class _Notebook extends StatelessWidget {
  const _Notebook(this.subject, {this.onTap});
  final Json subject;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final description = '${subject['description'] ?? ''}'.trim();
    const shape = BorderRadius.only(
        topLeft: Radius.circular(4),
        bottomLeft: Radius.circular(4),
        topRight: Radius.circular(10),
        bottomRight: Radius.circular(10));
    final label = Padding(
        padding: const EdgeInsets.fromLTRB(40, 20, 18, 20),
        child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: 116),
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
                color: c.surface,
                image: grainImage,
                borderRadius: StudyRadius.paper,
                boxShadow: c.lift1),
            child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                decoration: BoxDecoration(border: Border.all(color: c.line)),
                child: Row(children: [
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text('${subject['name']}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: text.headlineMedium),
                        const SizedBox(height: 4),
                        Text(
                            description.isEmpty
                                ? 'Chưa có mô tả.'
                                : description,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: text.bodyMedium!.copyWith(color: c.inkSoft)),
                      ])),
                  if (onTap != null)
                    Icon(Icons.chevron_right, color: c.inkSoft),
                ]))));
    return DecoratedBox(
        decoration: BoxDecoration(
            borderRadius: shape,
            boxShadow: const [
                  // Mép các trang giấy lộ ra dưới bìa
                  BoxShadow(color: Color(0xFFF3E6D0), offset: Offset(4, 4)),
                  BoxShadow(color: Color(0xFFCDB794), offset: Offset(5, 5)),
                ].reversed.toList() +
                c.paperShadow),
        child: ClipRRect(
            borderRadius: shape,
            child: CustomPaint(
                painter: _CoverPainter(subjectColor(subject['color_hex']),
                    Theme.of(context).brightness == Brightness.dark),
                child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(onTap: onTap, child: label)))));
  }
}

class _CoverPainter extends CustomPainter {
  const _CoverPainter(this.color, this.dark);
  final Color color;
  final bool dark;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    const shade = Color(0xFF2B1C12), shine = Color(0xFFFFF3DC);
    canvas.drawRect(
        r,
        Paint()
          ..color =
              dark ? Color.lerp(color, const Color(0xFF1C130D), .25)! : color);
    canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                shine.withOpacity(dark ? .08 : .2),
                shine.withOpacity(0),
                shade.withOpacity(.16)
              ],
              stops: const [
                0,
                .45,
                1
              ]).createShader(r));
    // Gáy vở và nếp gấp cạnh gáy
    canvas.drawRect(Rect.fromLTWH(0, 0, 20, size.height),
        Paint()..color = shade.withOpacity(.32));
    canvas.drawRect(Rect.fromLTWH(20, 0, 2, size.height),
        Paint()..color = shade.withOpacity(.16));
    canvas.drawRect(
        Rect.fromLTWH(22, 0, 10, size.height),
        Paint()
          ..shader = LinearGradient(
                  colors: [shine.withOpacity(.22), shine.withOpacity(0)])
              .createShader(Rect.fromLTWH(22, 0, 10, size.height)));
  }

  @override
  bool shouldRepaint(_CoverPainter old) =>
      old.color != color || old.dark != dark;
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

  Future<void> _rename() async {
    final body = await fieldsDialog(
        context, 'Đổi tên môn học', {'name': 'Tên môn học'},
        initial: subject, ok: 'Lưu tên', maxLength: 150);
    if (body == null) return;
    final result = await widget.api.patch('/subjects/${subject['id']}', body);
    if (mounted) {
      setState(() => subject = Map<String, dynamic>.from(result as Map));
    }
  }

  Future<void> _delete() async {
    if (!await confirm(context,
        'Tài liệu, quiz, bộ thẻ, trò chuyện và kế hoạch của môn vẫn được giữ, chỉ không còn gắn với môn. Mức nắm vững từng chủ đề sẽ bị xóa. Không thể hoàn tác.',
        title: 'Xóa môn này?',
        ok: 'Xóa môn học',
        cancel: 'Giữ lại',
        danger: true)) {
      return;
    }
    await widget.api.delete('/subjects/${subject['id']}');
    if (mounted) Navigator.pop(context);
  }

  void _documents() => open(
      context,
      Scaffold(
          appBar: AppBar(title: Text('${subject['name']}')),
          body: Builder(
              builder: (context) => ListView(
                      padding: EdgeInsets.fromLTRB(
                          20, 0, 20, MediaQuery.paddingOf(context).bottom + 24),
                      children: [
                        LibraryScreen(
                            api: widget.api, subjectId: subject['id'] as int)
                      ]))));

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết môn học')),
        body: ListView(
            padding: EdgeInsets.fromLTRB(
                20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              Reveal(child: _Notebook(subject)),
              const SizedBox(height: 28),
              ItemTile(
                  title: 'Tài liệu môn học',
                  icon: Icons.folder_open,
                  color: c.clay,
                  onTap: _documents),
              const SizedBox(height: 16),
              Text('Mức độ nắm vững', style: text.headlineMedium),
              const SizedBox(height: 4),
              Text('Tính từ các bài quiz bạn đã làm.',
                  style: text.bodyLarge!.copyWith(color: c.inkSoft)),
              const SizedBox(height: 16),
              AsyncView(
                  load: () => widget.api.get(
                      '/analytics/subjects/${subject['id']}/topic-mastery'),
                  builder: (data) {
                    final topics = rows(data['topics']);
                    if (topics.isEmpty) {
                      return const EmptyState(
                          title: 'Chưa có dữ liệu tiến độ',
                          message:
                              'Thêm tài liệu và làm quiz để theo dõi từng chủ đề.',
                          icon: Icons.insights);
                    }
                    return DecoratedBox(
                        decoration: paperDecoration(context),
                        child: Column(children: [
                          for (final (i, t) in topics.indexed) ...[
                            if (i > 0) Divider(height: 1, color: c.line),
                            _topic(context, t),
                          ]
                        ]));
                  }),
              const SizedBox(height: 28),
              ActionButton(
                  label: 'Đổi tên môn học',
                  icon: Icons.edit_outlined,
                  secondary: true,
                  errorText: _subjectError,
                  action: _rename),
              const SizedBox(height: 10),
              ActionButton(
                  label: 'Xóa môn học',
                  icon: Icons.delete_outline,
                  secondary: true,
                  danger: true,
                  errorText: _subjectError,
                  action: _delete),
            ]));
  }

  Widget _topic(BuildContext context, Json t) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final score = (t['mastery_score'] as num?)?.toDouble();
    final (label, tone, color) = switch (t['status']) {
      'STRONG' => ('Nắm vững', Tone.good, c.sage),
      'DEVELOPING' => ('Đang tiến bộ', Tone.warn, c.honey),
      'WEAK' => ('Cần ôn thêm', Tone.bad, c.brick),
      _ => ('Chưa đủ dữ liệu', Tone.idle, c.lineStrong),
    };
    final percent = score
        ?.toStringAsFixed(score == score.roundToDouble() ? 0 : 1)
        .replaceAll('.', ',');
    return Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(topicTitle(t['title']), style: text.titleMedium),
          const SizedBox(height: 8),
          ExcludeSemantics(
              child: LinearProgressIndicator(
                  value: (score ?? 0).clamp(0, 100) / 100,
                  color: color,
                  borderRadius: StudyRadius.pill,
                  minHeight: 8)),
          const SizedBox(height: 10),
          Wrap(
              spacing: 12,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                StatusBadge(label, tone: tone),
                Text(
                    [
                      if (percent != null) '$percent%',
                      '${t['attempts'] ?? 0} lượt làm',
                    ].join(', '),
                    style: text.bodyMedium!.copyWith(color: c.inkSoft)),
              ]),
        ]));
  }
}
