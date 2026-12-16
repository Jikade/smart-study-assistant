import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/tokens.dart';
import '../core/vi.dart';
import '../widgets/common.dart';
import 'advanced.dart';

DateTime _date(Object? iso) =>
    DateTime.tryParse('${iso ?? ''}') ?? DateTime.now();

/// Ngày kết thúc của kế hoạch: ngày thi, không có thì ngày bắt đầu.
String _target(Json p) => p['target_score'] == null
    ? ''
    : ', mục tiêu ${'${p['target_score']}'.replaceFirst(RegExp(r'\.0$'), '').replaceFirst('.', ',')}/10';

DateTime _endOf(Json p) => _date(p['exam_date'] ?? p['start_date']);

String _span(int m) => [
      if (m >= 60) '${m ~/ 60} giờ',
      if (m % 60 > 0 || m < 60) '${m % 60} phút'
    ].join(' ');

String _cut(String v, int max) {
  if (v.length <= max) return v;
  final part = v.substring(0, max - 1), space = part.lastIndexOf(' ');
  return '${(space > max * .6 ? part.substring(0, space) : part).trimRight()}…';
}

/// Tên tệp, có thể kèm " · Ưu tiên điểm/100 · lý do" (study_plan_service.py).
final _sourceLine = RegExp(
    r'^\s*Tài liệu:\s*(\S.*?)(?:\s+·\s+(Ưu tiên \d+/100 · .*?))?\s*$');

/// Dòng đầu của nhiệm vụ, theo taskSource() trong frontend/src/views.js. STUDY: tên tài liệu
/// trong mô tả "Tài liệu: tên tệp". REVIEW hoặc mô tả khác dạng: tên môn, không có thì
/// "Ôn tập tổng hợp". Không bao giờ trống.
String taskSource(Json task, String? subject) {
  final match = _sourceLine.firstMatch('${task['description'] ?? ''}');
  final file = task['task_type'] == 'STUDY' ? match?.group(1) : null;
  if (file != null) {
    var name = file
        .replaceFirst(RegExp(r'\.(pdf|docx|pptx|txt|md)$', caseSensitive: false), '')
        .replaceAll(RegExp('_+'), ' ');
    if (!RegExp(r'\s').hasMatch(name.trim())) {
      name = name.replaceAll(RegExp('-+'), ' ');
    }
    name = name.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(name)) {
      return _cut(name, 38);
    }
  }
  final own = subject?.trim() ?? '';
  return _cut(own.isEmpty ? 'Ôn tập tổng hợp' : own, 38);
}

/// Tên môn theo id. Chỉ là thông tin phụ nên tải lỗi thì trả về null.
Future<Map<int, String>?> _subjectNames(Api api) async {
  try {
    return {
      for (final s in rows(await api.get('/subjects?limit=200')))
        s['id'] as int: '${s['name']}'
    };
  } catch (_) {
    return null;
  }
}

class PlansScreen extends StatefulWidget {
  const PlansScreen({super.key, required this.api});
  final Api api;
  @override
  State<PlansScreen> createState() => _PlansScreenState();
}

class _PlansScreenState extends State<PlansScreen> {
  int revision = 0;

  Future<void> _create() async {
    final ok = await open<bool>(context, CreatePlan(api: widget.api));
    if (ok == true && mounted) setState(() => revision++);
  }

  Future<void> _open(Json plan) async {
    await open(context, PlanDetail(api: widget.api, plan: plan));
    if (mounted) setState(() => revision++);
  }

