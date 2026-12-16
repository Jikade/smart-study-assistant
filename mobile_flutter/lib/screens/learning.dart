import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/tokens.dart';
import '../widgets/common.dart';
import 'library.dart';
import 'advanced.dart';

String _quizTime(Json q) => q['duration_minutes'] == null
    ? 'Không giới hạn'
    : '${q['duration_minutes']} phút';

/// Số theo kiểu Việt Nam, tối đa hai chữ số lẻ: "66.67" thành 66,67, "3.00" thành 3.
String _number(Object? v) => (num.tryParse('$v') ?? 0)
    .toStringAsFixed(2)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceAll('.', ',');

/// Phiếu bài tập đục lỗ: ba lỗ ghim và đường lề đỏ ở mép trái.
class _PunchedSheet extends StatelessWidget {
  const _PunchedSheet({required this.child, this.onTap});
  final Widget child;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return DecoratedBox(
        decoration: paperDecoration(context),
        child: CustomPaint(
            painter: _HolePainter(c.pageDeep, c.brick),
            child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                    borderRadius: StudyRadius.paper,
                    onTap: onTap,
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(50, 18, 16, 14),
                        child: child)))));
  }
}

class _HolePainter extends CustomPainter {
  const _HolePainter(this.hole, this.margin);
  final Color hole, margin;
  @override
  void paint(Canvas canvas, Size size) {
    for (final f in const [1 / 6, .5, 5 / 6]) {
      final p = Offset(19, size.height * f);
      canvas.drawCircle(p, 6.5, Paint()..color = hole);
      canvas.drawCircle(
          p,
          6.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..color = const Color(0xFF543216).withOpacity(.35));
    }
    canvas.drawLine(Offset(38, 0), Offset(38, size.height),
        Paint()..color = margin.withOpacity(.4));
  }

  @override
  bool shouldRepaint(_HolePainter old) =>
      old.hole != hole || old.margin != margin;
}

/// Xấp thẻ: hai thẻ lệch nằm dưới, nội dung ở thẻ trên cùng. [index] đổi màu thẻ.
class _DeckPile extends StatelessWidget {
  const _DeckPile(
      {required this.index,
      required this.top,
      required this.child,
      this.onTap});
  final int index;

  /// Dòng nhỏ phía trên đường kẻ đỏ.
  final Widget top;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    const radius = BorderRadius.all(Radius.circular(9));
    final (front, low) = switch (index % 3) {
      0 => (c.noteHoney, c.noteSage),
      1 => (c.noteSage, c.notePeach),
      _ => (c.notePeach, c.noteSage),
    };
    Widget under(Color color, Offset shift, double angle) => Positioned.fill(
        child: Transform.translate(
            offset: shift,
            child: Transform.rotate(
                angle: angle,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: color,
                        borderRadius: radius,
                        boxShadow: c.lift2)))));
    return Padding(
        padding: const EdgeInsets.only(right: 8, bottom: 10),
        child: Stack(clipBehavior: Clip.none, children: [
          under(low, const Offset(7, 9), .026),
          under(c.noteCream, const Offset(3, 5), .011),
          DecoratedBox(
              decoration: BoxDecoration(
                  color: front,
                  image: grainImage,
                  borderRadius: radius,
                  boxShadow: c.lift1),
              child: Material(
                  type: MaterialType.transparency,
                  child: InkWell(
                      borderRadius: radius,
                      onTap: onTap,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(18, 12, 14, 8),
                                child: top),
                            Container(
                                height: 1,
                                color: const Color(0xFFA54A25).withOpacity(.5)),
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(18, 14, 14, 18),
                                child: child),
                          ])))),
        ]));
  }
}

/// Bốn ô thông tin của phiếu quiz.
class _QuizFacts extends StatelessWidget {
  const _QuizFacts(this.quiz);
  final Json quiz;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    Widget fact(String name, String value) => Expanded(
        child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration:
                BoxDecoration(border: Border(top: BorderSide(color: c.line))),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: text.bodySmall),
              Text(value, style: text.titleSmall),
            ])));
    Widget pair(Widget a, Widget b) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [a, const SizedBox(width: 16), b]);
    return Column(children: [
      pair(fact('Số câu', '${quiz['question_count'] ?? 0}'),
          fact('Độ khó', labelOf(quiz['difficulty']))),
      pair(fact('Thời gian', _quizTime(quiz)),
          fact('Cách tạo', labelOf(quiz['generation_mode']))),
    ]);
  }
}

class LearningScreen extends StatefulWidget {
  const LearningScreen({super.key, required this.api});
  final Api api;
  @override
  State<LearningScreen> createState() => _LearningScreenState();
}

class _LearningScreenState extends State<LearningScreen> {
  bool decks = false;
  int revision = 0;

  Future<void> create() async {
    final result =
        await open<bool>(context, GenerateScreen(api: widget.api, deck: decks));
    if (result == true && mounted) setState(() => revision++);
  }

  Future<void> createManual() async {
    final made = await open<bool>(
        context,
        decks
            ? ManualDeckScreen(api: widget.api)
            : ManualQuizScreen(api: widget.api));
    if (made == true && mounted) setState(() => revision++);
  }

  Future<void> reviewDue() async {
    final data = await widget.api.get('/flashcards/due');
    if (!mounted) return;
    await open(context,
        ReviewScreen(api: widget.api, cards: rows(data), title: 'Thẻ đến hạn'));
    if (mounted) setState(() => revision++);
  }

  Future<void> _open(Json item) async {
    await open(
        context, LearningDetail(api: widget.api, item: item, deck: decks));
    if (mounted) setState(() => revision++);
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Heading('Luyện tập',
            subtitle: decks
                ? 'Ôn đúng lúc sắp quên để nhớ lâu hơn.'
                : 'Tự kiểm tra bằng câu hỏi trắc nghiệm soạn từ tài liệu của bạn.'),
        SegmentedButton<bool>(segments: const [
          ButtonSegment(
              value: false,
              label: Text('Quiz'),
              icon: Icon(Icons.quiz_outlined)),
          ButtonSegment(
              value: true,
              label: Text('Flashcard'),
              icon: Icon(Icons.style_outlined)),
        ], selected: {
          decks
        }, onSelectionChanged: (v) => setState(() => decks = v.first)),
        const SizedBox(height: 20),
        ActionButton(
            label: decks ? 'Tạo bộ thẻ từ tài liệu' : 'Tạo quiz từ tài liệu',
            icon: Icons.auto_awesome,
            action: create),
        const SizedBox(height: 10),
        ActionButton(
            label: decks ? 'Tạo bộ thẻ thủ công' : 'Tạo quiz thủ công',
            icon: Icons.edit_note,
            secondary: true,
            action: createManual),
        if (decks) ...[
          const SizedBox(height: 10),
          ActionButton(
              label: 'Ôn thẻ đến hạn',
              icon: Icons.schedule,
              secondary: true,
              action: reviewDue),
        ],
        const SizedBox(height: 28),
        AsyncView(
            key: ValueKey('$decks/$revision'),
            load: () =>
                widget.api.get(decks ? '/flashcards/decks' : '/quizzes'),
            builder: (data) {
              final list = rows(data);
              if (list.isEmpty) {
                return decks
                    ? const EmptyState(
                        title: 'Chưa có bộ thẻ nào',
                        message:
                            'Để AI soạn thẻ hỏi đáp từ tài liệu của bạn, rồi ôn lại mỗi ngày vài phút.',
                        icon: Icons.style_outlined)
                    : const EmptyState(
                        title: 'Chưa có quiz nào',
                        message:
                            'Để AI soạn từ tài liệu của bạn, hoặc tự nhập câu hỏi.',
                        icon: Icons.quiz_outlined);
              }
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, item) in list.indexed)
                      Padding(
                          padding: EdgeInsets.only(bottom: decks ? 22 : 18),
                          child: Pressable(
                              child: decks
                                  ? _deck(context, item, i)
                                  : _quiz(context, item))),
                  ]);
            }),
      ]);

  Widget _quiz(BuildContext context, Json q) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return _PunchedSheet(
        onTap: () => _open(q),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: StatusBadge(labelOf(q['status']),
                        tone: statusTone(q['status'])))),
            Icon(Icons.chevron_right, color: c.inkSoft),
          ]),
          const SizedBox(height: 8),
          Text('${q['title']}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: text.headlineSmall),
          const SizedBox(height: 12),
          _QuizFacts(q),
        ]));
  }

  Widget _deck(BuildContext context, Json d, int index) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final note = '${d['description'] ?? ''}'.trim();
    return _DeckPile(
        index: index,
        onTap: () => _open(d),
        top: Text(
            '${labelOf(d['generation_mode'])}, ${labelOf(d['visibility']).toLowerCase()}',
            style: text.bodyMedium!.copyWith(color: c.noteInk)),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('${d['title']}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: text.headlineSmall!.copyWith(color: c.noteInk)),
                const SizedBox(height: 4),
                Text(note.isEmpty ? 'Bộ thẻ hỏi đáp' : note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium!.copyWith(color: c.noteInk)),
              ])),
          const SizedBox(width: 8),
          Icon(Icons.chevron_right, color: c.noteAccent),
        ]));
  }
}

