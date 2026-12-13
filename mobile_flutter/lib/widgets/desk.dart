// Cảnh bàn học vẽ 2D, dùng cho Đăng nhập, lỗi kết nối, màn hình chờ và Trang chủ.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/tokens.dart';

/// Độ nghiêng (-1 đến 1) theo thao tác kéo, thả tay thì trở về giữa.
/// Chỉ lắng nghe, không giành thao tác cuộn hay bấm của phần tử con.
class DeskTilt extends StatefulWidget {
  const DeskTilt({super.key, required this.builder});
  final Widget Function(BuildContext context, ValueNotifier<Offset> tilt)
      builder;
  @override
  State<DeskTilt> createState() => _DeskTiltState();
}

class _DeskTiltState extends State<DeskTilt>
    with SingleTickerProviderStateMixin {
  final tilt = ValueNotifier(Offset.zero);
  late final AnimationController back;
  Offset from = Offset.zero, start = Offset.zero, origin = Offset.zero;

  @override
  void initState() {
    super.initState();
    back = AnimationController(vsync: this, duration: StudyMotion.fade)
      ..addListener(() => tilt.value =
          from * (1 - StudyMotion.ease.transform(back.value)));
  }

  @override
  void dispose() {
    back.dispose();
    tilt.dispose();
    super.dispose();
  }

  void _release() {
    if (tilt.value == Offset.zero) return;
    from = tilt.value;
    back.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Listener(
      onPointerDown: (e) {
        back.stop();
        start = e.position;
        origin = tilt.value;
      },
      onPointerMove: (e) {
        if (still) return;
        final d = origin + (e.position - start) / 130;
        tilt.value = Offset(d.dx.clamp(-1, 1), d.dy.clamp(-1, 1));
      },
      onPointerUp: (_) => _release(),
      onPointerCancel: (_) => _release(),
      child: widget.builder(context, tilt),
    );
  }
}

/// Mặt bàn gỗ ghép tấm, trải dài theo chiều cao bất kỳ.
class TablePainter extends CustomPainter {
  const TablePainter(this.wood);
  final Color wood;
  @override
  void paint(Canvas canvas, Size size) =>
      _table(canvas, Offset.zero & size, wood);
  @override
  bool shouldRepaint(TablePainter old) => old.wood != wood;
}

void _table(Canvas canvas, Rect r, Color wood) {
  canvas.save();
  canvas.clipRect(r);
  canvas.drawRect(r, Paint()..color = wood);
  const brown = Color(0xFF543216);
  final line = Paint()..style = PaintingStyle.stroke;
  for (var y = r.top + 58, i = 0; y < r.bottom + 58; y += 58, i++) {
    for (var k = 0; k < 3; k++) {
      final gy = y - 46 + k * 15.0, bend = (i + k).isEven ? 4.0 : -3.0;
      canvas.drawPath(
          Path()
            ..moveTo(r.left, gy)
            ..cubicTo(r.left + r.width * .3, gy + bend,
                r.left + r.width * .62, gy - bend, r.right, gy + 1),
          line
            ..strokeWidth = .8
            ..color = brown.withOpacity(.1));
    }
    canvas.drawLine(
        Offset(r.left, y),
        Offset(r.right, y),
        line
          ..strokeWidth = 1.2
          ..color = brown.withOpacity(.24));
  }
  canvas.restore();
}

/// Những món bày trên bàn.
enum DeskSet {
  /// Đăng nhập: giấy note, ống bút, vở mở, chồng sách, đèn.
  study,

  /// Trang chủ: đèn, lịch chuỗi học, chậu cây theo cấp.
  home,
}

/// Tường và mặt bàn cùng đồ vật; mỗi món lệch theo [tilt] tùy độ xa gần.
class DeskPainter extends CustomPainter {
  DeskPainter({
    required this.set,
    required this.colors,
    required this.dark,
    required this.tilt,
    this.lampOn = true,
    this.page,
    this.streak,
    this.level,
    this.growth = 1,
  }) : super(repaint: Listenable.merge([tilt, page]));

  final DeskSet set;
  final StudyColors colors;
  final bool dark, lampOn;
  final ValueNotifier<Offset> tilt;

  /// Trang vở đang lật, 0 đến 1.
  final Animation<double>? page;
  final int? streak, level;

