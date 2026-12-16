import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import '../core/api.dart';
import '../core/tokens.dart';
import '../widgets/common.dart';

String documentStatus(dynamic value) => switch (value) {
      'READY' => 'Sẵn sàng',
      'UPLOADED' => 'Mới tải lên',
      'PROCESSING' => 'Đang xử lý',
      'FAILED' => 'Lỗi xử lý',
      _ => 'Chưa rõ trạng thái'
    };

Tone _statusTone(dynamic value) => switch (value) {
      'READY' => Tone.good,
      'PROCESSING' => Tone.warn,
      'FAILED' => Tone.bad,
      _ => Tone.idle
    };

// Giữ khớp với DOC_ERRORS trong frontend/src/views.js
final List<(RegExp, String)> _docErrors = [
  (
    RegExp('no readable text', caseSensitive: false),
    'Không đọc được chữ trong tệp. Hãy thử bản có chữ chọn được hoặc bản quét rõ nét hơn.'
  ),
  (
    RegExp(r'ocr failed at pdf page (\d+)', caseSensitive: false),
    r'Không nhận dạng được chữ ở trang $1. Hãy thử bản quét rõ nét hơn.'
  ),
  (
    RegExp(r'tesseract|\bocr\b', caseSensitive: false),
    'Không nhận dạng được chữ trong bản quét. Hãy thử bản quét rõ nét hơn.'
  ),
  (
    RegExp('unsupported (file type|extension)', caseSensitive: false),
    'Chỉ nhận tệp PDF, DOCX, PPTX, TXT hoặc MD.'
  ),
  (
    RegExp(r'exceeds (\d+) ?MB', caseSensitive: false),
    r'Tệp lớn hơn $1 MB. Hãy tách nhỏ hoặc nén tệp rồi tải lại.'
  ),
  (
    RegExp('encrypt|password', caseSensitive: false),
    'Tệp đang đặt mật khẩu. Hãy gỡ mật khẩu rồi tải lên lại.'
  ),
  (
    RegExp('must be ready', caseSensitive: false),
    'Tài liệu cần được xử lý xong trước khi tạo chỉ mục.'
  ),
  (
    RegExp('no chunks', caseSensitive: false),
    'Tài liệu chưa có đoạn trích nào. Hãy xử lý tài liệu trước.'
  ),
  (
    RegExp('not configured', caseSensitive: false),
    'Máy chủ chưa cài mô hình AI để tạo chỉ mục. Hãy báo người quản trị.'
  ),
  (
    RegExp('timed? ?out', caseSensitive: false),
    'Máy chủ AI phản hồi quá lâu. Thử lại sau ít phút.'
  ),
  (
    RegExp('cannot connect|connection|ollama|embedding', caseSensitive: false),
    'Máy chủ AI đang không phản hồi. Thử lại sau ít phút.'
  ),
  (
    RegExp('document not found', caseSensitive: false),
    'Tài liệu này không còn nữa.'
  ),
  (
    RegExp('subject not found', caseSensitive: false),
    'Môn học này không còn nữa.'
  ),
];

/// Đổi lỗi kỹ thuật của máy chủ thành câu người học hiểu được.
String docErrorText(Object? raw) {
  final text = raw is ApiException ? serverMessage(raw) : '${raw ?? ''}';
  if (isVietnamese(text)) return text;
  for (final (pattern, message) in _docErrors) {
    final m = pattern.firstMatch(text);
    if (m != null) {
      return m.groupCount > 0 ? message.replaceAll(r'$1', m[1] ?? '') : message;
    }
  }
  return 'Không xử lý được tài liệu này. Thử xử lý lại, nếu vẫn lỗi hãy tải lên một bản khác.';
}

String _sizeText(Object? bytes) {
  final n = (bytes as num?)?.toDouble() ?? 0;
  String one(double v) => v.toStringAsFixed(1).replaceAll('.', ',');
  if (n < 1024) return '${n.round()} B';
  if (n < 1024 * 1024) return '${one(n / 1024)} KB';
  return '${one(n / 1024 / 1024)} MB';
}

