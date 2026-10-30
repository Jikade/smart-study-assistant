import 'dart:async';
import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'library.dart';
import 'advanced.dart';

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
    final result = await open<bool>(context, GenerateScreen(api: widget.api, deck: decks));
    if (result == true && mounted) setState(() => revision++);
  }
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Heading('Luyện tập mỗi ngày', subtitle: 'Hiểu sâu hơn. Ghi nhớ lâu hơn.'), SegmentedButton<bool>(segments: const [ButtonSegment(value: false, label: Text('Quiz'), icon: Icon(Icons.quiz_outlined)), ButtonSegment(value: true, label: Text('Flashcard'), icon: Icon(Icons.style_outlined))], selected: {decks}, onSelectionChanged: (v) => setState(() => decks = v.first)), const SizedBox(height: 20),
    ActionButton(label: decks ? 'Tạo bộ thẻ từ tài liệu' : 'Tạo quiz từ tài liệu', icon: Icons.auto_awesome, action: create),
    const SizedBox(height: 8), ActionButton(label: decks ? 'Tạo bộ thẻ thủ công' : 'Tạo quiz thủ công', icon: Icons.edit_note, secondary: true, action: () async { final made = await open<bool>(context, decks ? ManualDeckScreen(api: widget.api) : ManualQuizScreen(api: widget.api)); if (made == true && mounted) setState(() => revision++); }),
    if (decks) ...[const SizedBox(height: 8), ActionButton(label: 'Ôn thẻ đến hạn', icon: Icons.schedule, secondary: true, action: () async { final data = await widget.api.get('/flashcards/due'); if (!context.mounted) return; await open(context, ReviewScreen(api: widget.api, cards: rows(data), title: 'Thẻ đến hạn')); if (mounted) setState(() => revision++); })],
    const SizedBox(height: 24), AsyncView(key: ValueKey('$decks/$revision'), load: () => widget.api.get(decks ? '/flashcards/decks' : '/quizzes'), builder: (data) { final list = rows(data); return list.isEmpty ? EmptyState(title: decks ? 'Chưa có bộ thẻ' : 'Chưa có bài quiz', message: 'Chọn tài liệu đã xử lý để tạo nội dung luyện tập.') : Column(children: [for (final item in list) ItemTile(title: '${item['title']}', subtitle: decks ? 'Chạm để ôn tập' : '${item['question_count']} câu hỏi • ${item['difficulty']}', icon: decks ? Icons.style_outlined : Icons.quiz_outlined, onTap: () async {
      await open(context, LearningDetail(api: widget.api, item: item, deck: decks));
      if (mounted) setState(() => revision++);
    })]); }),
  ]);
}
class GenerateScreen extends StatefulWidget {
  const GenerateScreen({super.key, required this.api, required this.deck});
  final Api api;
  final bool deck;
  @override
  State<GenerateScreen> createState() => _GenerateScreenState();
}
const quizModes = {'v5': 'V5 câu hỏi mới ngẫu nhiên (khuyến nghị)', 'normal': 'AI V4 / thường', 'weak': 'Chủ đề yếu', 'adaptive': 'Thích ứng', 'due': 'Đến hạn ôn'};
const quizEndpoints = {'v5': '/quizzes/generate-v5', 'normal': '/quizzes/generate', 'weak': '/quizzes/generate-weak-topic', 'adaptive': '/quizzes/generate-adaptive', 'due': '/quizzes/generate-due'};
class _GenerateScreenState extends State<GenerateScreen> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController();
  final count = TextEditingController(text: '5');
  final duration = TextEditingController();
  final perSection = TextEditingController(text: '2');
  List<int> docs = [];
  int? subjectId;
  String mode = 'v5', family = 'general', visibility = 'PRIVATE';
  bool get v5 => !widget.deck && mode == 'v5';
  @override
  void dispose() { title.dispose(); count.dispose(); duration.dispose(); perSection.dispose(); super.dispose(); }
  Json _body() {
    if (widget.deck) return {'title': title.text.trim(), 'document_ids': docs, 'subject_id': subjectId, 'card_count': int.parse(count.text)};
    final body = <String, dynamic>{'title': title.text.trim(), 'document_ids': docs, 'subject_id': subjectId, 'question_count': int.parse(count.text), if (duration.text.trim().isNotEmpty) 'duration_minutes': int.parse(duration.text.trim())};
    if (v5) body.addAll({'visibility': visibility, 'subject_family': family, 'max_per_section': int.parse(perSection.text)});
    return body;
  }
  String? _positive(String? v) { if (v == null || v.trim().isEmpty) return null; final n = int.tryParse(v); return n == null || n < 1 ? 'Nhập số ≥ 1' : null; }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(widget.deck ? 'Tạo flashcard' : 'Tạo quiz')), body: Form(key: form, child: ListView(padding: const EdgeInsets.all(20), children: [const Heading('Từ tài liệu đến luyện tập', subtitle: 'Nội dung được tạo bởi hệ thống AI của dự án.'),
    if (!widget.deck) ...[DropdownButtonFormField<String>(value: mode, isExpanded: true, decoration: const InputDecoration(labelText: 'Kiểu tạo'), items: [for (final e in quizModes.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() { mode = v!; if (v == 'v5' && (int.tryParse(count.text) ?? 0) > 5) count.text = '5'; })), const SizedBox(height: 16)],
    TextFormField(controller: title, decoration: const InputDecoration(labelText: 'Tên bộ luyện tập'), maxLength: 300, validator: (v) => v == null || v.trim().isEmpty ? 'Nhập tên bộ luyện tập' : null), const SizedBox(height: 16),
    SubjectField(api: widget.api, required: v5, onChanged: (v) => subjectId = v), const SizedBox(height: 16),
    TextFormField(controller: count, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.deck ? 'Số thẻ (1–100)' : v5 ? 'Số câu hỏi V5 (1–5)' : 'Số câu hỏi (1–50)'), validator: (v) { final n = int.tryParse(v ?? ''); final max = widget.deck ? 100 : v5 ? 5 : 50; return n == null || n < 1 || n > max ? 'Số lượng không hợp lệ' : null; }),
    if (!widget.deck) ...[const SizedBox(height: 16),
      TextFormField(controller: duration, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Thời lượng (phút, tuỳ chọn)'), validator: _positive)],
    if (v5) ...[const SizedBox(height: 16), DropdownButtonFormField<String>(value: family, decoration: const InputDecoration(labelText: 'Nhóm môn'), items: const [DropdownMenuItem(value: 'general', child: Text('Chung')), DropdownMenuItem(value: 'history', child: Text('Lịch sử')), DropdownMenuItem(value: 'economics', child: Text('Kinh tế')), DropdownMenuItem(value: 'biology', child: Text('Sinh học')), DropdownMenuItem(value: 'physics', child: Text('Vật lý')), DropdownMenuItem(value: 'geography', child: Text('Địa lý'))], onChanged: (v) => setState(() => family = v!)), const SizedBox(height: 16),
      TextFormField(controller: perSection, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Tối đa mỗi mục (1–50)'), validator: (v) { final n = int.tryParse(v ?? ''); return n == null || n < 1 || n > 50 ? 'Nhập 1–50' : null; }), const SizedBox(height: 16),
      DropdownButtonFormField<String>(value: visibility, decoration: const InputDecoration(labelText: 'Quyền xem'), items: const [DropdownMenuItem(value: 'PRIVATE', child: Text('Riêng tư')), DropdownMenuItem(value: 'UNLISTED', child: Text('Không công khai')), DropdownMenuItem(value: 'PUBLIC', child: Text('Công khai'))], onChanged: (v) => setState(() => visibility = v!))],
    const SizedBox(height: 20), OutlinedButton.icon(onPressed: () async { final result = await open<List<int>>(context, DocumentPicker(api: widget.api)); if (result != null && mounted) setState(() => docs = result); }, icon: const Icon(Icons.folder_open), label: Text(docs.isEmpty ? 'Chọn tài liệu nguồn' : 'Đã chọn ${docs.length} tài liệu')), const SizedBox(height: 24),
    if (v5) ...[ActionButton(label: 'Xem trước (chưa lưu)', icon: Icons.visibility_outlined, secondary: true, action: () async {
      if (!form.currentState!.validate()) return;
      if (docs.isEmpty) throw ApiException('Vui lòng chọn ít nhất một tài liệu.');
      final b = _body();
      final data = await widget.api.post('/quizzes/generate-v5-preview', {'subject_id': b['subject_id'], 'document_ids': b['document_ids'], 'question_count': b['question_count'], 'subject_family': family, 'max_per_section': b['max_per_section']});
      if (context.mounted) await open(context, QuizPreviewScreen(data: Map<String, dynamic>.from(data as Map)));
    }), const SizedBox(height: 10)],
    ActionButton(label: 'Tạo nội dung', icon: Icons.auto_awesome, action: () async {
      if (!form.currentState!.validate()) return;
      if (docs.isEmpty && (widget.deck ? false : mode == 'v5' || mode == 'normal')) throw ApiException('Vui lòng chọn ít nhất một tài liệu.');
      await widget.api.post(widget.deck ? '/flashcards/decks/generate' : quizEndpoints[mode]!, _body());
      if (context.mounted) Navigator.pop(context, true);
    }), const SizedBox(height: 16), const Text('Quá trình tạo nội dung có thể mất vài phút. Vui lòng đợi phản hồi của máy chủ.', style: TextStyle(color: muted), textAlign: TextAlign.center)])));
}
class LearningDetail extends StatelessWidget {
  const LearningDetail({super.key, required this.api, required this.item, required this.deck});
  final Api api;
  final Json item;
  final bool deck;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Sẵn sàng luyện tập')), body: ListView(padding: const EdgeInsets.all(24), children: [Panel(color: brand.withOpacity(.14), child: Column(children: [Icon(deck ? Icons.style_rounded : Icons.quiz_rounded, size: 72, color: brand), const SizedBox(height: 24), Text('${item['title']}', style: Theme.of(context).textTheme.headlineMedium, textAlign: TextAlign.center), const SizedBox(height: 14), Text(deck ? 'Lật thẻ, tự đánh giá và ôn tập đúng lúc.' : '${item['question_count']} câu hỏi • ${item['duration_minutes'] ?? 'Không giới hạn'} ${item['duration_minutes'] == null ? 'thời gian' : 'phút'}', textAlign: TextAlign.center)])), const SizedBox(height: 24), ActionButton(label: 'Bắt đầu học', icon: Icons.play_arrow_rounded, action: () async {
    final data = await api.get(deck ? '/flashcards/decks/${item['id']}' : '/quizzes/${item['id']}');
    if (!context.mounted) return;
    if (deck) { await open(context, ReviewScreen(api: api, cards: rows(data['cards']), title: '${item['title']}')); }
    else {
      final attempt = await api.post('/quizzes/${item['id']}/attempts');
      if (context.mounted) await open(context, QuizScreen(api: api, attempt: Map<String, dynamic>.from(attempt as Map), title: '${item['title']}'));
    }
  }), if (!deck && item['status'] != 'PUBLISHED') ...[const SizedBox(height: 16), ActionButton(label: 'Xuất bản quiz', icon: Icons.publish, secondary: true, action: () async { await api.post('/quizzes/${item['id']}/publish'); if (context.mounted) { toast(context, 'Đã xuất bản quiz'); Navigator.pop(context); } })], const SizedBox(height: 16), ActionButton(label: 'Chia sẻ lên cộng đồng', icon: Icons.people_outline, secondary: true, action: () async {
    if (!await confirm(context, 'Công khai bộ luyện tập này trên cộng đồng?')) return;
    await api.post('/community/posts', {if (deck) 'flashcard_deck_id': item['id'] else 'quiz_id': item['id'], 'title': item['title']});
    if (context.mounted) toast(context, 'Đã chia sẻ lên cộng đồng');
  })]));
}
class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, required this.api, required this.attempt, required this.title});
  final Api api;
  final Json attempt;
  final String title;
  @override
  State<QuizScreen> createState() => _QuizScreenState();
}
class _QuizScreenState extends State<QuizScreen> {
  late final List<Json> questions = rows(widget.attempt['questions']);
  final Map<int, int> answers = {};
  int index = 0;
  bool busy = false, submitted = false;
  Json? result;
  Timer? timer;
  DateTime? deadline;
  Duration? remaining;
  @override
  void initState() {
    super.initState();
    final minutes = widget.attempt['duration_minutes'] as int?;
    if (minutes != null) {
      deadline = DateTime.parse(widget.attempt['started_at'] as String).add(Duration(minutes: minutes));
      tick(); timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
    }
  }
  void tick() {
    if (!mounted || result != null) return;
    final d = deadline!.difference(DateTime.now());
    setState(() => remaining = d.isNegative ? Duration.zero : d);
    if (d.inSeconds <= 0) timer?.cancel();
  }
  @override
  void dispose() { timer?.cancel(); super.dispose(); }
  Future<void> submit() async {
    if (busy) return;
    if (!submitted && !await confirm(context, 'Nộp bài với ${answers.length}/${questions.length} câu đã trả lời?')) return;
    if (!mounted) return;
    setState(() => busy = true);
    try {
      if (!submitted) {
        try { await widget.api.post('/quizzes/attempts/${widget.attempt['attempt_id']}/submit', {'answers': [for (final q in questions) {'question_id': q['id'], 'selected_option_id': answers[q['id']]}]}); submitted = true; }
        on ApiException catch (e) { if (e.status != 409) rethrow; submitted = true; }
      }
      final data = await widget.api.get('/quizzes/attempts/${widget.attempt['attempt_id']}/result');
      timer?.cancel(); if (mounted) setState(() => result = Map<String, dynamic>.from(data as Map));
    } catch (e) { if (mounted) toast(context, e); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) {
    if (result != null) return Scaffold(appBar: AppBar(title: const Text('Kết quả luyện tập')), body: ListView(padding: const EdgeInsets.all(20), children: [Panel(color: brand.withOpacity(.14), child: Column(children: [const Icon(Icons.emoji_events_outlined, color: brand, size: 66), const SizedBox(height: 16), Text('${result!['percentage'] ?? 0}%', style: const TextStyle(fontSize: 44, color: brand, fontWeight: FontWeight.w800)), const Text('Bạn đã hoàn thành bài luyện tập!'), const SizedBox(height: 10), Text('Đúng: ${result!['correct_count']} • Sai: ${result!['wrong_count']} • Bỏ trống: ${result!['unanswered_count']}', textAlign: TextAlign.center)])), const SizedBox(height: 24), for (final a in rows(result!['answers'])) Padding(padding: const EdgeInsets.only(bottom: 14), child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(a['is_correct'] == true ? Icons.check_circle_outline : Icons.info_outline, color: a['is_correct'] == true ? Colors.teal : Colors.orange), const SizedBox(height: 10), Text('${a['question_text']}', style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text('Bạn chọn: ${a['selected_option']?['option_text'] ?? 'Chưa trả lời'}'), Text('Đáp án: ${a['correct_option']?['option_text'] ?? '—'}', style: const TextStyle(color: Colors.teal)), if (a['explanation'] != null) ...[const Divider(), Text('${a['explanation']}')]])))]));
    if (questions.isEmpty) return Scaffold(appBar: AppBar(title: Text(widget.title)), body: const EmptyState(title: 'Bài quiz chưa có câu hỏi'));
    final q = questions[index];
    final locked = busy || submitted || remaining == Duration.zero;
    return PopScope(canPop: false, onPopInvokedWithResult: (didPop, value) async { if (didPop || busy) return; if (await confirm(context, 'Rời bài làm? Các lựa chọn chưa nộp sẽ không được lưu.')) { if (context.mounted) Navigator.pop(context); } }, child: Scaffold(appBar: AppBar(title: Text(widget.title)), body: ListView(padding: const EdgeInsets.all(20), children: [Row(children: [Text('Câu ${index + 1} / ${questions.length}', style: const TextStyle(color: brand, fontWeight: FontWeight.bold)), const Spacer(), if (remaining != null) Text('${remaining!.inMinutes}:${(remaining!.inSeconds % 60).toString().padLeft(2, '0')}', style: const TextStyle(fontWeight: FontWeight.bold))]), const SizedBox(height: 12), TweenAnimationBuilder<double>(tween: Tween(end: answers.length / questions.length), duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic, builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 8, borderRadius: BorderRadius.circular(8))), const SizedBox(height: 24), AnimatedSwitcher(duration: const Duration(milliseconds: 220), child: Text('${q['question_text']}', key: ValueKey(index), style: Theme.of(context).textTheme.titleLarge)), const SizedBox(height: 24), for (final option in rows(q['options'])) AnimatedContainer(duration: const Duration(milliseconds: 200), curve: Curves.easeOut, margin: const EdgeInsets.only(bottom: 12), decoration: BoxDecoration(color: answers[q['id']] == option['id'] ? brand.withOpacity(.14) : Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(20), border: Border.all(width: answers[q['id']] == option['id'] ? 2 : 1, color: answers[q['id']] == option['id'] ? brand : line)), child: RadioListTile<int>(value: option['id'] as int, groupValue: answers[q['id']], onChanged: locked ? null : (v) => setState(() => answers[q['id'] as int] = v!), title: Text('${option['option_key']}. ${option['option_text']}'), contentPadding: const EdgeInsets.all(10))), const SizedBox(height: 12), Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [TextButton.icon(onPressed: index == 0 || busy ? null : () => setState(() => index--), icon: const Icon(Icons.arrow_back), label: const Text('Câu trước')), TextButton.icon(onPressed: index == questions.length - 1 || busy ? null : () => setState(() => index++), icon: const Icon(Icons.arrow_forward), label: const Text('Câu tiếp'))]), if (remaining == Duration.zero) const Text('Đã hết thời gian. Hãy nộp bài để xem kết quả.', style: TextStyle(color: Colors.orange)), const SizedBox(height: 24), FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Đang gửi…' : submitted ? 'Tải lại kết quả' : 'Nộp bài • ${answers.length}/${questions.length} câu'))])));
  }
}
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key, required this.api, required this.cards, required this.title});
  final Api api;
  final List<Json> cards;
  final String title;
  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}
