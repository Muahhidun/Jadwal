import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../data/adhkar.dart';
import '../data/adhkar_presentation.dart';
import '../data/app_state.dart';
import '../i18n/strings.dart';
import '../prayer/schedule.dart';
import '../prayer/schedule_service.dart';
import '../theme/text_scale.dart';
import '../theme/tokens.dart';
import '../theme/adaptive_layout.dart';
import '../theme/system_bars.dart';
import 'celebration.dart';
import 'contextual_hint.dart';
import '../services/live_activity_service.dart';
import '../services/zikr_speech_service.dart';
import 'reader_palette.dart';
import '../services/orientation_service.dart';
import 'zikr_reader_session.dart';

/// Чтение зикров — «книга» (README §4). Один зикр на экран, четыре локальные
/// палитры чтения и сегментированный прогресс. Никаких счётчиков нажатий.
class ReaderScreen extends StatefulWidget {
  const ReaderScreen({
    super.key,
    required this.collectionId,
    this.autoStartSpeech = false,
    this.initialIndex = 0,
  });
  final String collectionId;
  final bool autoStartSpeech;
  final int initialIndex;

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  ZikrCollection? collection;
  ZikrReaderSession? session;
  int _playbackRequest = 0;

  int get idx => session?.currentIndex ?? 0;
  bool get isSpeaking => session?.isCurrentSpeaking ?? false;
  bool get repeatConfirmed => session?.repeatConfirmed ?? false;

  @override
  void initState() {
    super.initState();
    AppOrientation.allowReading();
    LiveActivityService.activeCollection = widget.collectionId;
    ZikrSpeechService.init(
      onZikrStarted: (i, total) {
        if (mounted && session != null) {
          setState(() {
            session!.markCurrentSpeaking();
          });
        }
      },
      onReadingCompleted: () {
        if (mounted && session != null) {
          setState(session!.markPlaybackStopped);
        }
      },
    );

    LiveActivityService.init(
      nextZikrHandler: () {
        if (mounted &&
            collection != null &&
            idx < collection!.items.length - 1) {
          _goToIndex(idx + 1);
        }
      },
      prevZikrHandler: () {
        if (mounted && collection != null && idx > 0) {
          _goToIndex(idx - 1);
        }
      },
      tickZikrHandler: () {
        if (mounted && collection != null) {
          if (idx < collection!.items.length - 1) {
            _goToIndex(idx + 1);
          } else {
            _finish();
          }
        }
      },
    );

    AdhkarRepository.load().then((all) {
      if (mounted) {
        final col = all[widget.collectionId];
        setState(() {
          collection = col;
          if (col != null && col.items.isNotEmpty) {
            session = ZikrReaderSession(itemCount: col.items.length);
            final initialIndex = widget.initialIndex.clamp(
              0,
              col.items.length - 1,
            );
            if (initialIndex > 0) session!.select(initialIndex);
          }
        });
        _syncZikrLiveActivity();
        if (ZikrSpeechService.enabled &&
            widget.autoStartSpeech &&
            col != null &&
            col.items.isNotEmpty) {
          _playCurrent(col);
        }
      }
    });
  }

  Future<void> _playCurrent(ZikrCollection col) async {
    if (!ZikrSpeechService.enabled) return;
    final request = ++_playbackRequest;
    await ZikrSpeechService.stop();
    if (!mounted || request != _playbackRequest || session == null) return;

    final started = await ZikrSpeechService.speakZikr(
      col.items[idx],
      title: col.title(AppScope.of(context).lang),
    );
    if (!mounted || request != _playbackRequest || session == null) {
      if (started) ZikrSpeechService.stop();
      return;
    }
    setState(() {
      if (started) {
        session!.markCurrentSpeaking();
      } else {
        session!.markPlaybackStopped();
      }
    });
  }

  Future<void> _stopSpeech() async {
    final request = ++_playbackRequest;
    await ZikrSpeechService.stop();
    if (mounted && request == _playbackRequest && session != null) {
      setState(session!.markPlaybackStopped);
    }
  }

  Future<void> _toggleSpeech() async {
    final col = collection;
    if (col == null) return;
    if (isSpeaking) {
      await _stopSpeech();
    } else {
      await _playCurrent(col);
    }
  }

  Future<void> _goToIndex(int target) async {
    final currentSession = session;
    if (currentSession == null || target == currentSession.currentIndex) return;

    ++_playbackRequest;
    final stop = ZikrSpeechService.stop();
    if (mounted) {
      setState(() => currentSession.select(target));
      _syncZikrLiveActivity();
    }
    await stop;
  }

