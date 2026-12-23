import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../designer/design_settings_tab.dart';
import '../../designer/folders_dialog.dart';
import '../license_screen.dart';
import 'backup_tab.dart';
import 'basics_tabs.dart';
import 'branch_tab.dart';
import 'models_tab.dart';
import 'users_tab.dart';

/// تنظیمات مدیر: همهٔ اطلاعاتی که در نسخهٔ آنلاین از پنل مرکزی می‌آمد، اینجا تعریف می‌شود
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 10,
      child: Column(children: [
        const TabBar(isScrollable: true, tabs: [
          Tab(text: 'شعبه و قیمت‌ها'),
          Tab(text: 'مدل‌ها'),
          Tab(text: 'انواع چاپ'),
          Tab(text: 'حساب‌ها'),
          Tab(text: 'نیروها'),
          Tab(text: 'کاربران'),
          Tab(text: 'پوشه‌های طراحی'),
          Tab(text: 'تنظیمات طراحی'),
          Tab(text: 'پشتیبان'),
          Tab(text: 'لایسنس'),
        ]),
        Expanded(
          child: TabBarView(children: [
            BranchTab(state: state),
            ModelsTab(state: state),
            PrintTypesTab(state: state),
            AccountsTab(state: state),
            WorkersTab(state: state),
            UsersTab(state: state),
            SingleChildScrollView(padding: const EdgeInsets.all(16), child: FoldersPanel(db: state.db)),
            DesignSettingsTab(state: state),
            BackupTab(state: state),
            LicenseHolder.service == null
                ? const SizedBox.shrink()
                : LicenseView(service: LicenseHolder.service!, db: state.db),
          ]),
        ),
      ]),
    );
  }
}