class GenerateScreen extends StatefulWidget {
  const GenerateScreen({super.key, required this.api, required this.deck});
  final Api api;
  final bool deck;
  @override
  State<GenerateScreen> createState() => _GenerateScreenState();
}

/// Tên và mô tả từng kiểu tạo, giữ khớp với QUIZ_MODES trong frontend/src/views.js.
const quizModes = {
  'v5': (
    'Bám sát tài liệu (nên dùng)',
    'Lấy câu hỏi thẳng từ nội dung tài liệu, tạo nhanh. Từ 1 đến 5 câu.'
  ),
  'normal': (
    'AI tự soạn',
    'AI đọc tài liệu rồi viết câu hỏi. Chậm hơn, tối đa 50 câu.'
  ),
  'weak': ('Chủ đề yếu', 'Tập trung vào phần bạn hay làm sai.'),
  'adaptive': (
    'Thích ứng',
    'Ưu tiên phần bạn chưa nắm vững qua các lần làm trước.'
  ),
  'due': ('Đến hạn ôn', 'Hỏi lại các phần đã tới lịch ôn hôm nay.'),
};
const quizEndpoints = {
  'v5': '/quizzes/generate-v5',
  'normal': '/quizzes/generate',
  'weak': '/quizzes/generate-weak-topic',
  'adaptive': '/quizzes/generate-adaptive',
  'due': '/quizzes/generate-due'
};
const _families = {
  'general': 'Chung',
  'history': 'Lịch sử',
  'economics': 'Kinh tế',
  'biology': 'Sinh học',
  'physics': 'Vật lý',
  'geography': 'Địa lý',
};

/// Đổi lỗi tạo quiz thành lý do và cách khắc phục, theo quizError() trong frontend/src/app.js.
(String, List<String>) _quizError(Object e, {required bool v5}) {
  final text = '$e', status = e is ApiException ? e.status : null;
  const other = 'Đổi sang kiểu tạo khác, ví dụ Bám sát tài liệu.';
  bool has(String pattern) =>
      RegExp(pattern, caseSensitive: false).hasMatch(text);
  int? field(String name) =>
      int.tryParse(RegExp('$name: (\\d+)').firstMatch(text)?[1] ?? '');

  if (has('INSUFFICIENT_VALIDATED_QUESTIONS')) {
    final made = field('generated') ?? 0, asked = field('requested');
    return (
      made > 0
          ? 'Tài liệu đã chọn chỉ đủ cho $made câu đạt yêu cầu${asked == null ? '' : ', bạn cần $asked câu'}. Quiz chỉ được lưu khi đủ số câu.'
          : 'Tài liệu đã chọn không có đủ nội dung để đặt câu hỏi đạt yêu cầu.',
      [
        made > 0
            ? 'Giảm số câu xuống $made.'
            : 'Chọn tài liệu có nhiều khái niệm, sự kiện hoặc số liệu hơn.',
        'Chọn thêm tài liệu cùng môn.',
        'Tăng số câu tối đa mỗi phần nếu tài liệu ngắn.',
      ]
    );
  }
  if (has('no weak topics')) {
    return (
      'Chưa tìm thấy chủ đề yếu nào trong môn này.',
      [
        'Làm thêm vài quiz của môn để hệ thống biết phần nào bạn hay sai.',
        other
      ]
    );
  }
  if (has('no adaptive practice')) {
    return (
      'Chưa có chủ đề nào cần luyện thêm, các phần đã đo đều đang nắm vững.',
      ['Làm thêm quiz ở phần mới của môn.', other]
    );
  }
  if (has('no spaced-practice')) {
    return (
      'Hôm nay môn này chưa có phần nào tới lịch ôn lại.',
      ['Quay lại vào ngày khác.', other]
    );
  }
  if (has('not accessible|do not belong')) {
    return (
      'Có tài liệu không thuộc môn đã chọn hoặc không còn nữa.',
      ['Chọn lại tài liệu trong đúng môn học.']
    );
  }
  if (status != null &&
      status < 500 &&
      has('ready|no active chunks|no suitable|source chunk|topic sections')) {
    return (
      'Chưa có tài liệu nào sẵn sàng và đủ nội dung để soạn câu hỏi.',
      [
        'Vào tab Tài liệu, bấm Xử lý cho tài liệu chưa sẵn sàng.',
        'Chọn một tài liệu khác có nhiều chữ hơn.'
      ]
    );
  }
  if (has('subject not found')) {
    return ('Môn học đã chọn không còn nữa.', ['Chọn môn khác.']);
  }
  if (status == 503 || has('not configured')) {
    return (
      'Máy chủ chưa cài mô hình AI nên kiểu tạo này chưa dùng được.',
      ['Dùng kiểu Bám sát tài liệu, kiểu này không cần mô hình AI.']
    );
  }
  if (status == 502) {
    return (
      'AI chưa soạn được câu hỏi đạt yêu cầu từ tài liệu này, hoặc máy chủ AI đang quá tải.',
      [
        'Thử lại sau ít phút.',
        'Giảm số câu hoặc chọn tài liệu có nội dung rõ ràng hơn.',
        if (!v5) other
      ]
    );
  }
  if (status == null) {
    return (
      'Không nhận được phản hồi từ máy chủ. Mạng có thể bị ngắt, hoặc AI chạy quá lâu.',
      [
        'Kiểm tra kết nối mạng.',
        'Xem danh sách quiz đã có bài này chưa trước khi thử lại.'
      ]
    );
  }
  if (status == 422) {
    return (
      'Có thông tin trong form chưa hợp lệ.',
      [
        'Số câu phải từ 1 đến ${v5 ? 5 : 50}.',
        'Kiểm tra lại tiêu đề và thời lượng.'
      ]
    );
  }
  return (
    isVietnamese(text) ? text : 'Máy chủ gặp sự cố khi tạo quiz.',
    ['Thử lại sau ít phút.']
  );
}