  Future<List<Object?>> _load() async {
    final names = _subjectNames(widget.api);
    return [await widget.api.get('/study-plans'), await names];
  }

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Heading('Kế hoạch học',
            subtitle:
                'Chia tài liệu thành việc nhỏ cho từng ngày, tới ngày thi.'),
        ActionButton(
            label: 'Lên kế hoạch mới', icon: Icons.add, action: _create),
        const SizedBox(height: 28),
        AsyncView(
            key: ValueKey(revision),
            load: _load,
            builder: (data) {
              final [list, names] = data as List<Object?>;
              final plans = rows(list);
              if (plans.isEmpty) {
                return const EmptyState(
                    title: 'Chưa có kế hoạch nào',
                    message:
                        'Chọn ngày thi và số phút học mỗi ngày, tài liệu sẽ được chia thành lịch học.',
                    icon: Icons.calendar_month_outlined);
              }
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final p in plans)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 18),
                          child: Pressable(
                              child: _PlanSheet(p, names as Map<int, String>?,
                                  onTap: () => _open(p)))),
                  ]);
            }),
      ]);
}

/// Tờ lịch của một kế hoạch: ngày thi bên trái, thông tin bên phải.
class _PlanSheet extends StatelessWidget {
  const _PlanSheet(this.plan, this.names, {required this.onTap});
  final Json plan;
  final Map<int, String>? names;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final start = _date(plan['start_date']), end = _endOf(plan);
    final today = DateTime.now();
    final left = daysBetween(today, end), wait = daysBetween(today, start);
    final total = daysBetween(start, end) + 1;
    final when = wait > 0
        ? 'Bắt đầu sau $wait ngày'
        : left < 0
            ? 'Đã qua ngày thi'
            : left == 0
                ? 'Hôm nay là ngày thi'
                : 'Còn $left ngày tới ngày thi';
    final subject = plan['subject_id'] == null
        ? 'Mọi môn học'
        : names?[plan['subject_id']] ?? 'Chưa rõ môn học';
    return DecoratedBox(
        decoration: paperDecoration(context),
        child: Material(
            type: MaterialType.transparency,
            child: InkWell(
                borderRadius: StudyRadius.paper,
                onTap: onTap,
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _pad(context, end, plan['exam_date'] != null),
                                const SizedBox(width: 14),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text(subject,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.bodyMedium!
                                              .copyWith(color: c.inkSoft)),
                                      Text('${plan['title']}',
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.headlineSmall),
                                      const SizedBox(height: 8),
                                      StatusBadge(labelOf(plan['status']),
                                          tone: statusTone(plan['status'])),
                                    ])),
                                Icon(Icons.chevron_right, color: c.inkSoft),
                              ]),
                          const SizedBox(height: 14),
                          Text(
                              '${dateText(plan['start_date'])} đến ${dateText(isoDay(end))}, ${plan['daily_minutes']} phút mỗi ngày${_target(plan)}',
                              style: text.bodyMedium),
                          const SizedBox(height: 8),
                          // Số ngày đã trôi qua, không phải số việc đã xong
                          ExcludeSemantics(
                              child: LinearProgressIndicator(
                                  value: ((1 - wait) / total)
                                      .clamp(0, 1)
                                      .toDouble(),
                                  minHeight: 6,
                                  borderRadius: StudyRadius.pill)),
                          const SizedBox(height: 6),
                          Text(when,
                              style:
                                  text.bodyMedium!.copyWith(color: c.inkSoft)),
                        ])))));
  }

  // Ngày đã ghi bằng chữ ở dòng dưới nên khối này không đổi theo cỡ chữ
  Widget _pad(BuildContext context, DateTime day, bool exam) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    Widget line(String v, TextStyle style) =>
        Text(v, maxLines: 1, textScaler: TextScaler.noScaling, style: style);
    return ExcludeSemantics(
        child: Container(
            width: 78,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
                color: c.noteCream,
                image: grainImage,
                borderRadius: StudyRadius.paper,
                boxShadow: c.lift2),
            child: Column(children: [
              Container(
                  width: double.infinity,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  color: c.primary,
                  child: line('Tháng ${day.month}',
                      text.titleSmall!.copyWith(color: c.onPrimary))),
              line('${day.day}',
                  text.displaySmall!.copyWith(color: c.noteInk, height: 1.3)),
              line(exam ? 'Ngày thi' : 'Bắt đầu',
                  text.bodySmall!.copyWith(color: c.noteAccent)),
              const SizedBox(height: 6),
            ])));
  }
}

