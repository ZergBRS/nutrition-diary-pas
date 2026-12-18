part of 'ui.dart';

const mint = Color(0xffcbfa79);
const ink = Color(0xff123e38);
const mist = Color(0xfff1f5f2);

class Glass extends StatelessWidget {
  final Widget child;
  const Glass({super.key, required this.child});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(34),
    child: BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xeaffffff), Color(0xccf7fffa)],
          ),
          borderRadius: BorderRadius.circular(34),
          border: Border.all(color: Colors.white, width: 1.5),
        ),
        child: child,
      ),
    ),
  );
}

class _Waves extends CustomPainter {
  const _Waves();
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = const Color(0x20c7ffbe)
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9;
    for (int i = 0; i < 18; i++) {
      final x = size.width * .24 + i * 8;
      canvas.drawPath(
        Path()
          ..moveTo(x, size.height)
          ..cubicTo(
            x + 95,
            size.height - 50,
            x - 27,
            50,
            size.width * .86 + i * 8,
            -5,
          ),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Waves oldDelegate) => false;
}

class SummaryCard extends StatelessWidget {
  final double kcal;
  final DiaryController c;
  final List<FoodEntry> items;
  const SummaryCard(this.c, this.kcal, this.items, {super.key});
  @override
  Widget build(BuildContext context) {
    final g = c.goals, delta = g.calories - kcal;
    final ratio = kcal / g.calories;
    final color = delta < 0 ? const Color(0xffffb390) : mint;
    Widget bar(
      String title,
      double Function(FoodEntry) read,
      double target,
      Color tint,
    ) {
      final value = items.fold(0.0, (s, e) => s + read(e));
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
            const SizedBox(height: 5),
            FittedBox(
              child: Text.rich(
                TextSpan(
                  text: formatNumber(value),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                  children: [
                    TextSpan(
                      text: ' / ${formatNumber(target)} г',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: (value / target).clamp(0, 1),
              minHeight: 6,
              borderRadius: BorderRadius.circular(8),
              backgroundColor: mist,
              color: tint,
            ),
          ],
        ),
      );
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      child: Column(
        children: [
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              gradient: const LinearGradient(
                colors: [Color(0xff103932), Color(0xff196654)],
                end: Alignment.bottomRight,
              ),
            ),
            child: CustomPaint(
              painter: _Waves(),
              child: Padding(
                padding: const EdgeInsets.all(21),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            delta < 0 ? 'Сверх цели' : 'Осталось',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                            ),
                          ),
                          FittedBox(
                            child: Text.rich(
                              TextSpan(
                                text: formatNumber(delta.abs()),
                                style: const TextStyle(
                                  fontSize: 44,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1.6,
                                  color: Colors.white,
                                ),
                                children: [
                                  TextSpan(
                                    text: ' ккал',
                                    style: TextStyle(
                                      fontSize: 16,
                                      color: color,
                                      letterSpacing: 0,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          FittedBox(
                            child: Row(
                              children: [
                                Text(
                                  formatNumber(kcal),
                                  key: const Key('day-calories'),
                                  style: const TextStyle(color: Colors.white),
                                ),
                                Text(
                                  ' из ${formatNumber(g.calories)} ккал',
                                  style: const TextStyle(color: Colors.white70),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox.square(
                      dimension: MediaQuery.sizeOf(context).width < 360
                          ? 78
                          : 99,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: ratio.clamp(0, 1)),
                            duration: const Duration(milliseconds: 650),
                            curve: Curves.easeOutCubic,
                            builder: (_, v, _) => CircularProgressIndicator(
                              value: v,
                              strokeCap: StrokeCap.round,
                              strokeWidth: 9,
                              color: color,
                              backgroundColor: Colors.white24,
                            ),
                          ),
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.local_fire_department_rounded,
                                  color: color,
                                  size: 24,
                                ),
                                FittedBox(
                                  child: Text(
                                    '${(ratio * 100).round()}%',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(19, 15, 19, 20),
            child: Row(
              children: [
                bar(
                  'Белки',
                  (e) => e.protein,
                  g.protein,
                  const Color(0xff409f86),
                ),
                const SizedBox(width: 16),
                bar('Жиры', (e) => e.fat, g.fat, const Color(0xfff2ae54)),
                const SizedBox(width: 16),
                bar(
                  'Углеводы',
                  (e) => e.carbs,
                  g.carbs,
                  const Color(0xff9480d8),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Widget dock(DiaryController c) => SafeArea(
  top: false,
  minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
  child: Center(
    heightFactor: 1,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 480),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        boxShadow: const [
          BoxShadow(
            color: Color(0x220b443b),
            blurRadius: 28,
            offset: Offset(0, 7),
          ),
        ],
      ),
      child: Glass(
        child: NavigationBar(
          height: 66,
          elevation: 0,
          indicatorColor: mint,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          selectedIndex: c.tab,
          onDestinationSelected: c.selectTab,
          destinations: const [
            NavigationDestination(
              key: Key('tab-diary'),
              icon: Icon(Icons.restaurant_menu_rounded),
              label: 'Дневник',
            ),
            NavigationDestination(
              key: Key('tab-history'),
              icon: Icon(Icons.calendar_month_rounded),
              label: 'История',
            ),
            NavigationDestination(
              key: Key('tab-stats'),
              icon: Icon(Icons.equalizer_rounded),
              label: 'Статистика',
            ),
          ],
        ),
      ),
    ),
  ),
);