/// Theo deckError() trong frontend/src/app.js.
String _deckError(Object e, String count) {
  final text = '$e', status = e is ApiException ? e.status : null;
  if (status == null) {
    return 'Không nhận được phản hồi từ máy chủ. Kiểm tra mạng, rồi xem danh sách đã có bộ thẻ này chưa trước khi thử lại.';
  }
  if (status == 502) {
    final made = int.tryParse(
            RegExp(r'produced (\d+) usable').firstMatch(text)?[1] ?? '') ??
        0;
    return made > 0
        ? 'AI mới soạn được $made trên $count thẻ nên bộ thẻ chưa được lưu. Giảm số thẻ xuống $made hoặc chọn thêm tài liệu.'
        : 'AI chưa soạn được thẻ nào dùng được. Thử lại sau ít phút, hoặc chọn tài liệu khác có nội dung rõ ràng hơn.';
  }
  if (RegExp('no ready document', caseSensitive: false).hasMatch(text)) {
    return 'Chưa có tài liệu nào sẵn sàng để soạn thẻ. Vào tab Tài liệu, bấm Xử lý cho tài liệu của bạn trước.';
  }
  return serverMessage(e, const {
    403:
        'Có tài liệu không thuộc môn đã chọn hoặc không còn nữa. Hãy chọn lại tài liệu.',
    404: 'Môn học này không còn nữa. Hãy chọn môn khác.',
    422: 'Có thông tin trong form chưa hợp lệ. Kiểm tra lại tên và số thẻ.',
    503:
        'Máy chủ chưa cài mô hình AI nên chưa tạo được thẻ. Hãy báo người quản trị.',
  });
}

class _GenerateScreenState extends State<GenerateScreen> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController();
  final count = TextEditingController(text: '5');
  final duration = TextEditingController();
  final perSection = TextEditingController(text: '2');
  final errorKey = GlobalKey(), docsKey = GlobalKey();
  List<int> docs = [];
  int? subjectId;
  String mode = 'v5', family = 'general', visibility = 'PRIVATE';

  /// Đã bấm gửi mà còn lỗi: từ đó sửa ô nào thì ô đó tự kiểm tra lại.
  bool checked = false, working = false;
  String? docsError;
  (String, List<String>)? failure;

  bool get v5 => !widget.deck && mode == 'v5';
  bool get needsDocs => !widget.deck && (mode == 'v5' || mode == 'normal');

  /// Chỉ ba kiểu này bắt buộc chọn môn, theo quiz_service.py ở backend.
  bool get needsSubject =>
      !widget.deck && const ['weak', 'adaptive', 'due'].contains(mode);
  int get maxCount => widget.deck
      ? 100
      : v5
          ? 5
          : 50;

  @override
  void dispose() {
    title.dispose();
    count.dispose();
    duration.dispose();
    perSection.dispose();
    super.dispose();
  }

  Json _body() {
    final body = <String, dynamic>{
      'title': title.text.trim(),
      'document_ids': docs,
      'subject_id': subjectId,
    };
    if (widget.deck) return {...body, 'card_count': int.parse(count.text)};
    body['question_count'] = int.parse(count.text);
    if (duration.text.trim().isNotEmpty) {
      body['duration_minutes'] = int.parse(duration.text.trim());
    }
    if (v5) {
      body.addAll({
        'visibility': visibility,
        'subject_family': family,
        'max_per_section': int.parse(perSection.text)
      });
    }
    return body;
  }

  String? Function(String?) _range(int max) => (v) {
        final n = int.tryParse(v?.trim() ?? '');
        return n == null || n < 1 || n > max ? 'Nhập số từ 1 đến $max' : null;
      };

  bool _valid() {
    final missing = needsDocs && docs.isEmpty;
    setState(() {
      checked = true;
      failure = null;
      docsError = missing ? 'Chọn ít nhất một tài liệu đã sẵn sàng' : null;
    });
    final ok = checkForm(form);
    if (ok && missing) showKey(docsKey);
    return ok && !missing;
  }

  /// Chạy một yêu cầu AI, lỗi hiện ngay trong form.
  Future<void> _run(Future<void> Function() job) async {
    final messenger = ScaffoldMessenger.of(context);
    final name = title.text.trim(), isV5 = v5, n = count.text;
    setState(() => working = true);
    try {
      await job();
    } catch (e) {
      final error = widget.deck
          ? (_deckError(e, n), const <String>[])
          : _quizError(e, v5: isV5);
      if (mounted) {
        setState(() => failure = error);
        showKey(errorKey);
      } else {
        messenger.showSnackBar(
            SnackBar(content: Text('Không tạo được $name. ${error.$1}')));
      }
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> _preview() async {
    if (!_valid()) return;
    final b = _body();
    await _run(() async {
      final data = await widget.api.post('/quizzes/generate-v5-preview', {
        'subject_id': b['subject_id'],
        'document_ids': b['document_ids'],
        'question_count': b['question_count'],
        'subject_family': b['subject_family'],
        'max_per_section': b['max_per_section']
      });
      if (!mounted) return;
      setState(() => working = false);
      await open(context,
          QuizPreviewScreen(data: Map<String, dynamic>.from(data as Map)));
    });
  }

  Future<void> _create() async {
    if (!_valid()) return;
    final messenger = ScaffoldMessenger.of(context);
    final body = _body();
    await _run(() async {
      await widget.api.post(
          widget.deck ? '/flashcards/decks/generate' : quizEndpoints[mode]!,
          body);
      if (mounted) {
        Navigator.pop(context, true);
        messenger
            .showSnackBar(SnackBar(content: Text('Đã tạo ${body['title']}')));
      } else {
        messenger.showSnackBar(SnackBar(
            content: Text(
                'Đã tạo ${body['title']}. Kéo danh sách Luyện tập xuống để cập nhật.')));
      }
    });
  }

  Future<void> _pickDocs() async {
    final result =
        await open<List<int>>(context, DocumentPicker(api: widget.api));
    if (result != null && mounted) {
      setState(() {
        docs = result;
        docsError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final soft = text.bodyMedium!.copyWith(color: c.inkSoft);
    const gap = SizedBox(height: 18);
    final number = TextFormField(
        controller: count,
        keyboardType: TextInputType.number,
        decoration: InputDecoration(
            labelText:
                widget.deck ? 'Số thẻ (1–$maxCount)' : 'Số câu (1–$maxCount)'),
        validator: _range(maxCount));
    return Scaffold(
        appBar: AppBar(
            title:
                Text(widget.deck ? 'Tạo bộ thẻ bằng AI' : 'Tạo quiz bằng AI')),
        body: Form(
            key: form,
            autovalidateMode: checked
                ? AutovalidateMode.onUserInteraction
                : AutovalidateMode.disabled,
            // Không dùng ListView: ô đã cuộn khỏi màn hình sẽ không được kiểm tra
            child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                    20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!widget.deck) ...[
                        Text('Kiểu tạo', style: text.titleMedium),
                        const SizedBox(height: 8),
                        for (final e in quizModes.entries)
                          _ModeTile(
                              name: e.value.$1,
                              detail: e.value.$2,
                              selected: mode == e.key,
                              onTap: () {
                                setState(() {
                                  mode = e.key;
                                  docsError = null;
                                  if (v5 &&
                                      (int.tryParse(count.text) ?? 0) > 5) {
                                    count.text = '5';
                                  }
                                });
                                // Điều kiện chọn môn đổi theo kiểu tạo nên kiểm tra lại lỗi đang hiện
                                if (checked) {
                                  WidgetsBinding.instance
                                      .addPostFrameCallback((_) {
                                    if (mounted) form.currentState?.validate();
                                  });
                                }
                              }),
                        const SizedBox(height: 14),
                      ],
                      TextFormField(
                          controller: title,
                          maxLength: 300,
                          buildCounter: lateCounter,
                          decoration: InputDecoration(
                              labelText:
                                  widget.deck ? 'Tên bộ thẻ' : 'Tên quiz'),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Nhập ${widget.deck ? 'tên bộ thẻ' : 'tên quiz'}'
                              : null),
                      gap,
                      SubjectField(
                          api: widget.api,
                          required: needsSubject,
                          onChanged: (v) => setState(() => subjectId = v)),
                      gap,
                      OutlinedButton.icon(
                          key: docsKey,
                          onPressed: _pickDocs,
                          icon: const Icon(Icons.folder_open),
                          label: Text(docs.isEmpty
                              ? 'Chọn tài liệu nguồn'
                              : 'Đã chọn ${docs.length} tài liệu')),
                      const SizedBox(height: 6),
                      Text(
                          docsError ??
                              (docs.isNotEmpty
                                  ? (subjectId == null
                                      ? 'Dùng được tài liệu của mọi môn.'
                                      : 'Tài liệu cần thuộc đúng môn đã chọn.')
                                  : needsDocs
                                      ? (subjectId == null
                                          ? 'Chọn ít nhất một tài liệu, của môn nào cũng được.'
                                          : 'Chọn ít nhất một tài liệu, thuộc đúng môn đã chọn.')
                                      : widget.deck
                                          ? 'Không bắt buộc. Để trống thì AI dùng mọi tài liệu của môn, hoặc của bạn nếu không gắn môn.'
                                          : 'Không bắt buộc. AI tự tìm phần tài liệu phù hợp trong môn.'),
                          style: docsError == null
                              ? soft
                              : soft.copyWith(color: c.brickDeep)),
                      gap,
                      number,
                      if (!widget.deck) ...[
                        gap,
                        TextFormField(
                            controller: duration,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Thời lượng (phút)',
                                helperText: 'Để trống là không giới hạn.'),
                            validator: minutesProblem),
                      ],
                      if (v5) ...[
                        gap,
                        DropdownButtonFormField<String>(
                            value: family,
                            isExpanded: true,
                            decoration:
                                const InputDecoration(labelText: 'Nhóm môn'),
                            items: [
                              for (final e in _families.entries)
                                DropdownMenuItem(
                                    value: e.key, child: Text(e.value))
                            ],
                            onChanged: (v) => setState(() => family = v!)),
                        gap,
                        TextFormField(
                            controller: perSection,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Số câu tối đa mỗi phần (1–50)'),
                            validator: _range(50)),
                        gap,
                        VisibilityField(
                            value: visibility,
                            onChanged: (v) => setState(() => visibility = v)),
                      ],
                      const SizedBox(height: 26),
                      if (failure != null) ...[
                        ErrorNote(failure!.$1, key: errorKey),
                        if (failure!.$2.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text('Bạn có thể thử', style: text.titleMedium),
                          for (final tip in failure!.$2)
                            Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('•  ', style: text.bodyLarge),
                                      Expanded(
                                          child:
                                              Text(tip, style: text.bodyLarge)),
                                    ])),
                        ],
                        const SizedBox(height: 20),
                      ],
                      if (v5) ...[
                        ActionButton(
                            label: 'Xem trước (chưa lưu)',
                            icon: Icons.visibility_outlined,
                            secondary: true,
                            enabled: !working,
                            action: _preview),
                        const SizedBox(height: 10),
                      ],
                      ActionButton(
                          label: widget.deck ? 'Tạo bộ thẻ' : 'Tạo quiz',
                          icon: Icons.auto_awesome,
                          enabled: !working,
                          action: _create),
                      const SizedBox(height: 14),
                      if (working)
                        _WaitNote(widget.deck ? 'soạn thẻ' : 'soạn câu hỏi')
                      else
                        Text(
                            widget.deck
                                ? 'Càng nhiều thẻ, AI soạn càng lâu. Có thể mất vài phút.'
                                : 'AI soạn câu hỏi có thể mất vài phút.',
                            style: soft,
                            textAlign: TextAlign.center),
                    ]))));
  }
}

