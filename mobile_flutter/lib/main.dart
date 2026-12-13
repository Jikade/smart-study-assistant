import 'package:flutter/material.dart';
import 'core/api.dart';
import 'core/theme.dart';
import 'core/tokens.dart';
import 'core/vi.dart';
import 'screens/auth.dart';
import 'screens/shell.dart';
import 'widgets/common.dart';
import 'widgets/desk.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(StudyApp(api: Api()));
}

class StudyApp extends StatefulWidget {
  const StudyApp({super.key, required this.api});
  final Api api;
  @override
  State<StudyApp> createState() => _StudyAppState();
}

class _StudyAppState extends State<StudyApp> {
  bool loading = true;
  String? error;
  @override
  void initState() {
    super.initState();
    loadThemeMode();
    initialize();
  }

  Future<void> initialize() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await widget.api.initialize();
    } catch (e) {
      error = _startError(e);
    }
    if (mounted) setState(() => loading = false);
  }

  /// Dòng đầu là tiêu đề, phần còn lại là hướng dẫn.
  String _startError(Object e) {
    final status = e is ApiException ? e.status : 0;
    if (status == 401 || status == 403) {
      return 'Phiên đăng nhập đã hết hạn\nBấm "Tiếp tục ngoại tuyến" để về màn hình đăng nhập.';
    }
    if (status == null) {
      return 'Chưa kết nối được máy chủ\nĐịa chỉ đang dùng: ${widget.api.baseUrl}\n${'$e'.split('\n').last}';
    }
    return 'Chưa mở được bàn học\nMáy chủ đang gặp sự cố. Thử lại sau ít phút.';
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: widget.api,
      builder: (context, _) => ValueListenableBuilder<ThemeMode>(
          valueListenable: themeMode,
          builder: (context, mode, _) => MaterialApp(
                debugShowCheckedModeBanner: false,
                title: 'Smart Study',
                localizationsDelegates: const [
                  ViMaterialLocalizations.delegate
                ],
                theme: studyTheme(),
                darkTheme: studyDarkTheme(),
                themeMode: mode,
                // Rebuild navigator on session transitions so protected routes cannot survive logout.
                key: ValueKey(widget.api.authenticated),
                // Builder để có context nằm dưới Navigator, cần cho hộp cấu hình
                home: Builder(
                    builder: (context) => loading
                        ? const _Loading()
                        : error != null
                            ? ConnectionError(
                                message: error!,
                                retry: initialize,
                                configure: () async {
                                  final previousUrl = widget.api.baseUrl;
                                  await configureApi(context, widget.api);
                                  if (mounted &&
                                      widget.api.baseUrl != previousUrl) {
                                    await initialize();
                                  }
                                },
                                proceed: () => setState(() => error = null),
                              )
                            : widget.api.authenticated
                                ? StudyShell(api: widget.api)
                                : AuthScreen(api: widget.api)),
              )));
}

class ConnectionError extends StatelessWidget {
  const ConnectionError(
      {super.key,
      required this.message,
      required this.retry,
      required this.configure,
      required this.proceed});
  final String message;
  final VoidCallback retry, proceed;
  final Future<void> Function() configure;
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    // Dòng đầu là tiêu đề, phần còn lại là hướng dẫn
    final lines = message.split('\n');
    return DeskPage(
      lampOn: false,
      header: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 48),
          child: SizedBox(
              width: double.infinity,
              child: Text(lines.first, style: text.headlineLarge))),
      child: Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
            lines.length > 1
                ? lines.skip(1).join('\n')
                : 'Thử lại sau ít phút.',
            style: text.bodyLarge!.copyWith(color: c.inkMid)),
        const SizedBox(height: 20),
        FilledButton(onPressed: retry, child: const Text('Thử kết nối lại')),
        const SizedBox(height: 8),
        TextButton(
            onPressed: () => configure(),
            child: const Text('Cấu hình địa chỉ API')),
        TextButton(
            onPressed: proceed, child: const Text('Tiếp tục ngoại tuyến')),
      ])),
    );
  }
}

/// Chờ khởi động: cuốn vở trên bàn tự lật trang.
class _Loading extends StatefulWidget {
  const _Loading();
  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading>
    with SingleTickerProviderStateMixin {
  late final AnimationController page = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400), value: .62);
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      page.stop();
    } else if (!page.isAnimating) {
      page.repeat();
    }
  }

  @override
  void dispose() {
    page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DeskPage(
        page: page,
        header: Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 48),
            child: SizedBox(
                width: double.infinity,
                child: Semantics(
                    liveRegion: true,
                    child: Text('Đang mở bàn học…',
                        style: Theme.of(context).textTheme.headlineLarge)))),
        child: const SizedBox.shrink(),
      );
}
