import 'package:flutter/material.dart';
import '../core/api.dart';
import '../widgets/common.dart';
String day(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, required this.api});
  final Api api;
  @override
  State<PlansScreen> createState() => _PlansScreenState();
}
class _PlansScreenState extends State<PlansScreen> {
  int revision = 0;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [const Heading('Kế hoạch học tập', subtitle: 'Một bước nhỏ hôm nay, tiến bộ lớn ngày mai.'), Reveal(child: Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF7BA9D6), Color(0xFF3F6FA3)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(26), boxShadow: [BoxShadow(color: const Color(0xFF3F6FA3).withOpacity(.28), blurRadius: 22, offset: const Offset(0, 10))]), child: const Row(children: [Icon(Icons.event_available_outlined, color: Colors.white, size: 42), SizedBox(width: 16), Expanded(child: Text('Học đều đặn theo\nlịch dành riêng cho bạn.', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, height: 1.35)))]))), const SizedBox(height: 20), ActionButton(label: 'Lên kế hoạch mới', icon: Icons.add, action: () async { final ok = await open<bool>(context, CreatePlan(api: widget.api)); if (ok == true && mounted) setState(() => revision++); }), const SizedBox(height: 24), AsyncView(key: ValueKey(revision), load: () => widget.api.get('/study-plans'), builder: (data) { final plans = rows(data); return plans.isEmpty ? const EmptyState(title: 'Chưa có kế hoạch', message: 'Chọn ngày thi và thời gian học để tạo lịch ôn tập.', icon: Icons.calendar_month_outlined) : Column(children: [for (final p in plans) ItemTile(title: '${p['title']}', subtitle: '${p['daily_minutes']} phút/ngày • Thi ${p['exam_date'] ?? '—'}', icon: Icons.event_note, color: const Color(0xFF6495C6), onTap: () => open(context, PlanDetail(api: widget.api, plan: p)))]); })]);
}
class CreatePlan extends StatefulWidget {
  const CreatePlan({super.key, required this.api});
  final Api api;
  @override
  State<CreatePlan> createState() => _CreatePlanState();
}
class _CreatePlanState extends State<CreatePlan> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(), minutes = TextEditingController(text: '60');
  DateTime start = DateTime.now(), exam = DateTime.now().add(const Duration(days: 14));
  int? subjectId;
  @override
  void dispose() { title.dispose(); minutes.dispose(); super.dispose(); }
  Future<void> pick(bool isStart) async {
    final value = await showDatePicker(context: context, initialDate: isStart ? start : exam, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime.now().add(const Duration(days: 730)));
    if (value != null && mounted) setState(() { if (isStart) { start = value; if (exam.isBefore(start)) exam = start.add(const Duration(days: 1)); } else { exam = value; } });
  }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Kế hoạch mới')), body: Form(key: form, child: ListView(padding: const EdgeInsets.all(20), children: [const Heading('Mục tiêu của bạn'), TextFormField(controller: title, maxLength: 300, decoration: const InputDecoration(labelText: 'Tên kế hoạch'), validator: (v) => v == null || v.trim().isEmpty ? 'Nhập tên kế hoạch' : null), const SizedBox(height: 16), AsyncView(load: () => widget.api.get('/subjects?limit=200'), builder: (data) => DropdownButtonFormField<int>(value: subjectId, isExpanded: true, decoration: const InputDecoration(labelText: 'Môn học (không bắt buộc)'), items: [const DropdownMenuItem<int>(value: null, child: Text('Tổng hợp')), for (final s in rows(data)) DropdownMenuItem(value: s['id'] as int, child: Text('${s['name']}', overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() => subjectId = v))), const SizedBox(height: 16), TextFormField(controller: minutes, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Phút học mỗi ngày (1–720)'), validator: (v) { final n = int.tryParse(v ?? ''); return n == null || n < 1 || n > 720 ? 'Nhập số từ 1 đến 720' : null; }), const SizedBox(height: 20), ItemTile(title: 'Ngày bắt đầu', subtitle: day(start), icon: Icons.today, onTap: () => pick(true)), ItemTile(title: 'Ngày thi', subtitle: day(exam), icon: Icons.flag_outlined, onTap: () => pick(false)), const SizedBox(height: 20), ActionButton(label: 'Tạo kế hoạch', icon: Icons.auto_awesome, action: () async { if (!form.currentState!.validate()) return; if (day(exam).compareTo(day(start)) < 0) throw ApiException('Ngày thi phải từ ngày bắt đầu trở đi.'); await widget.api.post('/study-plans/generate', {'title': title.text.trim(), 'start_date': day(start), 'exam_date': day(exam), 'daily_minutes': int.parse(minutes.text), if (subjectId != null) 'subject_id': subjectId}); if (context.mounted) Navigator.pop(context, true); })])));
}
class PlanDetail extends StatefulWidget {
  const PlanDetail({super.key, required this.api, required this.plan});
  final Api api;
  final Json plan;
  @override
  State<PlanDetail> createState() => _PlanDetailState();
}
class _PlanDetailState extends State<PlanDetail> {
  int revision = 0;
  final Set<int> saving = {};
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text('${widget.plan['title']}')), body: ListView(padding: const EdgeInsets.all(20), children: [const Heading('Từng việc, từng ngày', subtitle: 'Đánh dấu những nội dung bạn đã hoàn thành.'), AsyncView(key: ValueKey(revision), load: () => widget.api.get('/study-plans/${widget.plan['id']}'), builder: (data) {
    final tasks = rows(data['tasks']), done = tasks.where((t) => t['status'] == 'COMPLETED').length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('$done / ${tasks.length} nhiệm vụ hoàn thành', style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 14), TweenAnimationBuilder<double>(tween: Tween(end: tasks.isEmpty ? 0 : done / tasks.length), duration: const Duration(milliseconds: 400), curve: Curves.easeOutCubic, builder: (context, v, _) => LinearProgressIndicator(value: v, minHeight: 8, borderRadius: BorderRadius.circular(8)))])), const SizedBox(height: 20), if (tasks.isEmpty) const EmptyState(), for (final task in tasks) Padding(padding: const EdgeInsets.only(bottom: 12), child: Panel(padding: 8, child: CheckboxListTile(value: task['status'] == 'COMPLETED', onChanged: saving.contains(task['id']) ? null : (value) async {
      final id = task['id'] as int;
      setState(() => saving.add(id));
      try { await widget.api.patch('/study-plans/tasks/$id', {'status': value == true ? 'COMPLETED' : 'PENDING'}); if (mounted) setState(() => revision++); }
      catch (e) { if (mounted) toast(context, e); }
      finally { if (mounted) setState(() => saving.remove(id)); }
    }, title: Text('${task['title']}'), subtitle: Text('${task['task_date']} • ${task['estimated_minutes']} phút\n${task['description'] ?? ''}'), controlAffinity: ListTileControlAffinity.leading)))]);
  })]));
}
