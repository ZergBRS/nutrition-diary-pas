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
  (List<FoodEntry>, DateTime, DateTime)? _snapshot;
  late PeriodReport _report;
  late List<String> _dates;
  late double _peak;

  void _updateReport(DateTime start, DateTime end) {
    final snapshot = (c.entries, start, end);
    if (_snapshot == snapshot) return;
    _snapshot = snapshot;
    final from = dateKey(start), to = dateKey(end);
    _report = PeriodReport(
      c.entriesByDay.entries
          .where(
            (day) => day.key.compareTo(from) >= 0 && day.key.compareTo(to) <= 0,
          )
          .expand((day) => day.value),
      start,
      end,
    );
    _dates = _report.days.keys.toList()..sort((a, b) => b.compareTo(a));
    _peak = _report.days.values.fold<double>(
      0,
      (value, row) => math.max(value, row.first),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final custom = c.statisticsRange != null;
    final (start, end) =
        c.statisticsRange ??
        (DateTime(today.year, today.month, today.day - 6), today);
    _updateReport(start, end);
    final report = _report;
    final colors = Theme.of(context).colorScheme;
    final goal = c.goals,
        targets = [goal.calories, goal.protein, goal.fat, goal.carbs];
    final max = math.max(_peak, goal.calories);
    return ListView.builder(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 135),
      itemCount: 1 + _dates.length,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
                LiquidPanel(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: Column(
                      children: [
                        Icon(
                          Icons.calendar_today_outlined,
                          size: 32,
                          color: colors.primary,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'За этот период записей нет',
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          'Выберите другие даты',
                          style: TextStyle(color: colors.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                )
              else ...[
                LiquidPanel(
                  radius: 29,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: CustomPaint(
                        painter: const _Tide(),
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
                              if (report.count > 1 && report.count <= 31)
                                _DailyChart(start, report, max, goal.calories),
                              const Divider(color: Colors.white24, height: 22),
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
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'По дням',
                  style: TextStyle(
                    letterSpacing: -.4,
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Нажмите на дату для сравнения с нормой.',
                  style: TextStyle(
                    fontSize: 13,
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          );
        }
        final key = _dates[index - 1], row = report.days[key]!;
        final date = DateTime.parse(key);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: LiquidPanel(
            child: Material(
              color: Colors.transparent,
              child: ExpansionTile(
                key: ValueKey(key),
                shape: const Border(),
                collapsedShape: const Border(),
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
                    color: row.first > goal.calories
                        ? Colors.orange
                        : colors.primary,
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
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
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
          ),
        );
      },
    );
  }
}

// The dash denotes a missing day. A logged zero has a coloured baseline.
class _DailyChart extends StatelessWidget {
  final DateTime start;
  final PeriodReport report;
  final double peak, target;
  const _DailyChart(this.start, this.report, this.peak, this.target);

  String _label(DateTime d) =>
      dateKey(d).substring(5).split('-').reversed.join('.');
  @override
  Widget build(BuildContext context) {
    final count = report.count;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        children: [
          SizedBox(
            height: 54,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 52 * target / peak,
                  child: const ColoredBox(
                    color: Colors.white38,
                    child: SizedBox(height: 1),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (int i = 0; i < count; i++)
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final date = dateKey(
                              DateTime(start.year, start.month, start.day + i),
                            );
                            final kcal = report.days[date]?.first;
                            return Semantics(
                              label:
                                  "${displayDate(date)}, ${kcal == null ? 'нет записей' : '${formatNumber(kcal)} ккал'}",
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: FractionallySizedBox(
                                  widthFactor: count <= 10 ? 0.56 : 0.7,
                                  child: Container(
                                    height: kcal == null
                                        ? 2
                                        : math.max(3, 52 * kcal / peak),
                                    decoration: BoxDecoration(
                                      color: kcal == null
                                          ? Colors.white38
                                          : kcal > target
                                          ? const Color(0xffffb180)
                                          : mint,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          DefaultTextStyle(
            style: const TextStyle(fontSize: 11, color: Colors.white),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(child: Text(_label(start))),
                Flexible(
                  flex: 3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('Норма · ${formatNumber(target)} ккал'),
                  ),
                ),
                Flexible(
                  child: Text(
                    _label(
                      DateTime(start.year, start.month, start.day + count - 1),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
