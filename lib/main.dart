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
    themeAnimationDuration: Duration.zero,
    theme: diaryTheme(Brightness.light),
    darkTheme: diaryTheme(Brightness.dark),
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