class CreatePlan extends StatefulWidget {
  const CreatePlan({super.key, required this.api});
  final Api api;
  @override
  State<CreatePlan> createState() => _CreatePlanState();
}

class _CreatePlanState extends State<CreatePlan> {
  final form = GlobalKey<FormState>();
  final title = TextEditingController(),
      minutes = TextEditingController(text: '60'),
      target = TextEditingController();
  final errorKey = GlobalKey();
  late DateTime start = _today(), exam = _today(14);
  int? subjectId;
  bool checked = false;
  String? error;

  static double? _score(String v) =>
      double.tryParse(v.trim().replaceFirst(',', '.'));

  static DateTime _today([int plus = 0]) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + plus);
  }

  @override
  void dispose() {
    title.dispose();
    minutes.dispose();
    target.dispose();
    super.dispose();
  }

  Future<void> pick(bool isStart) async {
    final last = _today(730);
    final value = await showDatePicker(
        context: context,
        helpText: isStart ? 'Ngày bắt đầu' : 'Ngày thi',
        initialDate: isStart ? start : exam,
        // Ngày thi sớm nhất là ngày bắt đầu, đúng điều kiện của máy chủ
        firstDate: isStart ? _today() : start,
        lastDate: exam.isAfter(last) ? exam : last);
    if (value == null || !mounted) return;
    setState(() {
      if (isStart) {
        start = value;
        if (exam.isBefore(start)) {
          exam = DateTime(start.year, start.month, start.day + 1);
        }
      } else {
        exam = value;
      }
    });
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() {
      checked = true;
      error = null;
    });
    if (!checkForm(form)) return;
    try {
      await widget.api.post('/study-plans/generate', {
        'title': title.text.trim(),
        'start_date': isoDay(start),
        'exam_date': isoDay(exam),
        'daily_minutes': int.parse(minutes.text.trim()),
        if (target.text.trim().isNotEmpty) 'target_score': _score(target.text),
        if (subjectId != null) 'subject_id': subjectId,
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => error = serverMessage(e, const {
            400:
                'Chưa có tài liệu nào sẵn sàng để chia lịch. Vào mục Tài liệu, xử lý tài liệu trước, hoặc chọn môn khác.',
            404: 'Môn học này không còn nữa. Hãy chọn môn khác.',
            422: 'Có thông tin chưa hợp lệ. Kiểm tra lại ngày và số phút.',
          }));
      showKey(errorKey, alignment: .6);
      return;
    }
    if (mounted) {
      toast(context, 'Đã tạo kế hoạch học');
      Navigator.pop(context, true);
    }
  }

  Widget _day(String label, DateTime value, bool isStart) => Semantics(
      button: true,
      child: InkWell(
          borderRadius: StudyRadius.control,
          onTap: () => pick(isStart),
          child: InputDecorator(
              decoration: InputDecoration(
                  labelText: label,
                  suffixIcon: const Icon(Icons.calendar_month_outlined)),
              child: Text('${weekdayOf(value)}, ${dateText(isoDay(value))}',
                  style: Theme.of(context).textTheme.bodyLarge))));

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Kế hoạch mới')),
      body: Form(
          key: form,
          autovalidateMode: checked
              ? AutovalidateMode.onUserInteraction
              : AutovalidateMode.disabled,
          child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                  20, 12, 20, MediaQuery.paddingOf(context).bottom + 24),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                        controller: title,
                        maxLength: 300,
                        buildCounter: lateCounter,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                            labelText: 'Tên kế hoạch',
                            hintText: 'Ví dụ: Ôn thi cuối kỳ Lịch sử'),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? 'Nhập tên kế hoạch'
                            : null),
                    const SizedBox(height: 20),
                    SubjectField(
                        api: widget.api,
                        limit: 200,
                        none: 'Mọi môn học',
                        onChanged: (v) => subjectId = v),
                    const SizedBox(height: 20),
                    _day('Ngày bắt đầu', start, true),
                    const SizedBox(height: 20),
                    _day('Ngày thi', exam, false),
                    const SizedBox(height: 20),
                    TextFormField(
                        controller: minutes,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Số phút học mỗi ngày',
                            helperText: 'Từ 1 đến 720 phút.'),
                        validator: (v) {
                          final n = int.tryParse((v ?? '').trim());
                          return n == null || n < 1 || n > 720
                              ? 'Nhập số phút từ 1 đến 720'
                              : null;
                        }),
                    const SizedBox(height: 20),
                    TextFormField(
                        controller: target,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                            labelText: 'Mục tiêu điểm (không bắt buộc)',
                            helperText:
                                'Thang 10. Chủ đề còn xa mục tiêu được xếp học trước.',
                            helperMaxLines: 2),
                        validator: (v) {
                          if ((v ?? '').trim().isEmpty) return null;
                          final n = _score(v!);
                          return n == null || n < 1 || n > 10
                              ? 'Nhập điểm từ 1 đến 10'
                              : null;
                        }),
                    const SizedBox(height: 24),
                    if (error != null) ...[
                      ErrorNote(error!, key: errorKey),
                      const SizedBox(height: 16),
                    ],
                    ActionButton(
                        label: 'Tạo kế hoạch',
                        icon: Icons.event_available_outlined,
                        action: _submit),
                  ]))));
}