/// Cho phép tên tệp dài xuống dòng sau dấu gạch, không bị cắt giữa chữ.
String softName(Object? name) =>
    '$name'.replaceAllMapped(RegExp('[_-]'), (m) => '${m[0]}​');

String _metaText(Json d, {bool updated = false}) => [
      _sizeText(d['file_size_bytes']),
      if (d['page_count'] != null) '${d['page_count']} trang',
      if (dateText(d['updated_at']).isNotEmpty)
        updated
            ? 'Cập nhật ${dateText(d['updated_at'], time: true)}'
            : dateText(d['updated_at']),
    ].join(', ');

/// Tờ giấy nhỏ gấp góc, ghi đuôi tệp.
class FileChip extends StatelessWidget {
  const FileChip(this.document, {super.key});
  final Json document;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final raw = '${document['file_extension'] ?? ''}'.isNotEmpty
        ? '${document['file_extension']}'
        : '${document['original_name']}'.split('.').last;
    final ext = raw.replaceAll('.', '').toUpperCase();
    return ExcludeSemantics(
        child: CustomPaint(
            painter: _ChipPainter(c.noteCream),
            child: SizedBox(
                width: 46,
                height: 54,
                child: Align(
                    alignment: const Alignment(0, .72),
                    child: Text(ext.length > 4 ? ext.substring(0, 4) : ext,
                        textScaler: TextScaler.noScaling,
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall!
                            .copyWith(color: c.noteAccent))))));
  }
}

class _ChipPainter extends CustomPainter {
  const _ChipPainter(this.paper);
  final Color paper;
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final sheet = Path()
      ..lineTo(w - 14, 0)
      ..lineTo(w, 14)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawShadow(sheet, const Color(0xFF543216), 2, false);
    canvas.drawPath(sheet, Paint()..color = paper);
    canvas.drawPath(
        Path()
          ..moveTo(w - 14, 0)
          ..lineTo(w, 14)
          ..lineTo(w - 14, 14)
          ..close(),
        Paint()..color = Color.lerp(paper, const Color(0xFF99703E), .38)!);
  }

  @override
  bool shouldRepaint(_ChipPainter old) => old.paper != paper;
}

/// Bìa hồ sơ có tai ghi [label], bên trong là các tờ giấy.
class _Folder extends StatelessWidget {
  const _Folder({required this.label, required this.children});
  final String label;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final manila = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF5F4A30)
        : const Color(0xFFE2C692);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CustomPaint(
          painter: _TabPainter(manila),
          child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 9, 36, 7),
              child:
                  Text(label, style: Theme.of(context).textTheme.titleSmall))),
      Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          decoration: BoxDecoration(
              color: manila,
              image: grainImage,
              borderRadius: const BorderRadius.only(
                  topRight: Radius.circular(10),
                  bottomLeft: Radius.circular(8),
                  bottomRight: Radius.circular(8)),
              boxShadow: c.paperShadow),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final child in children)
              Padding(padding: const EdgeInsets.only(bottom: 10), child: child)
          ])),
    ]);
  }
}

class _TabPainter extends CustomPainter {
  const _TabPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(0, size.height + 1)
        ..lineTo(0, 8)
        ..quadraticBezierTo(0, 0, 8, 0)
        ..lineTo(size.width - 22, 0)
        ..lineTo(size.width, size.height + 1)
        ..close(),
      Paint()..color = color);
  @override
  bool shouldRepaint(_TabPainter old) => old.color != color;
}

