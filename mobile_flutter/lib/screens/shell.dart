import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../core/tokens.dart';
import '../widgets/common.dart';
import '../widgets/desk.dart';
import 'auth.dart';
import 'library.dart';
import 'learning.dart';
import 'chat.dart';
import 'plans.dart';
import 'subjects.dart';
import 'extras.dart';
import 'advanced.dart';

class StudyShell extends StatefulWidget {
  const StudyShell({super.key, required this.api});
  final Api api;
  @override
  State<StudyShell> createState() => _StudyShellState();
}
class _StudyShellState extends State<StudyShell> {
  int tab = 0;
  int revision = 0;
  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    final pages = [HomeScreen(api: api, go: (i) => setState(() => tab = i)), LibraryScreen(api: api), LearningScreen(api: api), PlansScreen(api: api), ProfileScreen(api: api)];
    final c = StudyColors.of(context);
    return Scaffold(
      appBar: AppBar(
          title: Row(children: [
        Container(
            width: 36,
            height: 36,
            decoration:
                BoxDecoration(color: c.primary, borderRadius: StudyRadius.control),
            child: Icon(Icons.menu_book_rounded, color: c.onPrimary, size: 21)),
        const SizedBox(width: 10),
        const Expanded(
            child: Text('Smart Study', overflow: TextOverflow.ellipsis)),
        IconButton(
            tooltip: 'Thông báo',
            onPressed: () => open(context, NotificationsScreen(api: api)),
            icon: const Icon(Icons.notifications_none_rounded)),
      ])),
      // Nội dung chạy xuống dưới thanh điều hướng nổi; Builder để lấy được chiều cao của nó
      body: SafeArea(top: false, bottom: false, child: Builder(builder: (context) => Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: RefreshIndicator(onRefresh: () async => setState(() => revision++), child: ListView(key: ValueKey('$tab/$revision'), padding: tab == 0 ? EdgeInsets.zero : EdgeInsets.fromLTRB(20, 8, 20, MediaQuery.paddingOf(context).bottom + 32), physics: const AlwaysScrollableScrollPhysics(), children: [AnimatedSwitcher(duration: motion(context, StudyMotion.base), switchInCurve: StudyMotion.ease, transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(anim), child: child)), child: KeyedSubtree(key: ValueKey(tab), child: pages[tab]))])))))),
      extendBody: true,
      bottomNavigationBar: _FloatingNav(selected: tab, onSelected: (i) => setState(() => tab = i)),
    );
  }
}
/// Thanh điều hướng: khay gỗ nổi, tab đang mở là một miếng giấy đặt trên khay.
class _FloatingNav extends StatelessWidget {
  const _FloatingNav({required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;
  static const _tabs = [
    (Icons.home_outlined, Icons.home_rounded, 'Trang chủ'),
    (Icons.folder_outlined, Icons.folder_rounded, 'Tài liệu'),
    (Icons.psychology_outlined, Icons.psychology_rounded, 'Luyện tập'),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Lịch học'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Cá nhân'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return SafeArea(
        top: false,
        child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            // heightFactor giữ thanh cao vừa nội dung trên màn hình rộng
            child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: DecoratedBox(
                        decoration: BoxDecoration(
                            borderRadius: StudyRadius.card,
                            boxShadow: c.paperShadow),
                        child: ClipRRect(
                            borderRadius: StudyRadius.card,
                            child: CustomPaint(
                                painter: WoodPainter(c.wood),
                                child: Material(
                                    type: MaterialType.transparency,
                                    child: Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: Row(children: [
                                          for (final (i, tab) in _tabs.indexed)
                                            Expanded(
                                                child: _tab(context, c, tab, i)),
                                        ]))))))))));
  }

  Widget _tab(BuildContext context, StudyColors c, (IconData, IconData, String) tab, int i) {
    final (icon, activeIcon, label) = tab;
    final active = i == selected;
    final color = active ? c.link : c.ink;
    return Semantics(
        button: true,
        selected: active,
        child: Pressable(
            child: InkWell(
                borderRadius: StudyRadius.control,
                onTap: () => onSelected(i),
                child: AnimatedContainer(
                    duration: motion(context, StudyMotion.base),
                    curve: StudyMotion.ease,
                    height: 60,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    decoration: BoxDecoration(
                        color: active ? c.surface : c.surface.withOpacity(0),
                        borderRadius: StudyRadius.control,
                        boxShadow: active ? c.lift2 : null),
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(active ? activeIcon : icon, color: color, size: 24),
                          const SizedBox(height: 2),
                          // Máy hẹp hoặc cỡ chữ lớn thì nhãn co lại, không bị cắt
                          FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(label,
                                  maxLines: 1,
                                  style: TextStyle(
                                      color: color,
                                      fontSize: 13,
                                      height: 1.4,
                                      fontWeight: active
                                          ? FontWeight.w700
                                          : FontWeight.w500))),
                        ])))));
  }
}

