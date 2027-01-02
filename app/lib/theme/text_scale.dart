import 'package:flutter/material.dart';

import '../data/app_state.dart';

/// Размер текста выбирается в самом Дауам и не зависит от размера и жирности
/// шрифта телефона (решение владельца): при крупном системном тексте цифры
/// таймера обрезались, а кнопки уходили за экран.
const kTextScales = [1.0, 1.15, 1.3, 1.5];

String textScaleTitle(double scale, bool kz) => switch (scale) {
  1.15 => kz ? 'Үлкенірек' : 'Крупнее',
  1.3 => kz ? 'Үлкен' : 'Крупный',
  1.5 => kz ? 'Өте үлкен' : 'Очень крупный',
  _ => kz ? 'Қалыпты' : 'Обычный',
};

/// Общий масштаб интерфейса. Растёт на каждом шаге, но медленнее текста
/// зикров: кнопкам и карточкам некуда увеличиваться в полтора раза. Раньше
/// «Крупный» и «Очень крупный» упирались в один предел и выглядели одинаково.
class AppTextScale extends StatelessWidget {
  const AppTextScale({super.key, required this.child});
  final Widget child;

  static const maxScale = 1.3;

  /// На самых узких экранах (iPhone SE первого поколения) при 130% слова
  /// рвутся посередине и кнопки налезают друг на друга.
  static const narrowMaxScale = 1.15;

  static double scaleFor(double textScale, double shortestSide) {
    final top = shortestSide < 360 ? narrowMaxScale : maxScale;
    final step = ((textScale - 1) / (kTextScales.last - 1)).clamp(0.0, 1.0);
    return 1 + (top - 1) * step;
  }

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(
        scaleFor(
          AppScope.of(context).textScale,
          MediaQuery.sizeOf(context).shortestSide,
        ),
      ),
      boldText: false,
    ),
    child: child,
  );
}

/// Одна строка, которая при нехватке места становится мельче, а не теряет
/// конец слова за многоточием.
class FitLine extends StatelessWidget {
  const FitLine(
    this.text, {
    super.key,
    required this.style,
    this.alignment = Alignment.centerLeft,
  });
  final String text;
  final TextStyle style;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: alignment,
    child: Text(text, maxLines: 1, style: style),
  );
}

/// Текст на несколько строк, который переносится только между словами: если
/// самое длинное слово не входит в строку, весь текст становится мельче.
class FitWords extends StatelessWidget {
  const FitWords(
    this.text, {
    super.key,
    required this.style,
    this.maxLines,
    this.alongside = '',
  });
  final String text;

  /// Подпись соседней кнопки той же ширины: обе уменьшаются одинаково
  /// (только для одной строки).
  final String alongside;
  final TextStyle style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final painter = TextPainter(
        text: TextSpan(
          text: maxLines == 1
              ? '$text\n$alongside'
              : text.split(RegExp(r'[ \n]+')).join('\n'),
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textScaler: scaler,
        textDirection: Directionality.of(context),
      )..layout();
      final fit = (box.maxWidth - 1) / painter.width;
      painter.dispose();
      return Text(
        text,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
        style: style,
        textScaler: fit < 1 ? TextScaler.linear(scaler.scale(1) * fit) : scaler,
      );
    },
  );
}

/// Текст зикров в читалке — выбранный размер; на самых узких экранах не больше
/// 140%, иначе длинные слова транслитерации рвутся посередине.
class ReadingTextScale extends StatelessWidget {
  const ReadingTextScale({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(
        MediaQuery.sizeOf(context).shortestSide < 360
            ? AppScope.of(context).textScale.clamp(1.0, 1.4)
            : AppScope.of(context).textScale,
      ),
    ),
    child: child,
  );
}

/// Колонка на всю высоту экрана, которая на маленьком телефоне прокручивается,
/// а не выталкивает нижние кнопки за край. Внутри можно использовать Spacer.
class FillOrScroll extends StatelessWidget {
  const FillOrScroll({super.key, required this.padding, required this.child});
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SingleChildScrollView(
      padding: padding,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: (box.maxHeight - padding.vertical).clamp(
            0,
            double.infinity,
          ),
        ),
        child: IntrinsicHeight(child: child),
      ),
    ),
  );
}
