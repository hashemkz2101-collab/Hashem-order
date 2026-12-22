import 'package:flutter/material.dart';

import '../brand.dart';
import '../core/app_state.dart';
import '../widgets/ui.dart';

/// راه‌اندازی اولیه: اطلاعات شعبه و ساخت حساب مدیر — بدون نیاز به فعال‌سازی یا اینترنت
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.state});
  final AppState state;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final _complex = TextEditingController();
  final _branch = TextEditingController();
  final _code = TextEditingController();
  final _phone = TextEditingController();
  final _admin = TextEditingController(text: 'admin');
  final _adminName = TextEditingController(text: 'مدیر');
  final _pass = TextEditingController();
  final _pass2 = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final s = widget.state.settings;
    _complex.text = s.complexName.isEmpty ? Brand.appTitle : s.complexName;
    _branch.text = s.branchName;
    _code.text = s.branchCode;
    _phone.text = s.phone;
  }

  Future<void> _save() async {
    if (_branch.text.trim().isEmpty || _code.text.trim().isEmpty) {
      showMessage(context, 'نام شعبه و کد شعبه را کامل کنید.', error: true);
      return;
    }
    if (!RegExp(r'^[0-9A-Za-z]{1,6}$').hasMatch(_code.text.trim())) {
      showMessage(
        context,
        'کد شعبه فقط عدد یا حروف لاتین و حداکثر ۶ نویسه باشد.',
        error: true,
      );
      return;
    }
    if (_pass.text != _pass2.text) {
      showMessage(context, 'تکرار رمز عبور یکسان نیست.', error: true);
      return;
    }
    setState(() => _busy = true);
    final state = widget.state;
    await guard(context, () async {
      if (await state.db.userCount() == 0) {
        await state.db.createUser(
          username: _admin.text,
          displayName: _adminName.text,
          password: _pass.text,
          role: 'admin',
        );
      }
      final s = state.settings
        ..complexName = _complex.text.trim()
        ..branchName = _branch.text.trim()
        ..branchCode = _code.text.trim()
        ..phone = _phone.text.trim();
      await state.saveSettings(s);
      await state.load();
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BrandBackground(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'راه‌اندازی ${Brand.appTitle}',
                        style: Theme.of(context).textTheme.headlineSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'این نسخه کاملاً آفلاین است و به فعال‌سازی یا اینترنت نیاز ندارد.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'اطلاعات شعبه',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _complex,
                        decoration: const InputDecoration(
                          labelText: 'نام مجموعه',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _branch,
                        decoration: const InputDecoration(
                          labelText: 'نام شعبه *',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _code,
                        textDirection: TextDirection.ltr,
                        decoration: const InputDecoration(
                          labelText: 'کد شعبه *',
                          helperText: 'پیشوند شمارهٔ فاکتورها؛ مثلاً 15',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _phone,
                        decoration: const InputDecoration(
                          labelText: 'تلفن شعبه',
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'حساب مدیر',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _admin,
                        textDirection: TextDirection.ltr,
                        decoration: const InputDecoration(
                          labelText: 'نام کاربری مدیر',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _adminName,
                        decoration: const InputDecoration(
                          labelText: 'نام نمایشی',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _pass,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'رمز عبور (حداقل ۴ نویسه)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _pass2,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'تکرار رمز عبور',
                        ),
                        onSubmitted: (_) => _save(),
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: _busy ? null : _save,
                        icon: const Icon(Icons.check),
                        label: Text(
                          _busy ? 'در حال راه‌اندازی…' : 'ذخیره و راه‌اندازی',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
