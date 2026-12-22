part of 'ui.dart';

Future<void> openAssistant(
  BuildContext context,
  DiaryController c, {
  bool consult = false,
}) async {
  if (!c.canUseAI) return;
  final draft = await Navigator.push<FoodEntry>(
    context,
    MaterialPageRoute(builder: (_) => AssistantPage(c, consult)),
  );
  if (context.mounted && draft != null) {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => FoodPage(c: c, draft: draft),
      ),
    );
  }
}

class AssistantPage extends StatefulWidget {
  final DiaryController c;
  final bool consult;
  const AssistantPage(this.c, this.consult, {super.key});
  @override
  State<AssistantPage> createState() => _AssistantState();
}

class _AssistantState extends State<AssistantPage> {
  final name = TextEditingController(), mass = TextEditingController();
  final api = ApiClient(timeout: const Duration(seconds: 38));
  XFile? image;
  bool busy = false, sample = false;
  String? error;
  Map<String, dynamic>? result;
  @override
  void dispose() {
    name.dispose();
    mass.dispose();
    api.client.close();
    super.dispose();
  }

  double? get grams => double.tryParse(mass.text.trim().replaceAll(',', '.'));
  Future<void> run(String action, [ImageSource? source]) async {
    if (busy || !widget.c.canUseAI) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
      result = null;
    });
    try {
      final session = widget.c.session!;
      final payload = <String, String>{'action': action};
      if (source != null) {
        final file = await ImagePicker().pickImage(
          source: source,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 82,
          requestFullMetadata: false,
        );
        if (file == null || !mounted) return;
        final bytes = await file.readAsBytes();
        if (bytes.length > 3000000 || bytes.length < 12) {
          throw const ApiException(400, 'Выберите фото до 3 МБ.');
        }
        final type = bytes.first == 255
            ? 'jpeg'
            : bytes.first == 137
            ? 'png'
            : bytes.first == 82
            ? 'webp'
            : '';
        if (type.isEmpty) {
          throw const ApiException(400, 'Нужен снимок JPEG, PNG или WebP.');
        }
        payload['photo'] = 'data:image/$type;base64,${base64Encode(bytes)}';
        if (!mounted) return;
        setState(() {
          image = file;
          sample = false;
          name.clear();
          mass.clear();
        });
      } else {
        if (name.text.trim().isEmpty) {
          throw const ApiException(400, 'Заполните поле выше.');
        }
        payload['text'] = name.text.trim();
      }
      if (!mounted || widget.c.session != session || !widget.c.canUseAI) return;
      final data = await api.request(
        session.server,
        'POST',
        'ai',
        token: session.token,
        body: jsonEncode(payload),
      );
      if (!mounted || widget.c.session != session || !widget.c.canUseAI) return;
      if (source != null) {
        name.text = data['name'];
      } else {
        result = data;
      }
    } on ApiException catch (e) {
      if (mounted && e.code == 0) widget.c.markUnreachable();
      error = e.code == 0
          ? 'Нет ответа от сервера. Попробуйте ещё раз.'
          : e.message;
    } catch (_) {
      error =
          'Не удалось выполнить запрос. Проверьте доступ к фото и подключение.';
    } finally {
      if (mounted) {
        setState(() {
          busy = false;
        });
      }
    }
  }

  void example() {
    setState(() {
      sample = true;
      image = null;
      error = null;
      name.text = 'Овсяная каша';
      mass.text = '200';
      result = {
        'calories': 113,
        'protein': 4,
        'fat': 3,
        'carbs': 17.5,
        'fiber': 2,
        'vitaminC': null,
        'iron': 0.6,
        'advice':
            'Добавьте корицу или ягоды. К каше можно подать несладкий чай.',
      };
    });
  }

  double portion(String key) =>
      ((result![key] as num) * grams! / 100 * 10).round() / 10;
  void preview() {
    Navigator.pop(
      context,
      FoodEntry(
        id: '',
        name: '${name.text.trim()} · ${formatNumber(grams!)} г',
        date: widget.c.selectedDate,
        meal: meals.first,
        calories: portion('calories'),
        protein: portion('protein'),
        fat: portion('fat'),
        carbs: portion('carbs'),
      ),
    );
  }

  Widget photoControls() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _InputRow(
        itemWidth: 134,
        children: [
          for (final source in [ImageSource.camera, ImageSource.gallery])
            FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 50),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
              ),
              onPressed: busy || !widget.c.canUseAI
                  ? null
                  : () => run('identify', source),
              icon: Icon(
                source == ImageSource.camera
                    ? Icons.photo_camera_outlined
                    : Icons.image_outlined,
              ),
              label: Text(source == ImageSource.camera ? 'Камера' : 'Галерея'),
            ),
        ],
      ),
      TextButton(
        onPressed: busy ? null : example,
        child: const Text(
          'Демо без ИИ · каша 200 г',
          textAlign: TextAlign.center,
        ),
      ),
      if (image != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Image.file(
              File(image!.path),
              height: 150,
              fit: BoxFit.cover,
              semanticLabel: 'Выбранное фото блюда',
            ),
          ),
        ),
      const SizedBox(height: 4),
    ],
  );

  Widget answer(bool ask) {
    final colors = Theme.of(context).colorScheme;
    return LiquidPanel(
      radius: 24,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              header: true,
              child: Text(
                ask
                    ? 'Ответ ИИ'
                    : sample
                    ? 'Учебный пример'
                    : 'Оценка ИИ на порцию',
                style: TextStyle(
                  color: colors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 6),
            if (!ask) ...[
              Text(
                '${formatNumber(portion("calories"))} ккал',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -.7,
                  fontSize: 30,
                  color: colors.onSurface,
                ),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  for (final macro in [
                    ('protein', 'Б', 'Белки'),
                    ('fat', 'Ж', 'Жиры'),
                    ('carbs', 'У', 'Углеводы'),
                  ])
                    Text(
                      '${macro.$2} ${formatNumber(portion(macro.$1))} г',
                      semanticsLabel:
                          '${macro.$3} ${formatNumber(portion(macro.$1))} г',
                      style: TextStyle(
                        color: colors.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                ],
              ),
              const Divider(height: 26),
              for (final pair in [
                ('fiber', 'Клетчатка', 'г'),
                ('vitaminC', 'Витамин C', 'мг'),
                ('iron', 'Железо', 'мг'),
              ])
                Text(
                  '${pair.$2} · ${result![pair.$1] == null ? "нет оценки" : "${formatNumber(portion(pair.$1))} ${pair.$3}"}',
                  style: TextStyle(
                    color: colors.onSurfaceVariant,
                    height: 1.55,
                  ),
                ),
              const SizedBox(height: 14),
            ],
            SelectableText(
              result![ask ? 'answer' : 'advice'],
              style: TextStyle(height: 1.5, color: colors.onSurface),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.c,
    builder: (context, _) => _content(context),
  );
  Widget _content(BuildContext context) {
    final ask = widget.consult;
    final massValue = grams;
    final valid = massValue != null && massValue >= 0.1 && massValue <= 10000;
    final colors = Theme.of(context).colorScheme;
    return LiquidPage(
      child: Scaffold(
        appBar: AppBar(title: Text(ask ? 'Советы ИИ' : 'Оценка порции')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 580),
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  if (!widget.c.canUseAI)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text(
                        widget.c.aiNotice,
                        style: TextStyle(color: colors.error),
                      ),
                    ),
                  if (ask)
                    const _FeatureIntro(
                      'Что приготовим?',
                      'Спросите о рецепте или подаче. Ответ не изменит дневник.',
                      Icons.auto_awesome_rounded,
                    )
                  else
                    const _FeatureIntro(
                      'Что на тарелке?',
                      'Выберите снимок или введите название блюда. Проверьте состав перед сохранением.',
                      Icons.center_focus_strong,
                    ),
                  const SizedBox(height: 14),
                  Text(
                    ask
                        ? 'Вопрос будет отправлен в OpenAI через сервер приложения.'
                        : 'При выборе фото снимок отправится в OpenAI через сервер приложения. Для расчёта передаётся название блюда.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!ask) photoControls(),
                  TextField(
                    controller: name,
                    enabled: !busy,
                    maxLength: ask ? 700 : 85,
                    maxLines: ask ? 4 : 1,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: ask
                        ? TextInputAction.newline
                        : TextInputAction.next,
                    onChanged: (_) {
                      if (result == null && !sample && error == null) return;
                      setState(() {
                        result = null;
                        sample = false;
                        error = null;
                      });
                    },
                    decoration: InputDecoration(
                      alignLabelWithHint: ask,
                      labelText: ask ? 'Ваш вопрос' : 'Название блюда',
                      hintText: ask
                          ? 'Как приготовить рис с овощами?'
                          : 'Например, каша на молоке',
                    ),
                  ),
                  if (!ask)
                    TextField(
                      controller: mass,
                      enabled: !busy,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {
                        error = null;
                      }),
                      decoration: InputDecoration(
                        labelText: 'Масса порции',
                        suffixText: 'г',
                        errorMaxLines: 2,
                        errorText: mass.text.isNotEmpty && !valid
                            ? 'Введите массу от 0,1 до 10 000 г'
                            : null,
                      ),
                    ),
                  const SizedBox(height: 15),
                  if (error != null)
                    Semantics(
                      liveRegion: true,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(
                          error!,
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    ),
                  if (busy)
                    LinearProgressIndicator(
                      semanticsLabel: 'Ожидание ответа ИИ',
                      borderRadius: BorderRadius.circular(8),
                    )
                  else if (result == null || ask)
                    FilledButton(
                      onPressed: !widget.c.canUseAI
                          ? null
                          : ask
                          ? () => run('consult')
                          : valid
                          ? () => run('estimate')
                          : null,
                      child: Text(
                        ask ? 'Спросить' : 'Подтвердить и рассчитать',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  if (result != null && (ask || valid)) ...[
                    if (ask) const SizedBox(height: 16),
                    answer(ask),
                    if (!ask) ...[
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: preview,
                        child: const Text(
                          'Проверить и выбрать приём пищи',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
