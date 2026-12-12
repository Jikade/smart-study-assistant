// Design tokens của Smart Study, chốt từ frontend/redesign-preview.html.
// Bản web tương ứng: frontend/src/tokens.css. Đổi màu ở file này thì đổi cả bên kia.
// CHƯA nối vào theme.dart; chưa màn hình nào dùng.
import 'package:flutter/material.dart';

/// Màu và bóng đổ theo chế độ sáng, tối: `final c = StudyColors.of(context);`
@immutable
class StudyColors {
  const StudyColors._({
    required this.page,
    required this.pageDeep,
    required this.surface,
    required this.surfaceSunk,
    required this.line,
    required this.lineStrong,
    required this.ink,
    required this.inkMid,
    required this.inkSoft,
    required this.placeholder,
    required this.clay,
    required this.clayTint,
    required this.primary,
    required this.primaryHover,
    required this.primaryPress,
    required this.onPrimary,
    required this.link,
    required this.sage,
    required this.sageTint,
    required this.sageDeep,
    required this.honey,
    required this.honeyTint,
    required this.honeyDeep,
    required this.brick,
    required this.brickTint,
    required this.brickTintHover,
    required this.brickDeep,
    required this.idleTint,
    required this.wood,
    required this.noteHoney,
    required this.noteCream,
    required this.noteSage,
    required this.notePeach,
    required this.noteInk,
    required this.noteAccent,
    required this.cardBack,
    required this.onCardBack,
    required this.toast,
    required this.onToast,
    required this.glow,
    required this.focusRing,
    required this.scrim,
    required this.lift1,
    required this.lift2,
    required this.lift3,
    required this.paperShadow,
    required this.paperLift,
  });

  static StudyColors of(BuildContext context) =>
      forBrightness(Theme.of(context).brightness);

  static StudyColors forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  // Nền và bề mặt
  /// Nền trang.
  final Color page;

  /// Sidebar, rãnh, vùng lõm.
  final Color pageDeep;

  /// Tờ giấy, thẻ, hộp thoại.
  final Color surface;

  /// Nút viền khi rê chuột.
  final Color surfaceSunk;

  /// Đường kẻ trang trí.
  final Color line;

  /// Viền ô nhập, viền nút.
  final Color lineStrong;

  // Chữ
  /// Chữ chính.
  final Color ink;

  /// Đoạn dẫn, mục điều hướng, nhãn trung tính.
  final Color inkMid;

  /// Chữ phụ.
  final Color inkSoft;

  /// Chữ gợi ý trong ô nhập.
  final Color placeholder;

  // Đất nung: màu chủ đạo
  /// Điểm nhấn, thanh tiến độ, viền chọn.
  final Color clay;

  /// Nền nhạt khi rê nút chữ.
  final Color clayTint;

  /// Nền nút chính.
  final Color primary;

  /// Nút chính khi rê.
  final Color primaryHover;

  /// Cạnh dưới nút chính.
  final Color primaryPress;

  /// Chữ trên nút chính.
  final Color onPrimary;

  /// Liên kết, nút chữ, vòng focus.
  final Color link;

  // Xô thơm, mật ong, đỏ gạch: trạng thái
  /// Thành công: hình, biểu đồ.
  final Color sage;

  /// Thành công: nền nhãn.
  final Color sageTint;

  /// Thành công: chữ.
  final Color sageDeep;

  /// Cảnh báo: hình, biểu đồ.
  final Color honey;

  /// Cảnh báo: nền nhãn.
  final Color honeyTint;

  /// Cảnh báo: chữ.
  final Color honeyDeep;

  /// Lỗi: hình, viền ô sai.
  final Color brick;

  /// Lỗi: nền nhãn, nút xóa.
  final Color brickTint;

  /// Nút xóa khi rê.
  final Color brickTintHover;

  /// Lỗi: chữ.
  final Color brickDeep;

  /// Trung tính: nền nhãn.
  final Color idleTint;

  // Vật liệu bàn học
  /// Mặt bàn gỗ.
  final Color wood;

  /// Giấy note mật ong.
  final Color noteHoney;

  /// Giấy note kem.
  final Color noteCream;

  /// Giấy note xô thơm.
  final Color noteSage;

