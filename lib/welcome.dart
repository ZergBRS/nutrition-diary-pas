part of 'ui.dart';

class _FeatureIntro extends StatelessWidget {
  const _FeatureIntro(this.title, this.description, this.icon);

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return LiquidPanel(
      radius: 24,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (MediaQuery.textScalerOf(context).scale(22) < 30) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xff267567), Color(0xff083b37)],
                      ),
                      border: Border.all(color: Colors.white30),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Icon(
                        icon,
                        size: 23,
                        color: const Color(0xffcbfa79),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -.5,
                        height: 1.15,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              description,
              style: TextStyle(
                color: colors.onSurfaceVariant,
                fontSize: 15,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Keep related controls side by side only when their labels have room.
class _InputRow extends StatelessWidget {
  const _InputRow({required this.itemWidth, required this.children});
  final double itemWidth;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return LayoutBuilder(
      builder: (context, bounds) {
        const gap = 8.0;
        if (bounds.maxWidth <
            itemWidth * scale * children.length + gap * (children.length - 1)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: children,
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: gap,
          children: [for (final child in children) Expanded(child: child)],
        );
      },
    );
  }
}

class WelcomePage extends StatefulWidget {
  final DiaryController c;
  final bool editing;
  const WelcomePage({super.key, required this.c, this.editing = false});
  @override
  State<WelcomePage> createState() => _WelcomeState();
}

class _WelcomeState extends State<WelcomePage> {
  final form = GlobalKey<FormState>();
  final scroll = ScrollController();
  final name = TextEditingController(),
      age = TextEditingController(),
      height = TextEditingController(),
      weight = TextEditingController();
  final values = List.generate(4, (_) => TextEditingController());
  int step = 0;
  int? sex, daily, weekly;
  int? sport;
  static const sports = [
    'Силовые',
    'Бег и кардио',
    'Йога и растяжка',
    'Игровые виды',
    'Другое',
  ];
  String? error;
  bool remember = false, busy = false;
  NutritionPlan? plan;
  int manualFrom = 0;
  DiaryController get c => widget.c;
  @override
  void initState() {
    super.initState();
    final p = c.profile;
    name.text = c.nickname;
    age.text = p['age'] ?? '';
    height.text = p['height'] ?? '';
    weight.text = p['weight'] ?? '';
    sex = p['sex'];
    daily = p['daily'];
    weekly = p['weekly'];
    sport = p['sport'];
    remember = p.containsKey('age');
  }

  @override
  void dispose() {
    for (final field in [age, name, height, weight, ...values]) {
      field.dispose();
    }
    scroll.dispose();
    super.dispose();
  }

  void go(int index) {
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      error = null;
      step = index;
    });
  }

  void manual() {
    manualFrom = step;
    final g = step == 2 ? plan!.goals : c.goals;
    final n = [g.calories, g.protein, g.fat, g.carbs];
    for (int i = 0; i < 4; i++) {
      values[i].text = formatNumber(n[i]);
    }
    go(3);
  }

  void next() {
    if (!form.currentState!.validate()) return;
    if (step == 0) {
      if (sex == null) {
        setState(
          () => error = 'Выберите вариант формулы или введите нормы вручную.',
        );
        return;
      }
      go(1);
      return;
    }
    if (step == 1) {
      if (daily == null || weekly == null) {
        setState(() => error = 'Выберите обычную нагрузку и частоту занятий.');
        return;
      }
      try {
        plan = NutritionPlan.calculate(
          age: int.parse(age.text.trim()),
          height: parse(height.text),
          weight: parse(weight.text),
          male: sex == 0,
          daily: daily!,
          weekly: weekly!,
        );
        go(2);
      } on FormatException catch (e) {
        setState(() => error = e.message);
      }
      return;
    }
    final g = step == 2
        ? plan!.goals
        : Goals(
            calories: parse(values[0].text),
            protein: parse(values[1].text),
            fat: parse(values[2].text),
            carbs: parse(values[3].text),
          );
    save(g, {
      if (name.text.trim().isNotEmpty) 'nickname': name.text.trim(),
      if (remember && step == 3 && manualFrom != 2)
        ...(Map.of(c.profile)..remove('nickname')),
      if (remember && (step == 2 || manualFrom == 2)) ...{
        'age': age.text,
        'height': height.text,
        'weight': weight.text,
        'sex': sex,
        'daily': daily,
        'weekly': weekly,
        if (weekly != 0 && sport != null) 'sport': sport,
      },
    });
  }

  Future<void> save(Goals? target, Map<String, dynamic> profile) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await c.finishWelcome(target, profile);
      if (mounted && widget.editing) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          error = 'Не удалось завершить настройку. Попробуйте ещё раз.';
          busy = false;
        });
      }
    }
  }

  Future<void> forget() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить данные анкеты?'),
        content: const Text(
          'Имя и параметры исчезнут с устройства. Аккаунт, нормы и записи дневника останутся.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await save(null, {});
  }

  Widget field(
    String label,
    TextEditingController ctrl,
    String unit,
    double min,
    double max,
  ) {
    return TextFormField(
      controller: ctrl,
      key: ValueKey(label),
      keyboardType: TextInputType.numberWithOptions(decimal: ctrl != age),
      textInputAction: ctrl == weight || ctrl == values.last
          ? TextInputAction.done
          : TextInputAction.next,
      decoration: InputDecoration(
        labelText: label,
        suffixText: unit,
        errorMaxLines: 3,
      ),
      validator: (v) {
        if (ctrl == age && int.tryParse(v!.trim()) == null) {
          return 'Возраст в полных годах';
        }
        return numberError(v, max, min);
      },
    );
  }

  Widget heading(String label) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(
      label,
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurface,
        fontSize: 18,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
  Widget option(int index, String title, String description, IconData icon) {
    final selected = daily == index;
    final colors = Theme.of(context).colorScheme;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
        color: selected ? colors.primary : colors.outlineVariant,
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: selected,
        button: true,
        child: Material(
          color: selected
              ? colors.primaryContainer.withValues(alpha: .8)
              : colors.surface.withValues(alpha: .64),
          shape: shape,
          child: ListTile(
            shape: shape,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 4,
            ),
            minLeadingWidth: 24,
            horizontalTitleGap: 12,
            onTap: () => setState(() {
              daily = index;
              error = null;
            }),
            leading: Icon(
              icon,
              color: selected ? colors.onPrimaryContainer : colors.primary,
            ),
            title: Text(
              title,
              style: TextStyle(
                color: selected ? colors.onPrimaryContainer : colors.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              description,
              style: TextStyle(
                color: selected
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
                fontSize: 13,
              ),
            ),
            trailing: Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: selected ? colors.onPrimaryContainer : colors.outline,
            ),
          ),
        ),
      ),
    );
  }

  Widget choice(List<String> labels, int? selection, ValueChanged<int> update) {
    final colors = Theme.of(context).colorScheme;
    return _InputRow(
      itemWidth: 90,
      children: [
        for (int i = 0; i < labels.length; i++)
          Semantics(
            selected: selection == i,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: selection == i
                    ? colors.primary
                    : colors.surface.withValues(alpha: .68),
                foregroundColor: selection == i
                    ? colors.onPrimary
                    : colors.onSurface,
                side: BorderSide(
                  color: selection == i
                      ? colors.primary
                      : colors.outlineVariant,
                ),
                minimumSize: const Size(0, 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
              ),
              onPressed: () => setState(() {
                update(i);
                error = null;
              }),
              child: Text(labels[i], textAlign: TextAlign.center),
            ),
          ),
      ],
    );
  }

  Widget hero() {
    final title = [
      widget.editing ? 'Ваш профиль' : 'Добро пожаловать!',
      'Ваш обычный ритм',
      'Ваш ориентир',
      'Свои нормы',
    ][step];
    final desc = [
      'Рассчитаем дневные нормы для поддержания веса. Можно сразу ввести свои значения.',
      'Учитываем весь день, включая работу, учёбу и тренировки.',
      'На один день для поддержания веса. Можно изменить любое значение.',
      'Укажите цель на день. Анкета для этого не нужна.',
    ][step];
    return _FeatureIntro(
      title,
      desc,
      const [
        Icons.spa_rounded,
        Icons.directions_walk,
        Icons.track_changes_rounded,
        Icons.tune_rounded,
      ][step],
    );
  }

  List<Widget> personal() => [
    if (c.session!.email.endsWith('@example.test') && age.text.isEmpty)
      TextButton.icon(
        onPressed: () => setState(() {
          name.text = 'Антон';
          age.text = '23';
          height.text = '178';
          weight.text = '74';
          sex = 0;
        }),
        icon: const Icon(Icons.auto_awesome, size: 17),
        label: const Text('Подставить учебный пример'),
      ),
    const SizedBox(height: 14),
    TextFormField(
      key: const Key('first-name'),
      controller: name,
      textInputAction: TextInputAction.next,
      textCapitalization: TextCapitalization.words,
      maxLength: 32,
      decoration: const InputDecoration(
        labelText: 'Как к вам обращаться?',
        hintText: 'Имя или псевдоним',
        counterText: '',
        suffixIcon: Icon(Icons.person_outline),
      ),
    ),
    heading('Пол для расчёта'),
    choice(['Мужской', 'Женский'], sex, (v) => sex = v),
    const SizedBox(height: 16),
    field('Возраст', age, 'лет', 19, 78),
    const SizedBox(height: 12),
    _InputRow(
      itemWidth: 126,
      children: [
        field('Рост', height, 'см', 120, 230),
        field('Вес', weight, 'кг', 35, 250),
      ],
    ),
    const SizedBox(height: 16),
    const Text(
      'Оценка для здоровых взрослых 19–78 лет. При беременности, кормлении грудью или лечебной диете используйте нормы от специалиста.',
      style: TextStyle(height: 1.4, fontSize: 13),
    ),
    const SizedBox(height: 10),
    Text(
      'Имя остаётся на устройстве. Параметры используются в памяти телефона и сохраняются только по вашему выбору. На сервер дневника отправятся выбранные нормы КБЖУ.',
      style: TextStyle(
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        fontSize: 13,
        height: 1.4,
      ),
    ),
    if (widget.editing && c.profile.isNotEmpty)
      TextButton(
        onPressed: busy ? null : forget,
        style: TextButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.error,
        ),
        child: const Text('Удалить данные анкеты'),
      ),
  ];
  List<Widget> activity() => [
    heading('Чем занят ваш день?'),
    option(
      0,
      'В основном сижу',
      'Учёба, офис, работа за компьютером',
      Icons.chair_outlined,
    ),
    option(
      1,
      'Много хожу',
      'Работа на ногах, частые прогулки',
      Icons.directions_walk_rounded,
    ),
    option(
      2,
      'Физический труд',
      'Много часов активной работы',
      Icons.construction_rounded,
    ),
    heading('Тренировки в неделю'),
    const Text(
      'Считайте отдельные занятия по 30–60 минут. Работу и прогулки повторно не учитывайте.',
    ),
    const SizedBox(height: 12),
    choice(['Нет', '1–3', '4 и более'], weekly, (v) => weekly = v),
    if ((weekly ?? 0) > 0) ...[
      heading('Какие занятия вам ближе?'),
      const Text('По желанию. Поможет подобрать идею для рациона.'),
      Wrap(
        spacing: 8,
        children: [
          for (int i = 0; i < sports.length; i++)
            ChoiceChip(
              label: Text(sports[i]),
              selected: sport == i,
              onSelected: (v) => setState(() => sport = v ? i : null),
            ),
        ],
      ),
    ],
  ];
  List<Widget> review() {
    final p = plan!, g = p.goals;
    final colors = Theme.of(context).colorScheme;
    final tips = [
      'Когда день проходит за компьютером, заранее выберите время для обеда. Держите под рукой воду и простой перекус, например фрукт.',
      'Для долгого дня на ногах подготовьте перекус, который удобно взять с собой, например йогурт и фрукт.',
      'Если работа требует много сил, запланируйте перерыв на полноценный обед. Попробуйте сочетание крупы, овощей и рыбы или бобовых.',
    ];
    return [
      const SizedBox(height: 14),
      LiquidPanel(
        radius: 24,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${formatNumber(g.calories)} ккал',
                style: TextStyle(
                  fontSize: 34,
                  color: colors.onSurface,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: const Row(
                  children: [
                    Expanded(
                      flex: 15,
                      child: ColoredBox(
                        color: Color(0xff409f86),
                        child: SizedBox(height: 9),
                      ),
                    ),
                    Expanded(
                      flex: 30,
                      child: ColoredBox(
                        color: Color(0xfff2ae54),
                        child: SizedBox(height: 9),
                      ),
                    ),
                    Expanded(
                      flex: 55,
                      child: ColoredBox(
                        color: Color(0xff9480d8),
                        child: SizedBox(height: 9),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _InputRow(
                itemWidth: 72,
                children: [
                  for (final v in [
                    ('Белки', g.protein),
                    ('Жиры', g.fat),
                    ('Углеводы', g.carbs),
                  ])
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          v.$1,
                          style: TextStyle(
                            color: colors.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          '${formatNumber(v.$2)} г',
                          style: TextStyle(
                            color: colors.onSurface,
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
      heading('С чего начать'),
      Text(tips[daily!], style: const TextStyle(height: 1.45)),
      if (weekly! > 0 && sport != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(
            const [
              'После силовой тренировки попробуйте гречку с курицей или чечевицей и овощами.',
              'Перед пробежкой можно взять с собой банан, а после приготовить овсянку с йогуртом.',
              'В день йоги попробуйте лёгкий обед из риса, овощей и тофу.',
              'Для перерыва между играми удобно взять фрукт и бутылку воды.',
              'В день занятий подготовьте перекус заранее, например бутерброд с яйцом и овощами.',
            ][sport!],
          ),
        ),
      if (weekly! > 0)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: Text(
            'Тренировки уже учтены в среднем за неделю. Не добавляйте их калории второй раз.',
          ),
        ),
      ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: const Text('Как получились эти цифры?'),
        children: [
          Text(
            'Формула Миффлина — Сан Жеора даёт около ${formatNumber(p.resting)} ккал в покое. Умножаем на ${formatNumber2(p.factor)} с учётом активности и округляем до десятков. Доли энергии составляют 15 % для белков, 30 % для жиров и 55 % для углеводов. Граммы округлены. Это приблизительная оценка, а не назначение врача.',
          ),
        ],
      ),
    ];
  }

  String formatNumber2(double d) => d.toStringAsFixed(2).replaceAll('.', ',');
  List<Widget> custom() => [
    const SizedBox(height: 16),
    for (int i = 0; i < 4; i++)
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: field(
          ['Энергия', 'Белки', 'Жиры', 'Углеводы'][i],
          values[i],
          i == 0 ? 'ккал' : 'г',
          1,
          10000,
        ),
      ),
    const Text('Значения можно поменять позже в меню «Дневные нормы».'),
  ];

  Widget actions() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (error != null)
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
      FilledButton(
        key: const Key('setup-next'),
        onPressed: busy ? null : next,
        child: Text(
          busy
              ? 'Сохраняем…'
              : const [
                  'Продолжить',
                  'Рассчитать',
                  'Сохранить нормы',
                  'Сохранить нормы',
                ][step],
          textAlign: TextAlign.center,
        ),
      ),
      if (step != 3)
        TextButton(
          onPressed: busy ? null : manual,
          child: Text(
            step == 2 ? 'Изменить вручную' : 'Ввести нормы вручную',
            textAlign: TextAlign.center,
          ),
        ),
    ],
  );

  Widget content(BuildContext context, BoxConstraints size) {
    final colors = Theme.of(context).colorScheme;
    // Leave enough space to scroll the inputs above a landscape keyboard.
    final inlineActions =
        size.maxHeight < 320 || MediaQuery.textScalerOf(context).scale(16) > 22;
    return Column(
      children: [
        if (step < 3)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: LinearProgressIndicator(
              value: (step + 1) / 3,
              borderRadius: BorderRadius.circular(8),
              minHeight: 4,
              color: colors.primary,
              backgroundColor: colors.primary.withValues(alpha: .14),
            ),
          ),
        Expanded(
          child: SingleChildScrollView(
            controller: scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  hero(),
                  ...switch (step) {
                    0 => personal(),
                    1 => activity(),
                    2 => review(),
                    _ => custom(),
                  },
                  if (step == 2 ||
                      step == 3 &&
                          (manualFrom == 2 || c.profile.containsKey('age')))
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Запомнить анкету'),
                      subtitle: const Text(
                        'Только на этом устройстве. Удалить можно в профиле.',
                      ),
                      value: remember,
                      onChanged: (v) => setState(() => remember = v),
                    ),
                  if (inlineActions) ...[const SizedBox(height: 16), actions()],
                ],
              ),
            ),
          ),
        ),
        if (!inlineActions)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: actions(),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final back = step > 0;
    return LiquidPage(
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: back || widget.editing
              ? IconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  onPressed: busy
                      ? null
                      : () {
                          if (back) {
                            go(step == 3 ? manualFrom : step - 1);
                          } else {
                            Navigator.pop(context);
                          }
                        },
                  icon: const BackButtonIcon(),
                )
              : null,
          title: Text(
            step == 3 ? 'Вручную' : 'Шаг ${step + 1} из 3',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          actions: [
            if (!widget.editing)
              TextButton(
                key: const Key('skip-welcome'),
                onPressed: busy ? null : () => save(null, {}),
                child: const Text('Позже'),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: LayoutBuilder(builder: content),
            ),
          ),
        ),
      ),
    );
  }
}
