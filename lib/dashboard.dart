part of 'ui.dart';

/// Static ribbons, painted within the header and app mark.
class _Tide extends CustomPainter {
  const _Tide();
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final p = Paint();
    p.shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xff143943), Color(0xff005950), Color(0xff08a890)],
      stops: [0, .59, 1],
    ).createShader(rect);
    canvas.drawRect(rect, p);
    final w = size.width, h = size.height;
    void ribbon(double start, double crest, double end, Color rim, Color glow) {
      final wave = Path()
        ..moveTo(0, h * start)
        ..cubicTo(
          w * .50,
          h * (start + .28),
          w * .52,
          h * crest,
          w * .82,
          h * (crest + .05),
        )
        ..quadraticBezierTo(w * .96, h * (crest + .05), w, h * end);
      p
        ..shader = null
        ..color = rim
        ..strokeWidth = 1
        ..style = PaintingStyle.stroke;
      canvas.drawPath(wave, p);
      wave
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close();
      p
        ..style = PaintingStyle.fill
        ..color = Colors.white
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [const Color(0x003aeac2), glow],
        ).createShader(rect);
      canvas.drawPath(wave, p);
    }

    ribbon(.72, .02, -.26, const Color(0x245fffff), const Color(0x3625cce6));
    ribbon(.84, .24, .14, const Color(0x31aaffee), const Color(0x53304c83));
    ribbon(.92, .56, .30, const Color(0x426ffff0), const Color(0x504cffbe));
    ribbon(.98, .71, .65, const Color(0x75b8ffde), const Color(0x6602656c));
  }

  @override
  bool shouldRepaint(_Tide oldDelegate) => false;
}

class _GoalRing extends CustomPainter {
  final double progress;
  final bool over;
  const _GoalRing(this.progress, this.over);
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide * .435;
    final track = Rect.fromCircle(center: center, radius: r);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = r * .23
      ..color = const Color(0x44e5fffd);
    canvas.drawCircle(center, r, p);
    if (progress <= 0) return;
    final colors = over
        ? const [Color(0xfff9f09f), Color(0xffff9a73)]
        : const [Color(0xff61f3dc), mint];
    final angle = progress * math.pi * 2;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-math.pi / 2);
    canvas.translate(-center.dx, -center.dy);
    // The paint opacity also modulates shader colours. Reset the track alpha.
    p.color = Colors.white;
    p.shader = SweepGradient(
      colors: colors,
      endAngle: angle,
    ).createShader(track);
    canvas.drawArc(track, 0, angle, false, p);
    final cap = center + Offset(math.cos(angle), math.sin(angle)) * r;
    p
      ..style = PaintingStyle.fill
      ..shader = null
      ..color = colors.last;
    canvas.drawCircle(cap, r * .116, p);
    p.color = Colors.white;
    canvas.drawCircle(cap, r * .058, p);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GoalRing oldDelegate) =>
      progress != oldDelegate.progress || over != oldDelegate.over;
}

