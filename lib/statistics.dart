part of 'ui.dart';

class PeriodReport {
  final Map<String, List<double>> days = {};
  final totals = List.filled(4, 0.0);
  final int count;
  PeriodReport(Iterable<FoodEntry> entries, DateTime first, DateTime last)
    : count =
          DateTime.utc(last.year, last.month, last.day)
              .difference(DateTime.utc(first.year, first.month, first.day))
              .inDays +
          1 {
    if (count < 1) throw ArgumentError('Некорректный период');
    final start = dateKey(first), end = dateKey(last);
    for (final e in entries) {
      if (e.date.compareTo(start) < 0 || e.date.compareTo(end) > 0) continue;
      final row = days.putIfAbsent(e.date, () => List.filled(4, 0.0));
      final v = [e.calories, e.protein, e.fat, e.carbs];
      for (int i = 0; i < 4; i++) {
        row[i] += v[i];
        totals[i] += v[i];
      }
    }
  }
  double? get average => days.isEmpty ? null : totals.first / days.length;
}

class StatisticsView extends StatefulWidget {
  final DiaryController c;
  const StatisticsView({super.key, required this.c});
  @override
  State<StatisticsView> createState() => _StatisticsState();
}

class _StatisticsState extends State<StatisticsView> {
  DiaryController get c => widget.c;
  String stamp(DateTime date) => dateKey(date).split('-').reversed.join('.');
  Future<void> pick(DateTime first, DateTime last) async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
      initialDateRange: DateTimeRange(start: first, end: last),
      helpText: 'Начало и конец периода',
      saveText: 'Применить',
      confirmText: 'Применить',
      cancelText: 'Отмена',
      locale: const Locale('ru'),
    );
    if (mounted && selected != null) {
      setState(() => c.statisticsRange = (selected.start, selected.end));
    }
  }

  String delta(double v) => '${v > 0 ? "+" : ""}${formatNumber(v)}';
  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final custom = c.statisticsRange != null;
    final (start, end) =
        c.statisticsRange ??
        (DateTime(today.year, today.month, today.day - 6), today);
    final report = PeriodReport(c.entries, start, end);
    final goal = c.goals,
        targets = [goal.calories, goal.protein, goal.fat, goal.carbs];
    final max = report.days.values.fold<double>(
      goal.calories,
      (v, r) => v > r.first ? v : r.first,
    );
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 135),
      itemCount: report.days.isEmpty ? 1 : 1 + report.count,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Статистика',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 14),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('7 дней')),
                  ButtonSegment(value: true, label: Text('Период')),
                ],
                selected: {custom},
                onSelectionChanged: (v) {
                  if (v.first) {
                    pick(start, end);
                  } else {
                    setState(() => c.statisticsRange = null);
                  }
                },
              ),
              TextButton.icon(
                key: const Key('choose-period'),
                onPressed: () => pick(start, end),
                icon: const Icon(Icons.calendar_month_rounded, size: 19),
                label: Text('${stamp(start)} — ${stamp(end)}'),
              ),
              if (report.days.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Column(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 32,
                          color: green,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'За этот период записей нет',
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          'Выберите другие даты',
                          style: TextStyle(color: Colors.black54),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: ink,
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: CustomPaint(
                    painter: const _Waves(),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'В среднем за день с записями',
                            style: TextStyle(color: Colors.white),
                          ),
                          Text(
                            '${formatNumber(report.average!)} ккал',
                            style: const TextStyle(
                              color: mint,
                              fontWeight: FontWeight.w800,
                              fontSize: 30,
                            ),
                          ),
                          Text(
                            'Дней с записями: ${report.days.length} из ${report.count}',
                            style: const TextStyle(color: Colors.white),
                          ),
                          const Divider(color: Colors.white24, height: 28),
                          Text(
                            'Всего за период · ${formatNumber(report.totals.first)} ккал',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Б ${formatNumber(report.totals[1])} г   Ж ${formatNumber(report.totals[2])} г   У ${formatNumber(report.totals[3])} г',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'По дням',
                  style: TextStyle(
                    color: ink,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Text(
                  'Нажмите на дату для сравнения с текущими нормами. Дни без записей исключены из среднего.',
                  style: TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        }
        final date = DateTime(end.year, end.month, end.day - index + 1);
        final key = dateKey(date), row = report.days[key];
        if (row == null) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              '${stamp(date)}    ·    Нет записей',
              style: const TextStyle(color: Colors.black54),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ExpansionTile(
              key: ValueKey(key),
              shape: const Border(),
              title: Text(
                '${stamp(date)}   ·   ${formatNumber(row[0])} ккал',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(
                  value: row.first / max,
                  color: row.first > goal.calories ? Colors.orange : green,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              children: [
                Table(
                  columnWidths: const {0: FlexColumnWidth(1.35)},
                  children: [
                    for (int i = -1; i < 4; i++)
                      TableRow(
                        children: [
                          for (final label
                              in i < 0
                                  ? ['КБЖУ', 'Факт', 'Норма', 'Откл.']
                                  : [
                                      [
                                        'ккал',
                                        'Белки, г',
                                        'Жиры, г',
                                        'Углев., г',
                                      ][i],
                                      formatNumber(row[i]),
                                      formatNumber(targets[i]),
                                      delta(row[i] - targets[i]),
                                    ])
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: i < 0
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
                TextButton(
                  onPressed: () async {
                    await c.selectDate(key);
                    await c.selectTab(0);
                  },
                  child: const Text('Открыть в дневнике'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