  /// Cây lớn dần khi vừa có dữ liệu, 0 đến 1.
  final double growth;

  static const height = 190.0, horizon = 88.0;

  Color _c(int hex) =>
      dark ? Color.lerp(Color(hex), const Color(0xFF1C130D), .2)! : Color(hex);
  Paint _fill(Color c) => Paint()..color = c;
  Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    canvas.save();
    // Đồ vật có thể nhô lên trên phần tường, nhưng không tràn ra hai bên
    canvas.clipRect(Rect.fromLTRB(0, -120, w, size.height));
    _table(canvas, Rect.fromLTRB(0, horizon, w, size.height), colors.wood);
    canvas.drawRect(Rect.fromLTWH(0, horizon, w, 2),
        _fill(const Color(0xFFFFF3DC).withOpacity(dark ? .12 : .5)));
    // Giữ bố cục cân trên màn hình rộng
    final span = math.min(w, 480.0), left = (w - span) / 2;
    void at(double x, double y, double depth, void Function() draw) {
      canvas.save();
      canvas.translate(left + span * x - tilt.value.dx * depth,
          y - tilt.value.dy * depth * .35);
      draw();
      canvas.restore();
    }

    if (set == DeskSet.study) {
      at(.17, 10, 5,
          () => _note(canvas, colors.noteCream, 'Quang hợp\nở đâu?', -.07));
      at(.45, 0, 8,
          () => _note(canvas, colors.noteHoney, 'Ôn lại\nchương 3', .06));
      at(.87, 118, 7, () => _lamp(canvas));
      at(.12, 130, 10, () => _cup(canvas));
      at(.76, 150, 13, () => _books(canvas));
      at(.38, 166, 18, () => _openBook(canvas));
    } else {
      at(.25, 122, 6, () => _lamp(canvas));
      at(.56, 158, 13, () => _calendar(canvas));
      at(.86, 160, 16, () => _plant(canvas));
    }
    canvas.restore();
  }

  void _shadow(Canvas canvas, double width, [double h = 11]) => canvas.drawOval(
      Rect.fromCenter(center: const Offset(6, 1), width: width, height: h),
      Paint()
        ..color = const Color(0xFF3C2616).withOpacity(dark ? .5 : .3)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));

  void _text(Canvas canvas, String s, Offset center, double size, Color color,
      {bool display = false}) {
    final p = TextPainter(
        text: TextSpan(
            text: s,
            style: TextStyle(
                fontFamily: display ? StudyType.display : StudyType.body,
                fontFamilyFallback: const [StudyType.body],
                fontSize: size,
                height: 1.25,
                fontWeight: display ? FontWeight.w700 : FontWeight.w500,
                color: color)),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr)
      ..layout();
    p.paint(canvas, center - Offset(p.width / 2, p.height / 2));
    p.dispose();
  }

  void _note(Canvas canvas, Color paper, String text, double angle) {
    canvas.rotate(angle + tilt.value.dx * .05);
    final r = Rect.fromCenter(center: Offset.zero, width: 92, height: 56);
    canvas.drawRect(
        r.translate(2, 5),
        Paint()
          ..color = const Color(0xFF543216).withOpacity(.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    canvas.drawRect(r, _fill(paper));
    canvas.drawRect(
        Rect.fromCenter(center: const Offset(0, -28), width: 34, height: 11),
        _fill(const Color(0xFFFFF3DC).withOpacity(.65)));
    _text(canvas, text, Offset.zero, 14, colors.noteInk);
  }

  void _lamp(Canvas canvas) {
    const elbow = Offset(26, -72), neck = Offset(-40, -104);
    if (lampOn) {
      canvas.drawPath(
          Path()
            ..moveTo(-70, -88)
            ..lineTo(-118, 36)
            ..lineTo(20, 36)
            ..lineTo(-22, -74)
            ..close(),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                const Color(0xFFFFDD93).withOpacity(dark ? .34 : .5),
                const Color(0xFFFFDD93).withOpacity(0),
              ],
            ).createShader(const Rect.fromLTRB(-118, -86, 20, 36)));
      canvas.drawOval(
          Rect.fromCenter(
              center: const Offset(-46, 28), width: 170, height: 46),
          Paint()
            ..color = const Color(0xFFFFE3A0).withOpacity(dark ? .24 : .6)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    }
    _shadow(canvas, 74);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 62, height: 18),
        _fill(_c(0xFF86391A)));
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, -4), width: 62, height: 17),
        _fill(_c(0xFFB4532B)));
    canvas.drawPath(
        Path()
          ..moveTo(0, -5)
          ..lineTo(elbow.dx, elbow.dy)
          ..lineTo(neck.dx, neck.dy),
        _stroke(_c(0xFF9A6B34), 5));
    canvas.drawCircle(elbow, 5, _fill(_c(0xFF7A5226)));
    canvas.save();
    canvas.translate(neck.dx, neck.dy);
    canvas.rotate(.3);
    final head = Path()
      ..moveTo(-9, -12)
      ..quadraticBezierTo(0, -17, 9, -12)
      ..lineTo(26, 22)
      ..lineTo(-26, 22)
      ..close();
    canvas.drawPath(
        head,
        Paint()
          ..shader = LinearGradient(colors: [
            _c(0xFFCB6A40),
            _c(0xFFA54A25),
            _c(0xFF86391A),
          ]).createShader(const Rect.fromLTRB(-26, -17, 26, 22)));
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 22), width: 52, height: 13),
        _fill(lampOn ? const Color(0xFFFFE9AE) : _c(0xFF5E2A14)));
    canvas.restore();
  }

  void _cup(Canvas canvas) {
    _shadow(canvas, 50);
    for (final (x, lean, color) in const [
      (-9.0, -.13, 0xFFE3A93C),
      (1.0, .02, 0xFFB84A3A),
      (9.0, .15, 0xFF6C8FA3),
    ]) {
      canvas.save();
      canvas.translate(x, -30);
      canvas.rotate(lean);
      canvas.drawRect(const Rect.fromLTRB(-3, -32, 3, 8), _fill(_c(color)));
      canvas.drawPath(
          Path()
            ..moveTo(-3, -32)
            ..lineTo(0, -42)
            ..lineTo(3, -32)
            ..close(),
          _fill(_c(0xFFF1D9B2)));
      canvas.restore();
    }
    canvas.drawPath(
        Path()
          ..moveTo(-19, -38)
          ..lineTo(19, -38)
          ..lineTo(16, 0)
          ..quadraticBezierTo(0, 5, -16, 0)
          ..close(),
        Paint()
          ..shader = LinearGradient(
                  colors: [_c(0xFF6E8F71), _c(0xFF4C6E50), _c(0xFF3C5A40)])
              .createShader(const Rect.fromLTRB(-19, -38, 19, 4)));
  }

  void _books(Canvas canvas) {
    _shadow(canvas, 136, 14);
    var y = 0.0;
    for (final (width, h, dx, color) in const [
      (124.0, 20.0, 0.0, 0xFF3C5A40),
      (112.0, 17.0, 3.0, 0xFFC8643B),
      (118.0, 18.0, -4.0, 0xFFE3A93C),
      (96.0, 16.0, 2.0, 0xFF8E3A2D),
    ]) {
      // Chồng sách hơi trượt theo hướng nghiêng
      final x = dx + tilt.value.dx * y * .06;
      final r = Rect.fromLTWH(x - width / 2, y - h, width, h);
      canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)),
          _fill(_c(color)));
      canvas.drawRect(Rect.fromLTWH(r.left + 5, r.top, width - 12, 2),
          _fill(Colors.white.withOpacity(.16)));
      for (final bx in [r.left + 14, r.right - 18]) {
        canvas.drawRect(Rect.fromLTWH(bx, r.top, 3, h),
            _fill(const Color(0xFFFFF3DC).withOpacity(.6)));
      }
      canvas.drawRect(Rect.fromLTWH(r.left, r.bottom - 2, width, 2),
          _fill(Colors.black.withOpacity(.16)));
      y -= h;
    }
  }

  void _openBook(Canvas canvas) {
    _shadow(canvas, 150, 14);
    canvas.skew(tilt.value.dx * .12, 0);
    Path side(double s) => Path()
      ..moveTo(0, -24)
      ..cubicTo(22 * s, -36, 48 * s, -33, 66 * s, -27)
      ..lineTo(74 * s, -1)
      ..cubicTo(52 * s, -8, 24 * s, -10, 0, 0)
      ..close();
    canvas.drawPath(
        Path()
          ..moveTo(-71, -24)
          ..lineTo(71, -24)
          ..lineTo(79, 4)
          ..lineTo(-79, 4)
          ..close(),
        _fill(_c(0xFFA54A25)));
    for (final s in [-1.0, 1.0]) {
      canvas.drawPath(
          side(s),
          Paint()
            ..shader = LinearGradient(
              begin: s < 0 ? Alignment.centerRight : Alignment.centerLeft,
              end: s < 0 ? Alignment.centerLeft : Alignment.centerRight,
              colors: [_c(0xFFE7D6B8), _c(0xFFFBF3E2)],
              stops: const [0, .35],
            ).createShader(side(s).getBounds()));
      for (var i = 0; i < 3; i++) {
        final y = -24.0 + i * 6, marked = i == 1 && s > 0;
        canvas.drawPath(
            Path()
              ..moveTo(14 * s, y - 2)
              ..quadraticBezierTo(36 * s, y - 6, (i == 2 ? 46 : 60) * s, y - 1),
            _stroke(
                marked
                    ? _c(0xFFE3A93C)
                    : const Color(0xFF8A7460).withOpacity(.5),
                marked ? 3 : 1.4));
      }
    }
    // Trang đang lật từ phải sang trái
    final f = page?.value ?? .62, a = math.pi * f;
    if (f > .01 && f < .99) {
      final x = math.cos(a) * 68, lift = math.sin(a) * 52;
      final leaf = Path()
        ..moveTo(0, -24)
        ..quadraticBezierTo(x * .35, -30 - lift * .75, x, -27 - lift)
        ..lineTo(x * 1.09, -2 - lift)
        ..quadraticBezierTo(x * .4, -8 - lift * .7, 0, 0)
        ..close();
      canvas.drawPath(leaf, _fill(_c(0xFFF6E9CF)));
      canvas.drawPath(
          leaf, _stroke(const Color(0xFF8A7460).withOpacity(.35), 1));
    }
  }

  void _calendar(Canvas canvas) {
    _shadow(canvas, 118, 13);
    canvas.transform((Matrix4.identity()
          ..setEntry(3, 2, .0016)
          ..rotateY(tilt.value.dx * .45 - .1)
          ..rotateZ(.02))
        .storage);
    const r = Rect.fromLTRB(-52, -104, 52, 0);
    // Chân đế phía sau
    canvas.drawPath(
        Path()
          ..moveTo(46, -96)
          ..lineTo(62, -6)
          ..lineTo(50, 0)
          ..close(),
        _fill(_c(0xFF86391A)));
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(3)),
        _fill(_c(0xFFFBF4E6)));
    canvas.drawRect(
        const Rect.fromLTRB(-52, -104, 52, -78), _fill(_c(0xFFA54A25)));
    for (var x = -42.0; x <= 42; x += 14) {
      canvas.drawLine(
          Offset(x, -109), Offset(x, -101), _stroke(_c(0xFF6B4A2A), 2.4));
    }
    _text(
        canvas, 'Chuỗi học', const Offset(0, -89), 14, const Color(0xFFFFF3DC));
    _text(canvas, streak == null ? '–' : '$streak', const Offset(0, -49), 40,
        colors.noteInk,
        display: true);
    _text(canvas, 'ngày liên tiếp', const Offset(0, -15), 14,
        const Color(0xFF54483F));
  }

  void _plant(Canvas canvas) {
    _shadow(canvas, 66, 13);
    final lv = (level ?? 1).clamp(1, 20) * growth;
    final tall = 24 + lv * 3.2, sway = -tilt.value.dx * 7;
    Offset stem(double t) =>
        Offset(math.sin(t * 2.6) * 6 + sway * t * t, -44 - tall * t);
    final path = Path()..moveTo(0, -44);
    for (var i = 1; i <= 10; i++) {
      final p = stem(i / 10);
      path.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(path, _stroke(_c(0xFF59785C), 3.4));
    final n = (4 + lv / 2).round().clamp(4, 13);
    const greens = [0xFF5F8463, 0xFF78967A, 0xFF4C6E50];
    for (var i = 0; i < n; i++) {
      final t = .14 + .86 * i / (n - 1), p = stem(t);
      final side = i.isEven ? -1.0 : 1.0, top = i == n - 1;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(top ? sway * .03 : side * (1.25 - t * .45) + sway * .02);
      final s = (31 - 11 * t) * (.8 + lv * .015);
      canvas.drawPath(
          Path()
            ..cubicTo(-s * .42, -s * .3, -s * .34, -s * .8, 0, -s)
            ..cubicTo(s * .34, -s * .8, s * .42, -s * .3, 0, 0),
          _fill(_c(greens[i % 3])));
      canvas.drawLine(Offset(0, -s * .1), Offset(0, -s * .8),
          _stroke(const Color(0xFFDCE8D5).withOpacity(.4), 1));
      canvas.restore();
    }
    final clay = Paint()
      ..shader = LinearGradient(
              colors: [_c(0xFFCB6A40), _c(0xFFB4532B), _c(0xFF8B3C1C)])
          .createShader(const Rect.fromLTRB(-30, -48, 30, 0));
    canvas.drawPath(
        Path()
          ..moveTo(-26, -40)
          ..lineTo(26, -40)
          ..lineTo(20, 0)
          ..quadraticBezierTo(0, 5, -20, 0)
          ..close(),
        clay);
    canvas.drawRRect(
        RRect.fromLTRBR(-30, -48, 30, -37, const Radius.circular(3)), clay);
    canvas.drawRect(
        const Rect.fromLTRB(-24, -31, 24, -10), _fill(_c(0xFFFBF1DC)));
    _text(canvas, level == null ? 'Cấp –' : 'Cấp $level',
        const Offset(0, -20.5), 14, colors.noteInk,
        display: true);
  }

  @override
  bool shouldRepaint(DeskPainter old) =>
      old.streak != streak ||
      old.level != level ||
      old.growth != growth ||
      old.dark != dark ||
      old.lampOn != lampOn ||
      old.set != set;
}

