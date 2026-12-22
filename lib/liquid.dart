part of 'ui.dart';

const mint = Color(0xffcbfa79);
const ink = Color(0xff103d39);
const green = Color(0xff006857);

ThemeData diaryTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: green,
    brightness: brightness,
    primary: dark ? const Color(0xff81f4d0) : green,
    onPrimary: dark ? const Color(0xff00382e) : Colors.white,
    onSurface: dark ? const Color(0xffedf9f6) : const Color(0xff112f32),
    onSurfaceVariant: dark ? const Color(0xffb3cac8) : const Color(0xff486160),
    surface: dark ? const Color(0xff15292c) : const Color(0xfff6fbf9),
    secondaryContainer: dark
        ? const Color(0xff2a504e)
        : const Color(0xffd0efe7),
    onSecondaryContainer: dark ? const Color(0xffdefff3) : ink,
  );
  final edge = dark ? const Color(0x33d3fff6) : const Color(0xdbffffff);
  final fill = dark ? const Color(0xbf203b3e) : const Color(0xc9ffffff);
  final field = OutlineInputBorder(
    borderRadius: BorderRadius.circular(18),
    borderSide: BorderSide(color: scheme.onSurface.withValues(alpha: .14)),
  );
  final theme = ThemeData(useMaterial3: true, colorScheme: scheme);
  return theme.copyWith(
    scaffoldBackgroundColor: Colors.transparent,
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: scheme.onSurface,
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      titleTextStyle: theme.textTheme.titleLarge?.copyWith(
        fontSize: 20,
        color: scheme.onSurface,
        fontWeight: FontWeight.w700,
        letterSpacing: -.55,
      ),
    ),
    cardTheme: CardThemeData(
      color: fill,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: edge),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: fill,
      border: field,
      enabledBorder: field,
      focusedBorder: field.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 1.75),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 17, vertical: 17),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          letterSpacing: -.15,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        backgroundColor: fill,
        minimumSize: const Size(0, 48),
        side: BorderSide(color: scheme.primary.withValues(alpha: .28)),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: fill,
        selectedBackgroundColor: scheme.primary,
        selectedForegroundColor: scheme.onPrimary,
        side: BorderSide(color: scheme.primary.withValues(alpha: .17)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: scheme.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 5,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: edge),
      ),
    ),
    // Full-screen pickers use their own Scaffold, outside LiquidPage.
    datePickerTheme: DatePickerThemeData(
      rangePickerBackgroundColor: scheme.surface,
    ),
  );
}

/// One opaque, static layer per route keeps previous screens out of slide transitions.
class LiquidPage extends StatelessWidget {
  final Widget child;
  const LiquidPage({super.key, required this.child});
  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: Theme.of(context).brightness == Brightness.dark
        ? SystemUiOverlayStyle.light
        : SystemUiOverlayStyle.dark,
    child: Stack(
      fit: StackFit.expand,
      children: [
        const RepaintBoundary(child: _PageBackground()),
        child,
      ],
    ),
  );
}

// The background has no detail at pixel scale. Bake its four soft gradients
// into one small opaque texture and reuse it across scroll frames.
class _PageBackground extends StatefulWidget {
  const _PageBackground();
  @override
  State<_PageBackground> createState() => _PageBackgroundState();
}

class _PageBackgroundState extends State<_PageBackground> {
  ui.Image? _image;
  (int, int, bool)? _config;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    if (size.isEmpty) return const SizedBox.shrink();
    final scale = 384 / size.longestSide;
    final w = math.max(1, (size.width * scale).round()),
        h = math.max(1, (size.height * scale).round());
    final config = (w, h, dark);
    if (config != _config) {
      final recorder = ui.PictureRecorder();
      _Aurora(dark).paint(Canvas(recorder), Size(w.toDouble(), h.toDouble()));
      final picture = recorder.endRecording();
      final image = picture.toImageSync(w, h);
      picture.dispose();
      _image?.dispose();
      _image = image;
      _config = config;
    }
    return RawImage(
      image: _image,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.low,
    );
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }
}

class _Aurora {
  const _Aurora(this.dark);
  final bool dark;
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawColor(
      dark ? const Color(0xff0a171e) : const Color(0xffedf5f5),
      BlendMode.src,
    );
    final paint = Paint();
    void glow(double x, double y, double radius, Color color) {
      final center = Offset(size.width * x, size.height * y);
      paint.shader = RadialGradient(colors: [color, color.withValues(alpha: 0)])
          .createShader(
            Rect.fromCircle(center: center, radius: size.longestSide * radius),
          );
      canvas.drawRect(rect, paint);
    }

    glow(
      .08,
      .02,
      .56,
      dark ? const Color(0xff124944) : const Color(0xffb2efdd),
    );
    glow(1, .35, .47, dark ? const Color(0xff173955) : const Color(0xffc7e4ff));
    glow(
      .10,
      .74,
      .36,
      dark ? const Color(0xff272337) : const Color(0xfffbe9da),
    );
    glow(
      .85,
      1.02,
      .46,
      dark ? const Color(0xff0b403d) : const Color(0xffbdeee2),
    );
  }
}

/// Static glass for lists and fields. Only the floating controls sample pixels behind them.
class LiquidPanel extends StatelessWidget {
  const LiquidPanel({super.key, required this.child, this.radius = 24});
  final Widget child;
  final double radius;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final opaque = MediaQuery.highContrastOf(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: dark ? const Color(0x36d5fdf9) : const Color(0xfaffffff),
          width: 1.1,
        ),
        color: opaque ? colors.surface : null,
        gradient: opaque
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? const [Color(0xe0314a50), Color(0xc21b3137)]
                    : const [Color(0xfaffffff), Color(0x99ffffff)],
              ),
        boxShadow: Theme.of(context).platform == TargetPlatform.iOS
            ? const [BoxShadow(color: Color(0x0900342e), offset: Offset(0, 2))]
            : const [
                BoxShadow(
                  color: Color(0x0c00342e),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );
  }
}

class DiaryMark extends StatelessWidget {
  const DiaryMark({super.key});
  @override
  Widget build(BuildContext context) => const CustomPaint(
    painter: _Tide(),
    child: SizedBox.square(
      dimension: 86,
      child: Icon(Icons.spa_rounded, size: 54, color: mint),
    ),
  );
}