/// Đếm giây trong lúc AI chạy, để biết màn hình không bị treo.
class _WaitNote extends StatefulWidget {
  const _WaitNote(this.work);
  final String work;
  @override
  State<_WaitNote> createState() => _WaitNoteState();
}

class _WaitNoteState extends State<_WaitNote> {
  final watch = Stopwatch()..start();
  late final Timer timer =
      Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  @override
  void initState() {
    super.initState();
    timer;
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Column(children: [
      Text(
          'AI đang đọc tài liệu và ${widget.work}, có thể mất vài phút. Bạn cứ quay lại làm việc khác, xong sẽ có thông báo.',
          textAlign: TextAlign.center,
          style: text.bodyMedium!.copyWith(color: c.inkMid)),
      const SizedBox(height: 4),
      ExcludeSemantics(
          child: Text('Đã chạy ${watch.elapsed.inSeconds} giây',
              style: text.titleSmall)),
    ]);
  }
}

/// Một kiểu tạo quiz: chấm tròn, tên và mô tả ngắn.
class _ModeTile extends StatelessWidget {
  const _ModeTile(
      {required this.name,
      required this.detail,
      required this.selected,
      required this.onTap});
  final String name, detail;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return _ChoiceBox(
        selected: selected,
        onTap: onTap,
        leading: Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            color: selected ? c.link : c.lineStrong),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: text.titleMedium),
          Text(detail, style: text.bodyMedium!.copyWith(color: c.inkSoft)),
        ]));
  }
}

/// Khung chọn một trong nhiều, cả khung đều chạm được.
class _ChoiceBox extends StatelessWidget {
  const _ChoiceBox(
      {required this.selected,
      required this.onTap,
      required this.leading,
      required this.child});
  final bool selected;
  final VoidCallback? onTap;
  final Widget leading, child;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: MergeSemantics(
            child: Semantics(
                checked: selected,
                inMutuallyExclusiveGroup: true,
                enabled: onTap != null,
                child: AnimatedContainer(
                    duration: motion(context, StudyMotion.fast),
                    constraints: const BoxConstraints(minHeight: 56),
                    decoration: BoxDecoration(
                        color: selected ? c.clayTint : c.surface,
                        borderRadius: StudyRadius.control,
                        border: Border.all(
                            width: 1.5,
                            color: selected ? c.clay : c.lineStrong)),
                    child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                            borderRadius: StudyRadius.control,
                            onTap: onTap,
                            child: Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(12, 10, 14, 10),
                                child: Row(children: [
                                  leading,
                                  const SizedBox(width: 12),
                                  Expanded(child: child),
                                ]))))))));
  }
}

class LearningDetail extends StatelessWidget {
  const LearningDetail(
      {super.key, required this.api, required this.item, required this.deck});
  final Api api;
  final Json item;
  final bool deck;

  Future<void> _start(BuildContext context) async {
    final data = await api.get(
        deck ? '/flashcards/decks/${item['id']}' : '/quizzes/${item['id']}');
    if (!context.mounted) return;
    if (deck) {
      await open(
          context,
          ReviewScreen(
              api: api, cards: rows(data['cards']), title: '${item['title']}'));
    } else {
      final attempt = await api.post('/quizzes/${item['id']}/attempts');
      if (context.mounted) {
        await open(
            context,
            QuizScreen(
                api: api,
                attempt: Map<String, dynamic>.from(attempt as Map),
                title: '${item['title']}'));
      }
    }
  }

  Future<void> _publish(BuildContext context) async {
    await api.post('/quizzes/${item['id']}/publish');
    if (context.mounted) {
      toast(context, 'Đã xuất bản quiz');
      Navigator.pop(context);
    }
  }