  /// Giấy note đào.
  final Color notePeach;

  /// Chữ trên giấy note.
  final Color noteInk;

  /// Số phút, dòng phụ trên note.
  final Color noteAccent;

  /// Mặt sau flashcard, ảnh đại diện.
  final Color cardBack;

  /// Chữ trên mặt sau flashcard.
  final Color onCardBack;

  /// Nền thông báo nhanh.
  final Color toast;

  /// Chữ thông báo nhanh.
  final Color onToast;

  /// Ánh đèn loang.
  final Color glow;

  /// Quầng quanh ô đang nhập.
  final Color focusRing;

  /// Lớp phủ sau hộp thoại.
  final Color scrim;

  /// Mục đang chọn.
  final List<BoxShadow> lift1;

  /// Thẻ nổi, sách khi rê.
  final List<BoxShadow> lift2;

  /// Hộp thoại, ngăn kéo, thông báo.
  final List<BoxShadow> lift3;

  /// Tờ giấy nằm trên bàn.
  final List<BoxShadow> paperShadow;

  /// Tờ giấy được nhấc lên.
  final List<BoxShadow> paperLift;

  static const light = StudyColors._(
    page: Color(0xFFF5EEE4),
    pageDeep: Color(0xFFECE1D2),
    surface: Color(0xFFFBF7F1),
    surfaceSunk: Color(0xFFF1E8DB),
    line: Color(0xFFDFD0BD),
    lineStrong: Color(0xFF99846F),
    ink: Color(0xFF2B2420),
    inkMid: Color(0xFF54483F),
    inkSoft: Color(0xFF65584D),
    placeholder: Color(0xFF75675A),
    clay: Color(0xFFC8643B),
    clayTint: Color(0xFFF6E1D5),
    primary: Color(0xFFA54A25),
    primaryHover: Color(0xFF974220),
    primaryPress: Color(0xFF8B3C1C),
    onPrimary: Color(0xFFFBF7F1),
    link: Color(0xFFA54A25),
    sage: Color(0xFF78967A),
    sageTint: Color(0xFFDEE8DA),
    sageDeep: Color(0xFF3C5A40),
    honey: Color(0xFFE3A93C),
    honeyTint: Color(0xFFF8E7C1),
    honeyDeep: Color(0xFF74500D),
    brick: Color(0xFFB84A3A),
    brickTint: Color(0xFFF5D9D2),
    brickTintHover: Color(0xFFEFC8BF),
    brickDeep: Color(0xFF93352A),
    idleTint: Color(0xFFECE1D2),
    wood: Color(0xFFDAB485),
    noteHoney: Color(0xFFF8D98F),
    noteCream: Color(0xFFFBF1DC),
    noteSage: Color(0xFFDCE8D5),
    notePeach: Color(0xFFF5D6C4),
    noteInk: Color(0xFF2B2420),
    noteAccent: Color(0xFF8B3C1C),
    cardBack: Color(0xFF3C5A40),
    onCardBack: Color(0xFFF8F3E8),
    toast: Color(0xFF3A2E26),
    onToast: Color(0xFFFBF3E6),
    glow: Color(0x80FFD98A),
    focusRing: Color(0x42C8643B),
    scrim: Color(0x753C2616),
    lift1: [
      BoxShadow(
        color: Color(0x145C3A1E),
        offset: Offset(0, 1),
        blurRadius: 2,
      ),
    ],
    lift2: [
      BoxShadow(
        color: Color(0x125C3A1E),
        offset: Offset(0, 2),
        blurRadius: 4,
      ),
      BoxShadow(
        color: Color(0x385C3A1E),
        offset: Offset(0, 12),
        blurRadius: 28,
        spreadRadius: -10,
      ),
    ],
    lift3: [
      BoxShadow(
        color: Color(0x6B482A14),
        offset: Offset(0, 24),
        blurRadius: 60,
        spreadRadius: -16,
      ),
    ],
    paperShadow: [
      BoxShadow(
        color: Color(0x33543216),
        offset: Offset(0, 1),
        blurRadius: 1,
      ),
      BoxShadow(
        color: Color(0x3D543216),
        offset: Offset(0, 5),
        blurRadius: 8,
        spreadRadius: -3,
      ),
      BoxShadow(
        color: Color(0x6B543216),
        offset: Offset(0, 20),
        blurRadius: 30,
        spreadRadius: -14,
      ),
    ],
    paperLift: [
      BoxShadow(
        color: Color(0x1F543216),
        offset: Offset(0, 2),
        blurRadius: 2,
      ),
      BoxShadow(
        color: Color(0x47543216),
        offset: Offset(0, 16),
        blurRadius: 22,
        spreadRadius: -8,
      ),
      BoxShadow(
        color: Color(0x80543216),
        offset: Offset(0, 40),
        blurRadius: 50,
        spreadRadius: -20,
      ),
    ],
  );

