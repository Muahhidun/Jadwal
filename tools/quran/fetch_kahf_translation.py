#!/usr/bin/env python3
"""Скачивает переводы суры аль-Кахф с QuranEnc.com и пишет kahf_translation.js.

Тексты НЕ правим: условие издателя — без изменений, добавлений и сокращений,
с указанием источника и номера версии. Номер версии сверять на странице
перевода (quranenc.com/en/browse/<ключ>) перед каждым выпуском.
"""
import json
import pathlib
import subprocess

OUT = pathlib.Path(__file__).parents[2] / 'app/assets/quran/kahf/kahf_translation.js'
SETS = {
    'ru': ('russian_rwwad', '1.0.1',
           'Перевод смыслов: Центр переводов «Рувад», версия 1.0.1. Источник: QuranEnc.com'),
    'kz': ('kazakh_altai', '1.0.0',
           'Мағыналар аудармасы: Халифа Алтай, 1.0.0 нұсқасы. Дереккөз: QuranEnc.com'),
}

result = {}
for lang, (key, version, credit) in SETS.items():
    url = f'https://quranenc.com/api/v1/translation/sura/{key}/18'
    # urllib сайт отклоняет (403), обычный curl принимает.
    raw = subprocess.run(['curl', '-fsS', '-m', '60', url],
                         check=True, capture_output=True).stdout
    rows = json.loads(raw)['result']
    assert [int(r['aya']) for r in rows] == list(range(1, 111)), key
    assert all(r['translation'].strip() for r in rows), key
    result[lang] = {
        'key': key, 'version': version, 'credit': credit,
        'verses': {r['aya']: r['translation'] for r in rows},
        'footnotes': {r['aya']: r['footnotes'] for r in rows if r['footnotes']},
    }

OUT.write_text(
    '// Переводы смыслов суры аль-Кахф, QuranEnc.com. Текст не изменять.\n'
    '// Создано tools/quran/fetch_kahf_translation.py\n'
    'window.KAHF_TRANSLATION = '
    + json.dumps(result, ensure_ascii=False, indent=1) + ';\n', encoding='utf-8')
print('ok', OUT.stat().st_size)
