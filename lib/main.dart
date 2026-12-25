import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'brand.dart';
import 'core/app_state.dart';
import 'core/ui_colors.dart';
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

/// تم تاریک: سرمه‌ای با شبکهٔ هندسی؛ دکمه‌ها و ورودی‌ها آبی با کادر طلایی و نوشتهٔ سفید
ThemeData buildDarkTheme() {
  const gold = Ui.gold;
  final scheme = ColorScheme.dark(
    primary: gold,
    onPrimary: Ui.navy,
    secondary: gold,
    onSecondary: Ui.navy,
    tertiary: Brand.tertiary,
    surface: Ui.panel,
    onSurface: Colors.white,
    outline: gold,
    surfaceContainerHighest: Ui.blue,
  );
  final goldSide = BorderSide(color: gold.withValues(alpha: 0.9), width: 1.3);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: goldSide);
  OutlineInputBorder border(double w, Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: Colors.transparent,
    canvasColor: Ui.panel,
    dividerColor: Colors.white24,
    appBarTheme: AppBarTheme(
      backgroundColor: Brand.appBarColor,
      foregroundColor: Colors.white,
      iconTheme: const IconThemeData(color: Colors.white),
      actionsIconTheme: const IconThemeData(color: Colors.white),
      elevation: 0,
      shape: Border(bottom: BorderSide(color: gold.withValues(alpha: 0.6))),
    ),
    navigationRailTheme: NavigationRailThemeData(
      backgroundColor: Brand.appBarColor,
      selectedIconTheme: const IconThemeData(color: gold),
      selectedLabelTextStyle: const TextStyle(color: gold, fontWeight: FontWeight.bold),
      unselectedIconTheme: const IconThemeData(color: Colors.white70),
      unselectedLabelTextStyle: const TextStyle(color: Colors.white70),
      useIndicator: true,
      indicatorColor: gold.withValues(alpha: 0.2),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(backgroundColor: Ui.blue, foregroundColor: Colors.white, shape: shape),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(backgroundColor: Ui.blue, foregroundColor: Colors.white, shape: shape),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: goldSide, shape: shape),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Colors.white),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: Colors.white),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: Ui.blue,
      foregroundColor: Colors.white,
      shape: StadiumBorder(side: goldSide),
    ),
    tabBarTheme: const TabBarThemeData(
      labelColor: gold,
      unselectedLabelColor: Colors.white70,
      indicatorColor: gold,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: Ui.panel.withValues(alpha: 0.93),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12), side: BorderSide(color: gold.withValues(alpha: 0.55))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Ui.panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: goldSide),
    ),
    popupMenuTheme: PopupMenuThemeData(color: Ui.panel, shape: shape),
    dropdownMenuTheme: DropdownMenuThemeData(menuStyle: MenuStyle(backgroundColor: WidgetStatePropertyAll(Ui.panel))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Ui.blue,
      isDense: true,
      border: border(1.2, gold.withValues(alpha: 0.85)),
      enabledBorder: border(1.2, gold.withValues(alpha: 0.85)),
      focusedBorder: border(2, Ui.goldLight),
      disabledBorder: border(1, Colors.white24),
      errorBorder: border(1.4, Colors.redAccent),
      focusedErrorBorder: border(2, Colors.redAccent),
      labelStyle: const TextStyle(color: Colors.white),
      floatingLabelStyle: const TextStyle(color: Colors.white),
      hintStyle: const TextStyle(color: Colors.white54),
      prefixIconColor: Colors.white,
      suffixIconColor: Colors.white,
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: gold),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? gold : null),
      checkColor: const WidgetStatePropertyAll(Ui.navy),
      side: const BorderSide(color: gold, width: 1.5),
    ),
    radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? gold : Colors.white70)),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? gold : Colors.white70),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? gold.withValues(alpha: 0.45) : Colors.white24),
    ),
    sliderTheme: const SliderThemeData(activeTrackColor: gold, thumbColor: gold, inactiveTrackColor: Colors.white24),
    progressIndicatorTheme: const ProgressIndicatorThemeData(color: gold),
    listTileTheme: const ListTileThemeData(iconColor: Colors.white, textColor: Colors.white),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Ui.blue,
      contentTextStyle: const TextStyle(color: Colors.white, fontFamily: 'Vazirmatn'),
      shape: shape,
      behavior: SnackBarBehavior.floating,
    ),
    iconTheme: const IconThemeData(color: Colors.white),
  );
}

class HashemOrderApp extends StatelessWidget {
  const HashemOrderApp({super.key, required this.state, this.license, this.startupError});
  final AppState? state;
  final LicenseService? license;
  final Object? startupError;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state ?? ChangeNotifier(),
      builder: (context, _) => _app(),
    );
  }

  Widget _app() {
    final dark = state?.settings.darkTheme ?? false;
    Ui.dark = dark;
    return MaterialApp(
      // تغییر تم کل درخت را از نو می‌سازد تا رنگ‌های ثابت هم به‌روز شوند
      key: ValueKey(dark),
      title: Brand.appTitle,
      debugShowCheckedModeBanner: false,
      theme: dark ? buildDarkTheme() : buildTheme(),
      locale: const Locale('fa', 'IR'),
      supportedLocales: const [Locale('fa', 'IR'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: dark
            ? ColoredBox(
                color: Ui.navy,
                child: Stack(children: [
                  const Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: GeoPatternPainter()))),
                  child!,
                ]),
              )
            : child!,
      ),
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
