import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../core/tokens.dart';

void toast(BuildContext context, Object text) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$text'), behavior: SnackBarBehavior.floating));
}

Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

/// Thời lượng hiệu ứng, bằng 0 khi máy bật giảm chuyển động.
Duration motion(BuildContext context, Duration d) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

/// Vân giấy chồng lên màu nền, dùng chung cho giấy và gỗ.
const grainImage = DecorationImage(
    image: AssetImage('assets/textures/grain.png'),
    repeat: ImageRepeat.repeat,
    opacity: .5,
    scale: 2);

/// Tờ giấy nằm trên bàn: góc gần vuông, vân giấy, bóng nâu ấm.
/// Màu trong suốt được trộn với màu giấy để bóng không lộ qua.
BoxDecoration paperDecoration(BuildContext context, {Color? color}) {
  final c = StudyColors.of(context);
  return BoxDecoration(
    color: color == null ? c.surface : Color.alphaBlend(color, c.surface),
    image: grainImage,
    borderRadius: StudyRadius.paper,
    boxShadow: c.paperShadow,
  );
}

/// Mặt gỗ: ánh sáng từ trên, vân thớ ngang. Dùng cho khay và kệ.
class WoodPainter extends CustomPainter {
  const WoodPainter(this.wood);
  final Color wood;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(wood, const Color(0xFFFFF3DC), .22)!,
              wood,
              Color.lerp(wood, const Color(0xFF543216), .16)!,
            ],
            stops: const [0, .35, 1],
          ).createShader(rect));
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF543216).withOpacity(.13);
    for (var i = 0; i < 9; i++) {
      final y = size.height * (i + .5) / 9;
      final bend = (i.isEven ? 3.0 : -2.0) + i % 3;
      grain.strokeWidth = .6 + (i * 7 % 3) * .45;
      canvas.drawPath(
          Path()
            ..moveTo(0, y)
            ..cubicTo(size.width * (.2 + i % 4 * .06), y + bend,
                size.width * (.55 + i % 3 * .08), y - bend, size.width, y + 1),
          grain);
    }
  }

  @override
  bool shouldRepaint(WoodPainter old) => old.wood != wood;
}

/// Hiệu ứng xuất hiện: mờ dần và trượt nhẹ lên. Chỉ ảnh hưởng giao diện.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child, this.delay = 0});
  final Widget child;
  final int delay; // mili giây
  @override
  Widget build(BuildContext context) {
    final total = StudyMotion.lift.inMilliseconds + delay;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: motion(context, Duration(milliseconds: total)),
      curve: Interval(delay / total, 1, curve: StudyMotion.ease),
      builder: (context, t, child) => Opacity(
          opacity: t.clamp(0, 1),
          child: Transform.translate(
              offset: Offset(0, 12 * (1 - t)), child: child)),
      child: child,
    );
  }
}

/// Nghiêng về phía ngón tay khi chạm giữ, như ấn vào mép tờ giấy.
/// Không chặn sự kiện chạm của con; cuộn danh sách thì thả ra ngay.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child});
  final Widget child;
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  static const _maxTilt = .11; // radian ở mép thẻ
  bool down = false;
  Offset start = Offset.zero;
  Offset tilt = Offset.zero; // từ -1 đến 1 theo hai trục

  void _lean(Offset local) {
    final size = context.size;
    if (size == null || size.isEmpty) return;
    tilt = Offset((local.dx / size.width * 2 - 1).clamp(-1, 1),
        (local.dy / size.height * 2 - 1).clamp(-1, 1));
  }

  void _release() {
    if (down) setState(() => down = false);
  }

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (e) => setState(() {
          start = e.localPosition;
          _lean(start);
          down = true;
        }),
        onPointerMove: (e) {
          if (!down) return;
          if ((e.localPosition.dy - start.dy).abs() > kTouchSlop) {
            return _release();
          }
          setState(() => _lean(e.localPosition));
        },
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: down ? 1 : 0),
          duration:
              motion(context, down ? StudyMotion.fast : StudyMotion.lift),
          curve: StudyMotion.ease,
          builder: (context, t, child) => Transform(
            alignment: Alignment.center,
            transform: MediaQuery.disableAnimationsOf(context)
                ? Matrix4.identity()
                : (Matrix4.identity()
                  ..setEntry(3, 2, .0014) // phối cảnh
                  ..rotateX(-tilt.dy * _maxTilt * t)
                  ..rotateY(tilt.dx * _maxTilt * t)
                  ..scale(1 - .02 * t, 1 - .02 * t, 1.0)),
            child: child,
          ),
          child: widget.child,
        ),
      );
}

/// Trôi nhẹ liên tục (dùng cho hình trang trí).
class Floating extends StatefulWidget {
  const Floating(
      {super.key,
      required this.child,
      this.dx = 10,
      this.dy = 12,
      this.seconds = 4});
  final Widget child;
  final double dx, dy;
  final int seconds;
  @override
  State<Floating> createState() => _FloatingState();
}

class _FloatingState extends State<Floating>
    with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(
      vsync: this, duration: Duration(seconds: widget.seconds), value: .5);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      c.stop();
    } else if (!c.isAnimating) {
      c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: c,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(c.value) * 2 - 1;
        return Transform.translate(
            offset: Offset(widget.dx * t, widget.dy * t), child: child);
      },
      child: widget.child);
}

