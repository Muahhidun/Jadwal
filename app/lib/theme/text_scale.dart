import 'package:flutter/material.dart';

/// Интерфейс Дауам не зависит от размера и жирности шрифта в настройках
/// телефона: таймер, страницы и кнопки свёрстаны под точные размеры, и при
/// крупном системном тексте цифры обрезались, а кнопки уходили за экран.
class FixedTextScale extends StatelessWidget {
  const FixedTextScale({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.noScaling, boldText: false),
    child: child,
  );
}

/// Исключение — прокручиваемый текст зикров: кому нужны крупные буквы, тому
/// они нужны именно здесь. Берём системный размер, но в безопасных пределах.
class ReadingTextScale extends StatelessWidget {
  const ReadingTextScale({super.key, required this.child});
  final Widget child;

  static const maxScale = 1.5;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: MediaQueryData.fromView(
        View.of(context),
      ).textScaler.clamp(minScaleFactor: 1, maxScaleFactor: maxScale),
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
