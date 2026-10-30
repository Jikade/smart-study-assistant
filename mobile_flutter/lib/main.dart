import 'package:flutter/material.dart';
import 'core/api.dart';
import 'core/theme.dart';
import 'screens/auth.dart';
import 'screens/shell.dart';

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
      error = '$e';
    }
    if (mounted) setState(() => loading = false);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: widget.api,
      builder: (context, _) => ValueListenableBuilder<ThemeMode>(
          valueListenable: themeMode,
          builder: (context, mode, _) => MaterialApp(
                debugShowCheckedModeBanner: false,
                title: 'Smart Study',
                theme: studyTheme(),
                darkTheme: studyDarkTheme(),
                themeMode: mode,
                // Rebuild navigator on session transitions so protected routes cannot survive logout.
                key: ValueKey(widget.api.authenticated),
                home: loading
                    ? const Scaffold(
                        body: Center(child: CircularProgressIndicator()))
                    : error != null
                        ? ConnectionError(
                            message: error!,
                            retry: initialize,
                            configure: () async {
                              final previousUrl = widget.api.baseUrl;
                              await configureApi(context, widget.api);
                              if (mounted && widget.api.baseUrl != previousUrl)
                                await initialize();
                            },
                            proceed: () => setState(() => error = null),
                          )
                        : widget.api.authenticated
                            ? StudyShell(api: widget.api)
                            : AuthScreen(api: widget.api),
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
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
            child: Center(
                child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 60, color: brand),
            const SizedBox(height: 20),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton(
                onPressed: retry, child: const Text('Thử kết nối lại')),
            TextButton(
                onPressed: () => configure(),
                child: const Text('Cấu hình địa chỉ API')),
            TextButton(
                onPressed: proceed, child: const Text('Tiếp tục ngoại tuyến')),
          ]),
        ))),
      );
}