/// Một tờ giấy nằm trong bìa hồ sơ.
Widget _sheet(BuildContext context, Widget child) => DecoratedBox(
    decoration: BoxDecoration(
        color: StudyColors.of(context).surface,
        image: grainImage,
        borderRadius: StudyRadius.paper,
        boxShadow: StudyColors.of(context).lift1),
    child: Material(type: MaterialType.transparency, child: child));

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.api, this.subjectId});
  final Api api;
  final int? subjectId;
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int revision = 0;
  String query = '';

  Future<void> upload() async {
    final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'docx', 'pptx', 'txt', 'md'],
        withData: kIsWeb);
    if (result == null) return;
    final file = result.files.single;
    final path = kIsWeb ? null : file.path;
    if (kIsWeb && file.bytes == null) {
      throw ApiException(
          'Trình duyệt không đọc được nội dung tệp. Hãy chọn lại tệp.');
    }
    if (!kIsWeb && path == null) {
      throw ApiException(
          'Không đọc được đường dẫn tệp. Hãy chọn tệp đã tải về máy.');
    }
    await widget.api.upload(path, file.name,
        bytes: file.bytes, subjectId: widget.subjectId);
    if (mounted) {
      setState(() => revision++);
      toast(context, 'Đã tải lên. Mở tài liệu rồi bấm Xử lý để AI đọc tệp.');
    }
  }

  Future<void> _open(Json doc) async {
    await open(context, DocumentScreen(api: widget.api, document: doc));
    if (mounted) setState(() => revision++);
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Heading('Tài liệu',
          subtitle:
              'Tải giáo trình, bài giảng lên để hỏi đáp và tạo quiz, flashcard từ đó.'),
      ActionButton(
          label: 'Tải tài liệu lên', action: upload, errorText: docErrorText),
      const SizedBox(height: 8),
      Text('Nhận tệp PDF, Word (DOCX), PowerPoint (PPTX), TXT hoặc Markdown.',
          textAlign: TextAlign.center,
          style: text.bodyMedium!.copyWith(color: c.inkSoft)),
      const SizedBox(height: 20),
      TextField(
          onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
          decoration: const InputDecoration(
              hintText: 'Tìm theo tên tài liệu',
              prefixIcon: Icon(Icons.search))),
      const SizedBox(height: 20),
      AsyncView(
          key: ValueKey(revision),
          load: () => widget.api.get(
              '/documents?limit=200${widget.subjectId == null ? '' : '&subject_id=${widget.subjectId}'}'),
          builder: (data) {
            final all = rows(data);
            if (all.isEmpty) {
              return const EmptyState(
                  title: 'Chưa có tài liệu nào',
                  message:
                      'Tải lên một tệp PDF, DOCX, PPTX hoặc TXT để tạo quiz, flashcard và hỏi AI.',
                  icon: Icons.description_outlined);
            }
            final list = all
                .where((d) =>
                    '${d['original_name']}'.toLowerCase().contains(query))
                .toList();
            if (list.isEmpty) {
              return const EmptyState(
                  title: 'Không tìm thấy tài liệu',
                  message: 'Thử tìm bằng một từ khác trong tên tệp.',
                  icon: Icons.search_off);
            }
            final failed = list.where((d) => d['status'] == 'FAILED').length;
            final total =
                data is Map ? data['total'] ?? all.length : all.length;
            final count = query.isEmpty
                ? '$total tài liệu'
                : 'Tìm thấy ${list.length} trên $total tài liệu';
            return _Folder(
                label: failed > 0 ? '$count, $failed bị lỗi' : count,
                children: [for (final d in list) _row(context, d)]);
          }),
    ]);
  }

  Widget _row(BuildContext context, Json d) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Pressable(
        child: _sheet(
            context,
            InkWell(
                borderRadius: StudyRadius.paper,
                onTap: () => _open(d),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 10, 12),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                FileChip(d),
                                const SizedBox(width: 14),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(softName(d['original_name']),
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.titleMedium),
                                      Text(_metaText(d),
                                          style: text.bodyMedium!
                                              .copyWith(color: c.inkSoft)),
                                    ])),
                                Icon(Icons.chevron_right, color: c.inkSoft),
                              ]),
                          const SizedBox(height: 10),
                          StatusBadge(documentStatus(d['status']),
                              tone: _statusTone(d['status'])),
                          if (d['processing_error'] != null ||
                              d['status'] == 'FAILED') ...[
                            const SizedBox(height: 8),
                            Text(docErrorText(d['processing_error']),
                                style: text.bodyMedium!
                                    .copyWith(color: c.brickDeep)),
                          ],
                        ])))));
  }
}

