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

/// Общий масштаб интерфейса. Самый крупный шаг добавляет размер только
/// прокручиваемому тексту зикров: кнопкам и карточкам больше некуда расти.
class AppTextScale extends StatelessWidget {
  const AppTextScale({super.key, required this.child});
  final Widget child;

  static const maxScale = 1.3;

  /// На самых узких экранах (iPhone SE первого поколения) при 130% слова
  /// рвутся посередине и кнопки налезают друг на друга.
  static const narrowMaxScale = 1.15;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(
        AppScope.of(context).textScale.clamp(
          1.0,
          MediaQuery.sizeOf(context).shortestSide < 360
              ? narrowMaxScale
              : maxScale,
        ),
      ),
      boldText: false,
    ),
    child: child,
  );
}

/// Текст зикров в читалке — выбранный размер без ограничения.
class ReadingTextScale extends StatelessWidget {
  const ReadingTextScale({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(AppScope.of(context).textScale)),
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