  void _syncZikrLiveActivity() async {
    final col = collection;
    if (col == null || idx >= col.items.length) return;
    final item = col.items[idx];
    final title = widget.collectionId == 'morning'
        ? 'Утренние зикры'
        : 'Вечерние зикры';
    await LiveActivityService.startZikrSession(
      collectionId: widget.collectionId,
      currentIndex: idx,
      title: title,
      counterCurrent: idx + 1,
      counterTotal: col.items.length,
      zikrArabic: item.ar,
      zikrTranslation: item.ru ?? '',
    );
  }

  @override
  void dispose() {
    AppOrientation.lockPortrait();
    ++_playbackRequest;
    ZikrSpeechService.stop();
    if (LiveActivityService.activeCollection == widget.collectionId) {
      LiveActivityService.activeCollection = null;
    }
    super.dispose();
  }

  void _finish() {
    ++_playbackRequest;
    ZikrSpeechService.stop();
    LiveActivityService.stopActivity();
    final app = AppScope.of(context);
    // Повторное чтение не создаёт новое выполнение или празднование.
    if (app.isDone(widget.collectionId)) {
      Navigator.of(context).pop();
      return;
    }
    app.markDone(widget.collectionId);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => CelebrationScreen(collectionId: widget.collectionId),
      ),
    );
  }

  void _showPalettePicker(AppState app, ReaderPalette palette) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: palette.bg,
      barrierColor: Colors.black.withValues(alpha: .45),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        side: BorderSide(color: palette.divider),
      ),
      builder: (sheetContext) => ReaderPalettePicker(
        current: palette,
        selectedId: app.readerPalette,
        lang: app.lang,
        onSelected: (selected) {
          app.readerPalette = selected.id;
          Navigator.of(sheetContext).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = S.of(app.lang);
    final palette = ReaderPalette.current(context);
    final expanded = isExpandedLayout(context);
    final col = collection;
    if (col == null) {
      return JSystemBars(
        darkIcons: !palette.isDark,
        child: Scaffold(
          backgroundColor: palette.bg,
          body: Center(child: CircularProgressIndicator(color: palette.accent)),
        ),
      );
    }
    final z = col.items[idx];
    final last = idx == col.items.length - 1;
    final schedule = ScheduleScope.of(context);
    final now = schedule.now();
    final nowMin = now.hour * 60 + now.minute;
    final t = schedule.timesFor(app.city, now);
    final endPrayer = widget.collectionId == 'morning'
        ? Prayer.sunrise
        : Prayer.maghrib;
    final title = widget.collectionId == 'morning'
        ? s.readerMorning
        : s.readerEvening;
    final timerCaption = widget.collectionId == 'morning'
        ? s.toSunrise
        : s.toMaghrib;
    final remainingMin = t == null ? 0 : t.times[endPrayer]! - nowMin;
    final remaining = DayTimes.fmtDuration(remainingMin);

    return JSystemBars(
      darkIcons: !palette.isDark,
      child: Scaffold(
        backgroundColor: palette.bg,
        body: SafeArea(
          child: AdaptiveContentPane(
            expandedMaxWidth: 880,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: SizedBox(
                    height: remainingMin > 0 ? 48 : 34,
                    child: Stack(
                      alignment: Alignment.topCenter,
                      children: [
                        Align(
                          alignment: Alignment.topLeft,
                          child: GestureDetector(
                            onTap: () {
                              ZikrSpeechService.stop();
                              LiveActivityService.stopActivity();
                              Navigator.of(context).pop();
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                Icons.close,
                                size: expanded ? 27 : 22,
                                color: palette.source,
                              ),
                            ),
                          ),
                        ),
                        Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                key: const ValueKey('reader-title'),
                                textAlign: TextAlign.center,
                                style: JType.caption(
                                  palette.accent,
                                  size: expanded ? 14 : 11,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (remainingMin > 0)
                                Text(
                                  '$timerCaption · $remaining',
                                  style: JType.ui(
                                    expanded ? 14 : 11,
                                    color: palette.source,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Align(
                          alignment: Alignment.topRight,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ContextualHint(
                                id: 'reader-palette',
                                title: app.lang == 'kz'
                                    ? 'Оқуға ыңғайлы көрініс'
                                    : 'Удобный вид для чтения',
                                message: app.lang == 'kz'
                                    ? 'Осы батырмадан фон мен мәтін өлшемін таңдаңыз. Транскрипция мен аударманы олардың тақырыптарын басып жасыруға болады.'
                                    : 'Здесь можно выбрать фон и размер текста. Транскрипцию и перевод можно свернуть нажатием на их заголовки.',
                                child: GestureDetector(
                                  key: const ValueKey('reader-palette-button'),
                                  onTap: () => _showPalettePicker(app, palette),
                                  behavior: HitTestBehavior.opaque,
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(
                                      Icons.palette_outlined,
                                      size: expanded ? 27 : 22,
                                      color: palette.source,
                                    ),
                                  ),
                                ),
                              ),
                              if (ZikrSpeechService.enabled)
                                GestureDetector(
                                  key: const ValueKey('reader-speech-toggle'),
                                  onTap: _toggleSpeech,
                                  child: Padding(
                                    padding: const EdgeInsets.all(6),
                                    child: Icon(
                                      isSpeaking
                                          ? Icons.volume_up_rounded
                                          : Icons.volume_off_rounded,
                                      size: expanded ? 27 : 22,
                                      color: isSpeaking
                                          ? palette.accent
                                          : palette.source,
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
                const SizedBox(height: 14),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Row(
                    children: [
                      for (var i = 0; i < col.items.length; i++) ...[
                        Expanded(
                          child: Container(
                            height: 3,
                            decoration: BoxDecoration(
                              color: i <= idx
                                  ? palette.accent
                                  : palette.divider,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        if (i < col.items.length - 1) const SizedBox(width: 4),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${idx + 1} ${s.of_} ${col.items.length}',
                  style: JType.ui(expanded ? 14 : 11, color: palette.source),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 28,
                      vertical: 20,
                    ),
                    child: ReadingTextScale(
                      child: _ZikrBody(
                        z: z,
                        s: s,
                        lang: app.lang,
                        palette: palette,
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  child: AdaptiveContentPane(
                    expandedMaxWidth: 760,
                    child: Column(
                      children: [
                        Stack(
                          alignment: Alignment.centerRight,
                          children: [
                            Row(
                              children: [
                                // Ровно та же левая зона, что занята кнопкой «назад»
                                // и промежутком под ней в строке ниже.
                                const SizedBox(width: 64),
                                Expanded(
                                  child: Center(
                                    child: GestureDetector(
                                      key: const ValueKey('reader-skip-action'),
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        session!.skipCurrent();
                                        if (last) {
                                          _finish();
                                        } else {
                                          _goToIndex(idx + 1);
                                        }
                                      },
                                      behavior: HitTestBehavior.opaque,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        child: Text(
                                          app.lang == 'kz'
                                              ? 'Бұл зікірді өткізу'
                                              : 'Пропустить этот зикр',
                                          textAlign: TextAlign.center,
                                          style: JType.ui(
                                            expanded ? 15 : 12,
                                            w: FontWeight.w600,
                                            color: palette.source,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: idx > 0 ? () => _goToIndex(idx - 1) : null,
                              child: Container(
                                width: expanded ? 62 : 52,
                                height: expanded ? 62 : 52,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: idx > 0
                                        ? palette.button
                                        : palette.disabled,
                                  ),
                                ),
                                child: Icon(
                                  Icons.arrow_back,
                                  size: expanded ? 24 : 20,
                                  color: idx > 0
                                      ? palette.button
                                      : palette.disabled,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _ActionButton(
                                key: const ValueKey('reader-next-action'),
                                isConfirmed: repeatConfirmed,
                                palette: palette,
                                topText: repeatConfirmed
                                    ? s.repeatConfirmTitle.replaceAll(
                                        '{n}',
                                        '${z.repeat}',
                                      )
                                    : countLabel(z.repeat, app.lang),
                                bottomText: repeatConfirmed
                                    ? s.repeatConfirmBtn
                                    : (last ? s.finishBtn : s.nextBtn),
                                onTap: () {
                                  if (z.repeat > 1 && !repeatConfirmed) {
                                    HapticFeedback.selectionClick();
                                    setState(session!.confirmRepeat);
                                    return;
                                  }
                                  session!.markCurrentRead();
                                  HapticFeedback.mediumImpact();
                                  if (last) {
                                    _finish();
                                  } else {
                                    _goToIndex(idx + 1);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ReaderPalettePicker extends StatelessWidget {
  const ReaderPalettePicker({
    super.key,
    required this.current,
    required this.selectedId,
    required this.lang,
    required this.onSelected,
  });

  final ReaderPalette current;
  final String selectedId;
  final String lang;
  final ValueChanged<ReaderPalette> onSelected;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: current.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _ReaderTextSize(current: current, lang: lang),
            const SizedBox(height: 22),
            Text(
              lang == 'kz' ? 'Оқу түстері' : 'Цвета для чтения',
              textAlign: TextAlign.center,
              style: JType.ui(18, w: FontWeight.w700, color: current.ink),
            ),
            const SizedBox(height: 6),
            Text(
              lang == 'kz'
                  ? 'Таңдау барлық зікірлерге сақталады'
                  : 'Выбор сохранится для всех зикров',
              textAlign: TextAlign.center,
              style: JType.ui(12, color: current.source),
            ),
            const SizedBox(height: 18),
            for (final palette in ReaderPalette.options) ...[
              GestureDetector(
                key: ValueKey('reader-palette-${palette.id}'),
                onTap: () => onSelected(palette),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: current.fazPlate,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: palette.id == selectedId
                          ? current.accent
                          : current.divider,
                      width: palette.id == selectedId ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: palette.bg,
                          gradient: palette.swatchGradient,
                          shape: BoxShape.circle,
                          border: Border.all(color: palette.divider),
                        ),
                        child: Text(
                          'Aa',
                          style: JType.ui(
                            13,
                            w: FontWeight.w700,
                            color: palette.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          palette.title(lang),
                          style: JType.ui(
                            14,
                            w: FontWeight.w600,
                            color: current.ink,
                          ),
                        ),
                      ),
                      if (palette.id == selectedId)
                        Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: current.accent,
                        ),
                    ],
                  ),
                ),
              ),
              if (palette != ReaderPalette.options.last)
                const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }
}

/// Тот же размер текста, что в настройках: читать мелко неудобно именно здесь.
class _ReaderTextSize extends StatelessWidget {
  const _ReaderTextSize({required this.current, required this.lang});
  final ReaderPalette current;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final kz = lang == 'kz';
    return Column(
      children: [
        Text(
          kz ? 'Мәтін өлшемі' : 'Размер текста',
          style: JType.ui(18, w: FontWeight.w700, color: current.ink),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            for (final scale in kTextScales) ...[
              if (scale != kTextScales.first) const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  button: true,
                  selected: app.textScale == scale,
                  label: textScaleTitle(scale, kz),
                  child: GestureDetector(
                    key: ValueKey('reader-text-$scale'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      app.textScale = scale;
                    },
                    child: Container(
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: current.fazPlate,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: app.textScale == scale
                              ? current.accent
                              : current.divider,
                          width: app.textScale == scale ? 1.5 : 1,
                        ),
                      ),
                      child: ExcludeSemantics(
                        child: Text(
                          'А',
                          textScaler: TextScaler.noScaling,
                          style: JType.ui(
                            16 * scale,
                            w: FontWeight.w700,
                            color: current.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Короткая метка повторов: ru «1 раз / 3 раза / 5 раз», kz «N рет».
String countLabel(int repeat, String lang) {
  if (lang == 'kz') return '$repeat рет';
  final mod100 = repeat % 100;
  final mod10 = repeat % 10;
  final String word;
  if (mod100 >= 11 && mod100 <= 14) {
    word = 'раз';
  } else if (mod10 == 1) {
    word = 'раз';
  } else if (mod10 >= 2 && mod10 <= 4) {
    word = 'раза';
  } else {
    word = 'раз';
  }
  return '$repeat $word';
}

class _ZikrBody extends StatelessWidget {
  const _ZikrBody({
    required this.z,
    required this.s,
    required this.lang,
    required this.palette,
  });
  final Zikr z;
  final S s;
  final String lang;
  final ReaderPalette palette;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final originalTranslation = z.translation(lang);
    final translation = originalTranslation == null
        ? null
        : readerTranslation(originalTranslation);
    final faz = z.faz(lang);
    final expanded = isExpandedLayout(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          z.ar,
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: JType.arabic(expanded ? 34 : 26, color: palette.arabic),
        ),
        const SizedBox(height: 14),
        // Сворачиваемые блоки: транскрипция / перевод / достоинство.
        // Кому блок не нужен — сворачивает; выбор запоминается для всех зикров.
        if (z.translit != null)
          _Section(
            title: s.translitTitle,
            palette: palette,
            open: app.showTranslit,
            onToggle: () => app.showTranslit = !app.showTranslit,
            child: Text(
              readerTranscription(z.translit!),
              textAlign: TextAlign.center,
              style: JType.reading(
                expanded ? 20 : readerTransliterationFontSize,
                color: palette.translit,
                style: FontStyle.italic,
                h: 1.65,
              ),
            ),
          ),
        if (translation != null)
          _Section(
            title: s.translationTitle,
            palette: palette,
            open: app.showTranslation,
            onToggle: () => app.showTranslation = !app.showTranslation,
            child: Text(
              translation,
              textAlign: TextAlign.center,
              style: JType.reading(expanded ? 19 : 14.5, color: palette.ink),
            ),
          ),
        if (faz != null)
          _Section(
            title: s.fazTitle,
            palette: palette,
            open: app.showFaz,
            onToggle: () => app.showFaz = !app.showFaz,
            plate: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  faz,
                  style: JType.reading(
                    expanded ? 18 : 13.5,
                    color: palette.ink,
                    h: 1.6,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  readerSource(z.source),
                  style: JType.ui(
                    expanded ? 14.5 : 11.5,
                    color: palette.source,
                  ),
                ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Center(
              child: Text(
                readerSource(z.source),
                style: JType.ui(expanded ? 14.5 : 11.5, color: palette.source),
              ),
            ),
          ),
      ],
    );
  }
}

/// Сворачиваемый блок читалки: заголовок-капс + шеврон, тап по шапке
/// открывает/закрывает. [plate] — на подложке (для «Достоинства»).
class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.palette,
    required this.open,
    required this.onToggle,
    required this.child,
    this.plate = false,
  });
  final String title;
  final ReaderPalette palette;
  final bool open;
  final VoidCallback onToggle;
  final Widget child;
  final bool plate;

  @override
  Widget build(BuildContext context) {
    final expanded = isExpandedLayout(context);
    final header = GestureDetector(
      onTap: onToggle,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: JType.caption(palette.accent, size: expanded ? 13 : 10),
            ),
            const SizedBox(width: 4),
            Icon(
              open ? Icons.expand_less : Icons.expand_more,
              size: expanded ? 20 : 16,
              color: palette.accent,
            ),
          ],
        ),
      ),
    );
    final body = AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: open
          ? Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 10),
              child: child,
            )
          : const SizedBox(width: double.infinity),
    );
    if (!plate) return Column(children: [header, body]);
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: BoxDecoration(
        color: palette.fazPlate,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(children: [header, body]),
    );
  }
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    super.key,
    required this.topText,
    required this.bottomText,
    required this.isConfirmed,
    required this.palette,
    required this.onTap,
  });
  final String topText;
  final String bottomText;
  final bool isConfirmed;
  final ReaderPalette palette;
  final VoidCallback onTap;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _offsetAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );
    _offsetAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween(
          begin: 0.0,
          end: 6.0,
        ).chain(CurveTween(curve: Curves.easeOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 6.0,
          end: -6.0,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: -6.0,
          end: 4.0,
        ).chain(CurveTween(curve: Curves.easeInOut)),
        weight: 25,
      ),
      TweenSequenceItem(
        tween: Tween(
          begin: 4.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeIn)),
        weight: 25,
      ),
    ]).animate(_controller);
  }

  @override
  void didUpdateWidget(covariant _ActionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isConfirmed && !oldWidget.isConfirmed) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final expanded = isExpandedLayout(context);
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _offsetAnimation,
        builder: (context, child) {
          return Transform.translate(
            offset: Offset(_offsetAnimation.value, 0),
            child: child,
          );
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: expanded ? 62 : 52,
          decoration: BoxDecoration(
            color: widget.isConfirmed
                ? widget.palette.accent
                : widget.palette.button,
            borderRadius: BorderRadius.circular(100),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: JType.ui(
                  expanded ? 13 : 10.5,
                  w: FontWeight.w400,
                  color: widget.palette.buttonInk.withValues(alpha: .65),
                ),
                child: Text(widget.topText),
              ),
              const SizedBox(height: 1),
              AnimatedDefaultTextStyle(
                duration: const Duration(milliseconds: 200),
                style: JType.ui(
                  expanded ? 18 : 15,
                  w: FontWeight.w700,
                  color: widget.palette.buttonInk,
                ),
                child: Text(widget.bottomText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