/// Trang chủ: bàn học ở đầu, rồi việc hôm nay, giá sách, các tờ giấy trên mặt bàn.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api, required this.go});
  final Api api;
  final ValueChanged<int> go;
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map? gami;
  List<Json>? subjects; // null khi đang tải hoặc tải lỗi
  bool subjectsFailed = false;

  static const _bookHeights = [184.0, 168.0, 192.0, 160.0, 176.0];

  @override
  void initState() {
    super.initState();
    _loadSubjects();
  }

  Future<dynamic> _loadGami() async {
    final data = await widget.api.get('/gamification/me');
    if (mounted) setState(() => gami = data as Map);
    return data;
  }

  // Giá sách chỉ để xem nhanh: tải lỗi thì vẫn mở được trang Môn học
  Future<void> _loadSubjects() async {
    try {
      final list = rows(await widget.api.get('/subjects?limit=200'));
      if (mounted) {
        setState(() {
          subjects = list;
          subjectsFailed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => subjectsFailed = true);
    }
  }

  Future<void> _openSubjects() async {
    await open(context, SubjectsScreen(api: widget.api));
    if (mounted) await _loadSubjects();
  }

  int get _streak => (gami?['current_streak'] as num?)?.toInt() ?? 0;

  /// Số ngày từ lần học gần nhất, null khi chưa học lần nào.
  int? get _idleDays {
    final last = DateTime.tryParse('${gami?['last_study_date'] ?? ''}');
    if (last == null) return null;
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day)
        .difference(DateTime.utc(last.year, last.month, last.day))
        .inDays;
  }

  @override
  Widget build(BuildContext context) {
    Widget inset(Widget child) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20), child: child);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _desk(context),
      const SizedBox(height: 24),
      inset(_today(context)),
      const SizedBox(height: 32),
      _shelf(context),
      const SizedBox(height: 40),
      _bench(context),
    ]);
  }

  Widget _desk(BuildContext context) {
    final text = Theme.of(context).textTheme, c = StudyColors.of(context);
    final level = (gami?['level_no'] as num?)?.toInt();
    return DeskTilt(
        builder: (context, tilt) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 44),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                'Xin chào, ${widget.api.user?['full_name'] ?? 'bạn'}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.headlineLarge),
                            const SizedBox(height: 4),
                            Text(
                                gami == null
                                    ? 'Hôm nay bạn muốn khám phá điều gì?'
                                    : _streak > 0
                                        ? 'Bạn đang có chuỗi $_streak ngày học liên tiếp.'
                                        : 'Học hôm nay để bắt đầu chuỗi ngày đầu tiên.',
                                style:
                                    text.bodyLarge!.copyWith(color: c.inkSoft)),
                          ])),
                  // Cây lớn dần khi vừa tải xong cấp của bạn
                  TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: gami == null ? 0 : 1),
                      duration:
                          motion(context, const Duration(milliseconds: 900)),
                      curve: StudyMotion.ease,
                      builder: (context, t, _) => DeskScene(
                          set: DeskSet.home,
                          tilt: tilt,
                          streak: gami == null ? null : _streak,
                          level: level,
                          growth: t)),
                  // Mép trước của mặt bàn
                  Container(
                      height: 10,
                      decoration: BoxDecoration(
                          color:
                              Color.lerp(c.wood, const Color(0xFF543216), .32),
                          boxShadow: c.lift2)),
                ]));
  }

  Widget _today(BuildContext context) {
    final text = Theme.of(context).textTheme, c = StudyColors.of(context);
    final idle = _idleDays;
    final title = idle == null
        ? 'Từ câu hỏi nhỏ, đến hiểu biết lớn.'
        : idle <= 0
            ? 'Hôm nay bạn đã học rồi'
            : idle == 1 && _streak > 0
                ? 'Học hôm nay để giữ chuỗi $_streak ngày'
                : 'Quay lại với một câu hỏi nhỏ';
    Widget under(double dx, double angle) => Positioned.fill(
        child: Transform.translate(
            offset: Offset(dx, 5),
            child: Transform.rotate(
                angle: angle,
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        color: c.surfaceSunk,
                        borderRadius: StudyRadius.paper,
                        boxShadow: c.lift1)))));
    return Reveal(
        delay: 60,
        child: Pressable(
            child: Stack(clipBehavior: Clip.none, children: [
          under(3, .012),
          under(-2, -.009),
          DecoratedBox(
              decoration: paperDecoration(context),
              child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                            height: 12,
                            decoration: BoxDecoration(
                                color: c.clay,
                                borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(3)))),
                        Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Hôm nay học gì',
                                      style: text.titleMedium!
                                          .copyWith(color: c.link)),
                                  const SizedBox(height: 8),
                                  Text(title, style: text.headlineMedium),
                                  const SizedBox(height: 4),
                                  Text(
                                      'Trợ lý học tập AI trả lời dựa trên tài liệu của bạn.',
                                      style: text.bodyLarge!
                                          .copyWith(color: c.inkSoft)),
                                  const SizedBox(height: 20),
                                  FilledButton.icon(
                                      onPressed: () => open(context,
                                          ConversationsScreen(api: widget.api)),
                                      icon: const Icon(
                                          Icons.chat_bubble_outline,
                                          size: 18),
                                      label: const Text('Bắt đầu trò chuyện')),
                                ])),
                      ]))),
        ])));
  }

  Widget _shelf(BuildContext context) {
    final text = Theme.of(context).textTheme, c = StudyColors.of(context);
    final list = subjects ?? const <Json>[];
    final note = subjects != null
        ? list.isEmpty
            ? 'Giá sách còn trống. Vào đây để tạo môn đầu tiên.'
            : '${list.length} môn đang học'
        : subjectsFailed
            ? 'Chưa tải được giá sách. Vào đây để xem các môn.'
            : 'Đang tải…';
    return Reveal(
        delay: 120,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Material(
              type: MaterialType.transparency,
              child: InkWell(
                  onTap: _openSubjects,
                  child: Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 8),
                      child: Row(children: [
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text('Môn học', style: text.headlineMedium),
                              Text(note,
                                  style: text.bodyLarge!
                                      .copyWith(color: c.inkSoft)),
                            ])),
                        Icon(Icons.chevron_right, color: c.inkSoft),
                      ])))),
          SizedBox(
              height: list.isEmpty ? 32 : 208,
              child: Align(
                  alignment: Alignment.bottomLeft,
                  child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            for (final (i, s) in list.indexed)
                              Padding(
                                  padding: const EdgeInsets.only(right: 3),
                                  child: Pressable(
                                      child: BookSpine(
                                          title: '${s['name']}',
                                          color: subjectColor(s['color_hex']),
                                          height: _bookHeights[
                                              i % _bookHeights.length],
                                          onTap: _openSubjects))),
                          ])))),
          // Thanh kệ đỡ sách
          Container(
              height: 18,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                  borderRadius: StudyRadius.paper, boxShadow: c.lift2),
              child: ClipRRect(
                  borderRadius: StudyRadius.paper,
                  child: CustomPaint(painter: WoodPainter(c.wood)))),
        ]));
  }

  Widget _bench(BuildContext context) {
    final text = Theme.of(context).textTheme, c = StudyColors.of(context);
    return CustomPaint(
        painter: TablePainter(c.wood),
        child: Padding(
            // Chừa chỗ cho thanh điều hướng nổi
            padding: EdgeInsets.fromLTRB(
                20, 28, 20, MediaQuery.paddingOf(context).bottom + 32),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Không gian học tập', style: text.headlineMedium),
                  const SizedBox(height: 16),
                  IntrinsicHeight(
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                        Expanded(
                            child: _sheet(context, 'Tài liệu',
                                'Kho kiến thức của bạn', PaperArt.document,
                                angle: -.012,
                                height: 58,
                                tap: () => widget.go(1))),
                        const SizedBox(width: 14),
                        Expanded(
                            child: _sheet(context, 'Luyện tập',
                                'Quiz và flashcard', PaperArt.quiz,
                                angle: .012,
                                height: 58,
                                tap: () => widget.go(2))),
                      ])),
                  const SizedBox(height: 18),
                  _sheet(
                      context, 'Kế hoạch', 'Từng bước tiến bộ', PaperArt.plan,
                      angle: .004, height: 38, tap: () => widget.go(3)),
                  const SizedBox(height: 18),
                  ItemTile(
                      title: 'Cộng đồng học tập',
                      subtitle: 'Khám phá tài nguyên được chia sẻ',
                      icon: Icons.people_outline,
                      color: c.clay,
                      onTap: () =>
                          open(context, CommunityScreen(api: widget.api))),
                  const SizedBox(height: 8),
                  AsyncView(
                      load: _loadGami,
                      builder: (data) => _rhythm(context, data as Map)),
                ])));
  }

  Widget _sheet(BuildContext context, String title, String sub, PaperArt art,
      {required double angle,
      required double height,
      required VoidCallback tap}) {
    final text = Theme.of(context).textTheme, c = StudyColors.of(context);
    return Reveal(
        child: Transform.rotate(
            angle: angle,
            child: Pressable(
                child: DecoratedBox(
                    decoration: paperDecoration(context),
                    child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                            borderRadius: StudyRadius.paper,
                            onTap: tap,
                            child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(
                                          height: height,
                                          child: CustomPaint(
                                              painter:
                                                  PaperArtPainter(art, c))),
                                      const SizedBox(height: 12),
                                      Text(title, style: text.titleLarge),
                                      Text(sub,
                                          style: text.bodyMedium!
                                              .copyWith(color: c.inkSoft)),
                                    ]))))))));
  }

  /// Điểm kinh nghiệm trên thước kẻ. Khớp add_xp của backend: cấp n bắt đầu từ 100·(n−1)² XP.
  Widget _rhythm(BuildContext context, Map data) {
    final text = Theme.of(context).textTheme, c = StudyColors.of(context);
    final xp = (data['xp_total'] as num?)?.toInt() ?? 0;
    final level = (data['level_no'] as num?)?.toInt() ?? 1;
    final from = 100 * (level - 1) * (level - 1);
    final size = 100 * level * level - from;
    final gained = (xp - from).clamp(0, size);
    final longest = (data['longest_streak'] as num?)?.toInt() ?? 0;
    return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Nhịp học', style: text.headlineSmall),
      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
        CountUp(xp, style: text.displaySmall),
        Text(' XP', style: text.headlineMedium),
      ]),
      Text('Cấp $level, còn ${size - gained} XP nữa lên cấp ${level + 1}',
          style: text.bodyLarge!.copyWith(color: c.inkSoft)),
      const SizedBox(height: 12),
      ExcludeSemantics(
          child: SizedBox(
              height: 26,
              width: double.infinity,
              child: CustomPaint(
                  painter:
                      _RulerPainter(gained / size, c.clay, c.wood, c.ink)))),
      const SizedBox(height: 12),
      Text(
          longest > 0
              ? 'Chuỗi $_streak ngày, dài nhất $longest ngày'
              : 'Chuỗi $_streak ngày liên tiếp',
          style: text.bodyLarge),
    ]));
  }
}

