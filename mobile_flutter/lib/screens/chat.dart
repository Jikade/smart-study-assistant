import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/tokens.dart';
import '../widgets/common.dart';
import 'library.dart';

String _convoTitle(Json c) {
  final title = '${c['title'] ?? ''}'.trim();
  return title.isEmpty ? 'Cuộc trò chuyện chưa đặt tên' : title;
}

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, required this.api});
  final Api api;
  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  int revision = 0;

  Future<void> _create() async {
    final ids = await open<List<int>>(context, DocumentPicker(api: widget.api));
    if (ids == null || !mounted) return;
    final body = await fieldsDialog(
        context, 'Đặt tên cuộc trò chuyện', {'title': 'Tên cuộc trò chuyện'},
        ok: 'Tạo', maxLength: 300);
    if (body == null) return;
    final convo = await widget.api
        .post('/chat/conversations', {...body, 'document_ids': ids});
    if (!mounted) return;
    await _open(Map<String, dynamic>.from(convo as Map));
  }

  Future<void> _open(Json convo) async {
    await open(context, ChatScreen(api: widget.api, conversation: convo));
    if (mounted) setState(() => revision++);
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final papers = [c.noteHoney, c.noteCream, c.noteSage, c.notePeach];
    return Scaffold(
        appBar: AppBar(title: const Text('Trợ lý AI')),
        body: ListView(
            padding: EdgeInsets.fromLTRB(
                20, 4, 20, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              Text(
                  'Hỏi về bài học, AI trả lời từ tài liệu của bạn và ghi rõ nguồn.',
                  style: text.bodyLarge!.copyWith(color: c.inkSoft)),
              const SizedBox(height: 20),
              ActionButton(
                  label: 'Cuộc trò chuyện mới',
                  icon: Icons.add_comment_outlined,
                  errorText: (e) => serverMessage(e, const {
                        400:
                            'Có tài liệu không còn dùng được. Hãy chọn lại tài liệu.',
                      }),
                  action: _create),
              const SizedBox(height: 24),
              AsyncView(
                  key: ValueKey(revision),
                  load: () => widget.api.get('/chat/conversations'),
                  builder: (data) {
                    final list = rows(data);
                    if (list.isEmpty) {
                      return const EmptyState(
                          title: 'Chưa có cuộc trò chuyện nào',
                          message:
                              'Tạo một cuộc trò chuyện, chọn tài liệu cần hỏi rồi đặt câu hỏi đầu tiên.',
                          icon: Icons.forum_outlined);
                    }
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final item in list)
                            _note(context, item,
                                papers[(item['id'] as int? ?? 0) % 4]),
                        ]);
                  }),
            ]));
  }

  Widget _note(BuildContext context, Json item, Color paper) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Pressable(
            child: DecoratedBox(
                decoration: paperDecoration(context, color: paper),
                child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                        borderRadius: StudyRadius.paper,
                        onTap: () => _open(item),
                        child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 14, 10, 12),
                            child: Row(children: [
                              Expanded(
                                  child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                    Text(_convoTitle(item),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.titleMedium!
                                            .copyWith(color: c.noteInk)),
                                    const SizedBox(height: 2),
                                    Text(
                                        dateText(item['updated_at'],
                                            time: true),
                                        style: text.bodyMedium!.copyWith(
                                            color: c.noteInk.withOpacity(.82))),
                                  ])),
                              Icon(Icons.chevron_right, color: c.noteAccent),
                            ])))))));
  }
}

