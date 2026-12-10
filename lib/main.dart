import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'brand.dart';
import 'core/app_state.dart';
import 'data/database.dart';
import 'screens/login_screen.dart';
import 'screens/setup_screen.dart';
import 'screens/shell_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;
  AppState? state;
  try {
    final db = await LocalDatabase.open();
    state = AppState(db);
    await state.load();
  } catch (e) {
    startupError = e;
  }
  runApp(HashemOrderApp(state: state, startupError: startupError));
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.primary,
    primary: Brand.primary,
    secondary: Brand.secondary,
    surface: Brand.surface,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Vazirmatn',
    scaffoldBackgroundColor: Brand.surface,
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(),
      isDense: true,
    ),
  );
}

class HashemOrderApp extends StatelessWidget {
  const HashemOrderApp({super.key, required this.state, this.startupError});
  final AppState? state;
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
      builder: (context, child) => Directionality(textDirection: TextDirection.rtl, child: child!),
      home: startupError != null || state == null
          ? Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('راه‌اندازی دیتابیس محلی ممکن نشد:\n$startupError', textAlign: TextAlign.center),
                ),
              ),
            )
          : RootGate(state: state!),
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