/// Thước gỗ, phần đã đạt tô màu đất nung.
class _RulerPainter extends CustomPainter {
  const _RulerPainter(this.value, this.fill, this.wood, this.ink);
  final double value;
  final Color fill, wood, ink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3)));
    canvas.drawRect(Offset.zero & size, Paint()..color = wood);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width * value, size.height),
        Paint()..color = fill.withOpacity(.75));
    final tick = Paint()..color = ink.withOpacity(.5);
    for (var i = 1; i < 50; i++) {
      final x = size.width * i / 50;
      canvas.drawLine(Offset(x, 0), Offset(x, i % 5 == 0 ? 11 : 6), tick);
    }
    canvas.drawRect(Rect.fromLTWH(size.width * value - 1, 0, 3, size.height),
        Paint()..color = const Color(0xFF8B3C1C));
  }

  @override
  bool shouldRepaint(_RulerPainter old) =>
      old.value != value || old.wood != wood || old.fill != fill;
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.api});
  final Api api;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: api,
      builder: (context, _) =>
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Heading('Góc của bạn',
                subtitle: 'Quản lý tài khoản và hành trình học tập.'),
            _StudentCard(user: api.user ?? const {}),
            const SizedBox(height: 28),
            _group(context, 'Học tập', [
              _row(context, 'Phân tích học tập', Icons.insights_outlined,
                  () => open(context, AnalyticsScreen(api: api)),
                  sub: 'Mức độ nắm vững và lịch ôn'),
              _row(context, 'Môn học và tiến độ', Icons.bar_chart_rounded,
                  () => open(context, SubjectsScreen(api: api))),
              _row(context, 'Trò chuyện AI', Icons.auto_awesome,
                  () => open(context, ConversationsScreen(api: api))),
              _row(context, 'Xuất tệp PDF/DOCX', Icons.file_download_outlined,
                  () => open(context, ExportsScreen(api: api)),
                  sub: 'Quiz, flashcard, kế hoạch học'),
            ]),
            const SizedBox(height: 28),
            _group(context, 'Cài đặt', [
              _row(context, 'Chỉnh sửa hồ sơ', Icons.manage_accounts_outlined,
                  () => open(context, EditProfileScreen(api: api)),
                  sub: 'Họ tên, ảnh đại diện, múi giờ, ngôn ngữ'),
              _theme(context),
              _row(context, 'Kết nối máy chủ', Icons.dns_outlined,
                  () => configureApi(context, api),
                  sub: api.baseUrl),
            ]),
            const SizedBox(height: 28),
            ActionButton(
              label: 'Đăng xuất',
              secondary: true,
              icon: Icons.logout,
              action: () async {
                if (await confirm(
                    context, 'Đăng xuất khỏi tài khoản hiện tại?')) {
                  await api.signOut();
                }
              },
            ),
            const SizedBox(height: 10),
            ActionButton(
                label: 'Xóa tài khoản',
                secondary: true,
                danger: true,
                icon: Icons.delete_outline,
                errorText: (e) => serverMessage(e, const {
                      403: 'Mật khẩu chưa đúng.',
                      429: 'Nhập sai quá nhiều lần. Thử lại sau 15 phút.',
                    }),
                action: () => _deleteAccount(context)),
          ]));

  Future<void> _deleteAccount(BuildContext context) async {
    if (!await confirm(context,
        'Mọi tài liệu, quiz, bộ thẻ, kế hoạch, cuộc trò chuyện và điểm của bạn sẽ bị xóa vĩnh viễn. Không thể hoàn tác.',
        title: 'Xóa tài khoản?',
        ok: 'Tiếp tục',
        cancel: 'Giữ lại',
        danger: true)) {
      return;
    }
    if (!context.mounted) return;
    final value = await fieldsDialog(
        context, 'Nhập mật khẩu để xác nhận', const {'password': 'Mật khẩu'},
        ok: 'Xóa tài khoản', secret: true);
    if (value != null) await api.deleteAccount('${value['password']}');
  }

  /// Một tờ giấy gom các dòng cùng nhóm.
  Widget _group(BuildContext context, String title, List<Widget> children) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Panel(
            padding: 0,
            child: Column(children: [
              for (final (i, child) in children.indexed) ...[
                if (i > 0)
                  Divider(
                      height: 1,
                      indent: 56,
                      endIndent: 16,
                      color: StudyColors.of(context).line),
                child,
              ]
            ])),
      ]);

  Widget _row(
      BuildContext context, String title, IconData icon, VoidCallback tap,
      {String? sub}) {
    final c = StudyColors.of(context);
    return ListTile(
        minTileHeight: 60,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: Icon(icon, color: c.clay),
        title: Text(title),
        subtitle: sub == null
            ? null
            : Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis),
        trailing: Icon(Icons.chevron_right, color: c.inkSoft),
        onTap: tap);
  }

  Widget _theme(BuildContext context) {
    final c = StudyColors.of(context);
    ButtonSegment<ThemeMode> segment(
            ThemeMode value, String label, String tip) =>
        ButtonSegment(
            value: value,
            tooltip: tip,
            label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ListTile(
          minTileHeight: 52,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: Icon(Icons.dark_mode_outlined, color: c.clay),
          title: const Text('Giao diện')),
      Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeMode,
              builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: [
                      segment(ThemeMode.light, 'Sáng', 'Sáng'),
                      segment(ThemeMode.system, 'Tự động', 'Theo hệ thống'),
                      segment(ThemeMode.dark, 'Tối', 'Tối'),
                    ],
                    selected: {mode},
                    onSelectionChanged: (value) => setThemeMode(value.first),
                  ))),
    ]);
  }
}