  /// Tông nâu than, không đen tuyền.
  static const dark = StudyColors._(
    page: Color(0xFF2A211A),
    pageDeep: Color(0xFF211914),
    surface: Color(0xFF362B23),
    surfaceSunk: Color(0xFF43362C),
    line: Color(0xFF524337),
    lineStrong: Color(0xFF9C8773),
    ink: Color(0xFFF3E9DB),
    inkMid: Color(0xFFD9CAB8),
    inkSoft: Color(0xFFB9A793),
    placeholder: Color(0xFFA8967F),
    clay: Color(0xFFD9774C),
    clayTint: Color(0xFF4F2E1F),
    primary: Color(0xFFE08A5F),
    primaryHover: Color(0xFFE99A72),
    primaryPress: Color(0xFFB5633C),
    onPrimary: Color(0xFF24140C),
    link: Color(0xFFEFA27C),
    sage: Color(0xFF8FAF8E),
    sageTint: Color(0xFF374433),
    sageDeep: Color(0xFFB6D0B2),
    honey: Color(0xFFE3A93C),
    honeyTint: Color(0xFF4C3C1E),
    honeyDeep: Color(0xFFF0C876),
    brick: Color(0xFFD46A58),
    brickTint: Color(0xFF502C24),
    brickTintHover: Color(0xFF613629),
    brickDeep: Color(0xFFF2AE9F),
    idleTint: Color(0xFF4A3C31),
    wood: Color(0xFF6B4E34),
    noteHoney: Color(0xFFD9B96C),
    noteCream: Color(0xFFD8CBB2),
    noteSage: Color(0xFFB3C4AB),
    notePeach: Color(0xFFD8B4A1),
    noteInk: Color(0xFF2B2420),
    noteAccent: Color(0xFF6E2C10),
    cardBack: Color(0xFF3C5A40),
    onCardBack: Color(0xFFF8F3E8),
    toast: Color(0xFF57463A),
    onToast: Color(0xFFFBF3E6),
    glow: Color(0x29FFBE6E),
    focusRing: Color(0x57EFA27C),
    scrim: Color(0xA30C0805),
    lift1: [
      BoxShadow(
        color: Color(0x4D0A0603),
        offset: Offset(0, 1),
        blurRadius: 2,
      ),
    ],
    lift2: [
      BoxShadow(
        color: Color(0x470A0603),
        offset: Offset(0, 2),
        blurRadius: 4,
      ),
      BoxShadow(
        color: Color(0x800A0603),
        offset: Offset(0, 12),
        blurRadius: 28,
        spreadRadius: -10,
      ),
    ],
    lift3: [
      BoxShadow(
        color: Color(0xB30A0603),
        offset: Offset(0, 24),
        blurRadius: 60,
        spreadRadius: -16,
      ),
    ],
    paperShadow: [
      BoxShadow(
        color: Color(0x590A0603),
        offset: Offset(0, 1),
        blurRadius: 1,
      ),
      BoxShadow(
        color: Color(0x660A0603),
        offset: Offset(0, 5),
        blurRadius: 8,
        spreadRadius: -3,
      ),
      BoxShadow(
        color: Color(0x990A0603),
        offset: Offset(0, 20),
        blurRadius: 30,
        spreadRadius: -14,
      ),
    ],
    paperLift: [
      BoxShadow(
        color: Color(0x4D0A0603),
        offset: Offset(0, 2),
        blurRadius: 2,
      ),
      BoxShadow(
        color: Color(0x730A0603),
        offset: Offset(0, 16),
        blurRadius: 22,
        spreadRadius: -8,
      ),
      BoxShadow(
        color: Color(0xB30A0603),
        offset: Offset(0, 40),
        blurRadius: 50,
        spreadRadius: -20,
      ),
    ],
  );
}

