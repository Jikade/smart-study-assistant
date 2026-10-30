import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import 'library.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, required this.api});
  final Api api;
  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}
class _ConversationsScreenState extends State<ConversationsScreen> {
  int revision = 0;
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Trợ lý AI')), body: ListView(padding: const EdgeInsets.all(20), children: [const Heading('Cùng tìm lời giải', subtitle: 'Hỏi đáp dựa trên tài liệu bạn chọn.'), ActionButton(label: 'Cuộc trò chuyện mới', icon: Icons.add_comment_outlined, action: () async {
    final ids = await open<List<int>>(context, DocumentPicker(api: widget.api));
    if (ids == null || !context.mounted) return;
    final body = await fieldsDialog(context, 'Đặt tên cuộc trò chuyện', {'title': 'Tên cuộc trò chuyện'});
    if (body == null) return;
    final convo = await widget.api.post('/chat/conversations', {...body, 'document_ids': ids});
    if (!context.mounted) return;
    await open(context, ChatScreen(api: widget.api, conversation: Map<String, dynamic>.from(convo as Map)));
    if (mounted) setState(() => revision++);
  }), const SizedBox(height: 22), AsyncView(key: ValueKey(revision), load: () => widget.api.get('/chat/conversations'), builder: (data) { final list = rows(data); return list.isEmpty ? const EmptyState(title: 'Bắt đầu cuộc trò chuyện đầu tiên', message: 'Chọn tài liệu và đặt câu hỏi cho trợ lý AI.', icon: Icons.forum_outlined) : Column(children: [for (final c in list) ItemTile(title: '${c['title'] ?? 'Cuộc trò chuyện'}', subtitle: 'Tiếp tục trao đổi', icon: Icons.chat_bubble_outline, onTap: () => open(context, ChatScreen(api: widget.api, conversation: c)))]); })]));
}
class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.api, required this.conversation});
  final Api api;
  final Json conversation;
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}
class _ChatScreenState extends State<ChatScreen> {
  final input = TextEditingController();
  final scroll = ScrollController();
  List<Json> messages = [];
  bool loading = true, sending = false;
  String? error;
  @override
  void initState() { super.initState(); load(); }
  @override
  void dispose() { input.dispose(); scroll.dispose(); super.dispose(); }
  Future<void> load() async {
    setState(() { loading = true; error = null; });
    try { final data = await widget.api.get('/chat/conversations/${widget.conversation['id']}/messages'); if (mounted) setState(() => messages = rows(data)); }
    catch (e) { if (mounted) setState(() => error = '$e'); }
    finally { if (mounted) { setState(() => loading = false); bottom(); } }
  }
  void bottom() { WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted && scroll.hasClients) scroll.animateTo(scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut); }); }
  Future<void> send() async {
    final question = input.text.trim();
    if (question.isEmpty || sending || loading || error != null) return;
    setState(() => sending = true);
    try {
      final result = await widget.api.post('/chat/conversations/${widget.conversation['id']}/ask', {'question': question, 'input_mode': 'TEXT'});
      if (!mounted) return;
      setState(() { messages.add({'role': 'USER', 'content': question}); messages.add({'role': 'ASSISTANT', 'content': result['answer']}); input.clear(); }); bottom();
    } catch (e) { if (mounted) { toast(context, e); await load(); } }
    finally { if (mounted) setState(() => sending = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text('${widget.conversation['title'] ?? 'Trợ lý AI'}')), body: SafeArea(child: Column(children: [
    Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10), color: brand.withOpacity(.10), child: const Row(children: [Icon(Icons.verified_outlined, size: 16, color: brand), SizedBox(width: 8), Expanded(child: Text('AI trả lời dựa trên tài liệu đã chọn', style: TextStyle(color: brandDeep, fontSize: 12, fontWeight: FontWeight.w500)))])),
    Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : error != null ? Center(child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(error!), TextButton(onPressed: load, child: const Text('Thử lại'))]))) : messages.isEmpty ? const Center(child: EmptyState(title: 'Bạn muốn hiểu rõ điều gì?', message: 'Thử hỏi: Tóm tắt các ý chính trong tài liệu.', icon: Icons.auto_awesome)) : ListView.builder(controller: scroll, padding: const EdgeInsets.all(20), itemCount: messages.length, itemBuilder: (context, i) {
      final m = messages[i], isUser = '${messages[i]['role']}'.toUpperCase() == 'USER';
      return Align(alignment: isUser ? Alignment.centerRight : Alignment.centerLeft, child: Reveal(child: Container(margin: const EdgeInsets.only(bottom: 16), padding: const EdgeInsets.all(16), constraints: const BoxConstraints(maxWidth: 560), decoration: BoxDecoration(color: isUser ? brand : Theme.of(context).colorScheme.surface, border: isUser ? null : Border.all(color: line), borderRadius: BorderRadius.only(topLeft: const Radius.circular(20), topRight: const Radius.circular(20), bottomLeft: Radius.circular(isUser ? 20 : 4), bottomRight: Radius.circular(isUser ? 4 : 20))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(isUser ? 'BẠN' : 'SMART STUDY AI', style: TextStyle(color: isUser ? Colors.white70 : brand, fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w700)), const SizedBox(height: 8), SelectableText('${m['content']}', style: TextStyle(color: isUser ? Colors.white : Theme.of(context).colorScheme.onSurface, height: 1.6))]))));
    })),
    if (sending) const Padding(padding: EdgeInsets.all(10), child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)), SizedBox(width: 10), Text('Đang đọc tài liệu và trả lời…', style: TextStyle(color: muted))])),
    Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: TextField(controller: input, minLines: 1, maxLines: 5, enabled: !sending, decoration: const InputDecoration(hintText: 'Nhập câu hỏi của bạn…'))), const SizedBox(width: 10), IconButton.filled(style: IconButton.styleFrom(minimumSize: const Size(50, 50)), tooltip: 'Gửi câu hỏi', onPressed: sending || loading || error != null ? null : send, icon: const Icon(Icons.arrow_upward))])),
  ])));
}