/// Cảnh bàn học đặt dưới phần chữ trên tường. Chỉ để trang trí.
class DeskScene extends StatelessWidget {
  const DeskScene(
      {super.key,
      required this.set,
      required this.tilt,
      this.lampOn = true,
      this.page,
      this.streak,
      this.level,
      this.growth = 1});
  final DeskSet set;
  final ValueNotifier<Offset> tilt;
  final bool lampOn;
  final Animation<double>? page;
  final int? streak, level;
  final double growth;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
      child: RepaintBoundary(
          child: CustomPaint(
              size: const Size(double.infinity, DeskPainter.height),
              painter: DeskPainter(
                  set: set,
                  colors: StudyColors.of(context),
                  dark: Theme.of(context).brightness == Brightness.dark,
                  tilt: tilt,
                  lampOn: lampOn,
                  page: page,
                  streak: streak,
                  level: level,
                  growth: growth))));
}

/// Cả trang là một góc bàn học: chữ trên tường, đồ vật, rồi tờ giấy trên mặt bàn.
class DeskPage extends StatelessWidget {
  const DeskPage(
      {super.key,
      required this.header,
      required this.child,
      this.lampOn = true,
      this.page});
  final Widget header, child;
  final bool lampOn;
  final Animation<double>? page;

  Widget _width(Widget child, EdgeInsets padding) => Center(
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(padding: padding, child: child)));

  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context);
    final safe = MediaQuery.paddingOf(context);
    return Scaffold(
        backgroundColor: c.wood,
        body: DeskTilt(
            builder: (context, tilt) => LayoutBuilder(
                builder: (context, box) => SingleChildScrollView(
                    child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: CustomPaint(
                            painter: TablePainter(c.wood),
                            child: Column(children: [
                              ColoredBox(
                                  color: c.page,
                                  child: Column(children: [
                                    _width(
                                        header,
                                        EdgeInsets.fromLTRB(
                                            20, safe.top + 12, 20, 0)),
                                    DeskScene(
                                        set: DeskSet.study,
                                        tilt: tilt,
                                        lampOn: lampOn,
                                        page: page),
                                  ])),
                              _width(
                                  child,
                                  EdgeInsets.fromLTRB(
                                      16, 0, 16, safe.bottom + 24)),
                            ])))))));
  }
}