class SummaryCard extends StatelessWidget {
  final Goals goals;
  final List<FoodEntry> items;
  const SummaryCard(this.goals, this.items, {super.key});
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    double kcal = 0, protein = 0, fat = 0, carbs = 0;
    for (final e in items) {
      kcal += e.calories;
      protein += e.protein;
      fat += e.fat;
      carbs += e.carbs;
    }
    final delta = goals.calories - kcal;
    final ratio = goals.calories > 0 ? kcal / goals.calories : 0.0;
    final over = delta < 0;
    final tone = over ? const Color(0xffffc09e) : mint;
    final compact = MediaQuery.sizeOf(context).width < 360;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    Widget macro(String label, double value, double target, Color tint) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(
                TextSpan(
                  text: formatNumber(value),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                    letterSpacing: -.6,
                  ),
                  children: [
                    TextSpan(
                      text: ' / ${formatNumber(target)} г',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: scheme.onSurfaceVariant,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 9),
            LinearProgressIndicator(
              value: target > 0 ? (value / target).clamp(0, 1) : 0,
              minHeight: 6,
              borderRadius: BorderRadius.circular(9),
              color: tint,
              backgroundColor: scheme.onSurface.withValues(alpha: .09),
            ),
          ],
        ),
      );
    }

    return LiquidPanel(
      radius: 32,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(4),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(29),
              child: CustomPaint(
                painter: const _Tide(),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: 21,
                    horizontal: compact ? 16 : 21,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              over ? 'Сверх цели' : 'Осталось',
                              style: const TextStyle(
                                color: Color(0xffdcf6ef),
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text.rich(
                                TextSpan(
                                  text: formatNumber(delta.abs()),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 48,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -2,
                                    height: 1.15,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: ' ккал',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w600,
                                        letterSpacing: -.2,
                                        color: tone,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                children: [
                                  Text(
                                    formatNumber(kcal),
                                    key: const Key('day-calories'),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    ' из ${formatNumber(goals.calories)} ккал',
                                    style: const TextStyle(
                                      color: Color(0xffdcf6ef),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox.square(
                        dimension: compact ? 86 : 107,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            RepaintBoundary(
                              child: TweenAnimationBuilder<double>(
                                duration: reduceMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 480),
                                curve: Curves.easeOutCubic,
                                tween: Tween(begin: 0, end: ratio.clamp(0, 1)),
                                builder: (_, v, _) =>
                                    CustomPaint(painter: _GoalRing(v, over)),
                              ),
                            ),
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.local_fire_department_rounded,
                                        size: 24,
                                        color: tone,
                                      ),
                                      Text(
                                        '${(ratio * 100).round()}%',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 20,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: -.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              compact ? 14 : 20,
              10,
              compact ? 14 : 20,
              20,
            ),
            child: Row(
              children: [
                macro('Белки', protein, goals.protein, const Color(0xff24b29c)),
                const SizedBox(width: 14),
                macro('Жиры', fat, goals.fat, const Color(0xffffa45e)),
                const SizedBox(width: 14),
                macro('Углеводы', carbs, goals.carbs, const Color(0xff9984eb)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GlassTabs extends StatefulWidget {
  final DiaryController controller;
  const _GlassTabs(this.controller);

  @override
  State<_GlassTabs> createState() => _GlassTabsState();
}

enum _SlideGesture { drag, hold }

class _GlassTabsState extends State<_GlassTabs> {
  _SlideGesture? _gesture;
  double? _position;

  // Units are tab centres (0, 1, 2). Keep pointer updates inside the dock.
  void _move(Offset point, Size track) {
    final outside = point.dy < -48 || point.dy > track.height + 48;
    final next = outside
        ? null
        : (point.dx / track.width * _destinations.length - .5).clamp(
            0.0,
            _destinations.length - 1.0,
          );
    if (_position == next) return;
    if (next != null &&
        next.round() != (_position?.round() ?? widget.controller.tab) &&
        !MediaQuery.disableAnimationsOf(context)) {
      HapticFeedback.selectionClick();
    }
    setState(() => _position = next);
  }

  void _start(_SlideGesture gesture, Offset point, Size track) {
    _gesture = gesture;
    _move(point, track);
  }

  void _finish(_SlideGesture gesture, {bool cancel = false}) {
    // When the long press wins the gesture arena Flutter cancels the drag.
    if (_gesture != gesture) return;
    final target = _position?.round();
    _gesture = null;
    setState(() => _position = null);
    if (!cancel && target != null && target != widget.controller.tab) {
      widget.controller.selectTab(target);
    }
  }

  static const _destinations = [
    ('diary', 'Дневник', Icons.restaurant_menu_rounded),
    ('history', 'История', Icons.calendar_month_rounded),
    ('stats', 'Статистика', Icons.equalizer_rounded),
  ];
  Widget _surface(ColorScheme scheme, bool solid) {
    final dark = scheme.brightness == Brightness.dark;
    const radius = BorderRadius.all(Radius.circular(34));
    final Widget background;
    // Keep the fast iOS path in one compositing surface. A live
    // UIVisualEffectView below Flutter controls requires an extra overlay.
    final ios = Theme.of(context).platform == TargetPlatform.iOS;
    if (ios && widget.controller.nativeGlass && !solid) {
      background = const ExcludeSemantics(
        child: IgnorePointer(child: UiKitView(viewType: 'diary/glass')),
      );
    } else {
      final base = DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          color: solid ? scheme.surface : null,
          gradient: solid
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: ios
                      ? (dark
                            ? const [
                                Color(0xfd354d50),
                                Color(0xf31b333a),
                                Color(0xfc12262a),
                              ]
                            : const [
                                Color(0xfeffffff),
                                Color(0xf0e8f8f6),
                                Color(0xfdf7fffb),
                              ])
                      : dark
                      ? const [Color(0xef293e45), Color(0xd8132428)]
                      : const [Color(0xfaffffff), Color(0xcbeffaf9)],
                ),
          border: Border.all(
            width: 1.2,
            color: dark ? const Color(0x44ffffff) : Colors.white,
          ),
        ),
      );
      // Only the material is clipped. The lens can rise above its rim.
      background = solid || ios
          ? base
          : ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                child: base,
              ),
            );
    }
    return DecoratedBox(
      key: const Key('dock-surface'),
      decoration: const BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Color(0x24053039),
            blurRadius: 26,
            offset: Offset(0, 9),
          ),
        ],
      ),
      child: background,
    );
  }

  Widget _tab(int index, double position, double lift, ColorScheme scheme) {
    final (id, label, icon) = _destinations[index];
    final selected = position.round() == index;
    final focus = (1 - (position - index).abs()).clamp(0.0, 1.0);
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        selected: widget.controller.tab == index,
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key('tab-$id'),
            borderRadius: BorderRadius.circular(30),
            onTap: () => widget.controller.selectTab(index),
            child: ExcludeSemantics(
              child: Center(
                child: Transform.scale(
                  scale: 1 + lift * (.035 + .11 * focus),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(icon, size: 22, color: color),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          textScaler: MediaQuery.textScalerOf(
                            context,
                          ).clamp(maxScaleFactor: 1.35),
                          style: TextStyle(
                            color: color,
                            fontSize: 11.5,
                            fontWeight: selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final solid =
        MediaQuery.highContrastOf(context) ||
        MediaQuery.accessibleNavigationOf(context) ||
        reduce;
    final active = _position != null;
    final position = _position ?? widget.controller.tab.toDouble();
    final count = _destinations.length;
    return LayoutBuilder(
      builder: (context, constraints) {
        const inset = 6.2;
        final track = Size(
          constraints.maxWidth - 2 * inset,
          constraints.maxHeight - 2 * inset,
        );
        // Gesture coordinates stay on the original track even as the glass expands.
        Offset local(Offset p) => p - const Offset(inset, inset);
        return Listener(
          onPointerCancel: (_) {
            final gesture = _gesture;
            if (gesture != null) _finish(gesture, cancel: true);
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onHorizontalDragStart: (d) =>
                _start(_SlideGesture.drag, local(d.localPosition), track),
            onHorizontalDragUpdate: (d) => _move(local(d.localPosition), track),
            onHorizontalDragEnd: (_) => _finish(_SlideGesture.drag),
            onHorizontalDragCancel: () =>
                _finish(_SlideGesture.drag, cancel: true),
            onLongPressStart: (d) =>
                _start(_SlideGesture.hold, local(d.localPosition), track),
            onLongPressMoveUpdate: (d) => _move(local(d.localPosition), track),
            onLongPressEnd: (d) {
              _move(local(d.localPosition), track);
              _finish(_SlideGesture.hold);
            },
            onLongPressCancel: () => _finish(_SlideGesture.hold, cancel: true),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: active && !reduce ? 1 : 0),
              duration: reduce
                  ? Duration.zero
                  : Duration(milliseconds: active ? 165 : 235),
              curve: Curves.easeOutCubic,
              child: _surface(scheme, solid),
              builder: (context, lift, material) {
                final slotWidth = track.width / count;
                final lensWidth = 1 + lift * math.min(.26, 28 / slotWidth);
                return Transform.translate(
                  offset: Offset(0, -5 * lift),
                  transformHitTests: false,
                  child: Stack(
                    fit: StackFit.expand,
                    clipBehavior: Clip.none,
                    children: [
                      Transform.scale(
                        scaleX: 1 + .045 * lift,
                        scaleY: 1 + .11 * lift,
                        child: material,
                      ),
                      Padding(
                        padding: const EdgeInsets.all(inset),
                        child: AnimatedAlign(
                          alignment: Alignment(
                            2 * position / (count - 1) - 1,
                            0,
                          ),
                          duration: reduce || active
                              ? Duration.zero
                              : const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          child: FractionallySizedBox(
                            widthFactor: 1 / count,
                            heightFactor: 1,
                            child: Transform.scale(
                              scaleX: lensWidth,
                              scaleY: 1 + .52 * lift,
                              child: _TabLens(
                                key: const Key('tab-lens'),
                                lift: lift,
                                dark: scheme.brightness == Brightness.dark,
                                solid: solid,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(inset),
                        child: Row(
                          children: [
                            for (int i = 0; i < count; i++)
                              _tab(i, position, lift, scheme),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _TabLens extends StatelessWidget {
  const _TabLens({
    super.key,
    required this.lift,
    required this.dark,
    required this.solid,
  });
  final double lift;
  final bool dark, solid;

  @override
  Widget build(BuildContext context) {
    final tint = dark ? const Color(0xff6ffbdd) : const Color(0xff008675);
    final top = dark ? const Color(0xff28564f) : const Color(0xffd5fbee);
    final bottom = dark ? const Color(0xff143b40) : const Color(0xffafeadd);
    final glass = solid ? 0.0 : lift;
    return DecoratedBox(
      key: const Key('lens-glass'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: Color.lerp(
            dark ? const Color(0x55abfddd) : const Color(0xddffffff),
            dark ? const Color(0xffa0fce3) : Colors.white,
            lift,
          )!,
          width: 1.3 + .55 * lift,
        ),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(
              top,
              dark ? const Color(0x9058c0ae) : const Color(0xc6fcfffe),
              glass,
            )!,
            Color.lerp(
              Color.lerp(top, bottom, .45),
              dark ? const Color(0x242aa88e) : const Color(0x3332d7ba),
              glass,
            )!,
            Color.lerp(
              bottom,
              dark ? const Color(0x89176660) : const Color(0x9576e4cd),
              glass,
            )!,
          ],
          stops: const [0, .45, 1],
        ),
        boxShadow: [
          BoxShadow(
            color: Color.lerp(
              const Color(0x19005551),
              const Color(0x44032929),
              lift,
            )!,
            blurRadius: 6 + 7 * lift,
            offset: Offset(0, 2 + 3 * lift),
            blurStyle: BlurStyle.outer,
          ),
          if (lift > 0)
            BoxShadow(
              color: tint.withValues(alpha: .55 * lift),
              spreadRadius: .7,
              blurStyle: BlurStyle.outer,
            ),
        ],
      ),
    );
  }
}

Widget dock(DiaryController c) => SafeArea(
  top: false,
  minimum: const EdgeInsets.fromLTRB(18, 0, 18, 12),
  child: Center(
    heightFactor: 1,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 430),
      child: SizedBox(height: 68, width: double.infinity, child: _GlassTabs(c)),
    ),
  ),
);

class _Calories extends StatelessWidget {
  final double kcal;
  const _Calories(this.kcal);
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 82),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          children: [
            Text(
              formatNumber(kcal),
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                letterSpacing: -.5,
                color: colors.primary,
              ),
            ),
            Text(
              'ккал',
              style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

class _MealTile extends StatelessWidget {
  final DiaryController controller;
  final FoodEntry entry;
  const _MealTile(this.controller, this.entry);
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final e = entry;
    final (icon, tint) = switch (e.meal) {
      'Завтрак' => (Icons.wb_sunny_outlined, const Color(0xffffe2a8)),
      'Обед' => (Icons.ramen_dining_rounded, const Color(0xffbcefd7)),
      'Ужин' => (Icons.nightlight_outlined, const Color(0xffded8ff)),
      _ => (Icons.apple_rounded, const Color(0xffffd6c9)),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: LiquidPanel(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: Key('entry-${e.id}'),
            borderRadius: BorderRadius.circular(24),
            onTap: () => foodPage(context, controller, entry: e),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: tint,
                    foregroundColor: ink,
                    child: Icon(icon, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.meal,
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          e.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Б ${formatNumber(e.protein)} · Ж ${formatNumber(e.fat)} · У ${formatNumber(e.carbs)} г',
                          style: TextStyle(
                            fontSize: 12,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _Calories(e.calories),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
