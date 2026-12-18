import 'nutrition.dart';
import 'data/google_login.dart';
import 'dart:io';
import 'dart:ui' show ImageFilter;
import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import 'data/api_client.dart';
import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import 'data/models.dart';
import 'diary_controller.dart';

part 'dashboard.dart';
part 'welcome.dart';
part 'statistics.dart';
part 'assistant.dart';

const green = Color(0xFF116451);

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
    if (!form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.c.authenticate(email.text, password.text, 'Гость', register);
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(28),
            shrinkWrap: true,
            children: [
              Center(
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: const CustomPaint(
                    painter: _Waves(),
                    child: Icon(Icons.spa_rounded, size: 52, color: mint),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Дневник питания',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                'Ведите дневник по фото или вручную.\nСледите за балансом КБЖУ.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54, height: 1.5),
              ),
              const SizedBox(height: 28),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Вход')),
                  ButtonSegment(value: true, label: Text('Регистрация')),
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
                        icon: const Icon(Icons.auto_awesome_outlined, size: 16),
                        label: const Text('Заполнить тестовыми данными'),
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
                          onPressed: () => setState(() => hidden = !hidden),
                          icon: Icon(
                            hidden
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                      ),
                      validator: (v) => v!.length < 8 || v.length > 128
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
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const Key('login'),
                        onPressed: busy ? null : submit,
                        child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: busy
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(register ? 'Создать аккаунт' : 'Войти'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (googleEnabled) ...[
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
                                  if (mounted) setState(() => busy = false);
                                }
                              },
                        icon: const Icon(Icons.account_circle_outlined),
                        label: const Text('Продолжить с Google'),
                      ),
                      const Text(
                        'При входе Google и Firebase обработают данные аккаунта.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                    if (!register)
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
              const SizedBox(height: 16),
              TextButton.icon(
                onPressed: busy ? null : () => serverDialog(context, widget.c),
                icon: const Icon(Icons.dns_outlined, size: 18),
                label: const Text('Адрес сервера'),
              ),
              const Text(
                'После первого входа дневник доступен\nдаже без подключения к сети.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.black54,
                  height: 1.4,
                ),
              ),
            ],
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

