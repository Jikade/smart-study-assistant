import 'package:flutter/material.dart';
import '../core/api.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

Future<void> configureApi(BuildContext context, Api api) async {
  final values = await fieldsDialog(context, 'Kết nối máy chủ', {'url': 'Địa chỉ API'}, initial: {'url': api.baseUrl});
  if (values == null) return;
  try { await api.configure(values['url'] as String); if (context.mounted) toast(context, 'Đã lưu địa chỉ máy chủ'); } catch (e) { if (context.mounted) toast(context, e); }
}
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
    catch (e) { if (mounted) setState(() => error = '$e'); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 480), child: ListView(padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32), shrinkWrap: true, children: [
    Row(children: [Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: brand, borderRadius: BorderRadius.circular(18)), child: const Icon(Icons.school_rounded, color: Colors.white, size: 30)), const SizedBox(width: 12), const Text('smart study', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24)), const Spacer(), IconButton(tooltip: 'Cấu hình API', onPressed: busy ? null : () => configureApi(context, widget.api), icon: const Icon(Icons.tune))]),
    const SizedBox(height: 42),
    Container(height: 150, decoration: BoxDecoration(gradient: LinearGradient(colors: [brand.withOpacity(.18), accent.withOpacity(.16)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(28)), child: const Stack(alignment: Alignment.center, children: [Icon(Icons.auto_stories_rounded, color: brand, size: 88), Positioned(right: 35, top: 22, child: Icon(Icons.auto_awesome, color: accent, size: 30)), Positioned(left: 30, bottom: 25, child: Icon(Icons.check_circle, color: Color(0xFF5DBAA5), size: 28))])),
    const SizedBox(height: 28), Text(register ? 'Bắt đầu hành trình\nhọc tập của bạn.' : 'Học thông minh.\nTiến bộ mỗi ngày.', style: Theme.of(context).textTheme.headlineLarge), const SizedBox(height: 12), const Text('Tài liệu, luyện tập và trợ lý AI — trong một không gian.', style: TextStyle(color: muted, height: 1.6)), const SizedBox(height: 28),
    Form(key: form, child: AutofillGroup(child: Column(children: [
      if (register) ...[TextFormField(controller: name, autofillHints: const [AutofillHints.name], decoration: const InputDecoration(labelText: 'Họ và tên', prefixIcon: Icon(Icons.person_outline)), validator: (v) => (v?.trim().length ?? 0) < 2 ? 'Nhập ít nhất 2 ký tự' : null), const SizedBox(height: 16)],
      TextFormField(controller: email, keyboardType: TextInputType.emailAddress, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'Email', prefixIcon: Icon(Icons.mail_outline)), validator: (v) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(v?.trim() ?? '') ? null : 'Email không hợp lệ'), const SizedBox(height: 16),
      TextFormField(controller: password, obscureText: hidden, autofillHints: [register ? AutofillHints.newPassword : AutofillHints.password], onFieldSubmitted: (_) { if (!busy) submit(); }, decoration: InputDecoration(labelText: 'Mật khẩu', prefixIcon: const Icon(Icons.lock_outline), suffixIcon: IconButton(tooltip: hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu', onPressed: () => setState(() => hidden = !hidden), icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined))), validator: (v) => (v?.length ?? 0) < (register ? 8 : 1) ? (register ? 'Mật khẩu tối thiểu 8 ký tự' : 'Nhập mật khẩu') : null),
    ]))),
    if (error != null) Padding(padding: const EdgeInsets.only(top: 16), child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
    const SizedBox(height: 24), FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Đang kết nối…' : register ? 'Tạo tài khoản' : 'Đăng nhập')), const SizedBox(height: 12), TextButton(onPressed: busy ? null : () => setState(() { register = !register; error = null; }), child: Text(register ? 'Đã có tài khoản? Đăng nhập' : 'Chưa có tài khoản? Đăng ký')),
  ])))));
}
