import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'background_sync.dart';
import 'data/api_client.dart';
import 'data/credentials.dart';
import 'data/local_store.dart';
import 'data/models.dart';
import 'data/sync_service.dart';

class DiaryController extends ChangeNotifier with WidgetsBindingObserver {
  final LocalStore store;
  final ApiClient api;
  final Credentials credentials;
  Session? session;
  List<FoodEntry> entries = [];
  Goals goals = const Goals();
  int pending = 0, tab = 0;
  String selectedDate = dateKey(DateTime.now());
  late String server;
  String status = 'Готово к работе';
  bool syncing = false, realtime = false, active = true, _again = false;
  Future<void>? _flight;
  Timer? _poll, _reconnect;
  WebSocket? _socket;
  StreamSubscription<List<ConnectivityResult>>? _network;
  int _attempt = 0;
  DiaryController(
    this.store, {
    ApiClient? api,
    this.credentials = const Credentials(),
  }) : api = api ?? ApiClient();
  Future<void> initialize() async {
    server =
        await store.setting('server') ??
        (Platform.isAndroid
            ? 'http://10.0.2.2:3001/'
            : 'http://127.0.0.1:3001/');
    selectedDate = await store.setting('date') ?? selectedDate;
    tab = int.tryParse(await store.setting('tab') ?? '') ?? 0;
    session = await credentials.read();
    await reload();
    WidgetsBinding.instance.addObserver(this);
    _network = Connectivity().onConnectivityChanged.listen((results) {
      _hasNetwork = !results.contains(ConnectivityResult.none);
      if (!_hasNetwork) {
        final ws = _socket;
        _socket = null;
        unawaited(ws?.close());
        realtime = false;
        _reconnect?.cancel();
        notifyListeners();
        return;
      }
      if (active && session != null) {
        unawaited(sync());
        _connect();
      }
    });
    _start();
  }

  Future<void> reload() async {
    final s = session;
    if (s == null) {
      entries = [];
      goals = const Goals();
      pending = 0;
    } else {
      final data = await store.read(s.owner);
      final queue = await store.pending(s.owner);
      if (session != s) return;
      entries = data.entries;
      goals = data.goals;
      pending = queue.length;
    }
    notifyListeners();
  }

  Future<void> authenticate(
    String email,
    String password,
    String name,
    bool register,
  ) async {
    final s = await api.authenticate(server, email, password, name, register);
    await credentials.write(s);
    session = s;
    await reload();
    _start();
    unawaited(sync());
  }

  Future<void> logout() async {
    final old = session;
    await credentials.clear();
    session = null;
    _stop();
    status = 'Готово к работе';
    await reload();
    if (old != null) {
      unawaited(
        api
            .request(old.server, 'DELETE', 'auth/logout', token: old.token)
            .then<void>((_) {}, onError: (Object _) {}),
      );
    }
  }

  Future<void> setServer(String value) async {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme) ||
        uri.host.isEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.userInfo.isNotEmpty) {
      throw const FormatException(
        'Укажите адрес вида http://192.168.1.5:3001/',
      );
    }
    server = '${uri.toString().replaceAll(RegExp(r'/+$'), '')}/';
    await store.setSetting('server', server);
    notifyListeners();
  }

  Future<void> selectDate(String value) async {
    selectedDate = value;
    notifyListeners();
    await store.setSetting('date', value);
  }

  Future<void> selectTab(int value) async {
    tab = value;
    notifyListeners();
    await store.setSetting('tab', '$value');
  }

  Future<void> save(FoodEntry value) async {
    await store.save(session!.owner, value);
    await _edited();
  }

  Future<void> delete(String id) async {
    await store.delete(session!.owner, id);
    await _edited();
  }

  Future<void> saveGoals(Goals value) async {
    await store.saveGoals(session!.owner, value);
    await _edited();
  }

  Future<void> _edited() async {
    await reload();
    status = 'Сохранено на устройстве';
    notifyListeners();
    // A scheduler failure must never roll back the already committed local edit.
    try {
      await scheduleSync();
    } catch (_) {
      /* Foreground retry remains active. */
    }
    unawaited(sync());
  }

  Future<void> sync() {
    if (session == null) return Future.value();
    if (_flight != null) {
      _again = true;
      return _flight!;
    }
    final completer = Completer<void>();
    _flight = completer.future;
    () async {
      try {
        do {
          _again = false;
          final s = session;
          if (s == null) break;
          syncing = true;
          status = 'Синхронизация…';
          notifyListeners();
          try {
            await SyncService(
              store,
              api,
            ).synchronize(s, isCurrent: () => session == s);
            if (session == s) {
              await reload();
              status = 'Все изменения синхронизированы';
            }
          } on ApiException catch (e) {
            if (session == s) {
              status = e.code == 401
                  ? 'Сессия истекла. Выйдите и войдите снова'
                  : e.message;
              await reload();
            }
            _again = false;
            break;
          } catch (_) {
            if (session == s) {
              status = 'Не удалось обновить данные. Повторите позже';
            }
            _again = false;
            break;
          }
        } while (_again);
      } finally {
        syncing = false;
        _flight = null;
        notifyListeners();
        completer.complete();
      }
    }();
    return completer.future;
  }

  void _start() {
    if (session == null || !active) return;
    _poll?.cancel();
    _poll = Timer.periodic(
      const Duration(seconds: 15),
      (_) => unawaited(sync()),
    );
    _connect();
    unawaited(sync());
  }

  bool _connecting = false;
  bool _hasNetwork = true;
  Future<void> _connect() async {
    if (_connecting ||
        _socket != null ||
        !active ||
        !_hasNetwork ||
        session == null) {
      return;
    }
    _connecting = true;
    final s = session!;
    try {
      final uri = Uri.parse(s.server)
          .resolve('events')
          .replace(scheme: s.server.startsWith('https:') ? 'wss' : 'ws');
      final ws = await WebSocket.connect(
        uri.toString(),
        headers: {'Authorization': 'Bearer ${s.token}'},
      ).timeout(const Duration(seconds: 6));
      if (session != s || !active || !_hasNetwork) {
        await ws.close();
        return;
      }
      _socket = ws;
      ws.pingInterval = const Duration(seconds: 20);
      realtime = true;
      _attempt = 0;
      _reconnect?.cancel();
      notifyListeners();
      ws.listen(
        (event) {
          try {
            if ((jsonDecode(event as String) as Map)['type'] ==
                'diary.changed') {
              unawaited(sync());
            }
          } catch (_) {
            /* Ignore unknown events. */
          }
        },
        onDone: () => _disconnected(ws),
        onError: (Object error) => _disconnected(ws),
      );
    } catch (_) {
      _retry();
    } finally {
      _connecting = false;
    }
  }

  void _disconnected(WebSocket ws) {
    if (_socket != ws) return;
    _socket = null;
    realtime = false;
    notifyListeners();
    _retry();
  }

  void _retry() {
    if (!active || !_hasNetwork || session == null) return;
    _reconnect?.cancel();
    _reconnect = Timer(
      Duration(seconds: [2, 4, 8, 15][_attempt.clamp(0, 3)]),
      _connect,
    );
    _attempt++;
  }

  void _stop() {
    _poll?.cancel();
    _reconnect?.cancel();
    final ws = _socket;
    _socket = null;
    unawaited(ws?.close());
    realtime = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    active = state == AppLifecycleState.resumed;
    if (active) {
      _start();
      unawaited(reload());
    } else {
      _stop();
    }
  }

  @override
  void dispose() {
    _stop();
    _network?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    api.close();
    super.dispose();
  }
}