class _ReviewScreenState extends State<ReviewScreen> {
  int index = 0;
  bool flipped = false, busy = false;
  DateTime started = DateTime.now();
  Future<void> rate(int rating) async {
    if (busy) return;
    setState(() => busy = true);
    try { await widget.api.post('/flashcards/${widget.cards[index]['id']}/review', {'rating': rating, 'response_time_ms': DateTime.now().difference(started).inMilliseconds}); if (mounted) setState(() { index++; flipped = false; started = DateTime.now(); }); }
    catch (e) { if (mounted) toast(context, e); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) {
    final complete = index >= widget.cards.length;
    return Scaffold(appBar: AppBar(title: Text(widget.title)), body: ListView(padding: const EdgeInsets.all(24), children: complete ? [EmptyState(title: widget.cards.isEmpty ? 'Không có thẻ cần ôn' : 'Hoàn thành buổi ôn tập!', message: widget.cards.isEmpty ? 'Hãy quay lại sau hoặc chọn một bộ thẻ.' : 'Lịch ôn tiếp theo đã được hệ thống cập nhật.', icon: Icons.check_circle_outline), FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Quay lại'))] : [Text('THẺ ${index + 1} / ${widget.cards.length}', textAlign: TextAlign.center, style: const TextStyle(letterSpacing: 1.5, color: muted)), const SizedBox(height: 18), LinearProgressIndicator(value: index / widget.cards.length, borderRadius: BorderRadius.circular(8)), const SizedBox(height: 28), GestureDetector(onTap: busy ? null : () => setState(() => flipped = !flipped), child: AnimatedContainer(duration: const Duration(milliseconds: 220), constraints: const BoxConstraints(minHeight: 300), padding: const EdgeInsets.all(28), decoration: BoxDecoration(color: flipped ? brand.withOpacity(.14) : Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(28), border: Border.all(color: const Color(0xFFBFE6E0))), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(flipped ? 'ĐÁP ÁN' : 'CÂU HỎI', style: const TextStyle(fontSize: 11, color: brand, letterSpacing: 2)), const SizedBox(height: 28), AnimatedSwitcher(duration: const Duration(milliseconds: 320), transitionBuilder: (child, anim) => ScaleTransition(scale: Tween(begin: .85, end: 1.0).animate(anim), child: FadeTransition(opacity: anim, child: child)), child: Text('${widget.cards[index][flipped ? 'back_text' : 'front_text']}', key: ValueKey('$index$flipped'), style: const TextStyle(fontSize: 23, fontWeight: FontWeight.w600, height: 1.5), textAlign: TextAlign.center)), const SizedBox(height: 28), const Icon(Icons.touch_app_outlined, color: muted)]))), const SizedBox(height: 18), if (!flipped) OutlinedButton(onPressed: busy ? null : () => setState(() => flipped = true), child: const Text('Lật thẻ xem đáp án')), if (flipped) ...[const Text('Bạn nhớ nội dung này đến mức nào?', textAlign: TextAlign.center), const SizedBox(height: 12), Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [for (final entry in {0: 'Học lại', 1: 'Khó', 2: 'Nhớ', 3: 'Dễ'}.entries) OutlinedButton(onPressed: busy ? null : () => rate(entry.key), child: Text(entry.value))])], if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))]));
  }
}
