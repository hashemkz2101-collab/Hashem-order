import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../models/models.dart';
import '../../widgets/ui.dart';

/// کاربران محلی برنامه (مدیر و کاربر عادی)
class UsersTab extends StatefulWidget {
  const UsersTab({super.key, required this.state});
  final AppState state;

  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> {
  List<AppUser> _items = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final r = await widget.state.db.users();
    if (mounted) setState(() => _items = r);
  }

  Future<void> _edit([AppUser? u]) async {
    final username = TextEditingController(text: u?.username ?? '');
    final display = TextEditingController(text: u?.displayName ?? '');
    final pass = TextEditingController();
    String role = u?.role ?? 'user';
    bool active = u?.active ?? true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, setLocal) => AlertDialog(
          title: Text(u == null ? 'کاربر جدید' : 'ویرایش کاربر ${u.username}'),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: username,
                enabled: u == null,
                textDirection: TextDirection.ltr,
                decoration: const InputDecoration(labelText: 'نام کاربری'),
              ),
              const SizedBox(height: 10),
              TextField(controller: display, decoration: const InputDecoration(labelText: 'نام نمایشی')),
              const SizedBox(height: 10),
              TextField(
                controller: pass,
                obscureText: true,
                decoration: InputDecoration(
                    labelText: u == null ? 'رمز عبور (حداقل ۴ نویسه)' : 'رمز جدید (خالی = بدون تغییر)'),
              ),
              const SizedBox(height: 10),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'user', label: Text('کاربر پذیرش')),
                  ButtonSegment(value: 'admin', label: Text('مدیر')),
                ],
                selected: {role},
                onSelectionChanged: (v) => setLocal(() => role = v.first),
              ),
              SwitchListTile(title: const Text('فعال'), value: active, onChanged: (v) => setLocal(() => active = v)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('انصراف')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('ذخیره')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    final db = widget.state.db;
    if (u == null) {
      await guard(
          context,
          () => db.createUser(
              username: username.text, displayName: display.text, password: pass.text, role: role),
          success: 'کاربر ساخته شد.');
    } else {
      final updated = AppUser(
        id: u.id,
        username: u.username,
        displayName: display.text.trim().isEmpty ? u.username : display.text.trim(),
        role: role,
        active: active,
        passwordHash: u.passwordHash,
        salt: u.salt,
      );
      await guard(context, () => db.updateUser(updated, newPassword: pass.text), success: 'کاربر ذخیره شد.');
    }
    _load();
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Align(
        alignment: Alignment.centerRight,
        child: FilledButton.icon(onPressed: () => _edit(), icon: const Icon(Icons.person_add), label: const Text('کاربر جدید')),
      ),
      const SizedBox(height: 8),
      for (final u in _items)
        Card(
          child: ListTile(
            leading: Icon(u.isAdmin ? Icons.admin_panel_settings : Icons.person),
            title: Text('${u.displayName} (${u.username})', style: TextStyle(color: u.active ? null : Colors.grey)),
            subtitle: Text('${u.isAdmin ? 'مدیر' : 'کاربر پذیرش'}${u.active ? '' : ' · غیرفعال'}'),
            trailing: IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(u)),
          ),
        ),
    ]);
  }
}