// Máy chủ chỉ trả nguồn ngay sau khi hỏi, không trả lại khi tải tin nhắn cũ,
// nên giữ nguồn theo mã tin nhắn cho tới khi tắt app.
final _sources = <int, List<Json>>{};
final _docNames = <int, String>{};

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.api, required this.conversation});
  final Api api;
  final Json conversation;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final _end = GlobalKey(), _lastQuestion = GlobalKey();
  List<Json> messages = [];
  bool loading = true;
  String? error;

  /// Câu hỏi đang chờ trả lời, hoặc vừa hỏi hỏng (khi đó [failure] khác null).
  String? question, failure;
  bool get sending => question != null && failure == null;

  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  String get _path => '/chat/conversations/${widget.conversation['id']}';

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = rows(await widget.api.get('$_path/messages'));
      // Câu hỏi và câu trả lời được lưu cùng một lúc, xếp theo id để không bị đảo
      data.sort(
          (a, b) => (a['id'] as int? ?? 0).compareTo(b['id'] as int? ?? 0));
      for (final m in data) {
        if (m['id'] is int) _sources[m['id'] as int] = rows(m['citations']);
      }
      await _loadNames([for (final m in data) ...rows(m['citations'])]);
      if (mounted) setState(() => messages = data);
    } catch (e) {
      if (mounted) setState(() => error = serverMessage(e));
    } finally {
      if (mounted) {
        setState(() => loading = false);
        _show(_end, jump: true);
      }
    }
  }

  /// Cuộn tới một vị trí trong trang vở sau khi vẽ xong.
  void _show(GlobalKey target, {bool jump = false}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final at = target.currentContext;
        if (!mounted || at == null) return;
        Scrollable.ensureVisible(at,
            alignment: target == _end ? 1 : .02,
            duration: jump ? Duration.zero : motion(context, StudyMotion.lift),
            curve: StudyMotion.ease);
      });

  void send() {
    final text = input.text.trim();
    if (text.isEmpty || sending || loading || error != null) return;
    input.clear();
    _ask(text);
  }

  Future<void> _ask(String text) async {
    setState(() {
      question = text;
      failure = null;
    });
    _show(_end);
    try {
      final result = await widget.api
          .post('$_path/ask', {'question': text, 'input_mode': 'TEXT'}) as Map;
      final id = result['assistant_message_id'];
      final sources = rows(result['citations']);
      if (id is int) _sources[id] = sources;
      await _loadNames(sources);
      if (!mounted) return;
      final now = DateTime.now().toIso8601String();
      setState(() {
        messages.add({
          'id': result['user_message_id'],
          'role': 'USER',
          'content': text,
          'created_at': now
        });
        messages.add({
          'id': id,
          'role': 'ASSISTANT',
          'content': result['answer'],
          'created_at': now
        });
        question = null;
      });
      // Đưa câu hỏi lên đầu để đọc câu trả lời từ dòng đầu
      _show(_lastQuestion);
    } catch (e) {
      if (!mounted) return;
      setState(() => failure = switch (e) {
            ApiException(status: 404) =>
              'Cuộc trò chuyện này không còn nữa. Quay lại danh sách để cập nhật.',
            _ =>
              'Chưa nhận được câu trả lời. Máy chủ AI có thể đang bận hoặc mất kết nối.'
          });
      _show(_end);
    }
  }

  /// Nguồn chỉ có mã tài liệu, cần hỏi thêm tên. Không lấy được thì vẫn hiện đoạn trích.
  Future<void> _loadNames(List<Json> sources) => Future.wait([
        for (final id in {
          for (final s in sources)
            if (s['document_id'] is int &&
                !_docNames.containsKey(s['document_id']))
              s['document_id'] as int
        })
          widget.api.get('/documents/$id').then((d) {
            _docNames[id] = '${(d as Map)['original_name']}';
          }).catchError((_) {})
      ]);

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Scaffold(
        backgroundColor: c.surface,
        appBar: AppBar(
            backgroundColor: c.surface,
            title: Text(_convoTitle(widget.conversation)),
            actions: [
              DeleteButton(
                  api: widget.api,
                  path: '/chat/conversations/${widget.conversation['id']}',
                  noun: 'cuộc trò chuyện',
                  effect: 'Mọi câu hỏi và câu trả lời trong đó cũng bị xóa.',
                  onDone: () => Navigator.pop(context)),
            ]),
        body: SafeArea(
            child: Column(children: [
          Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: c.line))),
              child: Text('AI trả lời dựa trên tài liệu đã chọn',
                  style: text.bodyMedium!.copyWith(color: c.inkSoft))),
          Expanded(child: _page(context)),
          _composer(context),
        ])));
  }

  Widget _page(BuildContext context) {
    if (loading) return const Center(child: CircularProgressIndicator());
    if (error != null) {
      return Center(
          child: SingleChildScrollView(
              child: Column(children: [
        EmptyState(
            title: 'Không tải được tin nhắn',
            message: '$error Nội dung trò chuyện của bạn vẫn được giữ.',
            icon: Icons.cloud_off_outlined),
        OutlinedButton.icon(
            onPressed: load,
            icon: const Icon(Icons.refresh),
            label: const Text('Thử lại')),
        const SizedBox(height: 20),
      ])));
    }
    if (messages.isEmpty && question == null) {
      return const Center(
          child: SingleChildScrollView(
              child: EmptyState(
                  title: 'Đặt câu hỏi đầu tiên',
                  message: 'Ví dụ: “Tóm tắt ý chính của chương 1”.',
                  icon: Icons.edit_note)));
    }
    final last = messages.lastIndexWhere((m) => _isUser(m));
    return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Center(
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, m) in messages.indexed)
                        _isUser(m)
                            ? _Question('${m['content']}',
                                key: i == last ? _lastQuestion : null,
                                time: m['created_at'])
                            : _Answer(
                                api: widget.api,
                                id: m['id'],
                                text: '${m['content']}',
                                time: m['created_at'],
                                sources: _sources[m['id']] ?? const []),
                      if (question != null) _Question(question!),
                      if (sending) const _Waiting(),
                      if (failure != null) _failed(context),
                      SizedBox(key: _end, height: 8),
                    ]))));
  }

  static bool _isUser(Json m) => '${m['role']}'.toUpperCase() == 'USER';

  Widget _failed(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ErrorNote(failure!),
        const SizedBox(height: 10),
        OutlinedButton.icon(
            onPressed: () => _ask(question!),
            icon: const Icon(Icons.refresh, size: 20),
            label: const Text('Gửi lại câu hỏi')),
      ]));

  Widget _composer(BuildContext context) {
    final c = StudyColors.of(context);
    return Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
        decoration: BoxDecoration(
            color: c.page, border: Border(top: BorderSide(color: c.line))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
              child: TextField(
                  controller: input,
                  minLines: 1,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                      fillColor: c.surface,
                      hintText: 'Hỏi về tài liệu của bạn'))),
          const SizedBox(width: 8),
          IconButton.filled(
              style: IconButton.styleFrom(
                  minimumSize: const Size(52, 52),
                  backgroundColor: c.primary,
                  foregroundColor: c.onPrimary,
                  disabledBackgroundColor: c.pageDeep,
                  disabledForegroundColor: c.inkSoft),
              tooltip: 'Gửi câu hỏi',
              onPressed: sending || loading || error != null ? null : send,
              icon: const Icon(Icons.arrow_upward)),
        ]));
  }
}