/// Khoảng cách, đơn vị dp.
abstract final class StudySpace {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;

  /// Lề trang.
  static const double s16 = 16;
  static const double s20 = 20;

  /// Lề trong của khối.
  static const double s24 = 24;
  static const double s32 = 32;

  /// Giữa các phần lớn.
  static const double s48 = 48;
  static const double s64 = 64;
}

/// Kích thước chạm.
abstract final class StudySize {
  static const double control = 44;
  static const double input = 48;
  static const double controlLarge = 52;
}

/// Bo góc: giấy gần như vuông, điều khiển bo vừa, khối bo lớn.
abstract final class StudyRadius {
  static const paper = BorderRadius.all(Radius.circular(3));
  static const control = BorderRadius.all(Radius.circular(10));

  /// Nhóm nút chọn, thông báo nhanh.
  static const group = BorderRadius.all(Radius.circular(12));
  static const card = BorderRadius.all(Radius.circular(16));
  static const panel = BorderRadius.all(Radius.circular(20));
  static const pill = BorderRadius.all(Radius.circular(99));
}

/// Chuyển động. Bỏ qua khi `MediaQuery.disableAnimationsOf(context)` là true.
abstract final class StudyMotion {
  /// Đổi màu nút, ô nhập.
  static const fast = Duration(milliseconds: 180);

  /// Hộp thoại, thông báo, ngăn kéo.
  static const base = Duration(milliseconds: 250);

  /// Nhấc giấy, nghiêng thẻ.
  static const lift = Duration(milliseconds: 350);

  /// Hiện dần mảng lớn.
  static const fade = Duration(milliseconds: 600);

  /// Lật flashcard.
  static const flip = Duration(milliseconds: 750);

  static const ease = Cubic(.2, .7, .2, 1);
  static const easeFlip = Cubic(.3, .9, .3, 1.08);
}

/// Thang chữ 13, 14, 16, 18, 22, 28, 36 giống web (48 chỉ dùng ở Landing).
///
/// Hai font chưa được đóng gói trong pubspec.yaml. Cho tới lúc đó Flutter tự
/// dùng font hệ thống, vẫn đủ dấu tiếng Việt.
abstract final class StudyType {
  static const display = 'BricolageGrotesque';
  static const body = 'BeVietnamPro';

  static TextTheme textTheme(StudyColors c) {
    TextStyle title(double size, [double height = 1.3]) => TextStyle(
          fontFamily: display,
          fontFamilyFallback: const [body],
          fontSize: size,
          height: height,
          fontWeight: FontWeight.w700,
          letterSpacing: size >= 36 ? size * -.012 : 0,
          color: c.ink,
        );
    TextStyle text(
      double size,
      FontWeight weight, {
      double height = 1.6,
      Color? color,
    }) =>
        TextStyle(
          fontFamily: body,
          fontSize: size,
          height: height,
          fontWeight: weight,
          letterSpacing: 0,
          color: color ?? c.ink,
        );

    return TextTheme(
      // Con số lớn, kết quả quiz
      displaySmall: title(36),
      // Tiêu đề màn hình
      headlineLarge: title(28),
      // Tiêu đề khối, thanh trên cùng
      headlineMedium: title(22),
      headlineSmall: title(18),
      // Tiêu đề thẻ, dòng danh sách
      titleLarge: text(18, FontWeight.w600, height: 1.5),
      titleMedium: text(16, FontWeight.w600, height: 1.5),
      titleSmall: text(14, FontWeight.w600, height: 1.5),
      // Nội dung
      bodyLarge: text(16, FontWeight.w400),
      bodyMedium: text(14, FontWeight.w400),
      bodySmall: text(13, FontWeight.w400, height: 1.5, color: c.inkSoft),
      // Nút, nhãn, badge
      labelLarge: text(16, FontWeight.w600, height: 1.4),
      labelMedium: text(14, FontWeight.w500, height: 1.4),
      labelSmall: text(13, FontWeight.w600, height: 1.5),
    );
  }
}
