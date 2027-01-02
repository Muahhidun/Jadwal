import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jadwal/data/app_state.dart';
import 'package:jadwal/screens/kahf_reader.dart';
import 'package:jadwal/screens/reader_palette.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('переводы аль-Кахф полные, с источником и версией', () {
    final js = File('assets/quran/kahf/kahf_translation.js').readAsStringSync();
    final data =
        jsonDecode(js.substring(js.indexOf('{'), js.lastIndexOf('}') + 1))
            as Map<String, dynamic>;

    expect(data.keys, ['ru', 'kz']);
    for (final entry in {'ru': '1.0.1', 'kz': '1.0.0'}.entries) {
      final set = data[entry.key] as Map<String, dynamic>;
      final verses = set['verses'] as Map<String, dynamic>;
      expect(verses.keys, [for (var i = 1; i <= 110; i++) '$i']);
      expect(verses.values.every((v) => '$v'.trim().isNotEmpty), isTrue);
      expect(set['version'], entry.value);
      expect(set['credit'], contains(entry.value));
      expect(set['credit'], contains('QuranEnc.com'));
    }
    // Сноска переводчика — часть текста, её нельзя терять.
    expect((data['ru'] as Map)['footnotes'], contains('9'));
  });

  test(
    'по умолчанию открывается мусхаф, выбор перевода запоминается',
    () async {
      SharedPreferences.setMockInitialValues({});
      final state = await AppState.load();
      expect(state.kahfTranslation, isFalse);
      state.kahfTranslation = true;
      expect((await AppState.load()).kahfTranslation, isTrue);
    },
  );

  for (final scale in const [1.0, 1.5]) {
    testWidgets('переключатель помещается и нажимается, текст $scale', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: Center(
                child: KahfTranslationToggle(
                  label: 'Перевод',
                  selected: false,
                  palette: ReaderPalette.options.first,
                  onTap: () => taps++,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Перевод'));
      expect(taps, 1);
      expect(tester.takeException(), isNull);
      expect(
        tester
            .getSize(find.byKey(const ValueKey('kahf-translation-toggle')))
            .height,
        greaterThanOrEqualTo(44),
      );
    });
  }
}