  Future<void> _share(BuildContext context) async {
    final what = deck ? 'bộ thẻ' : 'quiz';
    if (!await confirm(context,
        'Ai cũng xem và sao chép được ${deck ? 'bộ thẻ' : 'quiz'} này. Quyền xem sẽ đổi thành công khai.',
        title: 'Chia sẻ $what lên Cộng đồng?', ok: 'Chia sẻ')) {
      return;
    }
    await api.post('/community/posts', {
      if (deck) 'flashcard_deck_id': item['id'] else 'quiz_id': item['id'],
      'title': item['title']
    });
    if (context.mounted) toast(context, 'Đã chia sẻ lên cộng đồng');
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final note = '${item['description'] ?? ''}'.trim();
    final gone = deck
        ? 'Bộ thẻ này không còn nữa. Quay lại danh sách để cập nhật.'
        : 'Quiz này không còn nữa. Quay lại danh sách để cập nhật.';
    return Scaffold(
        appBar: AppBar(
            title: Text(deck ? 'Chi tiết bộ thẻ' : 'Chi tiết quiz'),
            actions: [
              if (item['owner_id'] == api.user?['id'])
                DeleteButton(
                    api: api,
                    path: deck
                        ? '/flashcards/decks/${item['id']}'
                        : '/quizzes/${item['id']}',
                    noun: deck ? 'bộ thẻ' : 'quiz',
                    effect: deck
                        ? 'Mọi thẻ, lịch ôn và bài chia sẻ của bộ này cũng bị xóa.'
                        : 'Câu hỏi, các lần làm bài và bài chia sẻ của quiz này cũng bị xóa.',
                    onDone: () => Navigator.pop(context)),
            ]),
        body: ListView(
            padding: EdgeInsets.fromLTRB(
                20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              Reveal(
                  child: deck
                      ? _DeckPile(
                          index: 0,
                          top: Text(
                              '${labelOf(item['generation_mode'])}, ${labelOf(item['visibility']).toLowerCase()}',
                              style:
                                  text.bodyMedium!.copyWith(color: c.noteInk)),
                          child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 120),
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${item['title']}',
                                        style: text.headlineMedium!
                                            .copyWith(color: c.noteInk)),
                                    const SizedBox(height: 8),
                                    Text(note.isEmpty ? 'Bộ thẻ hỏi đáp' : note,
                                        style: text.bodyLarge!
                                            .copyWith(color: c.noteInk)),
                                  ])))
                      : _PunchedSheet(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                              StatusBadge(labelOf(item['status']),
                                  tone: statusTone(item['status'])),
                              const SizedBox(height: 12),
                              Text('${item['title']}',
                                  style: text.headlineMedium),
                              if (note.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(note,
                                    style: text.bodyLarge!
                                        .copyWith(color: c.inkSoft)),
                              ],
                              const SizedBox(height: 16),
                              _QuizFacts(item),
                            ]))),
              const SizedBox(height: 14),
              Text(
                  deck
                      ? 'Tự trả lời rồi lật thẻ và chấm mức nhớ. Thẻ nhớ tốt sẽ lâu mới quay lại.'
                      : 'Mỗi lúc một câu, chọn lại được cho tới khi nộp bài.',
                  style: text.bodyMedium!.copyWith(color: c.inkSoft)),
              const SizedBox(height: 24),
              ActionButton(
                  label: deck ? 'Bắt đầu ôn' : 'Bắt đầu làm',
                  icon: Icons.play_arrow_rounded,
                  errorText: (e) => serverMessage(e, {404: gone}),
                  action: () => _start(context)),
              if (!deck && item['status'] != 'PUBLISHED') ...[
                const SizedBox(height: 10),
                ActionButton(
                    label: 'Xuất bản quiz',
                    icon: Icons.publish,
                    secondary: true,
                    errorText: (e) => serverMessage(e, {
                          400:
                              'Chưa xuất bản được. Quiz cần ít nhất một câu, mỗi câu đủ 4 đáp án và một đáp án đúng.',
                          404: gone,
                        }),
                    action: () => _publish(context)),
              ],
              const SizedBox(height: 10),
              ActionButton(
                  label: 'Chia sẻ lên cộng đồng',
                  icon: Icons.people_outline,
                  secondary: true,
                  errorText: (e) => serverMessage(e, {
                        400:
                            'Quiz này chưa có câu hỏi nên chưa chia sẻ được.',
                        404: gone,
                      }),
                  action: () => _share(context)),
            ]));
  }
}

/// Trạng thái một câu trên dải số.
enum _Mark { open, done, correct, wrong, blank }

/// Dải số câu, tự cuộn để câu đang xem luôn nằm trong tầm nhìn.
class _NumberStrip extends StatefulWidget {
  const _NumberStrip(
      {required this.marks, required this.onTap, this.current = -1});
  final List<_Mark> marks;
  final ValueChanged<int> onTap;
  final int current;
  @override
  State<_NumberStrip> createState() => _NumberStripState();
}

class _NumberStripState extends State<_NumberStrip> {
  static const cell = 50.0;
  final scroll = ScrollController();

  @override
  void didUpdateWidget(_NumberStrip old) {
    super.didUpdateWidget(old);
    if (old.current == widget.current || !scroll.hasClients) return;
    final at = scroll.position;
    final target = (widget.current * cell + cell / 2 - at.viewportDimension / 2)
        .clamp(0.0, at.maxScrollExtent);
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(target);
    } else {
      scroll.animateTo(target,
          duration: StudyMotion.base, curve: StudyMotion.ease);
    }
  }

  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return SizedBox(
        height: cell,
        child: ListView.builder(
            controller: scroll,
            scrollDirection: Axis.horizontal,
            itemExtent: cell,
            itemCount: widget.marks.length,
            itemBuilder: (context, i) {
              final (back, ink, edge, name) = switch (widget.marks[i]) {
                _Mark.open => (
                    Colors.transparent,
                    c.ink,
                    c.lineStrong,
                    'chưa trả lời'
                  ),
                _Mark.done => (c.inkMid, c.surface, c.inkMid, 'đã trả lời'),
                _Mark.correct => (c.sageTint, c.sageDeep, c.sageDeep, 'đúng'),
                _Mark.wrong => (c.brickTint, c.brickDeep, c.brickDeep, 'sai'),
                _Mark.blank => (
                    Colors.transparent,
                    c.inkSoft,
                    c.lineStrong,
                    'bỏ trống'
                  ),
              };
              final on = i == widget.current;
              return Semantics(
                  button: true,
                  selected: on,
                  label: 'Câu ${i + 1}, $name',
                  excludeSemantics: true,
                  onTap: () => widget.onTap(i),
                  child: InkResponse(
                      radius: 24,
                      onTap: () => widget.onTap(i),
                      child: Center(
                          child: Container(
                              width: 46,
                              height: 46,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      width: 2,
                                      color: on ? c.clay : Colors.transparent)),
                              child: Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                      color: back,
                                      shape: BoxShape.circle,
                                      border:
                                          Border.all(width: 1.5, color: edge)),
                                  child: Text('${i + 1}',
                                      textScaler:
                                          MediaQuery.textScalerOf(context)
                                              .clamp(maxScaleFactor: 1.3),
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall!
                                          .copyWith(
                                              color: ink, height: 1.2)))))));
            }));
  }
}

class QuizScreen extends StatefulWidget {
  const QuizScreen(
      {super.key,
      required this.api,
      required this.attempt,
      required this.title});
  final Api api;
  final Json attempt;
  final String title;
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  late final List<Json> questions = rows(widget.attempt['questions']);
  final Map<int, int> answers = {};
  final scroll = ScrollController();
  int index = 0;
  bool busy = false, submitted = false;
  String? error;
  Json? result;
  Timer? timer;
  DateTime? deadline;
  Duration? remaining;