/// Thẻ sinh viên, nghiêng theo ngón tay khi chạm giữ.
class _StudentCard extends StatelessWidget {
  const _StudentCard({required this.user});
  final Map user;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final name = '${user['full_name'] ?? ''}'.trim();
    final avatarUrl = '${user['avatar_url'] ?? ''}'.trim();
    final uri = Uri.tryParse(avatarUrl);
    final hasAvatar = uri != null &&
        const {'http', 'https'}.contains(uri.scheme.toLowerCase()) &&
        uri.host.isNotEmpty;
    final initial = Center(
        child: name.isEmpty
            ? Icon(Icons.person_rounded, size: 44, color: c.onCardBack)
            : Text(name.characters.first.toUpperCase(),
                textScaler: TextScaler.noScaling,
                style: text.displaySmall!.copyWith(color: c.onCardBack)));
    return Reveal(
        child: Pressable(
            child: DecoratedBox(
                decoration: BoxDecoration(
                    color: c.surface,
                    image: grainImage,
                    borderRadius: StudyRadius.card,
                    boxShadow: c.paperShadow),
                child: ClipRRect(
                    borderRadius: StudyRadius.card,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ColoredBox(
                              color: c.cardBack,
                              child: Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(20, 10, 20, 12),
                                  child: Column(children: [
                                    // Lỗ xỏ dây đeo
                                    Container(
                                        width: 48,
                                        height: 9,
                                        decoration: BoxDecoration(
                                            color: c.page,
                                            borderRadius: StudyRadius.pill)),
                                    const SizedBox(height: 10),
                                    Row(children: [
                                      Icon(Icons.menu_book_rounded,
                                          size: 20, color: c.honey),
                                      const SizedBox(width: 8),
                                      Expanded(
                                          child: Text('Smart Study',
                                              style: text.titleMedium!.copyWith(
                                                  color: c.onCardBack))),
                                    ]),
                                  ]))),
                          Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(children: [
                                Container(
                                    width: 84,
                                    height: 104,
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                        color: c.surface,
                                        border: Border.all(color: c.line),
                                        borderRadius: StudyRadius.paper),
                                    child: ColoredBox(
                                        color: c.cardBack,
                                        child: hasAvatar
                                            ? Image.network(avatarUrl,
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, __, ___) =>
                                                    initial)
                                            : initial)),
                                const SizedBox(width: 16),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                      Text('Thẻ sinh viên',
                                          style: text.bodyMedium!
                                              .copyWith(color: c.inkSoft)),
                                      Text(name.isEmpty ? 'Sinh viên' : name,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: text.headlineMedium),
                                      const SizedBox(height: 4),
                                      Text('${user['email'] ?? ''}',
                                          style: text.bodyMedium!
                                              .copyWith(color: c.inkSoft)),
                                    ])),
                              ])),
                        ])))));
  }
}
