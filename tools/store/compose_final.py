"""Итоговые карточки сторов — вариант A «Небо» (RU/KZ, App Store и Google Play).

Первые три карточки — одно небо (день → закат → ночь), фон перетекает между ними.
Снимки экранов: app/tmp/store/raw2 (ru) и raw2kz (kz) из capture_v2_test.dart.
"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
import compose_v2 as c
from PIL import Image, ImageDraw

ROOT = '/Users/Dom/Джадуаль'
OUT = f'{ROOT}/store/screenshots'

TEXT = {
    'ru': {
        'day': ('Небо меняется\nвместе с намазом', 'Рассвет, день, закат и ночь — как за окном'),
        'sunset': ('Магриб —\nна закате', 'Вечерние зикры зовут, когда приходит их время'),
        'night': ('Иша —\nпод звёздами', 'Время до следующей молитвы всегда перед глазами'),
        'deeds': ('Дела дня\nпривязаны к намазу', 'Зикры, аль-Кахф и ваши напоминания — вовремя'),
        'travel': ('Едете —\nгород меняется сам', 'Включите автосмену, и время намаза обновится на iPhone и Apple Watch'),
        'zikr': ('Зикры уже\nвнутри', 'Арабский текст, транскрипция и источник'),
        'calendar': ('Тетрадь\nпостоянства', 'Видно, в какие дни дела выполнены'),
        'themes': ('Выберите\nсвой вид', 'Мекка, Медина и другие мечети'),
    },
    'kz': {
        'day': ('Аспан намазбен\nбірге өзгереді', 'Таң, күндіз, кеш және түн — терезедегідей'),
        'sunset': ('Ақшам —\nкүн батқанда', 'Кешкі зікір уақыты келгенде шақырады'),
        'night': ('Құптан —\nжұлдыздар астында', 'Келесі намазға дейінгі уақыт әрдайым көз алдыңызда'),
        'deeds': ('Күн істері\nнамазға байланған', 'Зікір, Кәһф сүресі және өз еске салғыштарыңыз — уақытылы'),
        'travel': ('Жолда қала\nөзі ауысады', 'Автоауыстыруды қоссаңыз, намаз уақыты iPhone мен Apple Watch-та жаңарады'),
        'zikr': ('Зікірлер\nқосымшаның ішінде', 'Араб мәтіні, транскрипция және дереккөзі'),
        'calendar': ('Тұрақтылық\nдәптері', 'Істер қай күні орындалғаны көрінеді'),
        'themes': ('Өз көрінісіңізді\nтаңдаңыз', 'Мекке, Мәдина және басқа мешіттер'),
    },
}

SKY = [('day', 'home-mecca-day'), ('sunset', 'home-mecca-sunset'), ('night', 'home-mecca-night')]
REST = [('deeds', 'today-night'), ('zikr', 'reader-dark'), ('calendar', 'calendar-day'),
        ('themes', 'home-medina-night')]


def balanced(dr, text, f, maxw):
    """Перенос ровными строками: без одинокого слова в конце."""
    lines = c.wrap(dr, text, f, maxw=maxw)
    if len(lines) < 2:
        return lines
    n, lo = len(lines), maxw * 0.4
    while lo < maxw:
        t = c.wrap(dr, text, f, maxw=lo)
        if len(t) <= n and all(dr.textlength(x, font=f) <= maxw for x in t):
            return t
        lo += maxw * 0.01
    return lines


def stars_around(img, n, seed, area, clear):
    """Звёзды, но не под текстом: clear — прямоугольники, где их быть не должно."""
    import random
    rnd = random.Random(seed)
    d = ImageDraw.Draw(img, 'RGBA')
    for _ in range(n):
        x, y = rnd.uniform(area[0], area[2]), rnd.uniform(area[1], area[3])
        rad, a = rnd.choice([1.5, 2, 2.5, 3.5]), rnd.randint(60, 180)
        if any(x0 <= x <= x1 and y0 <= y <= y1 for x0, y0, x1, y1 in clear):
            continue
        d.ellipse([x - rad, y - rad, x + rad, y + rad], fill=(255, 255, 255, a))


def travel(card, raw, w, top, h, pw):
    """Тот же телефон, что на остальных карточках, плюс часы и маршрут."""
    p = c.phone(Image.open(f'{raw}/travel-home.png').convert('RGB'), pw)
    px = (w - p.size[0]) // 2
    c.drop(card, p, px, top)
    # маршрут под строкой с городом
    f = c.font(c.INTER, w * 0.038, 'SemiBold')
    d = ImageDraw.Draw(card)
    a, b = 'Алматы', 'Астана'
    wa, wb = d.textlength(a, font=f), d.textlength(b, font=f)
    pad, arrow, ph = int(w * 0.05), int(w * 0.15), int(w * 0.088)
    pill = Image.new('RGBA', (int(wa + wb + arrow + 2 * pad), ph), (0, 0, 0, 0))
    q = ImageDraw.Draw(pill)
    q.rounded_rectangle([0, 0, pill.size[0] - 1, ph - 1], ph // 2, fill=(38, 44, 78, 255), outline=(232, 205, 140, 255), width=3)
    q.text((pad, ph / 2), a, font=f, fill=(190, 198, 215), anchor='lm')
    q.text((pad + wa + arrow, ph / 2), b, font=f, fill=(255, 255, 255), anchor='lm')
    x0, x1, y, k = pad + wa + arrow * 0.24, pad + wa + arrow * 0.76, ph / 2, w * 0.011
    q.line([x0, y, x1, y], fill=(232, 205, 140), width=5)
    q.line([x1 - k, y - k, x1, y, x1 - k, y + k], fill=(232, 205, 140), width=5, joint='curve')
    c.drop(card, pill, (w - pill.size[0]) // 2, top + int(h * 0.047), blur=18, alpha=90, dy=8)
    # часы у правого нижнего угла телефона
    s = Image.open(f'{raw}/travel-watch.png').convert('RGBA')
    sw = int(w * 0.32)
    s = c.rounded(s.resize((sw, int(s.size[1] * sw / s.size[0])), Image.LANCZOS), int(sw * 0.2))
    b = int(sw * 0.065)
    bw, bh = sw + 2 * b, s.size[1] + 2 * b
    body = Image.new('RGBA', (bw + b, bh), (0, 0, 0, 0))
    bd = ImageDraw.Draw(body)
    bd.rounded_rectangle([bw - b, bh * 0.26, bw + b * 0.6, bh * 0.44], b // 2, fill=(70, 76, 88, 255))
    bd.rounded_rectangle([0, 0, bw - 1, bh - 1], int(sw * 0.26), fill=(10, 12, 16, 255), outline=(90, 98, 110, 255), width=max(3, b // 5))
    body.alpha_composite(s, (b, b))
    c.drop(card, body, w - bw - int(w * 0.045), top + p.size[1] - bh + int(h * 0.012), blur=30, alpha=170, dy=20)


def build(lang, w, h, folder):
    c.W, c.H = w, h
    raw = f'{ROOT}/app/tmp/store/raw2' + ('' if lang == 'ru' else lang)
    shot = lambda n: Image.open(f'{raw}/{n}.png').convert('RGB')
    out = f'{OUT}/{folder}/{lang}'
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        if f.endswith('.png'):
            os.remove(os.path.join(out, f))
    big = c.font(c.INTER, w * 0.088, 'Bold')
    small = c.font(c.INTER, w * 0.040, 'Medium')
    # телефон: по ширине, но не выше, чем остаётся под текстом
    pw = min(int(w * 0.80), int((h * 0.70) / (2796 / 1290) / 1.0))
    top = int(h * 0.27)

    def card_text(card, key, sub_color):
        dr = ImageDraw.Draw(card)
        title, sub = TEXT[lang][key]
        y = c.text_center(dr, int(h * 0.06), title.split('\n'), big, (255, 255, 255), w=w)
        lines = balanced(dr, sub, small, w * 0.86)
        c.text_center(dr, y + 20, lines, small, sub_color, w=w)

    n = len(SKY)
    sky = c.hgrad(w * n, h, [(0, (92, 150, 214)), (0.33, (150, 170, 200)), (0.5, (236, 150, 92)),
                              (0.66, (120, 70, 96)), (0.85, (34, 36, 70)), (1, (18, 20, 44))]).convert('RGBA')
    stars_around(sky, 260, 3, (w * 1.8, 0, w * n, h * 0.6),
                 [(w * i, h * 0.05, w * (i + 1), h * 0.225) for i in range(n)])
    k = 1
    for i, (key, s) in enumerate(SKY):
        card = sky.crop((i * w, 0, (i + 1) * w, h)).copy()
        card_text(card, key, (255, 245, 225))
        p = c.phone(shot(s), pw)
        c.drop(card, p, (w - p.size[0]) // 2, top)
        card.convert('RGB').save(f'{out}/{k:02d}-{key}.png', optimize=True)
        k += 1
    # автосмена города есть только на iPhone
    rest = REST[:1] + [('travel', None)] + REST[1:] if folder.startswith('ios') else REST
    for j, (key, s) in enumerate(rest):
        card = c.vgrad(w, h, (22, 26, 52), (12, 14, 30)).convert('RGBA')
        stars_around(card, 150, 10 + j, (0, 0, w, h * 0.6), [(0, h * 0.05, w, h * 0.225)])
        card_text(card, key, (232, 205, 140))
        if s is None:
            travel(card, raw, w, top, h, pw)
        else:
            p = c.phone(shot(s), pw)
            c.drop(card, p, (w - p.size[0]) // 2, top)
        card.convert('RGB').save(f'{out}/{k:02d}-{key}.png', optimize=True)
        k += 1


def sheet(folder, lang):
    d = f'{OUT}/{folder}/{lang}'
    fs = sorted(f for f in os.listdir(d) if f.endswith('.png'))
    ims = [Image.open(f'{d}/{f}').convert('RGB') for f in fs]
    th = 717
    ims = [im.resize((int(im.size[0] * th / im.size[1]), th)) for im in ims]
    s = Image.new('RGB', (sum(i.size[0] + 8 for i in ims), th), 'white')
    x = 0
    for im in ims:
        s.paste(im, (x, 0))
        x += im.size[0] + 8
    os.makedirs(f'{OUT}/_preview', exist_ok=True)
    s.save(f'{OUT}/_preview/{folder}-{lang}.png')


if __name__ == '__main__':
    for lang in ('ru', 'kz'):
        build(lang, 1320, 2868, 'ios-6.9')
        build(lang, 1080, 2160, 'google-play')
        sheet('ios-6.9', lang)
        sheet('google-play', lang)
    print('ok')