  @override
  void initState() {
    super.initState();
    final minutes = widget.attempt['duration_minutes'] as int?;
    if (minutes != null) {
      // Lượt làm vừa được tạo. Tính theo giờ máy để đồng hồ không lệch với máy chủ
      deadline = DateTime.now().add(Duration(minutes: minutes));
      tick();
      timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
  }

  void tick() {
    if (!mounted || result != null) return;
    final d = deadline!.difference(DateTime.now());
    setState(() => remaining = d.isNegative ? Duration.zero : d);
    if (d <= Duration.zero) {
      timer?.cancel();
      submit();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    scroll.dispose();
    super.dispose();
  }

  void go(int i) {
    setState(() => index = i);
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  Future<void> submit() async {
    if (busy) return;
    if (!submitted && remaining != Duration.zero) {
      final blank = questions.length - answers.length;
      final ok = await confirm(
          context,
          blank > 0
              ? 'Câu bỏ trống không được điểm. Nộp rồi thì không sửa được nữa.'
              : 'Bạn đã trả lời đủ ${questions.length} câu. Nộp rồi thì không sửa được nữa.',
          title: blank > 0 ? 'Còn $blank câu chưa trả lời' : 'Nộp bài?',
          ok: blank > 0 ? 'Nộp luôn' : 'Nộp bài',
          cancel: 'Làm tiếp');
      // Hết giờ trong lúc đang hỏi thì bài đã tự nộp
      if (!mounted || busy || submitted) return;
      if (!ok) {
        if (blank > 0) {
          go(questions.indexWhere((q) => !answers.containsKey(q['id'])));
        }
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    final path = '/quizzes/attempts/${widget.attempt['attempt_id']}';
    try {
      if (!submitted) {
        try {
          await widget.api.post('$path/submit', {
            'answers': [
              for (final q in questions)
                {'question_id': q['id'], 'selected_option_id': answers[q['id']]}
            ]
          });
          submitted = true;
        } on ApiException catch (e) {
          // 409: bài đã nộp ở lần trước, chỉ cần lấy lại kết quả
          if (e.status != 409) rethrow;
          submitted = true;
        }
      }
      final data = await widget.api.get('$path/result');
      timer?.cancel();
      if (mounted) {
        setState(() => result = Map<String, dynamic>.from(data as Map));
      }
    } catch (e) {
      if (mounted) {
        final why =
            serverMessage(e, const {404: 'Không tìm thấy lượt làm bài này.'});
        final late = e is ApiException && e.status == 410;
        setState(() => error = submitted
            ? 'Bài đã nộp nhưng chưa lấy được kết quả. $why'
            : late
                ? 'Bài nộp trễ quá lâu nên không được chấm. Thoát rồi mở quiz để làm lại.'
                : '$why Các câu bạn chọn vẫn còn, bấm Nộp bài để thử lại.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> leave() async {
    if (busy) return;
    if (await confirm(context, 'Các câu đã chọn sẽ mất và bài không được chấm.',
            title: 'Thoát bài làm?',
            ok: 'Thoát, bỏ bài này',
            cancel: 'Làm tiếp',
            danger: true) &&
        mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (result != null) return _QuizResult(widget.api, result!);
    if (questions.isEmpty) {
      return Scaffold(
          appBar: AppBar(title: Text(widget.title)),
          body: const EmptyState(
              title: 'Quiz này chưa có câu hỏi',
              message: 'Chưa có câu nào nên chưa làm được.',
              icon: Icons.quiz_outlined));
    }
    return PopScope(
        canPop: submitted && !busy,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) leave();
        },
        child: Scaffold(
            appBar: AppBar(title: Text(widget.title)),
            body: Column(children: [
              _head(context),
              Expanded(
                  child: SingleChildScrollView(
                      controller: scroll,
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      child: KeyedSubtree(
                          key: ValueKey(index), child: _question(context)))),
            ]),
            bottomNavigationBar: _foot(context)));
  }

  Widget _head(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final left = remaining, low = left != null && left.inSeconds < 60;
    final seconds = left?.inSeconds ?? 0;
    return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
                child: Text(
                    '${answers.length} trên ${questions.length} câu đã trả lời',
                    style: text.bodyMedium!.copyWith(color: c.inkMid))),
            const SizedBox(width: 8),
            Container(
                padding:
                    EdgeInsets.symmetric(horizontal: low ? 10 : 0, vertical: 3),
                decoration: BoxDecoration(
                    color: low ? c.brickTint : null,
                    borderRadius: StudyRadius.pill),
                child: left == null
                    ? Text('Không giới hạn',
                        style: text.bodyMedium!.copyWith(color: c.inkMid))
                    : Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.schedule_rounded,
                            size: 18, color: low ? c.brickDeep : c.inkMid),
                        const SizedBox(width: 6),
                        Text(
                            seconds == 0
                                ? 'Hết giờ'
                                : '${seconds ~/ 60}:${'${seconds % 60}'.padLeft(2, '0')}',
                            semanticsLabel: seconds == 0
                                ? 'Hết giờ'
                                : 'Còn ${seconds ~/ 60} phút ${seconds % 60} giây',
                            style: text.titleSmall!.copyWith(
                                color: low ? c.brickDeep : c.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures()
                                ])),
                      ])),
          ]),
          const SizedBox(height: 8),
          _ProgressBar(answers.length / questions.length),
          const SizedBox(height: 8),
          _NumberStrip(current: index, onTap: go, marks: [
            for (final q in questions)
              answers.containsKey(q['id']) ? _Mark.done : _Mark.open
          ]),
        ]));
  }

  Widget _question(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final q = questions[index], chosen = answers[q['id']];
    final expired = remaining == Duration.zero;
    final locked = busy || submitted || expired;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (expired && !submitted) ...[
        const ErrorNote('Đã hết giờ. Bài được nộp tự động.'),
        const SizedBox(height: 14),
      ],
      Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Câu ${index + 1} trên ${questions.length}',
            style: text.titleSmall!.copyWith(color: c.link)),
        const SizedBox(height: 8),
        Text('${q['question_text']}', style: text.titleLarge),
        const SizedBox(height: 18),
        for (final o in rows(q['options']))
          _ChoiceBox(
              selected: chosen == o['id'],
              onTap: locked
                  ? null
                  : () =>
                      setState(() => answers[q['id'] as int] = o['id'] as int),
              leading: _Letter('${o['option_key']}',
                  back: chosen == o['id'] ? c.primary : null,
                  ink: chosen == o['id'] ? c.onPrimary : c.ink,
                  edge: chosen == o['id'] ? c.primary : c.lineStrong),
              child: Text('${o['option_text']}', style: text.bodyLarge)),
      ])),
    ]);
  }

  Widget _foot(BuildContext context) {
    final c = StudyColors.of(context);
    final last = index == questions.length - 1;
    // Còn câu để làm thì "Câu tiếp" là nút nổi, tới cuối hoặc làm đủ thì tới lượt "Nộp bài"
    final finish = last ||
        submitted ||
        answers.length == questions.length ||
        remaining == Duration.zero;
    const tight = EdgeInsets.symmetric(horizontal: 8, vertical: 8);
    Widget button(String label, bool strong, VoidCallback? action) => Expanded(
        child: strong
            ? FilledButton(
                style: FilledButton.styleFrom(padding: tight),
                onPressed: action,
                child: Text(label, textAlign: TextAlign.center))
            : OutlinedButton(
                style: OutlinedButton.styleFrom(padding: tight),
                onPressed: action,
                child: Text(label, textAlign: TextAlign.center)));
    return DecoratedBox(
        decoration: BoxDecoration(
            color: c.surface, border: Border(top: BorderSide(color: c.line))),
        child: SafeArea(
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (error != null) ...[
                    ErrorNote(error!),
                    const SizedBox(height: 10),
                  ],
                  Row(children: [
                    IconButton.outlined(
                        tooltip: 'Câu trước',
                        style: IconButton.styleFrom(
                            minimumSize: const Size(52, 52),
                            side: BorderSide(
                                color: index == 0 ? c.line : c.lineStrong)),
                        onPressed:
                            index == 0 || busy ? null : () => go(index - 1),
                        icon: const Icon(Icons.arrow_back)),
                    const SizedBox(width: 10),
                    button('Câu tiếp', !finish,
                        last || busy ? null : () => go(index + 1)),
                    const SizedBox(width: 10),
                    button(
                        busy
                            ? 'Đang chấm…'
                            : submitted
                                ? 'Tải lại kết quả'
                                : 'Nộp bài',
                        finish,
                        busy ? null : submit),
                  ]),
                ]))));
  }
}

/// Chữ cái của đáp án trong vòng tròn.
class _Letter extends StatelessWidget {
  const _Letter(this.letter,
      {this.back, required this.ink, required this.edge});
  final String letter;
  final Color? back;
  final Color ink, edge;
  @override
  Widget build(BuildContext context) => Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: back,
          shape: BoxShape.circle,
          border: Border.all(width: 1.5, color: edge)),
      child: Text(letter,
          textScaler:
              MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3),
          style: Theme.of(context)
              .textTheme
              .titleMedium!
              .copyWith(color: ink, height: 1.2)));
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar(this.value);
  final double value;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
          tween: Tween(end: value),
          duration: motion(context, StudyMotion.base),
          curve: StudyMotion.ease,
          builder: (context, v, _) => LinearProgressIndicator(
              value: v, minHeight: 6, borderRadius: StudyRadius.pill)));
}

