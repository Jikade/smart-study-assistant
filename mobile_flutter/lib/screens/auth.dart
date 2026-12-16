import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/tokens.dart';
import '../widgets/common.dart';
import '../widgets/desk.dart';

Future<void> configureApi(BuildContext context, Api api) async {
  final values = await fieldsDialog(context, 'Kết nối máy chủ', {'url': 'Địa chỉ API'}, initial: {'url': api.baseUrl});
  if (values == null) return;
  try { await api.configure(values['url'] as String); if (context.mounted) toast(context, 'Đã lưu địa chỉ máy chủ'); } catch (e) { if (context.mounted) toast(context, e); }
}

/// Câu báo lỗi dễ hiểu khi đăng nhập hoặc đăng ký.
String _authError(Object e) => switch (e is ApiException ? e.status : 0) {
      null =>
        'Không kết nối được máy chủ. Kiểm tra mạng và địa chỉ máy chủ (nút ở góc trên) rồi thử lại.',
      401 => 'Email hoặc mật khẩu không đúng. Kiểm tra lại rồi thử lần nữa.',
      403 => 'Tài khoản này đang bị khóa hoặc chưa được kích hoạt.',
      404 =>
        'Địa chỉ máy chủ chưa đúng. Kiểm tra lại bằng nút ở góc trên rồi thử lại.',
      409 => 'Email này đã có tài khoản. Hãy đăng nhập hoặc dùng email khác.',
      429 => 'Bạn đã nhập sai quá nhiều lần. Đợi khoảng 15 phút rồi thử lại.',
      422 => 'Thông tin chưa hợp lệ. Kiểm tra lại các ô đã nhập.',
      _ => 'Máy chủ đang gặp sự cố. Thử lại sau ít phút.',
    };

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.api});
  final Api api;
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}
class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController(), name = TextEditingController();
  bool register = false, hidden = true, busy = false;
  String? error;
  @override
  void dispose() { email.dispose(); password.dispose(); name.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() { busy = true; error = null; });
    try { await widget.api.signIn(email.text, password.text, name: register ? name.text : null); }
    catch (e) { if (mounted) setState(() => error = _authError(e)); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) {
    final c = StudyColors.of(context), text = Theme.of(context).textTheme;
    final fields = [
      if (register) ...[
        TextFormField(
            controller: name,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
                labelText: 'Họ và tên', prefixIcon: Icon(Icons.person_outline)),
            validator: (v) =>
                (v?.trim().length ?? 0) < 2 ? 'Nhập ít nhất 2 ký tự' : null),
        const SizedBox(height: 16),
      ],
      TextFormField(
          controller: email,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(
              labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)),
          validator: (v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                  .hasMatch(v?.trim() ?? '')
              ? null
              : 'Email không hợp lệ'),
      const SizedBox(height: 16),
      TextFormField(
          controller: password,
          obscureText: hidden,
          autofillHints: [
            register ? AutofillHints.newPassword : AutofillHints.password
          ],
          onFieldSubmitted: (_) {
            if (!busy) submit();
          },
          decoration: InputDecoration(
              labelText: 'Mật khẩu',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                  tooltip: hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                  onPressed: () => setState(() => hidden = !hidden),
                  icon: Icon(hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined))),
          validator: (v) => (v?.length ?? 0) < (register ? 8 : 1)
              ? (register ? 'Mật khẩu tối thiểu 8 ký tự' : 'Nhập mật khẩu')
              : null),
    ];
    return DeskPage(
      header: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: c.primary, borderRadius: StudyRadius.control),
              child:
                  Icon(Icons.menu_book_rounded, color: c.onPrimary, size: 23)),
          const SizedBox(width: 10),
          Expanded(child: Text('Smart Study', style: text.headlineSmall)),
          IconButton(
              tooltip: 'Cấu hình API',
              onPressed: busy ? null : () => configureApi(context, widget.api),
              icon: const Icon(Icons.tune)),
        ]),
        const SizedBox(height: 12),
        Text(
            register
                ? 'Bắt đầu hành trình\nhọc tập của bạn.'
                : 'Học thông minh.\nTiến bộ mỗi ngày.',
            style: text.headlineLarge),
        const SizedBox(height: 48),
      ]),
      child: Panel(
          child: Form(
              key: form,
              child: AutofillGroup(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                    ...fields,
                    if (error != null)
                      Semantics(
                          liveRegion: true,
                          child: Container(
                              margin: const EdgeInsets.only(top: 16),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                  color: c.brickTint,
                                  borderRadius: StudyRadius.control),
                              child: Text(error!,
                                  style: text.bodyMedium!
                                      .copyWith(color: c.brickDeep)))),
                    const SizedBox(height: 20),
                    FilledButton(
                        onPressed: busy ? null : submit,
                        child: Text(busy
                            ? 'Đang kết nối…'
                            : register
                                ? 'Tạo tài khoản'
                                : 'Đăng nhập')),
                    const SizedBox(height: 8),
                    TextButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                  register = !register;
                                  error = null;
                                }),
                        child: Text(
                            register
                                ? 'Đã có tài khoản? Đăng nhập'
                                : 'Chưa có tài khoản? Đăng ký',
                            textAlign: TextAlign.center)),
                  ])))),
    );
  }
}
