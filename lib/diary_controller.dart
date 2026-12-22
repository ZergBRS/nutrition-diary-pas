import 'data/google_login.dart';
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
  (DateTime, DateTime)? statisticsRange;
  bool onboarding = false;
  bool nativeGlass = false;
  Future<void> setNativeGlass(bool enabled) async {
    nativeGlass = enabled;
    notifyListeners();
    await store.setSetting('nativeGlass', enabled ? 'on' : 'off');
  }

  Map<String, dynamic> profile = {};
  String get nickname =>
      profile['nickname'] as String? ??
      (session?.name == 'Гость' ? '' : session?.name ?? '');
  Future<void> _profileFor(Session? s) async {
    profile = {};
    onboarding = false;
    if (s == null) return;
    onboarding = await store.setting('welcome:${s.owner}') == 'pending';
    final raw = await credentials.storage.read(
      key: 'personal-${base64Url.encode(utf8.encode(s.owner))}',
    );
    if (raw != null) profile = jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<void> finishWelcome(Goals? target, Map<String, dynamic> values) async {
    final s = session!;
    if (target != null) await saveGoals(target);
    if (session != s) return;
    final key = 'personal-${base64Url.encode(utf8.encode(s.owner))}';
    if (values.isEmpty) {
      await credentials.storage.delete(key: key);
    } else {
      await credentials.storage.write(key: key, value: jsonEncode(values));
    }
    await store.setSetting('welcome:${s.owner}', 'done');
    if (session != s) return;
    profile = values;
    onboarding = false;
    notifyListeners();
  }

  Future<void> signInWithGoogle() async {
    if (!_hasNetwork) throw const ApiException(0, 'Для входа нужен интернет.');
    final result = await googleLogin(api, server);
    if (result != null) await _activate(result.$1, result.$2);
  }

  // A reload replaces the snapshot. Sync/status notifications can reuse its index.
  List<FoodEntry> _entries = const [];
  Map<String, List<FoodEntry>>? _byDay;
  List<String>? _dates;
  List<FoodEntry> get entries => _entries;
  set entries(List<FoodEntry> value) {
    _entries = List.unmodifiable(value);
    _byDay = null;
    _dates = null;
  }

  Map<String, List<FoodEntry>> get entriesByDay => _byDay ??= _groupEntries();
  List<String> get dates => _dates ??= List.unmodifiable(
    entriesByDay.keys.toList()..sort((a, b) => b.compareTo(a)),
  );

  Map<String, List<FoodEntry>> _groupEntries() {
    final days = <String, List<FoodEntry>>{};
    for (final entry in entries) {
      (days[entry.date] ??= []).add(entry);
    }
    return Map.unmodifiable(
      days.map(
        (date, items) => MapEntry(date, List<FoodEntry>.unmodifiable(items)),
      ),
    );
  }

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
    if (Platform.isIOS) {
      nativeGlass = await store.setting('nativeGlass') == 'on';
    }
    session = await credentials.read();
    await _profileFor(session);
    await reload();
    WidgetsBinding.instance.addObserver(this);
    await _checkNetwork();
    _network = Connectivity().onConnectivityChanged.listen(
      (results) => updateConnection(!results.contains(ConnectivityResult.none)),
      onError:
          (Object _) {}, // Real requests still detect an unreachable server.
    );
    _start();
  }

  bool _serverUnavailable = false, _expired = false;
  bool get localOnly => session?.localOnly ?? false;
  bool get hasNetwork => _hasNetwork;
  bool get canUseAI =>
      session != null &&
      !localOnly &&
      _hasNetwork &&
      !_serverUnavailable &&
      !_expired;
  String get aiNotice => localOnly
      ? 'Для фото и советов ИИ подключитесь к интернету и войдите в аккаунт.'
      : !_hasNetwork
      ? 'Для фото и советов ИИ нужен интернет.'
      : _expired
      ? 'Для работы с ИИ войдите в аккаунт снова.'
      : 'Нет связи с сервером. Фото и советы ИИ временно недоступны.';
  String get displayStatus => localOnly
      ? 'Только на устройстве'
      : !_hasNetwork
      ? 'Без сети · данные на устройстве'
      : _expired
      ? 'Войдите в аккаунт снова'
      : _serverUnavailable
      ? 'Сервер недоступен'
      : status;

  Future<void> _checkNetwork() async {
    try {
      final result = await Connectivity().checkConnectivity();
      _hasNetwork = !result.contains(ConnectivityResult.none);
    } catch (_) {
      // Don't block local startup if the platform cannot report connectivity.
    }
  }

  void updateConnection(bool connected) {
    _hasNetwork = connected;
    if (!connected) {
      _stop();
    } else if (active && session != null && !localOnly) {
      _start();
    }
    notifyListeners();
  }

  void markUnreachable() {
    _serverUnavailable = true;
    notifyListeners();
  }

  Future<void> openGuest() async {
    if (session != null) return;
    await _activate(Session.guest, false);
  }

  // Retain the day index and statistics cache after a no-op refresh.
  bool _sameEntries(List<FoodEntry> next) {
    if (next.length != entries.length) return false;
    for (int i = 0; i < next.length; i++) {
      final a = entries[i], b = next[i];
      if (a.id != b.id ||
          a.name != b.name ||
          a.meal != b.meal ||
          a.date != b.date ||
          a.calories != b.calories ||
          a.protein != b.protein ||
          a.fat != b.fat ||
          a.carbs != b.carbs) {
        return false;
      }
    }
    return true;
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
      if (!_sameEntries(data.entries)) entries = data.entries;
      final next = data.goals;
      if (goals.calories != next.calories ||
          goals.protein != next.protein ||
          goals.fat != next.fat ||
          goals.carbs != next.carbs) {
        goals = next;
      }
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
    if (!_hasNetwork) throw const ApiException(0, 'Для входа нужен интернет.');
    final s = await api.authenticate(server, email, password, name, register);
    await _activate(s, register);
  }

  Future<void> _activate(Session s, bool created) async {
    if (created) await store.setSetting('welcome:${s.owner}', 'pending');
    await _profileFor(s);
    await credentials.write(s);
    tab = 0;
    selectedDate = dateKey(DateTime.now());
    session = s;
    _serverUnavailable = false;
    _expired = false;
    await reload();
    _start();
  }

  Future<void> logout() async {
    final old = session;
    await credentials.clear();
    session = null;
    statisticsRange = null;
    await _profileFor(null);
    _stop();
    status = 'Готово к работе';
    await reload();
    if (old != null && !old.localOnly && _hasNetwork) {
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
    if (localOnly) return;
    // A scheduler failure must never roll back the already committed local edit.
    try {
      await scheduleSync();
    } catch (_) {
      /* Foreground retry remains active. */
    }
    unawaited(sync());
  }

  Future<void> sync() {
    if (session == null || localOnly || !_hasNetwork) return Future.value();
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
          if (s == null || s.localOnly || !_hasNetwork) break;
          syncing = true;
          status = 'Синхронизация…';
          notifyListeners();
          try {
            await SyncService(
              store,
              api,
            ).synchronize(s, isCurrent: () => session == s && _hasNetwork);
            if (session == s) {
              _serverUnavailable = false;
              _expired = false;
              await reload();
              if (session == s) {
                status = pending == 0
                    ? 'Все изменения синхронизированы'
                    : 'Сохранено на устройстве';
              }
            }
          } on ApiException catch (e) {
            if (session == s) {
              _serverUnavailable = e.code == 0;
              _expired = e.code == 401;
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
    if (session == null || localOnly || !active || !_hasNetwork) return;
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 15), (timer) {
      // The live channel already reports changes. Keep a two-minute
      // reconciliation and the short retry interval for pending/offline work.
      if (!realtime ||
          pending != 0 ||
          _serverUnavailable ||
          _expired ||
          timer.tick % 8 == 0) {
        unawaited(sync());
      }
    });
    _connect();
    unawaited(sync());
  }

  bool _connecting = false;
  bool _hasNetwork = true;
  Future<void> _connect() async {
    if (localOnly ||
        _connecting ||
        _socket != null ||
        !active ||
        !_hasNetwork ||
        session == null) {
      return;
    }
    _connecting = true;
    final reconnecting = _attempt > 0;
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
      if (reconnecting) unawaited(sync());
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
      unawaited(_resumeNetwork());
      unawaited(reload());
    } else {
      _stop();
    }
  }

  bool _disposed = false;
  Future<void> _resumeNetwork() async {
    await _checkNetwork();
    if (!_disposed && active) updateConnection(_hasNetwork);
  }

  @override
  void dispose() {
    _disposed = true;
    active = false;
    _stop();
    _network?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    api.close();
    super.dispose();
  }
}