/// Bài đã chấm: điểm khoanh bút đỏ, rồi từng câu kèm giải thích.
class _QuizResult extends StatefulWidget {
  const _QuizResult(this.api, this.result);
  final Api api;
  final Json result;
  @override
  State<_QuizResult> createState() => _QuizResultState();
}

class _QuizResultState extends State<_QuizResult> {
  late final answers = rows(widget.result['answers']);
  late final keys = [for (final _ in answers) GlobalKey()];

  _Mark _mark(Json a) => switch ('${a['status']}'.toUpperCase()) {
        'CORRECT' => _Mark.correct,
        'WRONG' => _Mark.wrong,
        _ => _Mark.blank,
      };

  @override
  Widget build(BuildContext context) {
    final r = widget.result;
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final percent = (num.tryParse('${r['percentage']}') ?? 0).clamp(0, 100);
    final comment = percent >= 80
        ? 'Bạn nắm khá chắc phần này.'
        : percent >= 50
            ? 'Phần lớn đã ổn. Xem lại các câu sai bên dưới.'
            : 'Phần này cần ôn thêm. Đọc giải thích từng câu rồi làm lại.';
    return Scaffold(
        appBar: AppBar(title: const Text('Kết quả bài làm')),
        // Dựng đủ mọi câu để bấm số là cuộn tới được
        body: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Panel(
                      child: Column(children: [
                    CustomPaint(
                        painter: _RedPenPainter(c.brick),
                        child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 40, vertical: 22),
                            child: Column(children: [
                              Text(_number(r['score']),
                                  style: text.displaySmall!
                                      .copyWith(color: c.brickDeep)),
                              Text('trên ${_number(r['max_score'])} điểm',
                                  style: text.bodyMedium!
                                      .copyWith(color: c.inkSoft)),
                            ]))),
                    const SizedBox(height: 14),
                    Text('Đạt ${_number(percent)}%',
                        style: text.headlineMedium),
                    const SizedBox(height: 4),
                    Text(comment,
                        textAlign: TextAlign.center, style: text.bodyLarge),
                    const SizedBox(height: 16),
                    Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _count(_Mark.correct, r['correct_count'], 'câu đúng'),
                          _count(_Mark.wrong, r['wrong_count'], 'câu sai'),
                          _count(
                              _Mark.blank, r['unanswered_count'], 'bỏ trống'),
                        ]),
                  ])),
                  const SizedBox(height: 28),
                  Text('Xem lại từng câu', style: text.headlineMedium),
                  const SizedBox(height: 10),
                  if (answers.isEmpty)
                    Text('Chưa có dữ liệu chi tiết cho lần làm bài này.',
                        style: text.bodyLarge!.copyWith(color: c.inkSoft))
                  else
                    _NumberStrip(
                        marks: [for (final a in answers) _mark(a)],
                        onTap: (i) => showKey(keys[i], alignment: .02)),
                  const SizedBox(height: 14),
                  for (final (i, a) in answers.indexed)
                    Padding(
                        key: keys[i],
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _answer(context, a, i)),
                ])));
  }

  (Color, Color, IconData, String) _look(_Mark m) {
    final c = StudyColors.of(context);
    return switch (m) {
      _Mark.correct => (c.sageTint, c.sageDeep, Icons.check_rounded, 'Đúng'),
      _Mark.wrong => (c.brickTint, c.brickDeep, Icons.close_rounded, 'Sai'),
      _ => (c.idleTint, c.inkMid, Icons.circle_outlined, 'Bỏ trống'),
    };
  }

  Widget _chip(_Mark m, String label) {
    final (back, ink, icon, _) = _look(m);
    return Container(
        padding: const EdgeInsets.fromLTRB(9, 4, 12, 4),
        decoration: BoxDecoration(color: back, borderRadius: StudyRadius.pill),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 17, color: ink),
          const SizedBox(width: 6),
          Flexible(
              child: Text(label,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall!
                      .copyWith(color: ink))),
        ]));
  }

  Widget _count(_Mark m, Object? n, String unit) => _chip(m, '${n ?? 0} $unit');

  Widget _answer(BuildContext context, Json a, int i) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final mark = _mark(a);
    Widget option(String title, Object? raw, Color back, Color ink) {
      final o = raw is Map ? raw : null;
      return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(top: 10),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
          decoration:
              BoxDecoration(color: back, borderRadius: StudyRadius.control),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: text.labelSmall!.copyWith(color: ink)),
            Text(
                o == null
                    ? 'Không có'
                    : '${o['option_key']}. ${o['option_text']}',
                style: text.bodyLarge!.copyWith(color: ink)),
          ]));
    }

    final why = '${a['explanation'] ?? ''}'.trim();
    return DecoratedBox(
        decoration: paperDecoration(context),
        child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: double.infinity,
                  child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      runSpacing: 4,
                      children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Text('Câu ${a['question_order'] ?? i + 1}',
                              style: text.titleMedium),
                          const SizedBox(width: 10),
                          Flexible(child: _chip(mark, _look(mark).$4)),
                        ]),
                        Text(
                            '${_number(a['points_awarded'])}/${_number(a['points_possible'])} điểm',
                            style: text.bodyMedium!.copyWith(color: c.inkSoft)),
                      ])),
              const SizedBox(height: 10),
              Text('${a['question_text']}', style: text.titleMedium),
              if (mark == _Mark.wrong)
                option(
                    'Bạn chọn', a['selected_option'], c.brickTint, c.brickDeep),
              option(
                  mark == _Mark.correct
                      ? 'Bạn chọn, và đây là đáp án đúng'
                      : 'Đáp án đúng',
                  a['correct_option'],
                  c.sageTint,
                  c.sageDeep),
              if (why.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('Giải thích', style: text.titleSmall),
                const SizedBox(height: 2),
                Text(why, style: text.bodyLarge),
              ],
              ReportButton(widget.api, 'QUESTION', a['question_id']),
            ])));
  }
}

/// Hai vòng bút đỏ khoanh quanh điểm.
class _RedPenPainter extends CustomPainter {
  const _RedPenPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    final path = Path();
    for (var i = 0; i <= 96; i++) {
      // Vòng hơn một vòng rưỡi, bán kính hở dần ra như khoanh tay
      final t = i / 96, a = -2.2 + t * math.pi * 3.2;
      final grow = .9 + t * .1;
      final p = Offset(size.width / 2 + math.cos(a) * size.width / 2 * grow,
          size.height / 2 + math.sin(a + .06) * size.height / 2 * grow);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, pen);
  }

  @override
  bool shouldRepaint(_RedPenPainter old) => old.color != color;
}

class ReviewScreen extends StatefulWidget {
  const ReviewScreen(
      {super.key, required this.api, required this.cards, required this.title});
  final Api api;
  final List<Json> cards;
  final String title;
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

/// Thứ tự khớp rating 0–3 của backend.
const _ratings = [
  ('Quên', 'Không nhớ ra'),
  ('Khó', 'Nhớ ra chậm'),
  ('Nhớ', 'Nhớ đúng'),
  ('Dễ', 'Nhớ ngay'),
];

class _ReviewScreenState extends State<ReviewScreen> {
  int index = 0;

  /// [seen]: đã xem đáp án thì nút chấm ở lại, kể cả khi lật về câu hỏi.
  bool flipped = false, seen = false, busy = false;
  final tally = [0, 0, 0, 0];
  DateTime started = DateTime.now();

  void flip() => setState(() {
        flipped = !flipped;
        seen = true;
      });

