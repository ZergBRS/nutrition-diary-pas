part of 'ui.dart';

Future<void> openAssistant(
  BuildContext context,
  DiaryController c, {
  bool consult = false,
}) async {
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
    if (busy) return;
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
      final data = await api.request(
        session.server,
        'POST',
        'ai',
        token: session.token,
        body: jsonEncode(payload),
      );
      if (!mounted) return;
      if (source != null) {
        name.text = data['name'];
      } else {
        result = data;
      }
    } on ApiException catch (e) {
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

  @override
  Widget build(BuildContext context) {
    final ask = widget.consult;
    final valid = grams != null && grams! >= 0.1 && grams! <= 10000;
    return Scaffold(
      appBar: AppBar(title: Text(ask ? 'Советы ИИ' : 'Оценка порции')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: CustomPaint(
                    painter: const _Waves(),
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            ask
                                ? Icons.auto_awesome_rounded
                                : Icons.center_focus_strong,
                            color: mint,
                            size: 32,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            ask ? 'Что приготовим?' : 'Что на тарелке?',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            ask
                                ? 'Спросите о рецепте или подаче. Ответ не изменит дневник.'
                                : 'Выберите снимок или введите название блюда. Проверьте состав перед сохранением.',
                            style: const TextStyle(
                              color: Colors.white,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  ask
                      ? 'Вопрос будет отправлен в OpenAI через сервер приложения.'
                      : 'При выборе фото снимок отправится в OpenAI через сервер приложения. Для расчёта передаётся название блюда.',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 16),
                if (!ask) ...[
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: busy
                              ? null
                              : () => run('identify', ImageSource.camera),
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: const Text('Камера'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: busy
                              ? null
                              : () => run('identify', ImageSource.gallery),
                          icon: const Icon(Icons.image_outlined),
                          label: const Text('Галерея'),
                        ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: busy ? null : example,
                    child: const Text('Демо без ИИ · каша 200 г'),
                  ),
                  if (image != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: Image.file(
                          File(image!.path),
                          height: 150,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                ],
                TextField(
                  controller: name,
                  enabled: !busy,
                  maxLength: ask ? 700 : 85,
                  maxLines: ask ? 3 : 1,
                  onChanged: (_) => setState(() {
                    result = null;
                    sample = false;
                    error = null;
                  }),
                  decoration: InputDecoration(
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
                      errorText: mass.text.isNotEmpty && !valid
                          ? 'Введите массу от 0,1 до 10 000 г'
                          : null,
                    ),
                  ),
                const SizedBox(height: 15),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                if (busy)
                  const LinearProgressIndicator()
                else if (result == null || ask)
                  FilledButton(
                    onPressed: ask
                        ? () => run('consult')
                        : valid
                        ? () => run('estimate')
                        : null,
                    child: Text(ask ? 'Спросить' : 'Подтвердить и рассчитать'),
                  ),
                if (result != null && (ask || valid)) ...[
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!ask) ...[
                            Text(
                              sample ? 'Учебный пример' : 'Оценка ИИ на порцию',
                              style: const TextStyle(
                                color: green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '${formatNumber(portion("calories"))} ккал',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 26,
                                color: ink,
                              ),
                            ),
                            Text(
                              'Б ${formatNumber(portion("protein"))} г   Ж ${formatNumber(portion("fat"))} г   У ${formatNumber(portion("carbs"))} г',
                            ),
                            const Divider(height: 25),
                            for (final pair in [
                              ('fiber', 'Клетчатка', 'г'),
                              ('vitaminC', 'Витамин C', 'мг'),
                              ('iron', 'Железо', 'мг'),
                            ])
                              Text(
                                '${pair.$2} · ${result![pair.$1] == null ? "нет оценки" : "${formatNumber(portion(pair.$1))} ${pair.$3}"}',
                              ),
                            const SizedBox(height: 14),
                          ],
                          Text(
                            result![ask ? 'answer' : 'advice'],
                            style: const TextStyle(height: 1.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!ask) ...[
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: preview,
                      child: const Text('Проверить и выбрать приём пищи'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