class DocumentScreen extends StatefulWidget {
  const DocumentScreen({super.key, required this.api, required this.document});
  final Api api;
  final Json document;
  @override
  State<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends State<DocumentScreen> {
  late Json doc = Map.of(widget.document);
  int revision = 0;
  Future<void> reload() async {
    final data = await widget.api.get('/documents/${doc['id']}');
    if (mounted) {
      setState(() {
        doc = Map<String, dynamic>.from(data as Map);
        revision++;
      });
    }
  }

  Future<void> process() async {
    try {
      final result = await widget.api.post('/documents/${doc['id']}/process');
      if (mounted) {
        final n = result is Map ? result['chunks_created'] : null;
        toast(
            context,
            n == null
                ? 'Đã xử lý xong tài liệu'
                : 'Đã xử lý xong, có $n đoạn trích');
      }
    } catch (_) {
      // Xử lý hỏng cũng làm đổi trạng thái tài liệu
      await reload().catchError((_) {});
      rethrow;
    }
    await reload();
  }

  Future<void> embed() async {
    final result = await widget.api.post('/documents/${doc['id']}/embed');
    if (!mounted) return;
    final n = result is Map ? result['embeddings_created'] : null;
    toast(
        context,
        n is num && n > 0
            ? 'Đã tạo chỉ mục cho $n đoạn trích'
            : 'Chỉ mục đã đầy đủ, không cần tạo thêm');
  }

  Future<void> remove() async {
    if (!await confirm(context,
        'Tệp và các đoạn trích sẽ bị xóa khỏi thư viện của bạn. Không thể hoàn tác.',
        title: 'Xóa tài liệu này?',
        ok: 'Xóa tài liệu',
        cancel: 'Giữ lại',
        danger: true)) {
      return;
    }
    await widget.api.delete('/documents/${doc['id']}');
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final status = doc['status'], ready = status == 'READY';
    final failed = status == 'FAILED' || doc['processing_error'] != null;
    final next = switch (status) {
      'UPLOADED' =>
        'Tài liệu chưa được xử lý. Bấm Xử lý để AI đọc tệp và tách thành các đoạn trích.',
      'PROCESSING' =>
        'AI đang đọc tệp. Việc này có thể mất vài phút, bạn cứ quay lại sau.',
      _ => null
    };
    return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết tài liệu')),
        body: ListView(
            padding: EdgeInsets.fromLTRB(
                20, 8, 20, MediaQuery.paddingOf(context).bottom + 24),
            children: [
              Panel(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FileChip(doc),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Text(softName(doc['original_name']),
                                  style: text.headlineMedium)),
                        ]),
                    const SizedBox(height: 14),
                    StatusBadge(documentStatus(status),
                        tone: _statusTone(status)),
                    const SizedBox(height: 8),
                    Text(_metaText(doc, updated: true),
                        style: text.bodyMedium!.copyWith(color: c.inkSoft)),
                    if (failed) ...[
                      const SizedBox(height: 14),
                      ErrorNote(docErrorText(doc['processing_error'])),
                    ] else if (next != null) ...[
                      const SizedBox(height: 14),
                      Text(next, style: text.bodyLarge),
                    ],
                  ])),
              const SizedBox(height: 20),
              ActionButton(
                  label: ready || failed ? 'Xử lý lại' : 'Xử lý',
                  icon: Icons.auto_fix_high,
                  secondary: ready,
                  errorText: docErrorText,
                  action: process),
              const SizedBox(height: 10),
              // Máy chủ luôn từ chối tạo chỉ mục khi tài liệu chưa sẵn sàng
              ActionButton(
                  label: 'Tạo chỉ mục AI',
                  icon: Icons.hub_outlined,
                  secondary: !ready,
                  enabled: ready,
                  errorText: docErrorText,
                  action: embed),
              const SizedBox(height: 8),
              Text(
                  ready
                      ? 'Chỉ mục giúp hỏi đáp AI và quiz tìm đúng đoạn trong tài liệu.'
                      : 'Xử lý xong mới tạo được chỉ mục cho hỏi đáp AI.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium!.copyWith(color: c.inkSoft)),
              const SizedBox(height: 28),
              Text('Đoạn trích', style: text.headlineMedium),
              const SizedBox(height: 12),
              AsyncView(
                  key: ValueKey(revision),
                  load: () => widget.api.get('/documents/${doc['id']}/chunks'),
                  builder: (data) {
                    final chunks = rows(data);
                    if (chunks.isEmpty) {
                      return const EmptyState(
                          title: 'Chưa có đoạn trích',
                          message:
                              'Đoạn trích xuất hiện sau khi tài liệu được xử lý.',
                          icon: Icons.short_text);
                    }
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final chunk in chunks) _chunk(context, chunk)
                        ]);
                  }),
              const SizedBox(height: 16),
              ActionButton(
                  label: 'Xóa tài liệu',
                  icon: Icons.delete_outline,
                  secondary: true,
                  danger: true,
                  errorText: docErrorText,
                  action: remove),
            ]));
  }

  Widget _chunk(BuildContext context, Json chunk) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final from = chunk['page_start'], to = chunk['page_end'];
    return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DecoratedBox(
            decoration: paperDecoration(context),
            child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Text(
                                'Đoạn ${(chunk['chunk_index'] as int) + 1}',
                                style:
                                    text.titleSmall!.copyWith(color: c.link))),
                        if (from != null)
                          Text(
                              to != null && to != from
                                  ? 'Trang $from–$to'
                                  : 'Trang $from',
                              style:
                                  text.bodyMedium!.copyWith(color: c.inkSoft)),
                      ]),
                      const SizedBox(height: 6),
                      SelectableText('${chunk['content']}',
                          style: text.bodyLarge),
                    ]))));
  }
}

