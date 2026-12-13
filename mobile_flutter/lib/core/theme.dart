import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'tokens.dart';

final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

Future<void> loadThemeMode() async {
  try {
    final v = (await SharedPreferences.getInstance()).getString('theme_mode');
    themeMode.value = ThemeMode.values
        .firstWhere((m) => m.name == v, orElse: () => ThemeMode.system);
  } catch (_) {}
}

Future<void> setThemeMode(ThemeMode mode) async {
  themeMode.value = mode;
  try {
    await (await SharedPreferences.getInstance())
        .setString('theme_mode', mode.name);
  } catch (_) {}
}

ThemeData studyTheme() => _build(Brightness.light);
ThemeData studyDarkTheme() => _build(Brightness.dark);

ThemeData _build(Brightness b) {
  final c = StudyColors.forBrightness(b);
  final text = StudyType.textTheme(c);
  final scheme = ColorScheme.fromSeed(seedColor: c.clay, brightness: b).copyWith(
    primary: c.primary,
    onPrimary: c.onPrimary,
    primaryContainer: c.clayTint,
    onPrimaryContainer: c.link,
    secondary: c.sageDeep,
    onSecondary: c.surface,
    secondaryContainer: c.clayTint,
    onSecondaryContainer: c.ink,
    tertiary: c.honeyDeep,
    onTertiary: c.surface,
    tertiaryContainer: c.honeyTint,
    onTertiaryContainer: c.honeyDeep,
    error: c.brickDeep,
    onError: c.surface,
    errorContainer: c.brickTint,
    onErrorContainer: c.brickDeep,
    surface: c.surface,
    onSurface: c.ink,
    onSurfaceVariant: c.inkSoft,
    surfaceContainerLowest: c.surface,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surface,
    surfaceContainerHigh: c.surfaceSunk,
    surfaceContainerHighest: c.pageDeep,
    surfaceTint: Colors.transparent,
    outline: c.lineStrong,
    outlineVariant: c.line,
    inverseSurface: c.toast,
    onInverseSurface: c.onToast,
    inversePrimary: c.honey,
    shadow: const Color(0xFF543216),
    scrim: c.scrim,
  );

  OutlineInputBorder border(Color color, [double w = 1]) => OutlineInputBorder(
      borderRadius: StudyRadius.control,
      borderSide: BorderSide(color: color, width: w));
  const controlShape = RoundedRectangleBorder(borderRadius: StudyRadius.control);
  const buttonSize = Size(48, StudySize.controlLarge);
  const buttonPadding = EdgeInsets.symmetric(horizontal: 18, vertical: 10);

  return ThemeData(
    useMaterial3: true,
    brightness: b,
    fontFamily: StudyType.body,
    visualDensity: VisualDensity.standard,
    pageTransitionsTheme: const PageTransitionsTheme(
        builders: {TargetPlatform.android: ZoomPageTransitionsBuilder()}),
    colorScheme: scheme,
    scaffoldBackgroundColor: c.page,
    canvasColor: c.surface,
    hoverColor: c.clay.withOpacity(.06),
    highlightColor: c.clay.withOpacity(.08),
    splashColor: c.clay.withOpacity(.14),
    textTheme: text,
    appBarTheme: AppBarTheme(
      backgroundColor: c.page,
      foregroundColor: c.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.headlineMedium,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.page,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: text.bodyLarge!.copyWith(color: c.placeholder),
      labelStyle: text.bodyLarge!.copyWith(color: c.inkSoft),
      // Nhãn nổi bị thu còn 75%, đặt cỡ này để không nhỏ hơn 13
      floatingLabelStyle:
          text.bodyLarge!.copyWith(color: c.inkSoft, fontSize: 17.5),
      errorStyle: text.bodyMedium!.copyWith(color: c.brickDeep),
      helperStyle: text.bodyMedium!.copyWith(color: c.inkSoft),
      border: border(c.lineStrong),
      enabledBorder: border(c.lineStrong),
      disabledBorder: border(c.line),
      focusedBorder: border(c.link, 2),
      errorBorder: border(c.brick),
      focusedErrorBorder: border(c.brick, 2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: buttonSize,
        padding: buttonPadding,
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        disabledBackgroundColor: c.pageDeep,
        disabledForegroundColor: c.inkSoft,
        textStyle: text.labelLarge,
        shape: controlShape,
      ).copyWith(
        // Cạnh dưới đậm như nút trên web, ẩn đi khi nhấn hoặc khi bị khóa
        backgroundBuilder: (context, states, child) => DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: StudyRadius.control,
            border: states.contains(WidgetState.disabled) ||
                    states.contains(WidgetState.pressed)
                ? null
                : Border(bottom: BorderSide(color: c.primaryPress, width: 3)),
          ),
          child: child,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: buttonSize,
        padding: buttonPadding,
        backgroundColor: c.surface,
        foregroundColor: c.ink,
        disabledForegroundColor: c.inkSoft,
        side: BorderSide(color: c.lineStrong),
        textStyle: text.labelLarge,
        shape: controlShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: c.link,
        textStyle: text.labelLarge,
        shape: controlShape,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: c.ink,
        shape: controlShape,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.primary,
      foregroundColor: c.onPrimary,
      shape: const RoundedRectangleBorder(borderRadius: StudyRadius.card),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        textStyle: WidgetStatePropertyAll(text.titleMedium),
        side: WidgetStatePropertyAll(BorderSide(color: c.lineStrong)),
        shape: const WidgetStatePropertyAll(controlShape),
        backgroundColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? c.clayTint : c.surface),
        foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? c.link : c.inkMid),
      ),
    ),
    radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected) ? c.primary : c.lineStrong)),
    checkboxTheme: CheckboxThemeData(
        side: BorderSide(color: c.lineStrong, width: 1.6),
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(4)))),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.clay,
      linearTrackColor: c.pageDeep,
      circularTrackColor: Colors.transparent,
    ),
    listTileTheme: ListTileThemeData(
      minTileHeight: 56,
      iconColor: c.inkMid,
      titleTextStyle: text.titleMedium,
      subtitleTextStyle: text.bodyMedium!.copyWith(color: c.inkSoft, height: 1.5),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
          borderRadius: StudyRadius.card, side: BorderSide(color: c.line)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      barrierColor: c.scrim,
      shape: const RoundedRectangleBorder(borderRadius: StudyRadius.panel),
      titleTextStyle: text.headlineMedium,
      contentTextStyle: text.bodyLarge,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      headerBackgroundColor: c.clayTint,
      headerForegroundColor: c.ink,
      headerHelpStyle: text.titleSmall,
      headerHeadlineStyle: text.headlineLarge,
      weekdayStyle: text.titleSmall!.copyWith(color: c.inkSoft),
      dayStyle: text.bodyLarge,
      yearStyle: text.bodyLarge,
      dividerColor: c.line,
      todayBorder: BorderSide(color: c.clay, width: 1.6),
      shape: const RoundedRectangleBorder(borderRadius: StudyRadius.panel),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      modalBarrierColor: c.scrim,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.toast,
      contentTextStyle: text.bodyLarge!.copyWith(color: c.onToast, height: 1.5),
      actionTextColor: c.honey,
      shape: const RoundedRectangleBorder(borderRadius: StudyRadius.group),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: c.idleTint,
      selectedColor: c.clayTint,
      side: BorderSide.none,
      shape: const StadiumBorder(),
      labelStyle: text.labelMedium!.copyWith(color: c.inkMid),
    ),
    dividerTheme: DividerThemeData(color: c.line, space: 28, thickness: 1),
  );
}
