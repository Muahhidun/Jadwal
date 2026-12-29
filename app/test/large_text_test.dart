import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jadwal/data/adhkar.dart';
import 'package:jadwal/data/app_state.dart';
import 'package:jadwal/main.dart';
import 'package:jadwal/prayer/city.dart';
import 'package:jadwal/prayer/schedule_service.dart';
import 'package:jadwal/screens/about_screen.dart';
import 'package:jadwal/screens/celebration.dart';
import 'package:jadwal/screens/city_picker.dart';
import 'package:jadwal/screens/feature_tour.dart';
import 'package:jadwal/screens/features_guide.dart';
import 'package:jadwal/screens/home.dart';
import 'package:jadwal/screens/language_picker.dart';
import 'package:jadwal/screens/location_change_prompt.dart';
import 'package:jadwal/screens/onboarding.dart';
import 'package:jadwal/screens/reader.dart';
import 'package:jadwal/screens/reader_palette.dart';
import 'package:jadwal/screens/reminders.dart';
import 'package:jadwal/screens/settings_shell.dart';
import 'package:jadwal/screens/sounds_screen.dart';
import 'package:jadwal/theme/text_scale.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Системный размер шрифта не должен ломать ни один экран: первый отзыв после
/// публикации — обрезанный таймер на iPhone с увеличенным текстом.
/// SHOTS=1 дополнительно пишет снимки в tmp/large_text/.
final shots = Platform.environment['SHOTS'] == '1';

const phones = {
  'se': Size(320, 568),
  'se3': Size(375, 667),
  'mini': Size(375, 812),
  'max': Size(430, 932),
};

// Размер текста в самом Дауам. Шрифт телефона при этом всегда максимальный
// (310%, «Универсальный доступ») — на интерфейс он влиять не должен.
const scales = kTextScales;

final screens = <String, Widget Function(String lang)>{
  'about': (_) => const AboutScreen(),
  'privacy': (_) => const PrivacyScreen(),
  'sounds': (_) => const SoundsScreen(),
  'reminders': (_) => const RemindersScreen(),
  'reminder-guide': (_) => const ReminderGuideScreen(),
  'prayers': (_) => const PrayerRemindersScreen(),
  'worship': (_) => const WorshipRemindersScreen(),
  'custom': (_) => const CustomRemindersScreen(),
  'editor': (_) => const ReminderEditorScreen(),
  'detail-fajr': (_) => const ReminderDetailScreen(configId: 'fajr'),
  'detail-morning': (_) => const ReminderDetailScreen(configId: 'morning'),
  'clock': (_) => const ClockChoiceScreen(hour: 21, minute: 5),
  'prayer-choice': (_) => const PrayerChoiceScreen(selected: 2),
  'features': (_) => const FeaturesGuideScreen(),
  'tour': (_) => const FeatureTourScreen(),
  'city': (_) => const CityPicker(),
  'text-size': (_) => const TextSizeScreen(),
  'language': (_) => const LanguagePicker(),
  'appearance': (_) => const AppearancePicker(),
  'reader': (_) => const ReaderScreen(collectionId: 'morning'),
  for (var i = 0; i < 3; i++)
    'celebration$i': (_) =>
        CelebrationScreen(collectionId: 'morning', quoteIndex: i),
  'reader-look': (lang) => Builder(
    builder: (context) => Align(
      alignment: Alignment.bottomCenter,
      child: Material(
        color: ReaderPalette.options.first.bg,
        child: ReaderPalettePicker(
          current: ReaderPalette.options.first,
          selectedId: ReaderPalette.options.first.id,
          lang: lang,
          onSelected: (_) {},
        ),
      ),
    ),
  ),
  'location': (lang) => Builder(
    builder: (context) => Align(
      alignment: Alignment.bottomCenter,
      child: LocationChangePrompt(
        currentCity: kDefaultCity,
        detectedCity: kMajorCities[1],
        lang: lang,
        palette: dauamSettingsPalette(context),
        accent: dauamSettingsAccent(context),
        onKeepCurrent: () {},
        onUpdate: () {},
      ),
    ),
  ),
};

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 24; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<AppState> start(
  WidgetTester t,
  Size size,
  double scale, {
  String lang = 'ru',
  bool onboarded = true,
  bool guide = false,
  bool bold = false,
  DateTime? now,
}) async {
  // Пятница: все окна и дела, самый плотный вариант главного экрана.
  final at = now ?? DateTime(2026, 11, 13, 15, 52);
  t.view.physicalSize = size * 2;
  t.view.devicePixelRatio = 2;
  t.view.padding = size.height > 600
      ? const FakeViewPadding(top: 118, bottom: 68)
      : const FakeViewPadding(top: 40);
  t.platformDispatcher.textScaleFactorTestValue = 3.1;
  t.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(boldText: bold);
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  final done = 'done:${AppState.dayKey(DateTime.now())}';
  SharedPreferences.setMockInitialValues({
    if (onboarded) 'onboardingDone': true,
    if (!guide) 'pagesDiscoveryV1Seen': true,
    'contextHint:v1:reader-palette': true,
    'contextHint:v1:appearance': true,
    'lang': lang,
    'textScale': scale,
    'homeScene': 'medina',
    if (onboarded) done: ['morning', 'kahf'],
  });
  final app = await AppState.load();
  if (onboarded) {
    app.addReminder(
      ReminderConfig(
        id: 'mosque',
        title: 'Пятничный намаз в мечети с семьёй',
        prayer: 2,
        offsetMin: -30,
        anchor: 'prayer',
      ),
    );
  }
  final schedule = ScheduleService(
    await SharedPreferences.getInstance(),
    now: () => at,
  );
  for (final (year, month) in [(2026, 11), (2026, 12), (2027, 1)]) {
    schedule.preload(kDefaultCity, year, {
      for (var d = 1; d <= 31; d++)
        '$year-${month.toString().padLeft(2, '0')}-${d.toString().padLeft(2, '0')}':
            [390, 490, 735, 845, 965, 1060],
    });
  }
  await t.runAsync(AdhkarRepository.load);
  await t.pumpWidget(JadwalApp(state: app, schedule: schedule));
  await settle(t);
  return app;
}