  Future<void> rate(int rating) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await widget.api.post('/flashcards/${widget.cards[index]['id']}/review', {
        'rating': rating,
        'response_time_ms': DateTime.now().difference(started).inMilliseconds
      });
      if (mounted) {
        setState(() {
          tally[rating]++;
          index++;
          flipped = seen = false;
          started = DateTime.now();
        });
      }
    } catch (e) {
      if (mounted) {
        toast(
            context,
            e is ApiException && e.status != null
                ? 'Chưa lưu được lần chấm này. Thử lại sau ít phút.'
                : 'Chưa kết nối được máy chủ. Kiểm tra mạng rồi chấm lại.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.cards.length;
    return Scaffold(
        appBar: AppBar(title: Text(widget.title), actions: [
          if (seen && index < total)
            ReportButton(widget.api, 'FLASHCARD', widget.cards[index]['id'])
        ]),
        body: index >= total ? _done(context, total) : _card(context, total));
  }

  Widget _done(BuildContext context, int total) => ListView(
          padding: EdgeInsets.fromLTRB(
              24, 24, 24, MediaQuery.paddingOf(context).bottom + 24),
          children: [
            total == 0
                ? const EmptyState(
                    title: 'Không có thẻ nào cần ôn',
                    message: 'Thẻ tới lịch ôn sẽ hiện ở đây.',
                    icon: Icons.style_outlined)
                : EmptyState(
                    title: 'Hoàn thành buổi ôn tập!',
                    message: 'Đã ôn $total thẻ: ${[
                      for (final (i, r) in _ratings.indexed)
                        if (tally[i] > 0) '${r.$1} ${tally[i]}'
                    ].join(', ')}. Lịch ôn tiếp theo đã được cập nhật.',
                    icon: Icons.check_rounded),
            FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Quay lại')),
          ]);

  Widget _card(BuildContext context, int total) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final least = 470 * MediaQuery.textScalerOf(context).scale(1);
    return SafeArea(
        top: false,
        // Màn hình ngắn hoặc chữ phóng to thì cả trang cuộn, thẻ không bị ép thấp
        child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
                child: SizedBox(
                    height: math.max(box.maxHeight, least),
                    child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('Thẻ ${index + 1} trên $total',
                                  style: text.bodyMedium!
                                      .copyWith(color: c.inkMid)),
                              const SizedBox(height: 8),
                              _ProgressBar(index / total),
                              const SizedBox(height: 20),
                              // Thẻ chiếm phần còn lại, chữ dài thì cuộn bên trong, nút luôn ở đáy
                              Expanded(
                                  child: Reveal(
                                      key: ValueKey(index),
                                      child: _FlipCard(
                                          card: widget.cards[index],
                                          flipped: flipped,
                                          onTap: busy ? null : flip))),
                              const SizedBox(height: 20),
                              Text(
                                  seen
                                      ? 'Bạn nhớ thẻ này thế nào?'
                                      : 'Thử tự trả lời trước khi lật thẻ.',
                                  textAlign: TextAlign.center,
                                  style: text.bodyLarge!
                                      .copyWith(color: c.inkMid)),
                              const SizedBox(height: 10),
                              if (seen)
                                _RatingRow(onRate: busy ? null : rate)
                              else
                                SizedBox(
                                    height: 66,
                                    child: FilledButton(
                                        onPressed: busy ? null : flip,
                                        child:
                                            const Text('Lật thẻ xem đáp án'))),
                            ]))))));
  }
}

class _RatingRow extends StatelessWidget {
  const _RatingRow({required this.onRate});
  final ValueChanged<int>? onRate;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final looks = [
      (c.brickTint, c.brickDeep),
      (c.honeyTint, c.honeyDeep),
      (c.sageTint, c.sageDeep),
      (c.sageDeep, c.surface),
    ];
    Widget button(int i) => Expanded(
        child: Opacity(
            opacity: onRate == null ? .6 : 1,
            child: Material(
                color: looks[i].$1,
                borderRadius: StudyRadius.control,
                child: InkWell(
                    borderRadius: StudyRadius.control,
                    onTap: onRate == null ? null : () => onRate!(i),
                    child: MergeSemantics(
                        child: Semantics(
                            button: true,
                            child: ConstrainedBox(
                                constraints:
                                    const BoxConstraints(minHeight: 66),
                                child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 4, vertical: 6),
                                    child: Column(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(_ratings[i].$1,
                                              style: text.titleMedium!.copyWith(
                                                  color: looks[i].$2)),
                                          Text(_ratings[i].$2,
                                              textAlign: TextAlign.center,
                                              style: text.bodySmall!.copyWith(
                                                  height: 1.25,
                                                  color: looks[i].$2)),
                                        ])))))))));
    return LayoutBuilder(builder: (context, box) {
      Widget line(List<int> items) => IntrinsicHeight(
              child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                for (final i in items) ...[
                  if (i != items.first) const SizedBox(width: 8),
                  button(i)
                ]
              ]));
      // Chữ phóng to hoặc màn hình rất hẹp thì xếp hai hàng
      final cell = (box.maxWidth - 24) / 4;
      if (cell / MediaQuery.textScalerOf(context).scale(1) >= 62) {
        return line(const [0, 1, 2, 3]);
      }
      return Column(mainAxisSize: MainAxisSize.min, children: [
        line(const [0, 1]),
        const SizedBox(height: 8),
        line(const [2, 3]),
      ]);
    });
  }
}

/// Thẻ lật 3D quanh trục dọc, mỗi lúc chỉ dựng mặt đang quay về phía người xem.
class _FlipCard extends StatelessWidget {
  const _FlipCard(
      {required this.card, required this.flipped, required this.onTap});
  final Json card;
  final bool flipped;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
      child: TweenAnimationBuilder<double>(
          tween: Tween(end: flipped ? 1 : 0),
          duration: motion(context, StudyMotion.flip),
          curve: StudyMotion.easeFlip,
          builder: (context, t, _) {
            final angle = t * math.pi, back = angle > math.pi / 2;
            // Thẻ lùi nhẹ ra sau khi quay ngang để mép không tràn khỏi màn hình
            final depth = 1 - .08 * math.sin(angle).abs();
            return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, .0009)
                  ..rotateY(angle)
                  ..scale(depth, depth, 1.0),
                child: back
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.rotationY(math.pi),
                        child: _face(context, true))
                    : _face(context, false));
          }));

  Widget _face(BuildContext context, bool back) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    const radius = BorderRadius.all(Radius.circular(12));
    final ink = back ? c.onCardBack : c.noteInk;
    final hint = '${card['hint'] ?? ''}'.trim();
    return DecoratedBox(
        decoration: BoxDecoration(
            color: back ? c.cardBack : c.noteCream,
            image: grainImage,
            borderRadius: radius,
            boxShadow: c.paperShadow),
        child: Material(
            type: MaterialType.transparency,
            child: InkWell(
                borderRadius: radius,
                onTap: onTap,
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 14),
                    child: Column(children: [
                      Text(back ? 'Đáp án' : 'Câu hỏi',
                          style: text.titleSmall!.copyWith(
                              color: back ? c.onCardBack : c.noteAccent)),
                      Expanded(
                          child: Center(
                              child: SingleChildScrollView(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 10),
                                  child: Column(children: [
                                    Text(
                                        '${card[back ? 'back_text' : 'front_text']}',
                                        textAlign: TextAlign.center,
                                        style: text.headlineMedium!
                                            .copyWith(color: ink, height: 1.4)),
                                    if (!back && hint.isNotEmpty) ...[
                                      const SizedBox(height: 12),
                                      Text('Gợi ý: $hint',
                                          textAlign: TextAlign.center,
                                          style: text.bodyLarge!
                                              .copyWith(color: ink)),
                                    ],
                                  ])))),
                      Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.touch_app_outlined,
                                size: 18, color: ink),
                            const SizedBox(width: 6),
                            Flexible(
                                child: Text(
                                    back
                                        ? 'Chạm để xem câu hỏi'
                                        : 'Chạm để lật',
                                    style:
                                        text.bodyMedium!.copyWith(color: ink))),
                          ]),
                    ])))));
  }
}