/// Màu bìa của môn học. Thiếu, sai dạng hoặc là màu mặc định cũ của web
/// (#b8ff5a) thì dùng màu đất nung, giống frontend/src/views.js.
Color subjectColor(Object? hex) {
  final value =
      RegExp(r'^#([0-9a-f]{6})$').firstMatch('${hex ?? ''}'.toLowerCase())?[1];
  return value == null || value == 'b8ff5a'
      ? const Color(0xFFC8643B)
      : Color(0xFF000000 | int.parse(value, radix: 16));
}

/// Gáy sách trên giá. [color] là màu bìa của môn.
class BookSpine extends StatelessWidget {
  const BookSpine(
      {super.key,
      required this.title,
      required this.color,
      required this.height,
      required this.onTap});
  final String title;
  final Color color;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cover =
        dark ? Color.lerp(color, const Color(0xFF1C130D), .22)! : color;
    final ink = cover.computeLuminance() > .3
        ? const Color(0xFF2B2420)
        : const Color(0xFFFFF3DC);
    Widget band() => Container(
        height: 5,
        margin: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
            border: Border.symmetric(
                horizontal: BorderSide(color: ink.withOpacity(.6)))));
    return Semantics(
        button: true,
        label: title,
        excludeSemantics: true,
        onTap: onTap,
        child: SizedBox(
            width: 66,
            height: height,
            child: DecoratedBox(
                decoration: BoxDecoration(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(5)),
                    // Gáy cong: sáng ở giữa, tối về hai mép
                    gradient: LinearGradient(colors: [
                      Color.lerp(cover, Colors.black, .22)!,
                      Color.lerp(cover, Colors.white, .12)!,
                      cover,
                      Color.lerp(cover, Colors.black, .26)!,
                    ], stops: const [
                      0,
                      .28,
                      .62,
                      1
                    ])),
                child: Material(
                    type: MaterialType.transparency,
                    child: InkWell(
                        onTap: onTap,
                        child: Column(children: [
                          band(),
                          Expanded(
                              child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 6),
                                  child: RotatedBox(
                                      quarterTurns: 1,
                                      child: Center(
                                          child: Text(title,
                                              maxLines: 2,
                                              textAlign: TextAlign.center,
                                              overflow: TextOverflow.ellipsis,
                                              textScaler:
                                                  MediaQuery.textScalerOf(
                                                          context)
                                                      .clamp(
                                                          maxScaleFactor: 1.3),
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall!
                                                  .copyWith(
                                                      color: ink,
                                                      height: 1.3)))))),
                          band(),
                        ]))))));
  }
}

