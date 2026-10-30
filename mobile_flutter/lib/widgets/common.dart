import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';

void toast(BuildContext context, Object text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$text'), behavior: SnackBarBehavior.floating));
}
Future<T?> open<T>(BuildContext context, Widget page) => Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Hiệu ứng xuất hiện: mờ dần + trượt nhẹ lên. Chỉ ảnh hưởng giao diện.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.delay = 0});
  final Widget child;
  final int delay; // mili giây
  @override
  Widget build(BuildContext context) {
    final total = 560 + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 30 * (1 - t)), child: child)),
      child: child,
    );
  }
}

/// Thu nhỏ nhẹ khi chạm giữ; không chặn sự kiện chạm của con.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child});
  final Widget child;
  @override
  State<Pressable> createState() => _PressableState();
}
class _PressableState extends State<Pressable> {
  bool down = false;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => setState(() => down = true),
    onPointerUp: (_) => setState(() => down = false),
    onPointerCancel: (_) => setState(() => down = false),
    child: AnimatedScale(scale: down ? .965 : 1, duration: const Duration(milliseconds: 120), curve: Curves.easeOut, child: widget.child),
  );
}
/// Trôi nhẹ liên tục (dùng cho hình trang trí).
class Floating extends StatefulWidget {
  const Floating({super.key, required this.child, this.dx = 10, this.dy = 12, this.seconds = 4});
  final Widget child;
  final double dx, dy;
  final int seconds;
  @override
  State<Floating> createState() => _FloatingState();
}
class _FloatingState extends State<Floating> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: Duration(seconds: widget.seconds))..repeat(reverse: true);
  @override
  void dispose() { c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: CurvedAnimation(parent: c, curve: Curves.easeInOut), builder: (context, child) { final t = Curves.easeInOut.transform(c.value); return Transform.translate(offset: Offset(widget.dx * (t - .5) * 2, widget.dy * (t - .5) * 2), child: child); }, child: widget.child);
}
/// Đếm số từ 0 lên giá trị.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style});
  final int value;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(tween: IntTween(begin: 0, end: value), duration: const Duration(milliseconds: 900), curve: Curves.easeOutCubic, builder: (context, v, _) => Text('$v', style: style));
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.color, this.padding = 20});
  final Widget child;
  final Color? color;
  final double padding;
  @override
  Widget build(BuildContext context) => Reveal(child: Container(padding: EdgeInsets.all(padding), decoration: BoxDecoration(color: color ?? Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(24), border: Border.all(color: line), boxShadow: [BoxShadow(color: ink.withOpacity(.06), blurRadius: 18, offset: const Offset(0, 6))]), child: child));
}
class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) => Reveal(child: Padding(padding: const EdgeInsets.only(bottom: 20, top: 8), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: Theme.of(context).textTheme.headlineMedium), if (subtitle != null) ...[const SizedBox(height: 6), Text(subtitle!, style: const TextStyle(color: muted))]])));
}
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, this.title = 'Chưa có nội dung', this.message = 'Thêm nội dung đầu tiên để bắt đầu học.', this.icon = Icons.auto_stories_outlined});
  final String title, message;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20), child: Column(children: [Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: brand.withOpacity(.1), shape: BoxShape.circle), child: Icon(icon, size: 40, color: brand)), const SizedBox(height: 16), Text(title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center), const SizedBox(height: 8), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: muted))]));
}
class AsyncView extends StatefulWidget {
  const AsyncView({super.key, required this.load, required this.builder});
  final Future<dynamic> Function() load;
  final Widget Function(dynamic data) builder;
  @override
  State<AsyncView> createState() => _AsyncViewState();
}
class _AsyncViewState extends State<AsyncView> {
  late Future<dynamic> future;
  @override
  void initState() { super.initState(); future = widget.load(); }
  @override
  void didUpdateWidget(covariant AsyncView oldWidget) { super.didUpdateWidget(oldWidget); }
  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(future: future, builder: (context, snapshot) {
    if (snapshot.connectionState != ConnectionState.done) return const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()));
    if (snapshot.hasError) return Column(mainAxisSize: MainAxisSize.min, children: [EmptyState(title: 'Chưa tải được dữ liệu', message: '${snapshot.error}', icon: Icons.cloud_off_outlined), OutlinedButton.icon(onPressed: () => setState(() => future = widget.load()), icon: const Icon(Icons.refresh), label: const Text('Thử lại'))]);
    return Reveal(child: widget.builder(snapshot.data));
  });
}
class ActionButton extends StatefulWidget {
  const ActionButton({super.key, required this.label, required this.action, this.icon = Icons.add, this.iconColor, this.secondary = false});
  final String label;
  final Future<void> Function() action;
  final IconData icon;
  final Color? iconColor;
  final bool secondary;
  @override
  State<ActionButton> createState() => _ActionButtonState();
}
class _ActionButtonState extends State<ActionButton> {
  bool busy = false;
  Future<void> run() async {
    setState(() => busy = true);
    try { await widget.action(); } catch (e) { if (mounted) toast(context, e); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) {
    final icon = busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(widget.icon, size: 20, color: widget.iconColor);
    return widget.secondary ? OutlinedButton.icon(onPressed: busy ? null : run, icon: icon, label: Text(busy ? 'Đang xử lý…' : widget.label)) : FilledButton.icon(onPressed: busy ? null : run, icon: icon, label: Text(busy ? 'Đang xử lý…' : widget.label));
  }
}
class ItemTile extends StatelessWidget {
  const ItemTile({super.key, required this.title, this.subtitle, this.icon = Icons.description_outlined, this.onTap, this.trailing, this.color = brand});
  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color color;
  @override
  Widget build(BuildContext context) => Reveal(delay: 40, child: Pressable(child: Padding(padding: const EdgeInsets.only(bottom: 12), child: Material(color: Theme.of(context).colorScheme.surface, borderRadius: BorderRadius.circular(18), shadowColor: ink.withOpacity(.08), elevation: 1.5, child: ListTile(contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: line)), leading: Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(14)), child: Icon(icon, color: color)), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: subtitle == null ? null : Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis), trailing: trailing ?? (onTap == null ? null : const Icon(Icons.chevron_right, color: muted)), onTap: onTap)))));
}
Future<bool> confirm(BuildContext context, String message) async => await showDialog<bool>(context: context, builder: (c) => AlertDialog(title: const Text('Xác nhận'), content: Text(message), actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Hủy')), FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Đồng ý'))])) ?? false;

Future<Json?> fieldsDialog(BuildContext context, String title, Map<String, String> fields, {Json initial = const {}}) async {
  final controllers = {for (final key in fields.keys) key: TextEditingController(text: '${initial[key] ?? ''}')};
  final form = GlobalKey<FormState>();
  final result = await showDialog<Json>(context: context, builder: (c) => AlertDialog(title: Text(title), content: SingleChildScrollView(child: Form(key: form, child: Column(mainAxisSize: MainAxisSize.min, children: [for (final e in fields.entries) Padding(padding: const EdgeInsets.only(top: 14), child: TextFormField(controller: controllers[e.key], decoration: InputDecoration(labelText: e.value), validator: (v) => v == null || v.trim().isEmpty ? 'Vui lòng nhập ${e.value.toLowerCase()}' : null))]))), actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Hủy')), FilledButton(onPressed: () { if (form.currentState!.validate()) Navigator.pop(c, {for (final e in controllers.entries) e.key: e.value.text.trim()}); }, child: const Text('Tiếp tục'))]));
  // Dispose after the dialog's reverse animation has completed.
  Future<void>.delayed(const Duration(seconds: 1), () { for (final c in controllers.values) { c.dispose(); } });
  return result;
}
