import 'package:flutter/foundation.dart';

import '../data/database.dart';
import '../models/models.dart';

/// وضعیت سراسری برنامه: دیتابیس، تنظیمات شعبه و کاربر واردشده
class AppState extends ChangeNotifier {
  AppState(this.db);

  final LocalDatabase db;
  BranchSettings settings = BranchSettings();
  AppUser? user;
  bool needsSetup = true;

  /// شمارنده‌ای که با هر تغییر داده بالا می‌رود تا صفحه‌ها خودشان را تازه کنند
  int revision = 0;

  Future<void> load() async {
    settings = await db.loadSettings();
    needsSetup = !settings.isConfigured || await db.userCount() == 0;
    notifyListeners();
  }

  Future<void> saveSettings(BranchSettings s) async {
    await db.saveSettings(s);
    settings = s;
    notifyListeners();
  }

  void signIn(AppUser u) {
    user = u;
    notifyListeners();
  }

  void signOut() {
    user = null;
    notifyListeners();
  }

  void dataChanged() {
    revision++;
    notifyListeners();
  }

  String get userName => user?.displayName ?? '';
  bool get isAdmin => user?.isAdmin ?? false;
}
