import 'nutrition.dart';
import 'data/google_login.dart';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'dart:ui' show ImageFilter;
import 'dart:ui' as ui show PictureRecorder, Image;
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'data/api_client.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'data/models.dart';
import 'diary_controller.dart';

part 'dashboard.dart';
part 'liquid.dart';
part 'welcome.dart';
part 'statistics.dart';
part 'assistant.dart';

class LoginPage extends StatefulWidget {
  final DiaryController c;
  const LoginPage({super.key, required this.c});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController(), password = TextEditingController();
  bool register = false, busy = false, hidden = true;
  String? error;
  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (!widget.c.hasNetwork) {
      setState(
        () => error =
            'Для входа в аккаунт нужен интернет. Можно открыть гостевой дневник.',
      );
      return;
    }
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.c.authenticate(email.text, password.text, 'Гость', register);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiException && e.code == 0
              ? 'Нет связи с сервером. Проверьте подключение и повторите попытку.'
              : e.toString(),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => LiquidPage(
    child: Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              shrinkWrap: true,
              children: [
                Center(
                  child: LiquidPanel(
                    radius: 34,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(30),
                        child: const DiaryMark(),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Дневник питания',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.85,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  'Ведите дневник по фото или вручную.\nСледите за балансом КБЖУ.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 18),
                if (!widget.c.hasNetwork)
                  const Text(
                    'Без сети доступен гостевой дневник.',
                    textAlign: TextAlign.center,
                  ),
                OutlinedButton.icon(
                  key: const Key('guest'),
                  onPressed: busy
                      ? null
                      : () async {
                          setState(() {
                            busy = true;
                            error = null;
                          });
                          try {
                            await widget.c.openGuest();
                          } catch (_) {
                            if (mounted) {
                              setState(
                                () => error =
                                    'Не удалось открыть дневник на устройстве.',
                              );
                            }
                          } finally {
                            if (mounted) setState(() => busy = false);
                          }
                        },
                  icon: const Icon(Icons.phone_iphone_rounded),
                  label: const Text('Открыть без аккаунта'),
                ),
                const Text(
                  'Гостевой дневник хранится только на этом устройстве. Его может открыть любой, у кого есть доступ к приложению.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, height: 1.35),
                ),
                const SizedBox(height: 18),
                LiquidPanel(
                  radius: 29,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(17, 18, 17, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: false, label: Text('Вход')),
                            ButtonSegment(
                              value: true,
                              label: Text('Регистрация'),
                            ),
                          ],
                          selected: {register},
                          onSelectionChanged: busy
                              ? null
                              : (v) => setState(() {
                                  register = v.first;
                                  error = null;
                                }),
                        ),
                        const SizedBox(height: 22),
                        Form(
                          key: form,
                          child: Column(
                            children: [
                              if (register) ...[
                                const Text(
                                  'Для учебного показа используйте вымышленную почту и новый пароль. Сервер хранит адрес и хеш пароля. Подтверждение по почте не требуется.',
                                  style: TextStyle(fontSize: 13, height: 1.35),
                                ),
                                TextButton.icon(
                                  key: const Key('demo-fill'),
                                  onPressed: busy
                                      ? null
                                      : () {
                                          email.text =
                                              'demo-${DateTime.now().millisecondsSinceEpoch}@example.test';
                                          password.text = const Uuid().v4();
                                        },
                                  icon: const Icon(
                                    Icons.auto_awesome_outlined,
                                    size: 16,
                                  ),
                                  label: const Text(
                                    'Заполнить тестовыми данными',
                                  ),
                                ),
                              ],
                              TextFormField(
                                key: const Key('email'),
                                controller: email,
                                keyboardType: TextInputType.emailAddress,
                                autocorrect: false,
                                decoration: const InputDecoration(
                                  labelText: 'Email',
                                  prefixIcon: Icon(Icons.mail_outline),
                                ),
                                validator: (v) =>
                                    RegExp(
                                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                                    ).hasMatch(v!.trim())
                                    ? null
                                    : 'Укажите корректный email',
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                key: const Key('password'),
                                controller: password,
                                obscureText: hidden,
                                decoration: InputDecoration(
                                  labelText: 'Пароль',
                                  prefixIcon: const Icon(Icons.lock_outline),
                                  suffixIcon: IconButton(
                                    onPressed: () =>
                                        setState(() => hidden = !hidden),
                                    icon: Icon(
                                      hidden
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (v) =>
                                    v!.length < 8 || v.length > 128
                                    ? 'От 8 до 128 символов'
                                    : null,
                                onFieldSubmitted: (_) => busy ? null : submit(),
                              ),
                              if (error != null)
                                Padding(
                                  padding: const EdgeInsets.only(top: 14),
                                  child: Text(
                                    error!,
                                    style: TextStyle(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.error,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                  key: const Key('login'),
                                  onPressed: busy || !widget.c.hasNetwork
                                      ? null
                                      : submit,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                    child: busy
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : Text(
                                            register
                                                ? 'Создать аккаунт'
                                                : 'Войти',
                                          ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (googleEnabled && widget.c.hasNetwork) ...[
                                OutlinedButton.icon(
                                  onPressed: busy
                                      ? null
                                      : () async {
                                          setState(() {
                                            busy = true;
                                            error = null;
                                          });
                                          try {
                                            await widget.c.signInWithGoogle();
                                          } catch (e) {
                                            if (mounted) {
                                              setState(
                                                () => error = e is ApiException
                                                    ? e.message
                                                    : 'Не удалось войти через Google',
                                              );
                                            }
                                          } finally {
                                            if (mounted) {
                                              setState(() => busy = false);
                                            }
                                          }
                                        },
                                  icon: const Icon(
                                    Icons.account_circle_outlined,
                                  ),
                                  label: const Text('Продолжить с Google'),
                                ),
                                const Text(
                                  'При входе Google и Firebase обработают данные аккаунта.',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                              if (!register && widget.c.hasNetwork)
                                TextButton(
                                  key: const Key('demo'),
                                  onPressed: busy
                                      ? null
                                      : () {
                                          email.text = 'demo@lab.local';
                                          password.text = 'Diary2026';
                                          submit();
                                        },
                                  child: const Text('Войти в демоаккаунт'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton.icon(
                  onPressed: busy
                      ? null
                      : () => serverDialog(context, widget.c),
                  icon: const Icon(Icons.dns_outlined, size: 18),
                  label: const Text('Адрес сервера'),
                ),
                Text(
                  'После первого входа дневник доступен\nдаже без подключения к сети.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> serverDialog(BuildContext context, DiaryController c) async {
  final controller = TextEditingController(text: c.server);
  String? error;
  final route = DialogRoute<void>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, set) => AlertDialog(
        title: const Text('Адрес сервера'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(labelText: 'URL', errorText: error),
            ),
            const SizedBox(height: 12),
            const Text(
              'Для Android-эмулятора: http://10.0.2.2:3001/\nДля телефона: IP компьютера в общей Wi-Fi сети.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () async {
              try {
                await c.setServer(controller.text);
                if (context.mounted) Navigator.pop(context);
              } catch (e) {
                set(
                  () => error = e.toString().replaceFirst(
                    'FormatException: ',
                    '',
                  ),
                );
              }
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    ),
  );
  await Navigator.of(context).push(route);
  await route.completed;
  controller.dispose();
}

class HomePage extends StatefulWidget {
  final DiaryController c;
  const HomePage({super.key, required this.c});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  DiaryController get c => widget.c;
  Object? _lastInputs;
  late Widget _list;

  Widget _currentList() {
    final inputs = (
      c,
      c.session,
      c.entries,
      c.goals,
      c.selectedDate,
      c.tab,
      c.canUseAI,
      c.aiNotice,
      dateKey(DateTime.now()),
    );
    if (_lastInputs != inputs) {
      _lastInputs = inputs;
      _list = Builder(
        builder: switch (c.tab) {
          1 => historyView,
          2 => statsView,
          _ => diaryView,
        },
      );
    }
    return _list;
  }

  @override
  Widget build(BuildContext context) => LiquidPage(
    child: Scaffold(
      extendBody: true,
      appBar: AppBar(
        toolbarHeight: math.max(
          70,
          MediaQuery.textScalerOf(context).scale(45) + 15,
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              switch (c.tab) {
                1 => 'История питания',
                2 => 'Статистика',
                _ =>
                  c.nickname.isEmpty ? 'Мой дневник' : 'Привет, ${c.nickname}',
              },
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 24,
                letterSpacing: -.6,
              ),
            ),
            Text(
              c.displayStatus,
              key: const Key('sync-status'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                letterSpacing: 0,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          if (!c.localOnly)
            IconButton(
              key: const Key('refresh'),
              tooltip: 'Синхронизировать',
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).cardTheme.color,
              ),
              onPressed: c.syncing || !c.hasNetwork ? null : c.sync,
              icon: c.syncing
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.sync),
            ),
          PopupMenuButton<String>(
            key: const Key('menu'),
            tooltip: 'Профиль и настройки',
            position: PopupMenuPosition.under,
            padding: EdgeInsets.zero,
            icon: CircleAvatar(
              radius: 20,
              backgroundColor: Theme.of(context).colorScheme.primary,
              foregroundColor: Theme.of(context).colorScheme.onPrimary,
              child: c.nickname.trim().isEmpty
                  ? const Icon(Icons.person_outline_rounded)
                  : Text(
                      c.nickname.trim().characters.first.toUpperCase(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
            ),
            onSelected: (value) async {
              if (value == 'glass') {
                await c.setNativeGlass(!c.nativeGlass);
                return;
              }
              if (value == 'profile') {
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => WelcomePage(c: c, editing: true),
                  ),
                );
              }
              if (value == 'goals' && context.mounted) {
                await goalsDialog(context, c);
              }
              if (value == 'logout' && context.mounted) {
                final yes = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: Text(
                      c.localOnly
                          ? 'Закрыть гостевой дневник?'
                          : 'Выйти из аккаунта?',
                    ),
                    content: Text(
                      c.localOnly
                          ? 'Записи останутся на устройстве. Чтобы открыть их снова, выберите «Открыть без аккаунта». В аккаунт они не переносятся.'
                          : c.pending > 0
                          ? 'На устройстве остаются ${c.pending} несинхронизированных изменений. Для отправки войдите в этот аккаунт снова.'
                          : 'Ваши данные сохранятся на устройстве и сервере.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Отмена'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Выйти'),
                      ),
                    ],
                  ),
                );
                if (yes == true) await c.logout();
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'profile',
                child: Text('Профиль и расчёт'),
              ),
              const PopupMenuItem(value: 'goals', child: Text('Дневные нормы')),
              if (Theme.of(context).platform == TargetPlatform.iOS)
                CheckedPopupMenuItem<String>(
                  value: 'glass',
                  checked: c.nativeGlass,
                  child: const Text('Системное стекло iOS'),
                ),
              PopupMenuItem(
                value: 'logout',
                child: Text(
                  c.localOnly ? 'Войти в аккаунт' : 'Выйти из аккаунта',
                ),
              ),
            ],
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                if (c.pending > 0)
                  Text('В очереди: ${c.pending}', key: const Key('pending')),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: c.sync,
                    child: _currentList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: RepaintBoundary(child: dock(c)),
    ),
  );
  Widget diaryView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final items = c.entriesByDay[c.selectedDate] ?? const <FoodEntry>[];
    final grouped = <String, List<FoodEntry>>{};
    for (final item in items) {
      (grouped[item.meal] ??= []).add(item);
    }
    final date = DateTime.parse(c.selectedDate);
    final today = dateKey(DateTime.now()) == c.selectedDate;
    final title = today
        ? 'Сегодня, ${displayDate(c.selectedDate)}'
        : '${displayDate(c.selectedDate)} ${date.year}';
    final ordered = [for (final meal in meals) ...?grouped[meal]];
    final header = <Widget>[
      LiquidPanel(
        radius: 28,
        child: Row(
          children: [
            IconButton(
              key: const Key('previous-day'),
              tooltip: 'Предыдущий день',
              onPressed: date.isAfter(DateTime(2000))
                  ? () => c.selectDate(
                      dateKey(DateTime(date.year, date.month, date.day - 1)),
                    )
                  : null,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: DateTime.parse(c.selectedDate),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100, 12, 31),
                  );
                  if (d != null) await c.selectDate(dateKey(d));
                },
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.calendar_today_rounded, size: 16),
                      const SizedBox(width: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('next-day'),
              tooltip: 'Следующий день',
              onPressed: date.isBefore(DateTime(2100, 12, 31))
                  ? () => c.selectDate(
                      dateKey(DateTime(date.year, date.month, date.day + 1)),
                    )
                  : null,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
      const SizedBox(height: 13),
      SummaryCard(c.goals, items),
      const SizedBox(height: 15),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              key: const Key('scan'),
              onPressed: !c.canUseAI ? null : () => openAssistant(context, c),
              icon: const Icon(Icons.photo_camera_outlined),
              label: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('По фото'),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: !c.canUseAI
                  ? null
                  : () => openAssistant(context, c, consult: true),
              icon: const Icon(Icons.auto_awesome_rounded, size: 19),
              label: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Советы ИИ'),
              ),
            ),
          ),
        ],
      ),
      if (!c.canUseAI)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            c.aiNotice,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      const SizedBox(height: 12),
      Row(
        children: [
          const Expanded(
            child: Text(
              'Приёмы пищи',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w700,
                letterSpacing: -.55,
              ),
            ),
          ),
          TextButton.icon(
            key: const Key('add'),
            onPressed: () => foodPage(context, c),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Добавить'),
          ),
        ],
      ),
      const SizedBox(height: 4),
      if (items.isEmpty)
        LiquidPanel(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 25, horizontal: 12),
            child: Column(
              children: [
                CircleAvatar(
                  backgroundColor: scheme.secondaryContainer,
                  foregroundColor: scheme.onSecondaryContainer,
                  radius: 26,
                  child: const Icon(Icons.restaurant_menu_rounded, size: 26),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Пока нет записей',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Добавьте блюдо по фото или вручную',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
    return ListView.builder(
      key: const Key('diary-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 2, 18, 132),
      itemCount: header.length + ordered.length,
      itemBuilder: (context, index) => index < header.length
          ? header[index]
          : _MealTile(c, ordered[index - header.length]),
    );
  }

  Widget historyView(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dates = c.dates;
    return ListView.builder(
      key: const PageStorageKey('history'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 132),
      itemCount: dates.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dates.isEmpty
                      ? 'История появится после первой записи'
                      : 'Выберите день, чтобы увидеть записи',
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          );
        }
        final day = dates[index - 1], items = c.entriesByDay[day]!;
        double kcal = 0, protein = 0, fat = 0, carbs = 0;
        for (final e in items) {
          kcal += e.calories;
          protein += e.protein;
          fat += e.fat;
          carbs += e.carbs;
        }
        final date = DateTime.parse(day);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: LiquidPanel(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(24),
                onTap: () async {
                  await c.selectDate(day);
                  await c.selectTab(0);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 17,
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: scheme.secondaryContainer,
                        foregroundColor: scheme.onSecondaryContainer,
                        child: const Icon(Icons.calendar_month_rounded),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${displayDate(day)} ${date.year}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Б ${formatNumber(protein)} · Ж ${formatNumber(fat)} · У ${formatNumber(carbs)} г',
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _Calories(kcal),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget statsView(BuildContext context) => StatisticsView(c: c);
}

Future<void> foodPage(
  BuildContext context,
  DiaryController c, {
  FoodEntry? entry,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => FoodPage(c: c, entry: entry),
  ),
);

class FoodPage extends StatefulWidget {
  final DiaryController c;
  final FoodEntry? entry;
  final FoodEntry? draft;
  const FoodPage({super.key, required this.c, this.entry, this.draft});
  @override
  State<FoodPage> createState() => _FoodPageState();
}

class _FoodPageState extends State<FoodPage> {
  final form = GlobalKey<FormState>();
  late final TextEditingController name;
  late final List<TextEditingController> numbers;
  late String meal;
  late String date;
  bool busy = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final e = widget.entry ?? widget.draft;
    name = TextEditingController(text: e?.name ?? '');
    numbers = [e?.calories, e?.protein, e?.fat, e?.carbs]
        .map(
          (n) => TextEditingController(text: n == null ? '' : formatNumber(n)),
        )
        .toList();
    meal = e?.meal ?? meals.first;
    date = e?.date ?? widget.c.selectedDate;
  }

  @override
  void dispose() {
    name.dispose();
    for (final n in numbers) {
      n.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LiquidPage(
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          widget.entry == null ? 'Добавить приём пищи' : 'Изменить запись',
        ),
        actions: [
          if (widget.entry != null)
            IconButton(
              key: const Key('delete'),
              tooltip: 'Удалить запись',
              icon: const Icon(Icons.delete_outline),
              onPressed: busy
                  ? null
                  : () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (context) => AlertDialog(
                          title: const Text('Удалить запись?'),
                          content: Text(widget.entry!.name),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Отмена'),
                            ),
                            FilledButton(
                              key: const Key('confirm-delete'),
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Удалить'),
                            ),
                          ],
                        ),
                      );
                      if (yes == true) {
                        await widget.c.delete(widget.entry!.id);
                        if (context.mounted) Navigator.pop(context);
                      }
                    },
            ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: form,
              child: ListView(
                padding: const EdgeInsets.all(22),
                children: [
                  TextFormField(
                    key: const Key('food-name'),
                    controller: name,
                    decoration: const InputDecoration(
                      labelText: 'Название блюда',
                    ),
                    maxLength: 100,
                    validator: (v) =>
                        v!.trim().isEmpty ? 'Укажите название' : null,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: meal,
                    decoration: const InputDecoration(labelText: 'Приём пищи'),
                    items: meals
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) => meal = v!,
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: DateTime.parse(date),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100, 12, 31),
                      );
                      if (d != null) setState(() => date = dateKey(d));
                    },
                    icon: const Icon(Icons.calendar_today_outlined, size: 18),
                    label: Text(
                      '${displayDate(date)} ${DateTime.parse(date).year}',
                    ),
                  ),
                  const SizedBox(height: 22),
                  const Text(
                    'Пищевая ценность порции',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Введите значения для всего приёма пищи',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  ...List.generate(
                    4,
                    (i) => Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: TextFormField(
                        key: Key(
                          [
                            'food-calories',
                            'food-protein',
                            'food-fat',
                            'food-carbs',
                          ][i],
                        ),
                        controller: numbers[i],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          prefixIcon: Icon(
                            const [
                              Icons.local_fire_department_outlined,
                              Icons.egg_outlined,
                              Icons.water_drop_outlined,
                              Icons.grass_rounded,
                            ][i],
                          ),
                          labelText: [
                            'Калории, ккал',
                            'Белки, г',
                            'Жиры, г',
                            'Углеводы, г',
                          ][i],
                        ),
                        validator: (v) =>
                            numberError(v, i == 0 ? 100000 : 10000, 0),
                      ),
                    ),
                  ),
                  if (error != null)
                    Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  const SizedBox(height: 6),
                  FilledButton(
                    key: const Key('save-food'),
                    onPressed: busy
                        ? null
                        : () async {
                            if (!form.currentState!.validate()) return;
                            setState(() => busy = true);
                            try {
                              final n = numbers
                                  .map((c) => parse(c.text))
                                  .toList();
                              await widget.c.save(
                                FoodEntry(
                                  id: widget.entry?.id ?? const Uuid().v4(),
                                  name: name.text.trim(),
                                  date: date,
                                  meal: meal,
                                  calories: n[0],
                                  protein: n[1],
                                  fat: n[2],
                                  carbs: n[3],
                                ),
                              );
                              if (context.mounted) Navigator.pop(context);
                            } catch (_) {
                              if (mounted) {
                                setState(() {
                                  error = 'Не удалось сохранить запись';
                                  busy = false;
                                });
                              }
                            }
                          },
                    child: const Padding(
                      padding: EdgeInsets.all(14),
                      child: Text('Сохранить запись'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

double parse(String value) => double.parse(value.trim().replaceAll(',', '.'));
String? numberError(String? value, double max, double min) {
  final n = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
  return n == null || !n.isFinite || n < min || n > max
      ? 'Введите число от ${formatNumber(min)} до ${formatNumber(max)}'
      : null;
}

Future<void> goalsDialog(BuildContext context, DiaryController c) async {
  final f = GlobalKey<FormState>();
  final g = c.goals;
  final controllers = [
    g.calories,
    g.protein,
    g.fat,
    g.carbs,
  ].map((n) => TextEditingController(text: formatNumber(n))).toList();
  final route = DialogRoute<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Дневные нормы'),
      content: SingleChildScrollView(
        child: Form(
          key: f,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
              4,
              (i) => Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: TextFormField(
                  key: Key('goal-$i'),
                  controller: controllers[i],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: [
                      'Калории, ккал',
                      'Белки, г',
                      'Жиры, г',
                      'Углеводы, г',
                    ][i],
                  ),
                  validator: (v) => numberError(v, 10000, 1),
                ),
              ),
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Отмена'),
        ),
        FilledButton(
          key: const Key('save-goals'),
          onPressed: () async {
            if (!f.currentState!.validate()) return;
            final v = controllers.map((n) => parse(n.text)).toList();
            await c.saveGoals(
              Goals(calories: v[0], protein: v[1], fat: v[2], carbs: v[3]),
            );
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Сохранить'),
        ),
      ],
    ),
  );
  await Navigator.of(context).push(route);
  await route.completed;
  for (final controller in controllers) {
    controller.dispose();
  }
}
