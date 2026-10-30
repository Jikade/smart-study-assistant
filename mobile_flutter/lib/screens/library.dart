import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

String documentStatus(dynamic value) => switch (value) {
      'READY' => 'Sẵn sàng',
      'UPLOADED' => 'Chờ xử lý',
      'PROCESSING' => 'Đang xử lý',
      'FAILED' => 'Xử lý thất bại',
      _ => '$value'
    };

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
        allowedExtensions: ['pdf', 'docx', 'txt', 'md'],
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
      toast(context, 'Đã tải lên. Mở tài liệu và chọn Xử lý tài liệu.');
    }
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Heading('Thư viện của bạn',
            subtitle: 'Biến tài liệu thành kiến thức mỗi ngày.'),
        Reveal(
            child: Panel(
                color: brand.withOpacity(.10),
                child: Column(children: [
                  Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                          color: brand.withOpacity(.14),
                          shape: BoxShape.circle),
                      child: const Icon(Icons.cloud_upload_outlined,
                          size: 34, color: brand)),
                  const SizedBox(height: 12),
                  const Text('Thêm nguồn kiến thức mới',
                      style:
                          TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 6),
                  const Text('PDF, Word, TXT hoặc Markdown',
                      style: TextStyle(color: muted, fontSize: 12)),
                  const SizedBox(height: 16),
                  ActionButton(
                      label: 'Tải tài liệu lên',
                      icon: Icons.add,
                      action: upload)
                ]))),
        const SizedBox(height: 24),
        TextField(
            onChanged: (v) => setState(() => query = v.toLowerCase()),
            decoration: const InputDecoration(
                hintText: 'Tìm theo tên tài liệu',
                prefixIcon: Icon(Icons.search))),
        const SizedBox(height: 20),
        AsyncView(
            key: ValueKey(revision),
            load: () => widget.api.get(
                '/documents?limit=200${widget.subjectId == null ? '' : '&subject_id=${widget.subjectId}'}'),
            builder: (data) {
              final all = rows(data),
                  list = all
                      .where((d) =>
                          '${d['original_name']}'.toLowerCase().contains(query))
                      .toList();
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                        '${data['total'] ?? all.length} tài liệu • hiển thị ${list.length}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, color: muted)),
                    const SizedBox(height: 14),
                    if (list.isEmpty)
                      EmptyState(
                          title: query.isEmpty
                              ? 'Thư viện đang trống'
                              : 'Không tìm thấy tài liệu',
                          message: query.isEmpty
                              ? 'Tải tài liệu đầu tiên để tạo quiz, flashcard và hỏi AI.'
                              : 'Thử tìm bằng một từ khóa khác.'),
                    for (final e in list.indexed)
                      Reveal(
                          delay: 40 * (e.$1 > 6 ? 6 : e.$1),
                          child: ItemTile(
                              title: '${e.$2['original_name']}',
                              subtitle:
                                  '${documentStatus(e.$2['status'])} • ${((e.$2['file_size_bytes'] as num? ?? 0) / 1024).round()} KB',
                              icon: Icons.description_outlined,
                              onTap: () async {
                                await open(
                                    context,
                                    DocumentScreen(
                                        api: widget.api, document: e.$2));
                                if (mounted) setState(() => revision++);
                              }))
                  ]);
            }),
      ]);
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

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Chi tiết tài liệu')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Panel(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.description_rounded, color: brand, size: 46),
          const SizedBox(height: 18),
          Text('${doc['original_name']}',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          Chip(label: Text(documentStatus(doc['status']))),
          if (doc['processing_error'] != null)
            Text('${doc['processing_error']}',
                style: const TextStyle(color: Colors.red))
        ])),
        const SizedBox(height: 20),
        ActionButton(
            label: 'Xử lý tài liệu',
            icon: Icons.auto_fix_high,
            action: () async {
              await widget.api.post('/documents/${doc['id']}/process');
              await reload();
            }),
        const SizedBox(height: 10),
        ActionButton(
            label: 'Tạo embedding cho hỏi đáp AI',
            icon: Icons.hub_outlined,
            secondary: true,
            action: () async {
              await widget.api.post('/documents/${doc['id']}/embed');
              if (context.mounted) toast(context, 'Đã tạo embedding');
            }),
        const SizedBox(height: 24),
        const Heading('Nội dung đã trích xuất'),
        AsyncView(
            key: ValueKey(revision),
            load: () => widget.api.get('/documents/${doc['id']}/chunks'),
            builder: (data) {
              final chunks = rows(data);
              return chunks.isEmpty
                  ? const EmptyState(
                      title: 'Chưa có nội dung trích xuất',
                      message: 'Chọn Xử lý tài liệu để bắt đầu.')
                  : Column(children: [
                      for (final c in chunks)
                        Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Panel(
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                  Text('Đoạn ${(c['chunk_index'] as int) + 1}',
                                      style: const TextStyle(
                                          color: brand,
                                          fontWeight: FontWeight.bold)),
                                  const SizedBox(height: 8),
                                  SelectableText('${c['content']}')
                                ])))
                    ]);
            }),
        const SizedBox(height: 20),
        ActionButton(
            label: 'Xóa tài liệu',
            icon: Icons.delete_outline,
            secondary: true,
            action: () async {
              if (!await confirm(
                  context, 'Xóa tài liệu và dữ liệu trích xuất liên quan?')) {
                return;
              }
              await widget.api.delete('/documents/${doc['id']}');
              if (context.mounted) Navigator.pop(context);
            }),
      ]));
}

/// Selection is based on backend READY state; raw document IDs are never typed by users.
class DocumentPicker extends StatefulWidget {
  const DocumentPicker({super.key, required this.api});
  final Api api;
  @override
  State<DocumentPicker> createState() => _DocumentPickerState();
}

class _DocumentPickerState extends State<DocumentPicker> {
  final Set<int> selected = {};
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Chọn tài liệu nguồn')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const Text('Chọn tài liệu đã xử lý. Tối đa 20 tài liệu.',
            style: TextStyle(color: muted)),
        const SizedBox(height: 16),
        AsyncView(
            load: () => widget.api.get('/documents?limit=200'),
            builder: (data) {
              final docs =
                  rows(data).where((d) => d['status'] == 'READY').toList();
              return docs.isEmpty
                  ? const EmptyState(
                      title: 'Chưa có tài liệu sẵn sàng',
                      message: 'Tải tài liệu lên và xử lý trước khi tiếp tục.')
                  : Column(children: [
                      for (final d in docs)
                        CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text('${d['original_name']}'),
                            value: selected.contains(d['id']),
                            onChanged: (v) => setState(() {
                                  if (v == true && selected.length < 20) {
                                    selected.add(d['id'] as int);
                                  } else if (v == false) {
                                    selected.remove(d['id']);
                                  }
                                }))
                    ]);
            })
      ]),
      bottomNavigationBar: SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: FilledButton(
                  onPressed: selected.isEmpty
                      ? null
                      : () => Navigator.pop(context, selected.toList()),
                  child: Text('Sử dụng ${selected.length} tài liệu')))));
}
