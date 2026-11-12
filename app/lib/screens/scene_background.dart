import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../prayer/schedule.dart';
import '../prayer/city.dart';
import '../theme/home_scene.dart';
import '../theme/tokens.dart';

/// Динамическое «живое небо», привязанное к реальному времени суток
/// (через времена молитв города): солнце/луна плавно идут по дуге, цвета неба
/// перетекают ночь→рассвет→день→закат→ночь, на горизонте силуэт города-мечети,
/// ниже — город, который ночью оживает (окна, фонари). Цвет текста на главном
/// экране подстраивается под яркость неба (см. [skyForeground]).
class SceneBackground extends StatefulWidget {
  const SceneBackground({
    super.key,
    required this.progress,
    required this.screenHeight,
    required this.times,
    required this.nowSec,
    required this.city,
    required this.variant,
  });

  final double progress; // 0 — главный (небо), 1 — «день» (город внизу)
  final double screenHeight;
  final DayTimes times;
  final int nowSec;
  final City city;
  final HomeScene variant;

  @override
  State<SceneBackground> createState() => _SceneBackgroundState();
}

/// Верхняя часть общей вертикальной сцены. Нижний цвет намеренно совпадает
/// с самым верхним цветом главного неба: при свайпе два полноэкранных слоя
/// встречаются без отдельной линии или цветового скачка.
class QiblaSceneBackground extends StatelessWidget {
  const QiblaSceneBackground({
    super.key,
    required this.progress,
    required this.screenHeight,
    required this.times,
    required this.nowSec,
  });

  final double progress;
  final double screenHeight;
  final DayTimes times;
  final int nowSec;

  @override
  Widget build(BuildContext context) {
    final sky = _skyAt(times, nowSec ~/ 60);
    final deep = Color.lerp(sky.top, const Color(0xFF07101B), 0.78)!;
    final middle = Color.lerp(deep, sky.top, 0.46)!;

    return Positioned(
      left: 0,
      right: 0,
      top: -screenHeight * (1 + progress),
      // Небольшой физический нахлёст исключает субпиксельную щель во время
      // интерактивного жеста. Слой рисуется после главного неба, поэтому эти
      // четыре пикселя принадлежат верхней странице и не дают линии на стыке.
      height: screenHeight + (progress < 0 ? 4 : 0),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [deep, middle, sky.top],
            stops: const [0.0, 0.58, 1.0],
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0.62, -0.22),
              radius: 1.15,
              colors: [sky.bottom.withValues(alpha: 0.14), Colors.transparent],
            ),
          ),
        ),
      ),
    );
  }
}

