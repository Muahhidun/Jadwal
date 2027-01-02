import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:jadwal/data/app_state.dart';
import 'package:jadwal/main.dart';
import 'package:jadwal/prayer/city.dart';
import 'package:jadwal/prayer/schedule.dart';
import 'package:jadwal/prayer/schedule_service.dart';
import 'package:jadwal/screens/home.dart';
import 'package:jadwal/screens/city_picker.dart';
import 'package:jadwal/screens/location_change_prompt.dart';
import 'package:jadwal/services/background_city_service.dart';

const _gps = MethodChannel('flutter.baseflow.com/geolocator');
const _widgets = MethodChannel('kz.dauam/widgets');
const _backgroundCity = MethodChannel('kz.dauam/background_city');

class _CountingSchedule extends ScheduleService {
  _CountingSchedule(super.prefs, {required super.now});

  int reads = 0;

  @override
  DayTimes? timesFor(City city, DateTime date) {
    reads++;
    return super.timesFor(city, date);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const oldCity = City('Екібастұз', '51.7298', '75.3266');
  late City astana;
  late DateTime now;

  setUpAll(() async {
    astana = await CityRepository.nearest(51.133333, 71.433333);
    expect(astana.displayName('ru'), 'Астана');
  });

  Future<({AppState app, _CountingSchedule schedule})> start(
    WidgetTester tester,
  ) async {
    now = DateTime(2026, 7, 4, 12, 0, 5);
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({
      'onboardingDone': true,
      'pagesDiscoveryV1Seen': true,
      'lang': 'ru',
    });
    final app = await AppState.load()
      ..setCity(oldCity);
    final schedule = _CountingSchedule(
      await SharedPreferences.getInstance(),
      now: () => now,
    );
    for (final (city, next) in [(oldCity, 800), (astana, 810)]) {
      schedule.preload(city, now.year, {
        for (var day = 4; day < 20; day++)
          '2026-07-${day.toString().padLeft(2, '0')}': [
            300,
            420,
            next,
            1020,
            1140,
            1260,
          ],
      });
    }
    await tester.pumpWidget(JadwalApp(state: app, schedule: schedule));
    await tester.pump();
    return (app: app, schedule: schedule);
  }

  Future<void> settleTransition(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
  }

  Future<void> resume(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
  }

  tearDown(() {
    messenger.setMockMethodCallHandler(_gps, null);
    messenger.setMockMethodCallHandler(_widgets, null);
    messenger.setMockMethodCallHandler(_backgroundCity, null);
    BackgroundCityService.status.value = (
      enabled: false,
      authorized: false,
      available: false,
    );
  });

  testWidgets('settled schedule and calendar skip second-only refreshes', (
    tester,
  ) async {
    final state = await start(tester);
    now = now.add(const Duration(seconds: 1));
    final homeReads = state.schedule.reads;
    await tester.pump(const Duration(seconds: 1));
    expect(state.schedule.reads, greaterThan(homeReads));

    final home = tester.state(find.byType(HomeScreen)) as dynamic;
    home.swipeProgress = 1.0;
    await tester.pump();
    expect(
      find.byKey(state.app.navigationGuide.target('prayer-times')),
      findsOneWidget,
    );
    final dayReads = state.schedule.reads;
    now = now.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    expect(state.schedule.reads, dayReads);

    home.swipeProgress = 2.0;
    await tester.pump();
    expect(
      find.byKey(state.app.navigationGuide.target('calendar')),
      findsOneWidget,
    );
    final calendarReads = state.schedule.reads;
    now = now.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 5));
    expect(state.schedule.reads, calendarReads);

    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(state.schedule.reads, greaterThan(calendarReads));
  });

  testWidgets(
    'background city is opt-in and manual selection turns it off',
    (tester) async {
      var enabled = false;
      final explicitChanges = <bool>[];
      messenger.setMockMethodCallHandler(_backgroundCity, (call) async {
        if (call.method == 'setEnabled') {
          enabled = call.arguments as bool;
          explicitChanges.add(enabled);
        }
        return {'enabled': enabled, 'authorized': false, 'available': true};
      });
      final state = await start(tester);
      final context = tester.element(find.byType(HomeScreen));
      unawaited(CityPicker.open(context));
      await settleTransition(tester);
      final toggle = find.descendant(
        of: find.byKey(const ValueKey('background-city-switch')),
        matching: find.byType(CupertinoSwitch),
      );
      expect(tester.widget<CupertinoSwitch>(toggle).value, isFalse);
      expect(explicitChanges, isEmpty);
      tester.widget<CupertinoSwitch>(toggle).onChanged!(true);
      await settleTransition(tester);
      expect(tester.widget<CupertinoSwitch>(toggle).value, isTrue);
      expect(find.text('Разрешить в настройках iOS'), findsOneWidget);
      final city = find.text('Астана').last;
      await tester.ensureVisible(city);
      await tester.pump();
      await tester.tap(city);
      await settleTransition(tester);
      expect(explicitChanges, [true, false]);
      expect(state.app.city.displayName('ru'), 'Астана');
      expect(find.byType(CityPicker), findsNothing);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    'resume rejects stale GPS and defers a fresh city under a route',
    (tester) async {
      var positionRequests = 0;
      final oldRequest = Completer<Map<String, Object>>();
      Map<String, Object> fix(City city, DateTime timestamp) => {
        'latitude': city.lat,
        'longitude': city.lng,
        'timestamp': timestamp.millisecondsSinceEpoch,
        'accuracy': 100.0,
      };
      messenger.setMockMethodCallHandler(_gps, (call) async {
        switch (call.method) {
          case 'isLocationServiceEnabled':
            return true;
          case 'checkPermission':
            return 2;
          case 'getCurrentPosition':
            positionRequests++;
            if (positionRequests == 1) return oldRequest.future;
            final at = DateTime.now();
            return fix(
              astana,
              positionRequests == 2
                  ? at.subtract(const Duration(minutes: 50))
                  : at,
            );
          default:
            throw StateError('Unexpected location method ${call.method}');
        }
      });
      final snapshots = <Map<String, dynamic>>[];
      final firstSave = Completer<void>();
      messenger.setMockMethodCallHandler(_widgets, (call) async {
        if (call.method == 'saveSnapshot') {
          snapshots.add(
            jsonDecode(call.arguments as String) as Map<String, dynamic>,
          );
          if (snapshots.length == 1) await firstSave.future;
        }
        return null;
      });

      final state = await start(tester);
      expect(positionRequests, 1);
      final navigator = Navigator.of(tester.element(find.byType(HomeScreen)));
      unawaited(
        navigator.push<void>(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Читалка')),
          ),
        ),
      );
      await settleTransition(tester);
      await resume(tester);
      expect(positionRequests, 2);
      oldRequest.complete(fix(astana, DateTime.now()));
      await tester.pump();
      expect(
        find.byType(LocationChangePrompt, skipOffstage: false),
        findsNothing,
      );
      expect(state.app.city.name, oldCity.name);

      await tester.pump(const Duration(seconds: 25));
      await tester.pump();
      expect(positionRequests, 3);
      expect(
        find.byType(LocationChangePrompt, skipOffstage: false),
        findsNothing,
      );
      navigator.pop();
      await settleTransition(tester);
      final prompt = find.byType(LocationChangePrompt);
      expect(prompt, findsOneWidget);
      expect(
        tester.widget<LocationChangePrompt>(prompt).detectedCity.name,
        astana.name,
      );
      tester.widget<LocationChangePrompt>(prompt).onUpdate();
      await settleTransition(tester);

      expect(state.app.city.name, astana.name);
      expect(snapshots, hasLength(1));
      firstSave.complete();
      await tester.pump();
      await tester.pump();
      expect(snapshots.last['city'], 'Астана');
      final dhuhr = (snapshots.last['prayers'] as List).firstWhere(
        (prayer) => prayer['id'] == 'dhuhr',
      );
      expect(dhuhr['time'], '13:30');
    },
  );
}