/// Câu hỏi: tờ note vàng dán bên phải trang vở.
class _Question extends StatelessWidget {
  const _Question(this.content, {super.key, this.time});
  final String content;
  final Object? time;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final at = dateText(time, time: true);
    return Padding(
        padding: const EdgeInsets.only(left: 44, bottom: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('Bạn', style: text.titleSmall),
          const SizedBox(height: 4),
          DecoratedBox(
              decoration: paperDecoration(context, color: c.noteHoney),
              child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: SelectableText(content,
                      style: text.bodyLarge!.copyWith(color: c.noteInk)))),
          if (at.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(at, style: text.bodySmall)),
        ]));
  }
}

/// Câu trả lời: viết trên trang vở kẻ dòng, dưới là nguồn.
class _Answer extends StatelessWidget {
  const _Answer(
      {required this.api,
      required this.id,
      required this.text,
      this.time,
      this.sources = const []});
  final Api api;
  final Object? id;
  final String text;
  final Object? time;
  final List<Json> sources;

  static const _fontSize = 16.0, _line = 1.75;

  /// AI hay trả lời bằng vài ký hiệu Markdown: đậm, tiêu đề, gạch đầu dòng.
  static List<TextSpan> _spans(String raw) {
    final bold = RegExp(r'\*\*(?=\S)(.+?)\*\*');
    const strong = TextStyle(fontWeight: FontWeight.w700);
    final spans = <TextSpan>[];
    final lines = raw
        .trim()
        .replaceAllMapped(RegExp(r'\[SOURCE (\d+)\]', caseSensitive: false),
            (m) => '[Đoạn ${m[1]}]')
        .split('\n');
    for (final (i, source) in lines.indexed) {
      var line =
          source.replaceFirstMapped(RegExp(r'^( *)[*-] +'), (m) => '${m[1]}• ');
      final heading = RegExp(r'^#{1,6} +(.+)$').firstMatch(line);
      if (heading != null) {
        spans.add(
            TextSpan(text: heading[1]!.replaceAll('**', ''), style: strong));
      } else {
        var from = 0;
        for (final m in bold.allMatches(line)) {
          spans.add(TextSpan(text: line.substring(from, m.start)));
          spans.add(TextSpan(text: m[1], style: strong));
          from = m.end;
        }
        spans.add(TextSpan(text: line.substring(from)));
      }
      if (i < lines.length - 1) spans.add(const TextSpan(text: '\n'));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), theme = Theme.of(context).textTheme;
    final at = dateText(time, time: true);
    final pitch = MediaQuery.textScalerOf(context).scale(_fontSize) * _line;
    return Padding(
        padding: const EdgeInsets.only(bottom: 28),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Trợ lý AI', style: theme.titleSmall!.copyWith(color: c.link)),
          const SizedBox(height: 4),
          CustomPaint(
              painter: _RuledPainter(pitch, c.line, c.clay.withOpacity(.45)),
              child: Padding(
                  padding: const EdgeInsets.only(left: 14),
                  child: SelectableText.rich(TextSpan(children: _spans(text)),
                      style: theme.bodyLarge!.copyWith(height: _line),
                      // Mọi dòng cao bằng nhau để chữ nằm đúng trên dòng kẻ
                      strutStyle: const StrutStyle(
                          fontFamily: StudyType.body,
                          fontSize: _fontSize,
                          height: _line,
                          forceStrutHeight: true)))),
          if (sources.isNotEmpty) _Sources(sources),
          if (at.isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(at, style: theme.bodySmall)),
          ReportButton(api, 'MESSAGE', id),
        ]));
  }
}