class _SceneBackgroundState extends State<SceneBackground>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _introController;
  late Animation<double> _introAnimation;
  double _startX = 0;
  double _startY = 0;
  double _len = 80;
  // Фото-тема загружается одна — только выбранная: четыре декодированных
  // кадра сразу, а не двенадцать, чтобы не тратить память телефона.
  Map<String, ui.Image> _photo = const {};
  HomeScene? _photoFor;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _introAnimation = CurvedAnimation(
      parent: _introController,
      curve: Curves.easeOutCubic,
    );
    if (widget.nowSec % 24 == 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startShootingStar();
      });
    }
    _loadPhoto(widget.variant);
    _introController.forward(from: 0.0);
  }

  Future<ui.Image> _loadImage(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    return frame.image;
  }

  Future<void> _loadPhoto(HomeScene variant) async {
    if (!variant.isPhoto) return;
    try {
      final slots = variant.photoSlots;
      final images = await Future.wait([
        for (final slot in slots) _loadImage(variant.photoAsset(slot)),
      ]);
      if (!mounted || widget.variant != variant) return;
      setState(() {
        _photo = {for (final (i, slot) in slots.indexed) slot: images[i]};
        _photoFor = variant;
      });
    } catch (e) {
      debugPrint('Error loading theme artwork: $e');
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _introController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SceneBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.nowSec != oldWidget.nowSec && widget.nowSec % 24 == 0) {
      _startShootingStar();
    }
    if (widget.city.name != oldWidget.city.name ||
        widget.times.date != oldWidget.times.date ||
        widget.variant != oldWidget.variant) {
      _introController.forward(from: 0.0);
    }
    if (widget.variant != oldWidget.variant) _loadPhoto(widget.variant);
  }

  void _startShootingStar() {
    if (!mounted) return;
    final r = Random(widget.nowSec);
    final width = MediaQuery.of(context).size.width;
    final horizon = widget.screenHeight;
    _startX = width * (0.15 + r.nextDouble() * 0.55);
    _startY = horizon * (0.05 + r.nextDouble() * 0.25);
    _len = 60.0 + r.nextDouble() * 40.0;
    _controller.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    // Вся двухэкранная сцена едет за пальцем 1:1 — как вертикальная лента.
    // Мекку намеренно не замедляем отдельно: при классическом параллаксе она
    // задерживалась и оказывалась под карточками экрана «дня».
    final dy = -widget.progress * widget.screenHeight;
    return Positioned(
      left: 0,
      right: 0,
      top: dy,
      height: widget.screenHeight * 2,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: Listenable.merge([_controller, _introAnimation]),
                builder: (context, _) {
                  return CustomPaint(
                    painter: _ScenePainter(
                      times: widget.times,
                      nowSec: widget.nowSec,
                      shootingStarVal: _controller.value,
                      startX: _startX,
                      startY: _startY,
                      len: _len,
                      photoImages: _photoFor == widget.variant
                          ? _photo
                          : const {},
                      introVal: _introAnimation.value,
                      progress: widget.progress,
                      variant: widget.variant,
                    ),
                    size: Size.infinite,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Модель неба: цвета и «дневность» по времени ──────────────────────────────

class _SkyKey {
  final int min;
  final Color top, bottom;
  final double day; // 0 ночь … 1 полдень (для яркости/текста)
  const _SkyKey(this.min, this.top, this.bottom, this.day);
}

/// Ключевые кадры неба по времени дня, привязанные к молитвам города.
List<_SkyKey> _skyKeys(DayTimes t) {
  final fajr = t.times[Prayer.fajr]!;
  final sun = t.times[Prayer.sunrise]!;
  final dhuhr = t.times[Prayer.dhuhr]!;
  final asr = t.times[Prayer.asr]!;
  final magh = t.times[Prayer.maghrib]!;
  final isha = t.times[Prayer.isha]!;
  return [
    _SkyKey(0, const Color(0xFF090D1C), const Color(0xFF10182C), 0),
    _SkyKey(fajr, const Color(0xFF161A34), const Color(0xFF3A2E50), 0.06),
    _SkyKey(
      (fajr + sun) ~/ 2,
      const Color(0xFF2A3560),
      const Color(0xFF9A6E7A),
      0.18,
    ),
    _SkyKey(sun, const Color(0xFF4E74B4), const Color(0xFFE7B078), 0.4),
    _SkyKey(dhuhr, const Color(0xFF4F93D8), const Color(0xFFCFE3F2), 1.0),
    _SkyKey(asr, const Color(0xFF5A93CE), const Color(0xFFD8E0EA), 0.85),
    _SkyKey(magh - 30, const Color(0xFF3A5590), const Color(0xFFE8A768), 0.45),
    _SkyKey(magh, const Color(0xFF2A3568), const Color(0xFFDB7A50), 0.28),
    _SkyKey(isha, const Color(0xFF0E1428), const Color(0xFF1E2038), 0.05),
    _SkyKey(1440, const Color(0xFF090D1C), const Color(0xFF10182C), 0),
  ];
}

class _Sky {
  final Color top, bottom;
  final double day;
  const _Sky(this.top, this.bottom, this.day);
}

_Sky _skyAt(DayTimes t, int nowMin) {
  final keys = _skyKeys(t);
  _SkyKey a = keys.first, b = keys.last;
  for (var i = 0; i < keys.length - 1; i++) {
    if (nowMin >= keys[i].min && nowMin <= keys[i + 1].min) {
      a = keys[i];
      b = keys[i + 1];
      break;
    }
  }
  final span = (b.min - a.min);
  final x = span == 0 ? 0.0 : (nowMin - a.min) / span;
  return _Sky(
    Color.lerp(a.top, b.top, x)!,
    Color.lerp(a.bottom, b.bottom, x)!,
    a.day + (b.day - a.day) * x,
  );
}

/// Нормированные доли кадров: ночь → сумерки → день. Ночной кадр полностью
/// исчезает до восхода, а не остаётся непрозрачной подложкой под дневным.
({double day, double warm, double night}) photoPhaseWeights(double daylight) {
  double smoothStep(double edge0, double edge1) {
    final x = ((daylight - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return x * x * (3 - 2 * x);
  }

  final day = smoothStep(0.32, 0.70);
  final warm = smoothStep(0.04, 0.28) * (1 - day);
  return (day: day, warm: warm, night: (1 - day - warm).clamp(0.0, 1.0));
}

/// Цвета текста/акцента для главного экрана — подстраиваются под яркость неба.
class SkyFg {
  final Color text, faint, accent;
  final List<Shadow> shadows;
  const SkyFg(this.text, this.faint, this.accent, this.shadows);
}

/// Палитра второго экрана. Она использует ту же фазу суток, что и небо,
/// но намеренно не повторяет солнце, луну и город: только свет, глубину и
/// оттенок атмосферы. Так два экрана принадлежат одной сцене без перегруза.
class DaySurfacePalette {
  const DaySurfacePalette({
    required this.colors,
    required this.isLight,
    required this.top,
    required this.middle,
    required this.bottom,
    required this.glow,
    required this.surface,
    required this.border,
    required this.dock,
    required this.dockBorder,
    required this.shadow,
  });

  final JColors colors;
  final bool isLight;
  final Color top, middle, bottom, glow;
  final Color surface, border, dock, dockBorder, shadow;
}

double _smoothStep(double edge0, double edge1, double value) {
  final x = ((value - edge0) / (edge1 - edge0)).clamp(0.0, 1.0).toDouble();
  return x * x * (3 - 2 * x);
}

/// WCAG-контраст двух непрозрачных цветов. Нижний экран использует стекло,
/// поэтому фактический фон текста сначала нужно получить через [compositeOver].
double colorContrastRatio(Color foreground, Color background) {
  final a = foreground.computeLuminance();
  final b = background.computeLuminance();
  return (max(a, b) + 0.05) / (min(a, b) + 0.05);
}

/// Результат наложения полупрозрачного [foreground] на [background].
Color compositeOver(Color foreground, Color background) {
  final alpha = foreground.a;
  return Color.from(
    alpha: 1,
    red: foreground.r * alpha + background.r * (1 - alpha),
    green: foreground.g * alpha + background.g * (1 - alpha),
    blue: foreground.b * alpha + background.b * (1 - alpha),
  );
}

double _minimumContrast(Color color, Iterable<Color> backgrounds) => backgrounds
    .map((background) => colorContrastRatio(color, background))
    .reduce(min);

Color _ensureContrast(
  Color color,
  Color endpoint,
  Iterable<Color> backgrounds, {
  double minimum = 4.5,
}) {
  if (_minimumContrast(color, backgrounds) >= minimum) return color;

  var low = 0.0;
  var high = 1.0;
  for (var i = 0; i < 14; i++) {
    final t = (low + high) / 2;
    final candidate = Color.lerp(color, endpoint, t)!;
    if (_minimumContrast(candidate, backgrounds) >= minimum) {
      high = t;
    } else {
      low = t;
    }
  }
  return Color.lerp(color, endpoint, high)!;
}

/// Целевые контрасты текста на стекле: основной и вторичный — сильно выше
/// минимума WCAG 4.5:1: на рассвете экран часто тусклый (автояркость), и запас
/// нужен, чтобы текст не выглядел «серым на сером».
const double _bodyContrast = 10.0;
const double _faintContrast = 7.0;

/// Лучший достижимый контраст ([endpoint] — самый тёмный/светлый текст) на
/// фоне [backgrounds] с наложенным [layer] должен быть не ниже порога. Если
/// ниже, двигаем стекло к [anchor] (непрозрачному полюсу) минимально нужным
/// шагом. Слой, который уже достаточно контрастен, возвращается без изменений.
Color _strengthenLayer(
  Color layer,
  Color anchor,
  List<Color> backgrounds,
  Color endpoint, {
  double target = 11.0,
}) {
  double score(Color candidate) => _minimumContrast(endpoint, [
    for (final background in backgrounds) compositeOver(candidate, background),
  ]);
  if (score(layer) >= target) return layer;

  var low = 0.0;
  var high = 1.0;
  for (var i = 0; i < 14; i++) {
    final t = (low + high) / 2;
    if (score(Color.lerp(layer, anchor, t)!) >= target) {
      high = t;
    } else {
      low = t;
    }
  }
  return Color.lerp(layer, anchor, high)!;
}

DaySurfacePalette daySurfacePalette(DayTimes t, int nowSec) {
  final sky = _skyAt(t, nowSec ~/ 60);
  final fajrSec = t.times[Prayer.fajr]! * 60;
  final sunriseSec = t.times[Prayer.sunrise]! * 60;
  final maghribSec = t.times[Prayer.maghrib]! * 60;
  final ishaSec = t.times[Prayer.isha]! * 60;

  // Небо начинает краснеть заранее, но это не повод заранее смешивать
  // светлую поверхность с тёмно-серой темой. Именно такая смесь делала весь
  // нижний экран мутным за 20–30 минут до Магриба. До самого Магриба держим
  // чистую светлую основу; затем плавно переходим в ночную к Иша. На рассвете
  // выполняем обратный переход от Фаджра до восхода.
  final double nightBlend;
  if (nowSec < fajrSec) {
    nightBlend = 1;
  } else if (nowSec < sunriseSec) {
    final dawnProgress = (nowSec - fajrSec) / (sunriseSec - fajrSec);
    nightBlend = 1 - _smoothStep(0, 1, dawnProgress);
  } else if (nowSec < maghribSec) {
    nightBlend = 0;
  } else if (nowSec < ishaSec) {
    final duskProgress = (nowSec - maghribSec) / (ishaSec - maghribSec);
    nightBlend = _smoothStep(0, 1, duskProgress);
  } else {
    nightBlend = 1;
  }
  // Поверхности следуют за рассветом с самого его начала. Прежний порог
  // 0.18 делал карточки уже белыми, когда фон ещё был сумрачно-серым.
  final surfaceBlend = _smoothStep(0.0, 0.58, nightBlend);

  final lightTop = Color.lerp(const Color(0xFFDDE8ED), sky.bottom, 0.38)!;
  final lightMiddle = Color.lerp(const Color(0xFFCAD8DE), sky.top, 0.16)!;
  final lightBottom = Color.lerp(lightMiddle, const Color(0xFFB8C9C8), 0.64)!;

  final darkTop = Color.lerp(const Color(0xFF172235), sky.bottom, 0.30)!;
  final darkMiddle = Color.lerp(const Color(0xFF101B24), sky.top, 0.18)!;
  final darkBottom = Color.lerp(darkMiddle, const Color(0xFF061112), 0.78)!;

  const lightColors = JColors(
    bg: Color(0xFFD7E2E4),
    ink: Color(0xFF1E2830),
    sub: Color(0xFF34434C),
    faint: Color(0xFF3D4B54),
    hair: Color(0xFFB6C1C4),
    gold: Color(0xFF855B0B),
    green: Color(0xFF4F7460),
    gdim: Color(0xFFD8E4DC),
    red: Color(0xFF9E4B43),
    card: Color(0xFFF7F4EC),
    btnbg: Color(0xFF1E2830),
    btnink: Color(0xFFF7F4EC),
  );
  const darkColors = JColors(
    bg: Color(0xFF0D171D),
    ink: Color(0xFFF1EFE7),
    sub: Color(0xFFD3D9D5),
    faint: Color(0xFFB1BCB7),
    hair: Color(0xFF35423F),
    gold: Color(0xFFE0AE4A),
    green: Color(0xFF678A74),
    gdim: Color(0xFF26362E),
    red: Color(0xFFB45B52),
    card: Color(0xFF172127),
    btnbg: Color(0xFFF1EFE7),
    btnink: Color(0xFF10191E),
  );

  final top = Color.lerp(lightTop, darkTop, nightBlend)!;
  final middle = Color.lerp(lightMiddle, darkMiddle, nightBlend)!;
  final bottom = Color.lerp(lightBottom, darkBottom, nightBlend)!;

  // За полчаса до Магриба фон уже заметно темнеет, но прежнее стекло всё ещё
  // пропускало его примерно на 30%. На серо-синем результате вторичный текст
  // и календарь падали до 1.5–2.4:1. В сумерках делаем карточку плотнее, при
  // этом сама атмосферная смена цвета остаётся плавной.
  final twilightReadability =
      _smoothStep(0.24, 0.50, nightBlend) *
      (1 - _smoothStep(0.66, 0.84, nightBlend));
  final baseSurface = Color.lerp(
    const Color(0xB8FFFFFF),
    const Color(0xA6172228),
    surfaceBlend,
  )!;
  final softSurface = baseSurface.withValues(
    alpha: (baseSurface.a + 0.18 * twilightReadability).clamp(0.0, 1.0),
  );
  List<Color> over(Color layer, Iterable<Color> backgrounds) => [
    for (final background in backgrounds) compositeOver(layer, background),
  ];

  // Не интерполируем светлый и тёмный текст через средне-серый: именно эта
  // промежуточная смесь теряла читаемость. Выбираем полярность по худшему из
  // трёх участков градиента.
  const darkEndpoint = Color(0xFF05090C);
  const lightEndpoint = Color(0xFFFCFAF4);
  final softBackgrounds = over(softSurface, [top, middle, bottom]);
  final darkScore = _minimumContrast(darkEndpoint, softBackgrounds);
  final lightScore = _minimumContrast(lightEndpoint, softBackgrounds);
  final useDarkText = darkScore >= lightScore;
  final baseColors = useDarkText ? lightColors : darkColors;
  final endpoint = useDarkText ? darkEndpoint : lightEndpoint;

  // На рассвете и в сумерках серо-розовое небо под полупрозрачным стеклом даёт
  // подложку среднего тона: и тёмный, и светлый текст там упираются примерно в
  // 4.3–4.5:1, что на телефоне читается как «серое на сером». Если лучший
  // возможный контраст ниже порога, делаем стекло плотнее и сдвигаем его к
  // светлому/тёмному полюсу ровно настолько, насколько нужно. Днём и ночью
  // условие не срабатывает, и палитра остаётся прежней.
  final surfaceAnchor = useDarkText
      ? const Color(0xFFFAF7EF)
      : const Color(0xFF111B21);
  final surface = _strengthenLayer(
    softSurface,
    surfaceAnchor,
    [top, middle, bottom],
    endpoint,
  );
  final cardBackgrounds = over(surface, [top, middle, bottom]);

  final softDock = Color.lerp(
    const Color(0xC7F8F7F2),
    const Color(0xB518232A),
    surfaceBlend,
  )!;
  // На панели цвет текста отдельно не подтягивается, поэтому запас выше.
  final dock = _strengthenLayer(softDock, surfaceAnchor, [
    middle,
    bottom,
  ], endpoint, target: 16);

  final colors = JColors(
    bg: baseColors.bg,
    ink: _ensureContrast(
      baseColors.ink,
      endpoint,
      cardBackgrounds,
      minimum: _bodyContrast,
    ),
    sub: _ensureContrast(
      baseColors.sub,
      endpoint,
      cardBackgrounds,
      minimum: _bodyContrast,
    ),
    faint: _ensureContrast(
      baseColors.faint,
      endpoint,
      cardBackgrounds,
      minimum: _faintContrast,
    ),
    hair: _ensureContrast(
      baseColors.hair,
      endpoint,
      cardBackgrounds,
      minimum: 3,
    ),
    gold: _ensureContrast(
      baseColors.gold,
      endpoint,
      cardBackgrounds,
      minimum: _faintContrast,
    ),
    green: baseColors.green,
    gdim: baseColors.gdim,
    red: baseColors.red,
    card: baseColors.card,
    btnbg: baseColors.btnbg,
    btnink: baseColors.btnink,
  );
  final isLight = useDarkText;

  return DaySurfacePalette(
    colors: colors,
    isLight: isLight,
    top: top,
    middle: middle,
    bottom: bottom,
    glow: sky.bottom,
    surface: surface,
    border: Color.lerp(
      const Color(0x8AFFFFFF),
      const Color(0x1FFFFFFF),
      surfaceBlend,
    )!,
    dock: dock,
    dockBorder: Color.lerp(
      const Color(0xA8FFFFFF),
      const Color(0x2BFFFFFF),
      surfaceBlend,
    )!,
    shadow: Color.lerp(
      const Color(0x200D1B22),
      const Color(0x33000000),
      surfaceBlend,
    )!,
  );
}

/// Днём — тёмный текст, ночью — светлый. Без бледных промежуточных цветов:
/// на пёстром небе (закат/рассвет) они нечитаемы. Вместо этого — жёсткий
/// выбор день/ночь + мягкая контрастная тень, сильнее всего в переходные фазы.
SkyFg skyForeground(DayTimes t, int nowSec) {
  final sky = _skyAt(t, nowSec ~/ 60);

  // Вычисляем примерный цвет неба позади текста (верхняя треть экрана)
  final textBgColor = Color.lerp(sky.top, sky.bottom, 0.25)!;

  const darkText = Color(0xFF1B2230);
  const lightText = Color(0xFFF2EFE6);

  double contrastRatio(Color foreground, Color background) {
    final a = foreground.computeLuminance();
    final b = background.computeLuminance();
    return (max(a, b) + 0.05) / (min(a, b) + 0.05);
  }

  // Старый фиксированный порог 0.43 ошибочно считал полуденное голубое небо
  // «тёмным» и оставлял белую ночную палитру. Выбираем тот вариант, который
  // реально даёт больший контраст на текущем небе.
  final useDarkText =
      contrastRatio(darkText, textBgColor) >=
      contrastRatio(lightText, textBgColor);

  // Тени полностью убираем по запросу пользователя
  const shadows = <Shadow>[];

  return useDarkText
      ? SkyFg(
          darkText,
          const Color(0xFF34445A),
          const Color(0xFF7A540B),
          shadows,
        )
      : SkyFg(
          lightText,
          const Color(0xFFC9CDC2),
          const Color(0xFFE2B85E),
          shadows,
        );
}

// ── Художник сцены ───────────────────────────────────────────────────────────

class _ScenePainter extends CustomPainter {
  _ScenePainter({
    required this.times,
    required this.nowSec,
    required this.shootingStarVal,
    required this.startX,
    required this.startY,
    required this.len,
    required this.introVal,
    required this.progress,
    required this.variant,
    this.photoImages = const {},
  });
  final DayTimes times;
  final int nowSec;
  final double shootingStarVal;
  final double startX;
  final double startY;
  final double len;
  final double introVal;
  final double progress;
  final HomeScene variant;

  /// Кадры фото-темы по времени суток: sunrise / day / sunset / night.
  final Map<String, ui.Image> photoImages;

  @override
  void paint(Canvas canvas, Size size) {
    final W = size.width, H = size.height;
    final horizon = H * 0.5; // низ главного экрана / линия горизонта
    final nowMin = nowSec ~/ 60;

    // Вычисляем времена молитв для определения фаз дня и ночи
    final sun = times.times[Prayer.sunrise]!;
    final dhuhr = times.times[Prayer.dhuhr]!;
    final magh = times.times[Prayer.maghrib]!;
    final isDay = nowMin >= sun && nowMin <= magh;

    // Intro-анимация выполняется только при первом создании сцены и реальной
    // смене города/дня. Стабильные ключи в HomeScreen не дают ей повториться
    // после обычного перехода на экран Киблы и обратно.
    final startMin = isDay ? sun : magh;
    final startSky = _skyAt(times, startMin);
    final targetSky = _skyAt(times, nowMin);
    final skyTop = Color.lerp(startSky.top, targetSky.top, introVal)!;
    final skyBottom = Color.lerp(startSky.bottom, targetSky.bottom, introVal)!;
    final skyDay = startSky.day + (targetSky.day - startSky.day) * introVal;
    final night = (1 - skyDay * 2).clamp(0.0, 1.0); // 1 глубокая ночь … 0 день
    final sky = _Sky(skyTop, skyBottom, skyDay);
    final daySurface = daySurfacePalette(times, nowSec);

    // Небо и нижний экран — один непрерывный градиент на всю высоту сцены.
    // Отдельные прямоугольники раньше давали заметный горизонтальный стык
    // после свайпа, особенно на светлом дневном небе.
    final sceneRect = Rect.fromLTRB(0, 0, W, H);
    canvas.drawRect(
      sceneRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            skyTop,
            skyBottom,
            daySurface.top,
            daySurface.middle,
            daySurface.bottom,
          ],
          stops: const [0.0, 0.43, 0.53, 0.72, 1.0],
        ).createShader(sceneRect),
    );

    // Звёзды и падающая звезда — ночью
    if (night > 0.15) {
      _stars(canvas, W, horizon, night);
      _shootingStar(canvas, night);
    }

    // 2. Координаты солнца/луны (расчет целевых значений)
    double targetFracX, targetAlt; // targetAlt: 0 у горизонта … 1 зенит
    if (isDay) {
      if (nowMin <= dhuhr) {
        final f = (nowMin - sun) / max(1, dhuhr - sun);
        targetFracX = 0.12 + f * 0.38;
        targetAlt = f;
      } else {
        final f = (nowMin - dhuhr) / max(1, magh - dhuhr);
        targetFracX = 0.5 + f * 0.38;
        targetAlt = 1.0 - f;
      }
    } else {
      final total = (1440 - magh) + sun;
      final nm = nowMin >= magh ? nowMin - magh : nowMin + (1440 - magh);
      final f = nm / max(1, total);
      targetFracX = 0.12 + f * 0.76;
      targetAlt = sin(f * pi);
    }

    // 3. Интерполяция координат (восхождение солнца/луны от горизонта по дуге)
    // Анимируем координаты от старта (горизонт: 0.12, 0.0) до цели
    final fracX = 0.12 + (targetFracX - 0.12) * introVal;
    final alt = 0.0 + (targetAlt - 0.0) * introVal;

    final cx = W * fracX;
    final cy = horizon * 0.92 - alt * horizon * 0.78;

    // Затемнение к низу — читаемость карточек «дня»
    final scrim = Rect.fromLTRB(0, horizon, W, H);
    canvas.drawRect(
      scrim,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: daySurface.isLight
              ? [const Color(0x00FFFFFF), const Color(0x12FFFFFF)]
              : [const Color(0x00061112), const Color(0x52061112)],
        ).createShader(scrim),
    );

    // Солнце / луна по дуге
    _celestial(canvas, cx, cy, horizon, isDay);

    // Художественный горизонт выбирается отдельно от геолокации пользователя.
    switch (variant) {
      case HomeScene.mecca ||
          HomeScene.medina ||
          HomeScene.astana ||
          HomeScene.steppe:
        _photoScene(canvas, W, horizon, sky, morning: nowMin < dhuhr);
      case HomeScene.minimal:
        _minimalHorizon(canvas, W, horizon, sky, night);
    }
  }

  void _stars(Canvas canvas, double W, double horizon, double night) {
    final rnd = Random(7);
    final p = Paint()..color = Colors.white;
    for (var i = 0; i < 90; i++) {
      final x = rnd.nextDouble() * W;
      final y = rnd.nextDouble() * horizon * 0.85;
      final tw = 0.4 + 0.6 * (0.5 + 0.5 * sin((nowSec / 3 + i) * 0.7));
      p.color = Colors.white.withValues(
        alpha: (0.15 + rnd.nextDouble() * 0.5) * night * tw,
      );
      canvas.drawCircle(Offset(x, y), rnd.nextDouble() * 1.2 + 0.4, p);
    }
  }

  void _shootingStar(Canvas canvas, double night) {
    if (shootingStarVal <= 0.0 || shootingStarVal >= 1.0) return;

    final prog = shootingStarVal;
    final dx = startX + prog * 120.0;
    final dy = startY + prog * 60.0;
    final a = (1.0 - prog) * night;
    if (a <= 0) return;

    final head = Offset(dx, dy);
    final tail = Offset(dx - len * 0.7, dy - len * 0.35);

    final paint = Paint()
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..shader = ui.Gradient.linear(head, tail, [
        Colors.white.withValues(alpha: a),
        Colors.white.withValues(alpha: 0.0),
      ]);

    canvas.drawLine(head, tail, paint);
  }

  void _celestial(
    Canvas canvas,
    double cx,
    double cy,
    double horizon,
    bool isDay,
  ) {
    if (isDay) {
      // солнце с мягким свечением
      final glow = Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFFFFF3C8).withValues(alpha: 0.85),
                const Color(0xFFFFE29A).withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: Offset(cx, cy), radius: horizon * 0.19),
            );
      canvas.drawCircle(Offset(cx, cy), horizon * 0.19, glow);
      canvas.drawCircle(
        Offset(cx, cy),
        horizon * 0.048,
        Paint()..color = const Color(0xFFFFF0C0),
      );
    } else {
      final glow = Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFFE9E2C2).withValues(alpha: 0.35),
                const Color(0xFFE9E2C2).withValues(alpha: 0.0),
              ],
            ).createShader(
              Rect.fromCircle(center: Offset(cx, cy), radius: horizon * 0.13),
            );
      canvas.drawCircle(Offset(cx, cy), horizon * 0.13, glow);
      // На 20% меньше прежнего: луна не спорит с таймером за внимание.
      final r = horizon * 0.042;
      final path1 = Path()
        ..addOval(Rect.fromCircle(center: Offset(cx, cy), radius: r));
      final path2 = Path()
        ..addOval(
          Rect.fromCircle(
            center: Offset(cx + r * 0.55, cy - r * 0.25),
            radius: r,
          ),
        );
      final crescent = Path.combine(PathOperation.difference, path1, path2);
      canvas.drawPath(crescent, Paint()..color = const Color(0xFFDCCB8E));
    }
  }

  /// Фото-тема: кадры владельца на восход, день, закат и ночь. Как у Мекки,
  /// один ракурс — плавно меняется только свет. Днём — дневной кадр, в
  /// сумерках — восход (утром) или закат (вечером), после Иша — ночной.
  /// Если у темы нет своего кадра сумерек, берём дневной с тёплым светом.
  void _photoScene(
    Canvas canvas,
    double width,
    double horizon,
    _Sky sky, {
    required bool morning,
  }) {
    final day = photoImages['day'];
    if (day == null) return;
    final nightImage = photoImages['night'] ?? day;
    final warm = photoImages[morning ? 'sunrise' : 'sunset'];

    // Все фото-темы продолжаются под краем главного экрана. При коротком
    // медленном свайпе пользователь видит этот запас, а не ровный обрез фото.
    final dstWidth = width * variant.photoZoom;
    final dstHeight = dstWidth * day.height / day.width;
    final photoBleed = horizon * 0.045;
    final dest = Rect.fromLTWH(
      (width - dstWidth) / 2,
      horizon - dstHeight,
      dstWidth,
      dstHeight + photoBleed,
    );
    Rect src(ui.Image image) =>
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());

    double smoothStep(double edge0, double edge1, double value) {
      final x = ((value - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
      return x * x * (3 - 2 * x);
    }

    // Те же пороги, что у Мекки: смена света идёт вместе с небом.
    final weights = photoPhaseWeights(sky.day);

    void drawFrame(ui.Image image, Paint framePaint) =>
        canvas.drawImageRect(image, src(image), dest, framePaint);

    void drawFrames() {
      // Суммируем premultiplied RGBA внутри отдельного прозрачного слоя.
      // Последовательный srcOver оставлял ночной силуэт (и зелёную подсветку)
      // под полупрозрачными утренним/дневным кадрами, создавая тёмную обводку.
      void blendFrame(ui.Image image, double weight, {Color? tint}) {
        if (weight <= 0) return;
        final framePaint = Paint()
          ..isAntiAlias = true
          ..filterQuality = FilterQuality.high
          ..blendMode = BlendMode.plus
          ..color = Colors.white.withValues(alpha: weight);
        if (tint != null) {
          framePaint.colorFilter = ColorFilter.mode(tint, BlendMode.modulate);
        }
        drawFrame(image, framePaint);
      }

      blendFrame(nightImage, weights.night);
      blendFrame(
        warm ?? day,
        weights.warm,
        tint: warm == null
            ? (morning ? const Color(0xFFFFD2B0) : const Color(0xFFFFB592))
            : null,
      );
      blendFrame(day, weights.day);
    }

    final photoOpacity = 1 - smoothStep(0.45, 0.75, progress);
    canvas.saveLayer(
      dest,
      Paint()..color = Colors.white.withValues(alpha: photoOpacity),
    );
    drawFrames();
    // На главном экране (до horizon) изображение остаётся непрозрачным.
    // Уже за его краем последние пиксели плавно уходят в общий фон сцены.
    final fadeStart = dstHeight / dest.height;
    canvas.drawRect(
      dest,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Colors.white,
            Colors.white,
            Colors.transparent,
            Colors.transparent,
          ],
          // Последние несколько пикселей прозрачны полностью: у границы
          // saveLayer иначе остаётся тёмная субпиксельная черта.
          stops: [0.0, fadeStart, 1 - 5 / dest.height, 1.0],
        ).createShader(dest),
    );
    // Не создаём отдельную полосу ПОД пейзажем: она давала тёмный, затем
    // светлый градиент на полусвайпе. Сама земля растворяется в общем фоне
    // на большей части высоты изображения.
    final dissolve = smoothStep(0.0, 0.40, progress);
    final edgeDissolve = smoothStep(0.0, 0.18, progress);
    if (dissolve > 0) {
      canvas.drawRect(
        dest,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.white,
              Colors.white,
              Colors.white.withValues(alpha: 1 - dissolve * 0.30),
              Colors.white.withValues(alpha: 1 - edgeDissolve),
              Colors.white.withValues(alpha: 1 - edgeDissolve),
            ],
            stops: const [0.0, 0.35, 0.68, 0.97, 1.0],
          ).createShader(dest),
      );
    }
    canvas.restore();
    if (photoOpacity > 0.001) {
      // Skia оставляет один светлый texel по краю offscreen-слоя даже после
      // dstIn. Здесь фото уже полностью прозрачно; восстановим точный фон.
      final palette = daySurfacePalette(times, nowSec);
      final sceneRect = Rect.fromLTRB(0, 0, width, horizon * 2);
      canvas.drawRect(
        Rect.fromLTRB(0, dest.bottom - 1, width, dest.bottom + 1),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              sky.top,
              sky.bottom,
              palette.top,
              palette.middle,
              palette.bottom,
            ],
            stops: const [0.0, 0.43, 0.53, 0.72, 1.0],
          ).createShader(sceneRect),
      );
    }
  }

  void _minimalHorizon(
    Canvas canvas,
    double width,
    double horizon,
    _Sky sky,
    double night,
  ) {
    // В минимальной теме остаются только небо и свет. Небольшая дымка
    // визуально завершает первый экран, не превращаясь в объект или город.
    final rect = Rect.fromLTRB(0, horizon * .72, width, horizon + 8);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            sky.bottom.withValues(alpha: .10 + night * .08),
            const Color(0xFF071117).withValues(alpha: .08 + night * .12),
          ],
          stops: const [0, .72, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_ScenePainter old) =>
      old.nowSec != nowSec ||
      old.times != times ||
      !identical(old.photoImages, photoImages) ||
      old.variant != variant ||
      old.introVal != introVal ||
      old.progress != progress ||
      old.shootingStarVal != shootingStarVal;
}