class PlanDetail extends StatefulWidget {
  const PlanDetail({super.key, required this.api, required this.plan});
  final Api api;
  final Json plan;
  @override
  State<PlanDetail> createState() => _PlanDetailState();
}

class _PlanDetailState extends State<PlanDetail> {
  final Set<int> saving = {};

  /// Trạng thái vừa đổi trên máy này, đè lên dữ liệu đã tải.
  final Map<int, String> changed = {};
  bool? pastOpen;

  Future<List<Object?>> _load() async {
    final names = widget.plan['subject_id'] == null
        ? Future<Map<int, String>?>.value()
        : _subjectNames(widget.api);
    return [
      await widget.api.get('/study-plans/${widget.plan['id']}'),
      await names
    ];
  }

  String _status(Json t) => changed[t['id']] ?? '${t['status']}';
  bool _open(Json t) => const {'PENDING', 'IN_PROGRESS'}.contains(_status(t));
  bool _done(Json t) => _status(t) == 'COMPLETED';

  Future<void> _toggle(Json task, bool done) async {
    final id = task['id'] as int, before = _status(task);
    if (!saving.add(id)) return;
    final next = done ? 'COMPLETED' : 'PENDING';
    setState(() => changed[id] = next);
    try {
      await widget.api.patch('/study-plans/tasks/$id', {'status': next});
    } catch (e) {
      if (!mounted) return;
      // Lưu hỏng thì trả ô đánh dấu về trạng thái trên máy chủ
      setState(() => changed[id] = before);
      toast(context,
          serverMessage(e, const {404: 'Nhiệm vụ này không còn nữa.'}));
    } finally {
      saving.remove(id);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Kế hoạch học'), actions: [
        DeleteButton(
            api: widget.api,
            path: '/study-plans/${widget.plan['id']}',
            noun: 'kế hoạch',
            effect: 'Mọi nhiệm vụ của kế hoạch cũng bị xóa.',
            onDone: () => Navigator.pop(context)),
      ]),
      body: ListView(
          padding: EdgeInsets.fromLTRB(
              20, 4, 20, MediaQuery.paddingOf(context).bottom + 24),
          children: [
            AsyncView(
                load: _load,
                builder: (data) {
                  final [plan, names] = data as List<Object?>;
                  final p = Map<String, dynamic>.from(plan as Map);
                  return _book(context, p,
                      (names as Map<int, String>?)?[p['subject_id']]);
                }),
          ]));

  Widget _book(BuildContext context, Json p, String? subject) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final tasks = rows(p['tasks']), today = isoDay(DateTime.now());
    final start = '${p['start_date']}', end = isoDay(_endOf(p));
    final byDay = <String, List<Json>>{};
    for (final t in tasks) {
      (byDay['${t['task_date']}'] ??= []).add(t);
    }
    if (tasks.isNotEmpty &&
        today.compareTo(start) >= 0 &&
        today.compareTo(end) <= 0) {
      byDay[today] ??= [];
    }
    final days = byDay.keys.toList()..sort();
    final past = days.where((d) => d.compareTo(today) < 0).toList();
    final next = days.where((d) => d.compareTo(today) >= 0).toList();
    final showPast = pastOpen ?? next.isEmpty;
    final done = tasks.where(_done).length;
    final pastLeft = past.expand((d) => byDay[d]!).where(_open).length;

    Widget day(String d) => _day(context, d, byDay[d]!,
        today: d == today, exam: d == p['exam_date'], subject: subject);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('${p['title']}', style: text.headlineLarge),
      const SizedBox(height: 10),
      Wrap(
          spacing: 12,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            StatusBadge(labelOf(p['status']), tone: statusTone(p['status'])),
            Text('${dateText(start)} đến ${dateText(end)}',
                style: text.bodyMedium!.copyWith(color: c.inkSoft)),
            Text('${p['daily_minutes']} phút mỗi ngày${_target(p)}',
                style: text.bodyMedium!.copyWith(color: c.inkSoft)),
          ]),
      const SizedBox(height: 20),
      if (tasks.isEmpty)
        const EmptyState(
            title: 'Chưa có nhiệm vụ nào',
            message: 'Kế hoạch này không có việc nào được xếp lịch.',
            icon: Icons.event_busy_outlined)
      else ...[
        Semantics(
            liveRegion: true,
            child: Text('Đã xong $done trên ${tasks.length} nhiệm vụ',
                style: text.titleMedium)),
        const SizedBox(height: 8),
        ExcludeSemantics(
            child: TweenAnimationBuilder<double>(
                tween: Tween(end: done / tasks.length),
                duration: motion(context, StudyMotion.lift),
                curve: StudyMotion.ease,
                builder: (context, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 8,
                    borderRadius: StudyRadius.pill,
                    color: c.sage))),
        const SizedBox(height: 24),
        // Cuốn sổ lịch gáy lò xo, các ngày là từng phần trên cùng tờ giấy
        Padding(
            padding: const EdgeInsets.only(top: 10),
            child: CustomPaint(
                foregroundPainter: _WirePainter(c.pageDeep, c.inkSoft),
                child: DecoratedBox(
                    decoration: paperDecoration(context),
                    child: Material(
                        type: MaterialType.transparency,
                        child: Padding(
                            padding: const EdgeInsets.only(top: 26, bottom: 4),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (past.isNotEmpty)
                                    _pastHead(context, past.length, pastLeft,
                                        showPast),
                                  if (showPast)
                                    for (final d in past) day(d),
                                  for (final d in next) day(d),
                                ])))))),
      ],
    ]);
  }

  Widget _pastHead(BuildContext context, int days, int left, bool showing) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    return Semantics(
        button: true,
        expanded: showing,
        child: InkWell(
            onTap: () => setState(() => pastOpen = !showing),
            child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 56),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 8, 14, 8),
                    child: Row(children: [
                      Expanded(
                          child: Text(
                              '$days ngày đã qua, ${left > 0 ? 'còn $left việc chưa xong' : 'không còn việc nào'}',
                              style:
                                  text.titleMedium!.copyWith(color: c.link))),
                      const SizedBox(width: 8),
                      Icon(showing ? Icons.expand_less : Icons.expand_more,
                          color: c.link),
                    ])))));
  }

  Widget _day(BuildContext context, String iso, List<Json> tasks,
      {required bool today, required bool exam, String? subject}) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final d = _date(iso);
    final left = tasks.where(_open).length;
    final count = tasks.isEmpty
        ? null
        : left > 0
            ? 'Còn $left việc'
            : tasks.any(_done)
                ? 'Đã xong hết'
                : 'Đã bỏ qua';
    // Trên giấy note màu mật ong thì dùng màu chữ của note
    final ink = today ? c.noteInk : c.ink,
        soft = today ? c.noteAccent : c.inkSoft;
    // Ink để màu tờ note nằm dưới hiệu ứng chạm của ô đánh dấu
    return Ink(
        decoration: BoxDecoration(
            color: today ? c.noteHoney : null,
            border: Border(
                top: BorderSide(
                    color: today ? c.clay : c.line, width: today ? 4 : 1))),
        padding: const EdgeInsets.fromLTRB(18, 14, 14, 8),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          MergeSemantics(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                if (today)
                  Text('Hôm nay',
                      style: text.titleMedium!.copyWith(color: c.noteAccent)),
                Text('${weekdayOf(d)}, ${d.day} tháng ${d.month}',
                    style: text.headlineSmall!.copyWith(color: ink)),
                if (count != null)
                  Text(count, style: text.bodyMedium!.copyWith(color: soft)),
              ])),
          if (exam)
            Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                            color: c.primary, borderRadius: StudyRadius.paper),
                        child: Text('Ngày thi',
                            style: text.titleSmall!
                                .copyWith(color: c.onPrimary))))),
          if (tasks.isEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text('Hôm nay không có nhiệm vụ nào.',
                    style: text.bodyLarge!.copyWith(color: ink))),
          for (final t in tasks) _task(context, t, subject, ink, soft),
        ]));
  }

  Widget _task(
      BuildContext context, Json t, String? subject, Color ink, Color soft) {
    final text = Theme.of(context).textTheme;
    final status = _status(t), description = '${t['description'] ?? ''}'.trim();
    final minutes = (t['estimated_minutes'] as num?)?.toInt() ?? 0;
    final line = _sourceLine.firstMatch(description);
    final note = line == null ? description : line.group(2) ?? '';
    return CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        horizontalTitleGap: 8,
        titleAlignment: ListTileTitleAlignment.top,
        controlAffinity: ListTileControlAffinity.leading,
        value: status == 'COMPLETED',
        side: BorderSide(color: soft, width: 1.6),
        onChanged: (v) => _toggle(t, v == true),
        title: Text(taskSource(t, subject),
            style: text.bodyMedium!.copyWith(color: soft)),
        subtitle:
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(topicTitle(t['title']),
              style: text.titleMedium!
                  .copyWith(color: status == 'COMPLETED' ? soft : ink)),
          if (note.isNotEmpty)
            Text(note, style: text.bodyMedium!.copyWith(color: ink)),
          Text(_span(minutes), style: text.bodyMedium!.copyWith(color: soft)),
          // Đặt từ bản web; ở đây chỉ đánh dấu xong hoặc chưa như trước
          if (const {'IN_PROGRESS', 'SKIPPED'}.contains(status))
            Padding(
                padding: const EdgeInsets.only(top: 6),
                child: StatusBadge(labelOf(status), tone: statusTone(status))),
        ]));
  }
}

/// Gáy lò xo ở mép trên cuốn sổ: lỗ đục và vòng dây.
class _WirePainter extends CustomPainter {
  const _WirePainter(this.hole, this.wire);
  final Color hole, wire;
  @override
  void paint(Canvas canvas, Size size) {
    final count = (size.width / 22).floor(), step = size.width / count;
    final holes = Paint()..color = hole;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = wire;
    for (var i = 0; i < count; i++) {
      final x = step * (i + .5);
      canvas.drawCircle(Offset(x, 13), 4, holes);
      canvas.drawLine(Offset(x, 12), Offset(x, -6), ring);
    }
  }

  @override
  bool shouldRepaint(_WirePainter old) => old.hole != hole || old.wire != wire;
}
