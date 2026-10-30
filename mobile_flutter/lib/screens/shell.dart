import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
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
    return Scaffold(
      appBar: AppBar(title: Row(children: [Container(padding: const EdgeInsets.all(7), decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(11)), child: const Icon(Icons.school_rounded, color: Colors.white, size: 20)), const SizedBox(width: 10), const Expanded(child: Text('Smart Study', overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, letterSpacing: -.3))), IconButton.filledTonal(style: IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surface, foregroundColor: brandDeep), tooltip: 'Thông báo', onPressed: () => open(context, NotificationsScreen(api: api)), icon: const Icon(Icons.notifications_none_rounded))])),
      body: SafeArea(top: false, child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: RefreshIndicator(onRefresh: () async => setState(() => revision++), child: ListView(key: ValueKey('$tab/$revision'), padding: const EdgeInsets.fromLTRB(20, 8, 20, 120), physics: const AlwaysScrollableScrollPhysics(), children: [AnimatedSwitcher(duration: const Duration(milliseconds: 260), switchInCurve: Curves.easeOutCubic, transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: SlideTransition(position: Tween(begin: const Offset(0, .03), end: Offset.zero).animate(anim), child: child)), child: KeyedSubtree(key: ValueKey(tab), child: pages[tab]))]))))),
      extendBody: true,
      bottomNavigationBar: _FloatingNav(selected: tab, onSelected: (i) => setState(() => tab = i)),
    );
  }
}
class _Pop extends StatelessWidget {
  const _Pop(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(tween: Tween(begin: .6, end: 1), duration: const Duration(milliseconds: 450), curve: Curves.elasticOut, builder: (context, s, _) => Transform.scale(scale: s, child: Icon(icon)));
}
class _FloatingNav extends StatelessWidget {
  const _FloatingNav({required this.selected, required this.onSelected});
  final int selected;
  final ValueChanged<int> onSelected;
  @override
  Widget build(BuildContext context) => SafeArea(top: false, child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: Container(
    decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(28), border: Border.all(color: line), boxShadow: [BoxShadow(color: ink.withOpacity(.10), blurRadius: 24, offset: const Offset(0, 8))]),
    child: ClipRRect(borderRadius: BorderRadius.circular(28), child: NavigationBar(selectedIndex: selected, onDestinationSelected: onSelected, destinations: const [NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: _Pop(Icons.home_rounded), label: 'Trang chủ'), NavigationDestination(icon: Icon(Icons.folder_outlined), selectedIcon: _Pop(Icons.folder_rounded), label: 'Tài liệu'), NavigationDestination(icon: Icon(Icons.psychology_outlined), selectedIcon: _Pop(Icons.psychology_rounded), label: 'Luyện tập'), NavigationDestination(icon: Icon(Icons.calendar_month_outlined), selectedIcon: _Pop(Icons.calendar_month_rounded), label: 'Lịch học'), NavigationDestination(icon: Icon(Icons.person_outline_rounded), selectedIcon: _Pop(Icons.person_rounded), label: 'Cá nhân')])))));
}
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.api, required this.go});
  final Api api;
  final ValueChanged<int> go;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const SizedBox(height: 10), const Text('CHÀO MỪNG TRỞ LẠI', style: TextStyle(color: brand, fontSize: 11, letterSpacing: 1.8, fontWeight: FontWeight.w700)), Heading('Xin chào, ${api.user?['full_name'] ?? 'bạn'} 👋', subtitle: 'Hôm nay bạn muốn khám phá điều gì?'),
    Reveal(delay: 60, child: ClipRRect(borderRadius: BorderRadius.circular(28), child: Stack(children: [
      Positioned(right: -40, top: -40, child: Floating(dx: 14, dy: 10, seconds: 5, child: Container(width: 160, height: 160, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withOpacity(.10))))),
      Positioned(right: 30, bottom: -50, child: Floating(dx: 12, dy: 16, seconds: 3, child: Container(width: 110, height: 110, decoration: BoxDecoration(shape: BoxShape.circle, color: accent.withOpacity(.22))))),
      Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF14B8A6), Color(0xFF0B5F66)], begin: Alignment.topLeft, end: Alignment.bottomRight)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Row(children: [Icon(Icons.auto_awesome, color: Color(0xFFFFD08A)), SizedBox(width: 8), Flexible(child: Text('TRỢ LÝ HỌC TẬP AI', overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white70, fontSize: 11, letterSpacing: 1.4)))]), const SizedBox(height: 18), const Text('Từ câu hỏi nhỏ,\nđến hiểu biết lớn.', style: TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700, height: 1.25)), const SizedBox(height: 12), const Text('Hỏi đáp dựa trên tài liệu của bạn.', style: TextStyle(color: Colors.white70)), const SizedBox(height: 20), FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: brandDeep), onPressed: () => open(context, ConversationsScreen(api: api)), icon: const Icon(Icons.chat_bubble_outline, size: 18), label: const Text('Bắt đầu trò chuyện'))]))]))),
    const SizedBox(height: 22), AsyncView(load: () => api.get('/gamification/me'), builder: (data) => Reveal(delay: 120, child: Row(children: [Expanded(child: _stat(context, '${data['current_streak'] ?? 0}', 'Ngày liên tiếp', Icons.local_fire_department_outlined, const Color(0xFFDC9450))), const SizedBox(width: 12), Expanded(child: _stat(context, '${data['xp_total'] ?? 0}', 'Điểm kinh nghiệm', Icons.bolt_rounded, brand))]))),
    const SizedBox(height: 28), Text('Không gian học tập', style: Theme.of(context).textTheme.titleLarge), const SizedBox(height: 16),
    Reveal(delay: 200, child: LayoutBuilder(builder: (context, box) => Wrap(spacing: 12, runSpacing: 12, children: [
      _quick(context, box.maxWidth, 'Tài liệu', 'Kho kiến thức của bạn', Icons.folder_open_rounded, const Color(0xFF5B9A8A), () => go(1)),
      _quick(context, box.maxWidth, 'Luyện tập', 'Quiz & flashcard', Icons.psychology_outlined, brand, () => go(2)),
      _quick(context, box.maxWidth, 'Môn học', 'Sắp xếp việc học', Icons.auto_stories_outlined, const Color(0xFFD48D51), () => open(context, SubjectsScreen(api: api))),
      _quick(context, box.maxWidth, 'Kế hoạch', 'Từng bước tiến bộ', Icons.event_note_rounded, const Color(0xFF6495C6), () => go(3)),
    ]))), const SizedBox(height: 26), ItemTile(title: 'Cộng đồng học tập', subtitle: 'Khám phá tài nguyên được chia sẻ', icon: Icons.people_outline, onTap: () => open(context, CommunityScreen(api: api))),
  ]);
  Widget _stat(BuildContext context, String value, String label, IconData icon, Color color) => Panel(padding: 16, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Icon(icon, color: color), const SizedBox(height: 10), CountUp(int.tryParse(value) ?? 0, style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.onSurface)), Text(label, style: const TextStyle(fontSize: 12, color: muted))]));
  Widget _quick(BuildContext context, double width, String title, String sub, IconData icon, Color color, VoidCallback tap) => SizedBox(width: (width - 12) / 2, child: Pressable(child: Material(color: Theme.of(context).colorScheme.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: const BorderSide(color: line)), clipBehavior: Clip.antiAlias, child: InkWell(borderRadius: BorderRadius.circular(22), onTap: tap, child: Padding(padding: const EdgeInsets.all(18), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withOpacity(.1), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: color, size: 27)), const SizedBox(height: 18), Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)), const SizedBox(height: 5), Text(sub, style: const TextStyle(color: muted, fontSize: 12))]))))));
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
                style: const TextStyle(color: muted),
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
          subtitle: 'Sáng / Tối / Theo hệ thống',
          icon: Icons.dark_mode_outlined,
          trailing: ValueListenableBuilder<ThemeMode>(
            valueListenable: themeMode,
            builder: (context, mode, _) => SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              style: const ButtonStyle(
                visualDensity: VisualDensity.compact,
              ),
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  icon: Icon(Icons.light_mode_outlined, size: 18),
                ),
                ButtonSegment(
                  value: ThemeMode.system,
                  icon: Icon(Icons.brightness_auto_outlined, size: 18),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  icon: Icon(Icons.dark_mode_outlined, size: 18),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (value) => setThemeMode(value.first),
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