class HomePage extends StatelessWidget {
  final DiaryController c;
  const HomePage({super.key, required this.c});
  @override
  Widget build(BuildContext context) => Scaffold(
    extendBody: true,
    appBar: AppBar(
      toolbarHeight: 70,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            c.nickname.isEmpty ? 'Мой дневник' : 'Привет, ${c.nickname}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 23,
              letterSpacing: -.6,
              color: ink,
            ),
          ),
          Text(
            c.status,
            key: const Key('sync-status'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Colors.black54),
          ),
        ],
      ),
      actions: [
        IconButton(
          key: const Key('refresh'),
          tooltip: 'Синхронизировать',
          onPressed: c.sync,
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
          onSelected: (value) async {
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
                  title: const Text('Выйти из аккаунта?'),
                  content: Text(
                    c.pending > 0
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
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'profile', child: Text('Профиль и расчёт')),
            PopupMenuItem(value: 'goals', child: Text('Дневные нормы')),
            PopupMenuItem(value: 'logout', child: Text('Выйти из аккаунта')),
          ],
        ),
      ],
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            if (c.pending > 0)
              Text('В очереди: ${c.pending}', key: const Key('pending')),
            Expanded(
              child: RefreshIndicator(
                onRefresh: c.sync,
                child: c.tab == 0
                    ? diaryView(context)
                    : c.tab == 1
                    ? historyView(context)
                    : statsView(context),
              ),
            ),
          ],
        ),
      ),
    ),
    bottomNavigationBar: dock(c),
  );
  List<FoodEntry> day(String d) => c.entries.where((e) => e.date == d).toList();
  double total(List<FoodEntry> entries, double Function(FoodEntry) read) =>
      entries.fold(0, (sum, e) => sum + read(e));
  Widget diaryView(BuildContext context) {
    final items = day(c.selectedDate);
    final kcal = total(items, (e) => e.calories);
    return ListView(
      key: const Key('diary-list'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 134),
      children: [
        Row(
          children: [
            IconButton(
              key: const Key('previous-day'),
              tooltip: 'Предыдущий день',
              onPressed: () => c.selectDate(
                dateKey(
                  DateTime.parse(
                    c.selectedDate,
                  ).subtract(const Duration(days: 1)),
                ),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: TextButton(
                onPressed: () async {
                  final d = await showDatePicker(
                    context: context,
                    initialDate: DateTime.parse(c.selectedDate),
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (d != null) await c.selectDate(dateKey(d));
                },
                child: Text(
                  '${c.selectedDate == dateKey(DateTime.now()) ? 'Сегодня, ' : ''}${displayDate(c.selectedDate)}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            IconButton(
              key: const Key('next-day'),
              tooltip: 'Следующий день',
              onPressed: () => c.selectDate(
                dateKey(
                  DateTime.parse(c.selectedDate).add(const Duration(days: 1)),
                ),
              ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        SummaryCard(c, kcal, items),
        const SizedBox(height: 15),
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                key: const Key('scan'),
                onPressed: () => openAssistant(context, c),
                icon: const Icon(Icons.center_focus_strong_rounded),
                label: const Text('По фото'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => openAssistant(context, c, consult: true),
                icon: const Icon(Icons.auto_awesome_rounded, size: 19),
                label: const Text('Советы ИИ'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Приёмы пищи',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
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
        const SizedBox(height: 12),
        if (items.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                Icon(Icons.restaurant_menu, size: 40, color: Colors.black38),
                SizedBox(height: 14),
                Text('Пока нет записей'),
                SizedBox(height: 6),
                Text(
                  'Добавьте первый приём пищи',
                  style: TextStyle(color: Colors.black54),
                ),
              ],
            ),
          ),
        ...meals
            .where((m) => items.any((e) => e.meal == m))
            .expand(
              (m) => [
                Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 8),
                  child: Text(
                    m,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black54,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ...items
                    .where((e) => e.meal == m)
                    .map(
                      (e) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          child: ListTile(
                            key: Key('entry-${e.id}'),
                            leading: CircleAvatar(
                              backgroundColor: const [
                                Color(0xffffedce),
                                Color(0xffdef2e0),
                                Color(0xffede6ff),
                                Color(0xffffe3d9),
                              ][meals.indexOf(m)],
                              child: Icon(
                                const [
                                  Icons.wb_sunny_outlined,
                                  Icons.ramen_dining_rounded,
                                  Icons.nightlight_outlined,
                                  Icons.apple_rounded,
                                ][meals.indexOf(m)],
                                size: 21,
                                color: ink,
                              ),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            title: Text(
                              e.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                'Б ${formatNumber(e.protein)} · Ж ${formatNumber(e.fat)} · У ${formatNumber(e.carbs)} г',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  formatNumber(e.calories),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                    color: green,
                                  ),
                                ),
                                const Text(
                                  'ккал',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                            onTap: () => foodPage(context, c, entry: e),
                          ),
                        ),
                      ),
                    ),
              ],
            ),
      ],
    );
  }

  Widget historyView(BuildContext context) {
    final dates = c.entries.map((e) => e.date).toSet().toList()
      ..sort((a, b) => b.compareTo(a));
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 134),
      children: [
        const Text(
          'История питания',
          style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        const Text(
          'Выберите день, чтобы увидеть записи',
          style: TextStyle(color: Colors.black54),
        ),
        const SizedBox(height: 24),
        if (dates.isEmpty) const Text('История появится после первой записи'),
        ...dates.map((d) {
          final items = day(d);
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                leading: const Icon(
                  Icons.calendar_today_outlined,
                  color: green,
                ),
                title: Text(
                  '${displayDate(d)} ${DateTime.parse(d).year}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '${items.length} записей · Б ${formatNumber(total(items, (e) => e.protein))} · Ж ${formatNumber(total(items, (e) => e.fat))} · У ${formatNumber(total(items, (e) => e.carbs))} г',
                ),
                trailing: Text(
                  '${formatNumber(total(items, (e) => e.calories))}\nккал',
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: green,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () async {
                  await c.selectDate(d);
                  await c.selectTab(0);
                },
              ),
            ),
          );
        }),
      ],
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
  Widget build(BuildContext context) => Scaffold(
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
                      lastDate: DateTime(2100),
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
                const Text(
                  'Введите значения для всего приёма пищи',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 18),
                ...List.generate(
                  4,
                  (i) =>
                      Padding(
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
