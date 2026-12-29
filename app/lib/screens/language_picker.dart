import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_state.dart';
import '../theme/home_scene.dart';
import '../theme/text_scale.dart';
import '../theme/tokens.dart';
import 'contextual_hint.dart';
import 'settings_shell.dart';

class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key});

  static Future<void> open(BuildContext context) =>
      DauamSettingsSheet.open<void>(
        context,
        heightFactor: .50,
        builder: (_) => const LanguagePicker(),
      );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final kz = app.lang == 'kz';
    return DauamSettingsPage(
      root: true,
      title: kz ? 'Тіл' : 'Язык',
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            DauamSection(
              footer: kz
                  ? 'Интерфейс тілі бірден өзгереді.'
                  : 'Язык интерфейса изменится сразу.',
              children: [
                DauamChoiceRow(
                  title: 'Қазақша',
                  subtitle: 'Kazakh',
                  selected: app.lang == 'kz',
                  onTap: () {
                    app.lang = 'kz';
                    HapticFeedback.mediumImpact();
                  },
                ),
                DauamChoiceRow(
                  title: 'Русский',
                  subtitle: 'Russian',
                  selected: app.lang == 'ru',
                  onTap: () {
                    app.lang = 'ru';
                    HapticFeedback.mediumImpact();
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Размер текста Дауам. Экран меняется сразу — это и есть предпросмотр.
class TextSizeScreen extends StatelessWidget {
  const TextSizeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final kz = app.lang == 'kz';
    final accent = dauamSettingsAccent(context);
    return DauamSettingsPage(
      title: kz ? 'Мәтін өлшемі' : 'Размер текста',
      child: ListView(
        padding: const EdgeInsets.only(top: 8, bottom: 24),
        children: [
          DauamSection(
            footer: kz
                ? 'Бүкіл қосымшадағы мәтін мен зікірлер үлкейеді. Таймер мен «әл-Кәһф» мұсхафы өзгермейді. Телефон баптауындағы қаріп өлшемі Дауамға әсер етпейді.'
                : 'Увеличивается текст во всём приложении и зикры. Таймер и мусхаф аль-Кахф не меняются. Размер шрифта в настройках телефона на Дауам не влияет.',
            children: [
              for (final scale in kTextScales)
                DauamSettingsRow(
                  key: ValueKey('text-scale-$scale'),
                  title: textScaleTitle(scale, kz),
                  trailing: app.textScale == scale
                      ? Icon(CupertinoIcons.check_mark, size: 18, color: accent)
                      : const SizedBox(width: 18),
                  onTap: () {
                    app.textScale = scale;
                    HapticFeedback.selectionClick();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class AppearancePicker extends StatelessWidget {
  const AppearancePicker({super.key});

  static Future<void> open(BuildContext context) =>
      DauamSettingsSheet.open<void>(
        context,
        heightFactor: .88,
        builder: (_) => const AppearancePicker(),
      );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final kz = app.lang == 'kz';
    return DauamSettingsPage(
      root: true,
      title: kz ? 'Көрініс' : 'Оформление',
      child: ListenableBuilder(
        listenable: app,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          children: [
            DauamSection(
              label: kz ? 'Басты экран' : 'Главный экран',
              footer: kz
                  ? 'Көрініс намаз уақыттары есептелетін қалаға әсер етпейді.'
                  : 'Оформление не влияет на город, по которому рассчитываются времена молитв.',
              children: [
                for (final scene in HomeScene.values)
                  if (scene != HomeScene.minimal)
                    ContextualHint(
                      key: ValueKey('scene-hint-${scene.storageValue}'),
                      id: 'appearance',
                      enabled: scene == HomeScene.mecca,
                      title: kz
                          ? 'Көріністі өзіңіз таңдаңыз'
                          : 'Выберите свой вид',
                      message: kz
                          ? 'Мекке, Мәдина, Астана немесе дала көрінісін таңдаңыз. Намаз уақыттары өзгермейді.'
                          : 'Выберите Мекку, Медину, Астану или степь. Времена молитв останутся прежними.',
                      child: _SceneChoiceRow(
                        scene: scene,
                        selected: app.homeScene == scene,
                        title: _sceneTitle(scene, kz),
                        subtitle: _sceneSubtitle(scene, kz),
                        onTap: () {
                          app.homeScene = scene;
                          HapticFeedback.mediumImpact();
                        },
                      ),
                    ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Название темы — для строки «Оформление» в настройках.
String homeSceneTitle(HomeScene scene, bool kz) => _sceneTitle(scene, kz);

String _sceneTitle(HomeScene scene, bool kz) => switch (scene) {
  HomeScene.mecca => kz ? 'Мекке' : 'Мекка',
  HomeScene.medina => kz ? 'Мәдина' : 'Медина',
  HomeScene.astana => kz ? 'Астана' : 'Астана',
  HomeScene.steppe => kz ? 'Дала' : 'Степь',
  HomeScene.minimal => kz ? 'Минимализм' : 'Минимализм',
};

String _sceneSubtitle(HomeScene scene, bool kz) => switch (scene) {
  HomeScene.mecca =>
    kz ? 'Қағба және Харам мешіті' : 'Кааба и Заповедная мечеть',
  HomeScene.medina => kz ? 'Пайғамбар мешіті' : 'Мечеть Пророка ﷺ',
  HomeScene.astana => kz ? 'Әзірет Сұлтан мешіті' : 'Мечеть Хазрет Султан',
  HomeScene.steppe => kz ? 'Төбелер арасындағы киіз үй' : 'Юрта среди холмов',
  HomeScene.minimal => kz ? 'Тек аспан мен жарық' : 'Только небо и свет',
};

class _SceneChoiceRow extends StatelessWidget {
  const _SceneChoiceRow({
    required this.scene,
    required this.selected,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final HomeScene scene;
  final bool selected;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = dauamSettingsPalette(context).colors;
    final accent = dauamSettingsAccent(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 76),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
            child: Row(
              children: [
                _ScenePreview(scene: scene, selected: selected),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: JType.ui(15.5, w: FontWeight.w700, color: c.ink),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: JType.ui(12.5, color: c.faint),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Icon(
                  selected
                      ? CupertinoIcons.check_mark_circled_solid
                      : CupertinoIcons.circle,
                  size: 21,
                  color: selected ? accent : c.faint.withValues(alpha: .55),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScenePreview extends StatelessWidget {
  const _ScenePreview({required this.scene, required this.selected});

  final HomeScene scene;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final accent = dauamSettingsAccent(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      width: 70,
      height: 52,
      // Обводка — поверх картинки: иначе превью темы перекрывало её и
      // рамка выбранной темы выглядела обрезанной.
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: selected ? accent : Colors.white.withValues(alpha: .22),
          width: selected ? 2 : 1,
        ),
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: .18),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _ScenePreviewPainter(scene)),
          // Фото-тема: дневной кадр поверх нарисованного неба превью.
          if (scene.isPhoto)
            Image.asset(
              scene.photoAsset('day'),
              fit: BoxFit.cover,
              alignment: Alignment.bottomCenter,
              filterQuality: FilterQuality.medium,
            ),
        ],
      ),
    );
  }
}

class _ScenePreviewPainter extends CustomPainter {
  const _ScenePreviewPainter(this.scene);

  final HomeScene scene;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF243C70), Color(0xFFE09A62)],
        ).createShader(rect),
    );
    canvas.drawCircle(
      Offset(size.width * .72, size.height * .28),
      size.height * .10,
      Paint()..color = const Color(0xFFFFE2A3),
    );

    switch (scene) {
      case HomeScene.minimal:
        canvas.drawRect(
          Rect.fromLTWH(0, size.height * .82, size.width, size.height * .18),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0x33131F27)],
            ).createShader(rect),
        );
      // Фото-темы: кадр накладывается виджетом Image поверх этого неба.
      // Пустой блок, а не пустой case: иначе вариант провалился бы в соседний.
      case HomeScene.mecca ||
          HomeScene.medina ||
          HomeScene.astana ||
          HomeScene.steppe:
        {}
    }
  }

  @override
  bool shouldRepaint(_ScenePreviewPainter oldDelegate) =>
      oldDelegate.scene != scene;
}
