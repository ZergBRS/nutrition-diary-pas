import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';
import 'data/api_client.dart';
import 'data/credentials.dart';
import 'data/local_store.dart';
import 'data/sync_service.dart';

const backgroundIdentifier = 'ru.lgtu.diary.sync';
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, input) async {
    WidgetsFlutterBinding.ensureInitialized();
    final session = await const Credentials().read();
    if (session == null) return true;
    final store = await LocalStore.open();
    final api = ApiClient();
    try {
      await SyncService(store, api).synchronize(session);
      // A new local edit can arrive while an earlier batch is being sent.
      return (await store.pending(session.owner)).isEmpty;
    } on ApiException catch (e) {
      return !e.retryable; // Authentication needs an interactive login.
    } finally {
      api.close();
      // Android sqflite shares its cached native connection across engines.
      // Closing it here invalidates the foreground handle. Keep that single
      // connection for the process lifetime. iOS engines own their connection.
      if (!Platform.isAndroid) await store.close();
    }
  });
}

Future<void> scheduleSync() async {
  await Workmanager().registerOneOffTask(
    backgroundIdentifier,
    backgroundIdentifier,
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingWorkPolicy.update,
    backoffPolicy: BackoffPolicy.exponential,
    backoffPolicyDelay: const Duration(seconds: 15),
    // iOS chooses the actual execution time; Android uses WorkManager.
    initialDelay: Duration(seconds: Platform.isIOS ? 30 : 2),
  );
}
