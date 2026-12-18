import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:workmanager/workmanager.dart';
import 'background_sync.dart';
import 'data/local_store.dart';
import 'diary_controller.dart';
import 'ui.dart';

late DiaryController diary;
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Workmanager().initialize(callbackDispatcher);
  diary = DiaryController(await LocalStore.open());
  await diary.initialize();
  runApp(DiaryApp(controller: diary));
}

class DiaryApp extends StatelessWidget {
  final DiaryController controller;
  const DiaryApp({super.key, required this.controller});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Дневник питания',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ru'),
    supportedLocales: const [Locale('ru')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 51),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: ink),
        ),
      ),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF116451),
        brightness: Brightness.light,
        primary: green,
        secondaryContainer: const Color(0xffdcefe5),
        onSecondaryContainer: ink,
        surface: mist,
      ),
      scaffoldBackgroundColor: mist,
      appBarTheme: const AppBarTheme(
        backgroundColor: mist,
        centerTitle: false,
        scrolledUnderElevation: 0,
        foregroundColor: ink,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(17),
          borderSide: const BorderSide(color: Color(0xffdbe5e0)),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(17)),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    ),
    home: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => controller.session == null
          ? LoginPage(c: controller)
          : controller.onboarding
          ? WelcomePage(c: controller)
          : HomePage(c: controller),
    ),
  );
}