Future<void> check(WidgetTester t, String name) async {
  if (shots) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await t.pump();
    await expectLater(
      find.byType(JadwalApp),
      matchesGoldenFile('../tmp/large_text/$name.png'),
    );
  }
}

/// Выполняет [body], собирая ошибки вёрстки вместо падения на первой.
Future<void> collect(
  WidgetTester t,
  List<String> problems,
  String name,
  Future<void> Function() body,
) async {
  final old = FlutterError.onError;
  FlutterError.onError = (d) =>
      problems.add('$name: ${d.exceptionAsString().split('\n').first}');
  try {
    await body();
  } finally {
    FlutterError.onError = old;
  }
}

void main() {
  setUpAll(() async {
    for (final font in {
      'Manrope': 'assets/fonts/Manrope.ttf',
      'Inter': 'assets/fonts/Inter.ttf',
      'Literata': 'assets/fonts/Literata.ttf',
      'Amiri': 'assets/fonts/Amiri-Regular.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
      'packages/cupertino_icons/CupertinoIcons':
          'packages/cupertino_icons/assets/CupertinoIcons.ttf',
    }.entries) {
      await (FontLoader(font.key)..addFont(rootBundle.load(font.value))).load();
    }
  });

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockStreamHandler(
          const EventChannel('hemanthraj/flutter_compass'),
          MockStreamHandler.inline(onListen: (_, _) {}),
        );
  });

  testWidgets('цифры таймера помещаются в свои ячейки при 310%', (t) async {
    await start(t, phones['max']!, 1.5, bold: true);
    final digit = find.text('8').hitTestable().evaluate().isNotEmpty
        ? find.text('8')
        : find.text('3');
    final text = t.renderObject<RenderParagraph>(
      find.descendant(of: digit.first, matching: find.byType(RichText)),
    );
    final cell = t.getSize(
      find.ancestor(of: digit.first, matching: find.byType(ClipRect)).first,
    );
    expect(text.textScaler, TextScaler.noScaling);
    // Строка шрифта выше самой цифры; рамка — 1.12 размера, цифра — 0.73.
    expect(text.text.style!.fontSize! * 1.12, closeTo(cell.height, .01));
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('крупный заголовок не ложится на подпись таймера', (t) async {
    for (final phone in phones.values) {
      for (final (lang, sub, caption) in [
        ('ru', 'после Асра · до захода солнца', 'ДО МАГРИБА'),
        ('kz', 'Екінтіден кейін · күн батқанға дейін', 'АҚШАМҒА ДЕЙІН'),
      ]) {
        await start(t, phone, 1.5, lang: lang);
        expect(
          t.getRect(find.text(sub)).bottom,
          lessThanOrEqualTo(t.getRect(find.text(caption)).top),
          reason: '$phone $lang',
        );
        await t.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets('текст зикра растёт до 150%, интерфейс — до 130%', (t) async {
    await start(t, phones['max']!, 1.5);
    final nav = t.state<NavigatorState>(find.byType(Navigator).first);
    nav.push(
      MaterialPageRoute<void>(
        builder: (_) => const ReaderScreen(collectionId: 'morning'),
      ),
    );
    await settle(t);
    double scaleOf(Finder f) =>
        MediaQuery.textScalerOf(t.element(f)).scale(10) / 10;
    expect(scaleOf(find.byKey(const ValueKey('reader-next-action'))), 1.3);
    expect(
      scaleOf(
        find
            .descendant(
              of: find.byType(ReadingTextScale),
              matching: find.byType(Text),
            )
            .first,
      ),
      1.5,
    );
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('поиск города виден над клавиатурой на iPhone SE', (t) async {
    final problems = <String>[];
    await collect(t, problems, 'typing', () async {
      await start(t, phones['se']!, 1, onboarded: false);
      final state = t.state(find.byType(OnboardingScreen)) as dynamic;
      // ignore: invalid_use_of_protected_member
      state.setState(() => state.step = 1);
      await settle(t);
      t.view.viewInsets = const FakeViewPadding(bottom: 2 * 260);
      await settle(t);
      await check(t, 'typing');
      expect(find.text('Астана').hitTestable(), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
    expect(problems.toSet(), isEmpty);
  });

  for (final phone in phones.entries) {
    for (final scale in scales) {
      for (final lang in ['ru', 'kz']) {
        final tag = '${phone.key}-$scale-$lang';
        testWidgets('главный экран и страницы $tag', (t) async {
          final problems = <String>[];
          await collect(t, problems, 'home', () async {
            await start(t, phone.value, scale, lang: lang);
            for (final page in [0.0, 1.0, 2.0, -1.0]) {
              (t.state(find.byType(HomeScreen)) as dynamic).swipeProgress =
                  page;
              await settle(t);
              await check(t, 'home${page.toInt()}-$tag');
            }
            await t.pumpWidget(const SizedBox());
          });
          expect(problems.toSet(), isEmpty);
        });

        testWidgets('онбординг $tag', (t) async {
          final problems = <String>[];
          await collect(t, problems, 'onboarding', () async {
            await start(t, phone.value, scale, lang: lang, onboarded: false);
            await check(t, 'onb0-$tag');
            final state = t.state(find.byType(OnboardingScreen)) as dynamic;
            for (final step in [1, 2, 3]) {
              // ignore: invalid_use_of_protected_member
              state.setState(() => state.step = step);
              await settle(t);
              await check(t, 'onb$step-$tag');
            }
            await t.pumpWidget(const SizedBox());
          });
          expect(problems.toSet(), isEmpty);
        });

        testWidgets('остальные экраны $tag', (t) async {
          final problems = <String>[];
          await start(t, phone.value, scale, lang: lang);
          for (final screen in screens.entries) {
            await collect(t, problems, screen.key, () async {
              final nav = t.state<NavigatorState>(find.byType(Navigator).first);
              nav.push(
                MaterialPageRoute<void>(
                  builder: (_) => Material(
                    color: const Color(0xFF10151F),
                    child: screen.value(lang),
                  ),
                ),
              );
              await settle(t);
              await check(t, '${screen.key}-$tag');
              nav.popUntil((r) => r.isFirst);
              await settle(t);
            });
          }
          await collect(t, problems, 'close', () async {
            await t.pumpWidget(const SizedBox());
          });
          expect(problems.toSet(), isEmpty);
        });
      }
    }
  }
}