/// Hình nhỏ trên từng tờ giấy ở Trang chủ.
enum PaperArt { document, quiz, plan }

class PaperArtPainter extends CustomPainter {
  const PaperArtPainter(this.art, this.c);
  final PaperArt art;
  final StudyColors c;

  Paint _pen(Color color, double width) => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = width;

  @override
  void paint(Canvas canvas, Size size) {
    switch (art) {
      case PaperArt.document:
        for (final (i, f) in const [1.0, .9, .96, .55].indexed) {
          final y = 6 + i * 14.0;
          canvas.drawLine(
              Offset(3, y),
              Offset(size.width * f - 3, y),
              i == 1
                  ? _pen(c.honey, 7)
                  : _pen(c.lineStrong.withOpacity(.45), 3));
        }
      case PaperArt.quiz:
        const picked = [1, 3, 0];
        final step = math.min(size.width / 4, 26.0);
        for (var row = 0; row < 3; row++) {
          for (var k = 0; k < 4; k++) {
            final p = Offset(8 + k * step, 8 + row * 20.0);
            if (picked[row] == k) {
              canvas.drawCircle(p, 7, Paint()..color = c.clay);
            } else {
              canvas.drawCircle(p, 6.2, _pen(c.lineStrong, 1.5));
            }
          }
        }
      case PaperArt.plan:
        // Bảy ô của một tuần trên lịch
        final step = size.width / 7, s = math.min(step - 6, 30.0);
        for (var k = 0; k < 7; k++) {
          final r = Rect.fromLTWH(k * step + (step - s) / 2, 4, s, s);
          canvas.drawRect(r, Paint()..color = c.sageTint);
          canvas.drawRect(Rect.fromLTWH(r.left, r.top, s, 8),
              Paint()..color = k == 6 ? c.clay : c.sage);
        }
    }
  }

  @override
  bool shouldRepaint(PaperArtPainter old) => old.art != art || old.c != c;
}
