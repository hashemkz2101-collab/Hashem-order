import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'brand.dart';
import 'core/app_state.dart';
import 'data/database.dart';
import 'license/license_gate.dart';
import 'license/license_service.dart';
import 'screens/license_screen.dart';
import 'screens/login_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/shell_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;
  AppState? state;
  LicenseService? license;
  try {
    final db = await LocalDatabase.open();
    state = AppState(db);
    await state.load();
    // لایسنس کاملاً جدا از دیتابیس است؛ خطای آن هرگز به داده‌ها آسیب نمی‌زند
    license = LicenseService();
    await license.init();
    LicenseHolder.service = license;
  } catch (e) {
    startupError = e;
  }
  runApp(HashemOrderApp(state: state, license: license, startupError: startupError));
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.primary,
    brightness: Brightness.light,
    primary: Brand.primary,
    secondary: Brand.secondary,
    onSecondary: Brand.primaryDark,
    tertiary: Brand.tertiary,
    surface: Brand.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: Brand.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: Brand.appBarColor,
      foregroundColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.white),
      actionsIconTheme: const IconThemeData(color: Colors.white),
      elevation: 0,
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Brand.appBarColor,
      selectedIconTheme: IconThemeData(color: Brand.secondary),
      selectedLabelTextStyle: TextStyle(
        color: Brand.secondary,
        fontWeight: FontWeight.bold,
      ),
      unselectedIconTheme: const IconThemeData(color: Colors.white70),
      unselectedLabelTextStyle: const TextStyle(color: Colors.white70),
      useIndicator: true,
      indicatorColor: Brand.secondary.withValues(alpha: 0.18),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Brand.secondary,
        foregroundColor: Brand.primaryDark,
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Brand.secondary,
        foregroundColor: Brand.primaryDark,
      ),
    ),
    // تب‌های برنامه (مثل تنظیمات) روی پس‌زمینهٔ روشن صفحه هستند، نه روی نوار تیرهٔ بالا؛
    // پس رنگ تب غیرفعال باید برای زمینهٔ روشن خوانا باشد، نه سفیدِ کم‌رنگ (که روی زمینهٔ
    // روشن تقریباً نامرئی می‌شود و باعث می‌شد خیلی از زبانه‌ها «گم» به نظر برسند).
    tabBarTheme: TabBarThemeData(
      labelColor: Brand.primary,
      unselectedLabelColor: Colors.black54,
      indicatorColor: Brand.secondary,
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Brand.secondary,
      foregroundColor: Brand.primaryDark,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: Brand.secondary),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Brand.secondary : null,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? Brand.secondary.withValues(alpha: 0.5)
            : null,
      ),
    ),
    cardTheme: const CardThemeData(elevation: 1, margin: EdgeInsets.zero),
    inputDecorationTheme: InputDecorationTheme(
      border: const OutlineInputBorder(),
      focusedBorder: OutlineInputBorder(
        borderSide: BorderSide(color: Brand.primary, width: 1.6),
      ),
      isDense: true,
    ),
  );
}

class HashemOrderApp extends StatelessWidget {
  const HashemOrderApp({super.key, required this.state, this.license, this.startupError});
  final AppState? state;
  final LicenseService? license;
  final Object? startupError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: Brand.appTitle,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: startupError != null || state == null || license == null
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'راه‌اندازی دیتابیس محلی ممکن نشد:\n$startupError',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            )
          : LicenseGate(service: license!, db: state!.db, child: RootGate(state: state!)),
    );
  }
}

/// تصمیم می‌گیرد کدام صفحه نمایش داده شود: راه‌اندازی، ورود یا برنامه
class RootGate extends StatelessWidget {
  const RootGate({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        if (state.needsSetup) return SetupScreen(state: state);
        if (state.user == null) return LoginScreen(state: state);
        return ShellScreen(state: state);
      },
    );
  }
}