/// Đếm số từ 0 lên giá trị, có dấu chấm ngăn hàng nghìn.
class CountUp extends StatelessWidget {
  const CountUp(this.value, {super.key, this.style});
  final int value;
  final TextStyle? style;
  static final _thousands = RegExp(r'\B(?=(\d{3})+$)');
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: motion(context, const Duration(milliseconds: 900)),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) =>
          Text('$v'.replaceAll(_thousands, '.'), style: style));
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.color, this.padding = 20});
  final Widget child;
  final Color? color;
  final double padding;
  @override
  Widget build(BuildContext context) => Reveal(
      child: DecoratedBox(
          decoration: paperDecoration(context, color: color),
          // Lớp trong suốt để hiệu ứng chạm của nút và ô chọn nằm trên mặt giấy
          child: Material(
              type: MaterialType.transparency,
              child: Padding(padding: EdgeInsets.all(padding), child: child))));
}

class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.subtitle});
  final String title;
  final String? subtitle;
  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Reveal(
        child: Padding(
            padding: const EdgeInsets.only(
                bottom: StudySpace.s20, top: StudySpace.s8),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: text.headlineLarge),
              if (subtitle != null) ...[
                const SizedBox(height: StudySpace.s4),
                Text(subtitle!,
                    style: text.bodyLarge!
                        .copyWith(color: StudyColors.of(context).inkSoft)),
              ],
            ])));
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key,
      this.title = 'Chưa có nội dung',
      this.message = 'Thêm nội dung đầu tiên để bắt đầu học.',
      this.icon = Icons.auto_stories_outlined});
  final String title, message;
  final IconData icon;

  // Hai tờ note xếp lệch, hình nằm trên tờ trên cùng
  Widget _note(Color color, double angle, List<BoxShadow> shadow,
          [Widget? child]) =>
      Transform.rotate(
          angle: angle,
          child: Container(
              width: 76,
              height: 76,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: color,
                  image: grainImage,
                  borderRadius: StudyRadius.paper,
                  boxShadow: shadow),
              child: child));

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final text = Theme.of(context).textTheme;
    return Padding(
        padding: const EdgeInsets.symmetric(
            vertical: StudySpace.s32, horizontal: StudySpace.s20),
        child: Column(children: [
          ExcludeSemantics(
              child: Stack(alignment: Alignment.center, children: [
            _note(c.noteSage, .16, c.lift1),
            _note(c.noteHoney, -.07, c.paperShadow,
                Icon(icon, size: 38, color: c.noteAccent)),
          ])),
          const SizedBox(height: StudySpace.s24),
          Text(title, style: text.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: StudySpace.s4),
          Text(message,
              textAlign: TextAlign.center,
              style: text.bodyLarge!.copyWith(color: c.inkSoft)),
        ]));
  }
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
  void initState() {
    super.initState();
    future = widget.load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<dynamic>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return Center(
              child: Padding(
                  padding: const EdgeInsets.all(StudySpace.s48),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: StudySpace.s16),
                    Text('Đang tải…',
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                            color: StudyColors.of(context).inkSoft)),
                  ])));
        }
        if (snapshot.hasError) {
          return Column(mainAxisSize: MainAxisSize.min, children: [
            EmptyState(
                title: 'Chưa tải được dữ liệu',
                message: '${snapshot.error}',
                icon: Icons.cloud_off_outlined),
            OutlinedButton.icon(
                onPressed: () => setState(() => future = widget.load()),
                icon: const Icon(Icons.refresh),
                label: const Text('Thử lại')),
          ]);
        }
        return Reveal(child: widget.builder(snapshot.data));
      });
}

class ActionButton extends StatefulWidget {
  const ActionButton(
      {super.key,
      required this.label,
      required this.action,
      this.icon = Icons.add,
      this.iconColor,
      this.secondary = false});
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
    try {
      await widget.action();
    } catch (e) {
      if (mounted) toast(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final icon = busy
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
                strokeWidth: 2.5, color: StudyColors.of(context).inkSoft))
        : Icon(widget.icon, size: 20, color: widget.iconColor);
    final label = Text(busy ? 'Đang xử lý…' : widget.label,
        textAlign: TextAlign.center);
    final onPressed = busy ? null : run;
    return widget.secondary
        ? OutlinedButton.icon(onPressed: onPressed, icon: icon, label: label)
        : FilledButton.icon(onPressed: onPressed, icon: icon, label: label);
  }
}

class ItemTile extends StatelessWidget {
  const ItemTile(
      {super.key,
      required this.title,
      this.subtitle,
      this.icon = Icons.description_outlined,
      this.onTap,
      this.trailing,
      this.color = brand});
  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    return Reveal(
        delay: 40,
        child: Padding(
            padding: const EdgeInsets.only(bottom: StudySpace.s12),
            child: Pressable(
                child: DecoratedBox(
                    decoration: paperDecoration(context),
                    child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                            minTileHeight: 72,
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            shape: const RoundedRectangleBorder(
                                borderRadius: StudyRadius.paper),
                            leading: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                    color: color.withOpacity(.16),
                                    borderRadius: StudyRadius.control),
                                child: Icon(icon, color: color)),
                            title: Text(title),
                            subtitle: subtitle == null
                                ? null
                                : Text(subtitle!,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis),
                            trailing: trailing ??
                                (onTap == null
                                    ? null
                                    : Icon(Icons.chevron_right,
                                        color: c.inkSoft)),
                            onTap: onTap))))));
  }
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
