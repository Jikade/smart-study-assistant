import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../core/tokens.dart';
import '../widgets/common.dart';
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
      body: SafeArea(top: false, child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: RefreshIndicator(onRefresh: () async => setState(() => revision++), child: ListView(key: ValueKey('$tab/$revision'), padding: const EdgeInsets.fromLTRB(20, 8, 20, 120), physics: const AlwaysScrollableScrollPhysics(), children: [AnimatedSwitcher(duration: motion(context, StudyMotion.base), switchInCurve: StudyMotion.ease, transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(anim), child: child)), child: KeyedSubtree(key: ValueKey(tab), child: pages[tab]))]))))),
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

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.api, required this.go});
  final Api api;
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Heading('Xin chào, ${api.user?['full_name'] ?? 'bạn'}', subtitle: 'Hôm nay bạn muốn khám phá điều gì?'),
    Reveal(delay: 60, child: Builder(builder: (context) {
      final c = StudyColors.of(context), text = Theme.of(context).textTheme;
      Widget light(double size) => Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [c.honey.withOpacity(.34), c.honey.withOpacity(0)])));
      return DecoratedBox(decoration: BoxDecoration(color: c.cardBack, image: grainImage, borderRadius: StudyRadius.card, boxShadow: c.paperShadow), child: ClipRRect(borderRadius: StudyRadius.card, child: Stack(children: [
        Positioned(right: -70, top: -80, child: Floating(dx: 14, dy: 10, seconds: 5, child: light(240))),
        Padding(padding: const EdgeInsets.all(24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Icon(Icons.auto_awesome, color: c.honey, size: 20), const SizedBox(width: 8), Flexible(child: Text('Trợ lý học tập AI', overflow: TextOverflow.ellipsis, style: text.titleSmall!.copyWith(color: c.onCardBack)))]),
          const SizedBox(height: 14), Text('Từ câu hỏi nhỏ,\nđến hiểu biết lớn.', style: text.headlineLarge!.copyWith(color: c.onCardBack)),
          const SizedBox(height: 8), Text('Hỏi đáp dựa trên tài liệu của bạn.', style: text.bodyLarge!.copyWith(color: c.onCardBack)),
          const SizedBox(height: 20), FilledButton.icon(onPressed: () => open(context, ConversationsScreen(api: api)), icon: const Icon(Icons.chat_bubble_outline, size: 18), label: const Text('Bắt đầu trò chuyện')),
        ])),
      ])));
    })),
    const SizedBox(height: 22), AsyncView(load: () => api.get('/gamification/me'), builder: (data) => Reveal(delay: 120, child: Row(children: [Expanded(child: _stat(context, '${data['current_streak'] ?? 0}', 'Ngày liên tiếp', Icons.local_fire_department_outlined, accent)), const SizedBox(width: 12), Expanded(child: _stat(context, '${data['xp_total'] ?? 0}', 'Điểm kinh nghiệm', Icons.bolt_rounded, brand))]))),
    const SizedBox(height: 28), Text('Không gian học tập', style: Theme.of(context).textTheme.headlineMedium), const SizedBox(height: 16),
    Reveal(delay: 200, child: LayoutBuilder(builder: (context, box) => Wrap(spacing: 12, runSpacing: 12, children: [
      _quick(context, box.maxWidth, 'Tài liệu', 'Kho kiến thức của bạn', Icons.folder_open_rounded, StudyColors.of(context).sage, () => go(1)),
      _quick(context, box.maxWidth, 'Luyện tập', 'Quiz & flashcard', Icons.psychology_outlined, brand, () => go(2)),
      _quick(context, box.maxWidth, 'Môn học', 'Sắp xếp việc học', Icons.auto_stories_outlined, accent, () => open(context, SubjectsScreen(api: api))),
      _quick(context, box.maxWidth, 'Kế hoạch', 'Từng bước tiến bộ', Icons.event_note_rounded, StudyColors.of(context).brick, () => go(3)),
    ]))), const SizedBox(height: 26), ItemTile(title: 'Cộng đồng học tập', subtitle: 'Khám phá tài nguyên được chia sẻ', icon: Icons.people_outline, onTap: () => open(context, CommunityScreen(api: api))),
  ]);
  Widget _stat(BuildContext context, String value, String label, IconData icon, Color color) {
    final text = Theme.of(context).textTheme;
    return Panel(padding: 16, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: color), const SizedBox(height: 8), CountUp(int.tryParse(value) ?? 0, style: text.headlineLarge), Text(label, style: text.bodyMedium!.copyWith(color: StudyColors.of(context).inkSoft))]));
  }
  Widget _quick(BuildContext context, double width, String title, String sub, IconData icon, Color color, VoidCallback tap) {
    final text = Theme.of(context).textTheme;
    return SizedBox(width: (width - 12) / 2, child: Pressable(child: DecoratedBox(decoration: paperDecoration(context), child: Material(type: MaterialType.transparency, child: InkWell(borderRadius: StudyRadius.paper, onTap: tap, child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(width: 48, height: 48, decoration: BoxDecoration(color: color.withOpacity(.16), borderRadius: StudyRadius.control), child: Icon(icon, color: color, size: 26)), const SizedBox(height: 14), Text(title, style: text.titleLarge), Text(sub, style: text.bodyMedium!.copyWith(color: StudyColors.of(context).inkSoft))])))))));
  }
}
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.api});
  final Api api;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: api,
      builder: (context, _) {
    final avatarUrl = '${api.user?['avatar_url'] ?? ''}'.trim();
    final avatarUri = Uri.tryParse(avatarUrl);
    final hasAvatar = avatarUri != null &&
        const {'http', 'https'}.contains(avatarUri.scheme.toLowerCase()) &&
        avatarUri.host.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading(
          'Góc của bạn',
          subtitle: 'Quản lý tài khoản và hành trình học tập.',
        ),
        Panel(
          child: Column(
            children: [
              CircleAvatar(
                radius: 34,
                backgroundColor: brand.withOpacity(.14),
                child: ClipOval(
                  child: hasAvatar
                      ? Image.network(
                          avatarUrl,
                          width: 68,
                          height: 68,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Icon(
                            Icons.person_rounded,
                            size: 40,
                            color: brand,
                          ),
                        )
                      : const Icon(
                          Icons.person_rounded,
                          size: 40,
                          color: brand,
                        ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '${api.user?['full_name'] ?? ''}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                '${api.user?['email'] ?? ''}',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium!
                    .copyWith(color: StudyColors.of(context).inkSoft),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ItemTile(
          title: 'Chỉnh sửa hồ sơ',
          subtitle: 'Họ tên, avatar, múi giờ, ngôn ngữ',
          icon: Icons.manage_accounts_outlined,
          onTap: () => open(context, EditProfileScreen(api: api)),
        ),
        ItemTile(
          title: 'Phân tích học tập',
          subtitle: 'Mức độ nắm vững & lịch ôn',
          icon: Icons.insights_outlined,
          onTap: () => open(context, AnalyticsScreen(api: api)),
        ),
        ItemTile(
          title: 'Xuất tệp PDF/DOCX',
          subtitle: 'Quiz, flashcard, kế hoạch học',
          icon: Icons.file_download_outlined,
          onTap: () => open(context, ExportsScreen(api: api)),
        ),
        ItemTile(
          title: 'Môn học & tiến độ',
          icon: Icons.bar_chart_rounded,
          onTap: () => open(context, SubjectsScreen(api: api)),
        ),
        ItemTile(
          title: 'Trò chuyện AI',
          icon: Icons.auto_awesome,
          onTap: () => open(context, ConversationsScreen(api: api)),
        ),
        ItemTile(
          title: 'Giao diện',
          subtitle: 'Sáng, tự động, tối',
          icon: Icons.dark_mode_outlined,
          // Ba nút vừa đủ 48px để còn chỗ cho tiêu đề
          trailing: SizedBox(
            width: 147,
            child: ValueListenableBuilder<ThemeMode>(
              valueListenable: themeMode,
              builder: (context, mode, _) => SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.light,
                    tooltip: 'Sáng',
                    icon: Icon(Icons.light_mode_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    tooltip: 'Theo hệ thống',
                    icon: Icon(Icons.brightness_auto_outlined, size: 18),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    tooltip: 'Tối',
                    icon: Icon(Icons.dark_mode_outlined, size: 18),
                  ),
                ],
                selected: {mode},
                onSelectionChanged: (value) => setThemeMode(value.first),
              ),
            ),
          ),
        ),
        ItemTile(
          title: 'Kết nối máy chủ',
          subtitle: api.baseUrl,
          icon: Icons.dns_outlined,
          onTap: () => configureApi(context, api),
        ),
        ActionButton(
          label: 'Đăng xuất',
          secondary: true,
          icon: Icons.logout,
          action: () async {
            if (await confirm(context, 'Đăng xuất khỏi tài khoản hiện tại?')) {
              await api.signOut();
            }
          },
        ),
      ],
    );
  });
}