/// Selection is based on backend READY state; raw document IDs are never typed by users.
class DocumentPicker extends StatefulWidget {
  const DocumentPicker({super.key, required this.api});
  final Api api;
  @override
  State<DocumentPicker> createState() => _DocumentPickerState();
}

class _DocumentPickerState extends State<DocumentPicker> {
  static const _limit = 20;
  final Set<int> selected = {};

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Scaffold(
        appBar: AppBar(title: const Text('Chọn tài liệu nguồn')),
        body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: [
              Text('Chọn tài liệu để AI dựa vào, tối đa $_limit tài liệu.',
                  style: text.bodyLarge!.copyWith(color: c.inkSoft)),
              const SizedBox(height: 20),
              AsyncView(
                  load: () => widget.api.get('/documents?limit=200'),
                  builder: (data) {
                    final docs = rows(data)
                        .where((d) => d['status'] == 'READY')
                        .toList();
                    if (docs.isEmpty) {
                      return const EmptyState(
                          title: 'Chưa có tài liệu sẵn sàng',
                          message:
                              'Vào tab Tài liệu để tải lên và xử lý tài liệu trước.',
                          icon: Icons.description_outlined);
                    }
                    return _Folder(
                        label: '${docs.length} tài liệu sẵn sàng',
                        children: [for (final d in docs) _row(context, d)]);
                  })
            ]),
        bottomNavigationBar: DecoratedBox(
            decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.line))),
            child: SafeArea(
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                    child: FilledButton(
                        onPressed: selected.isEmpty
                            ? null
                            : () => Navigator.pop(context, selected.toList()),
                        child: Text(selected.isEmpty
                            ? 'Chưa chọn tài liệu nào'
                            : 'Sử dụng ${selected.length} tài liệu'))))));
  }

  Widget _row(BuildContext context, Json d) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final on = selected.contains(d['id']);
    return _sheet(
        context,
        CheckboxListTile(
            contentPadding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            shape:
                const RoundedRectangleBorder(borderRadius: StudyRadius.paper),
            secondary: FileChip(d),
            selected: on,
            selectedTileColor: c.clayTint.withOpacity(.6),
            title: Text(softName(d['original_name']),
                style: text.titleMedium!.copyWith(color: c.ink)),
            subtitle: Text(_metaText(d),
                style: text.bodyMedium!.copyWith(color: c.inkSoft)),
            value: on,
            onChanged: !on && selected.length >= _limit
                ? null
                : (v) => setState(() => v == true
                    ? selected.add(d['id'] as int)
                    : selected.remove(d['id']))));
  }
}