class _RuledPainter extends CustomPainter {
  const _RuledPainter(this.pitch, this.line, this.margin);
  final double pitch;
  final Color line, margin;
  @override
  void paint(Canvas canvas, Size size) {
    final rule = Paint()
      ..color = line.withOpacity(.75)
      ..strokeWidth = 1;
    for (var y = pitch - 1; y <= size.height + 1; y += pitch) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }
    canvas.drawLine(
        const Offset(5, 0),
        Offset(5, size.height),
        Paint()
          ..color = margin
          ..strokeWidth = 1.5);
  }

  @override
  bool shouldRepaint(_RuledPainter old) =>
      old.pitch != pitch || old.line != line || old.margin != margin;
}

/// Nguồn gộp theo tài liệu, chạm vào tên để đọc đoạn trích.
class _Sources extends StatelessWidget {
  const _Sources(this.sources);
  final List<Json> sources;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final byDoc = <Object?, List<Json>>{};
    for (final s in sources) {
      (byDoc[s['document_id']] ??= []).add(s);
    }
    return Padding(
        padding: const EdgeInsets.only(top: 14),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Nguồn', style: text.titleSmall),
          for (final e in byDoc.entries)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Material(
                    color: c.page,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                        borderRadius: StudyRadius.control,
                        side: BorderSide(color: c.line)),
                    child: ExpansionTile(
                        shape: const Border(),
                        collapsedShape: const Border(),
                        iconColor: c.inkSoft,
                        collapsedIconColor: c.inkSoft,
                        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                        childrenPadding:
                            const EdgeInsets.fromLTRB(14, 0, 14, 14),
                        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                        leading:
                            Icon(Icons.description_outlined, color: c.link),
                        title: Text(
                            softName(_docNames[e.key] ??
                                'Tài liệu không lấy được tên'),
                            style: text.titleSmall),
                        subtitle: Text('${e.value.length} đoạn',
                            style: text.bodySmall),
                        children: [
                          for (final s in e.value) _excerpt(context, s)
                        ]))),
        ]));
  }

  Widget _excerpt(BuildContext context, Json s) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final excerpt = '${s['excerpt'] ?? ''}';
    return Container(
        margin: const EdgeInsets.only(top: 4, bottom: 6),
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
            border: Border(left: BorderSide(color: c.honey, width: 3))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Đoạn ${s['rank_order']}',
              style: text.labelSmall!.copyWith(color: c.inkSoft)),
          // Máy chủ cắt đoạn trích ở 400 ký tự
          Text(excerpt.length >= 400 ? '$excerpt…' : excerpt,
              style: text.bodyMedium),
        ]));
  }
}

/// AI có thể soạn cả phút: ba chấm và đếm giây để biết app không treo.
class _Waiting extends StatefulWidget {
  const _Waiting();
  @override
  State<_Waiting> createState() => _WaitingState();
}

class _WaitingState extends State<_Waiting>
    with SingleTickerProviderStateMixin {
  late final AnimationController dots = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200));
  late final Timer timer;
  int seconds = 0;

  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(
        const Duration(seconds: 1), (_) => setState(() => seconds++));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      dots.stop();
    } else if (!dots.isAnimating) {
      dots.repeat();
    }
  }

  @override
  void dispose() {
    timer.cancel();
    dots.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final label = seconds < 20
        ? 'Đang tìm trong tài liệu và soạn câu trả lời…'
        : 'AI vẫn đang soạn, câu dài có thể mất hơn một phút.';
    return Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Trợ lý AI', style: text.titleSmall!.copyWith(color: c.link)),
          const SizedBox(height: 8),
          ExcludeSemantics(
              child: AnimatedBuilder(
                  animation: dots,
                  builder: (context, _) => Row(children: [
                        for (var i = 0; i < 3; i++)
                          Container(
                              width: 9,
                              height: 9,
                              margin: const EdgeInsets.only(right: 6),
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: c.clay.withOpacity(
                                      (dots.value * 3).floor() == i ? 1 : .35)))
                      ]))),
          const SizedBox(height: 8),
          Semantics(
              liveRegion: true,
              child: Text(label,
                  style: text.bodyLarge!.copyWith(color: c.inkSoft))),
          if (seconds >= 5)
            ExcludeSemantics(
                child: Text('$seconds giây',
                    style: text.bodyMedium!.copyWith(color: c.inkSoft))),
        ]));
  }
}
