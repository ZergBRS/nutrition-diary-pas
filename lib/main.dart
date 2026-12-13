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
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFF356A4B),
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFF6F5F0),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF6F5F0),
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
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
          : HomePage(c: controller),
    ),
  );
}
