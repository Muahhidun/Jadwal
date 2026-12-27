import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import '../data/app_state.dart';
import '../prayer/aladhan.dart';
import '../prayer/city.dart';
import '../screens/location_change_prompt.dart';
import '../screens/settings_shell.dart';

/// Сервис авто-определения смены города и вежливого предложения обновить расписание
class LocationCheckerService {
  int _session = 0;
  int? _checkingSession;
  ({City current, City detected})? _pending;
  bool _presenting = false;
  bool get hasPending => _pending != null;

  /// Город, предложение которого человек уже закрыл («Оставить»). Его не
  /// повторяем, но другой город (новая поездка) снова вызывает подсказку.
  /// Раньше один показ блокировал проверки до полной выгрузки приложения,
  /// поэтому возвращение из фона в новом городе ничего не предлагало.
  String? _dismissedCityKey;

  static String _cityKey(City c) => '${c.source}:${c.latStr}:${c.lngStr}';

  /// Отбрасываем результаты проверок, начатых до ухода в фон.
  void invalidate() {
    _session++;
    _pending = null;
  }

  /// Дальше этого от любого пункта справочника ДУМК — человек за пределами
  /// Казахстана (у границы, например в Ташкенте или Бишкеке, ближайшее село
  /// справочника рядом, и его времена практически те же).
  static const _abroadKm = 120.0;

  /// Фоновая проверка GPS может завершиться уже после того, как
  /// пользователь открыл настройки или читалку. Новый modal route в этот
  /// момент оставлял над приложением недоступный затемняющий слой.
  /// Поэтому автоподсказку разрешено показывать только с текущего route.
  @visibleForTesting
  static bool canPresentPrompt(BuildContext context) {
    if (!context.mounted) return false;
    final route = ModalRoute.of(context);
    return route != null && route.isCurrent;
  }

  /// Сохраняем свежий результат до возвращения на основной экран.
  Future<void> checkLocationChange({
    required City currentCity,
    required String lang,
  }) async {
    final session = _session;
    if (_checkingSession == session || _presenting || hasPending) return;
    _checkingSession = session;

    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;

      final perm = await Geolocator.checkPermission();
      if (_session != session ||
          (perm != LocationPermission.whileInUse &&
              perm != LocationPermission.always)) {
        return;
      }

      final requestedAt = DateTime.now();
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 20),
        ),
      );
      if (_session != session ||
          pos.timestamp.isBefore(
            requestedAt.subtract(const Duration(seconds: 5)),
          )) {
        return;
      }

      final (nearest, km) = await CityRepository.nearestWithDistance(
        pos.latitude,
        pos.longitude,
      );

      City detectedCity = nearest;
      if (km > _abroadKm) {
        // За границей: справочник ДУМК не подходит, нужен местный расчёт.
        // Уже стоим на этом месте — ничего не предлагаем.
        if (currentCity.isLocalCalc &&
            CityRepository.distanceKm(
                  pos.latitude,
                  pos.longitude,
                  currentCity.lat,
                  currentCity.lng,
                ) <
                50) {
          return;
        }
        if (_session != session) return;
        final place = await PlaceNameApi.lookup(
          pos.latitude,
          pos.longitude,
          lang,
        );
        // Координаты места за границей округляем до ~1 км: для времён намаза
        // точнее не нужно, а отправлять точную позицию незачем. (Координаты
        // ДУМК внутри Казахстана НЕ округляются никогда — это другой путь.)
        detectedCity = City(
          place?.city ?? (lang == 'kz' ? 'Қазіргі орын' : 'Текущее место'),
          pos.latitude.toStringAsFixed(2),
          pos.longitude.toStringAsFixed(2),
          region: place?.country ?? '',
          source: City.sourceLocal,
        );
      }

      if (_session != session) return;
      final changed = _cityKey(detectedCity) != _cityKey(currentCity);
      if (!changed) {
        // Вернулись в «свой» город — прежний отказ больше не нужен.
        _dismissedCityKey = null;
        return;
      }
      if (_dismissedCityKey == _cityKey(detectedCity)) return;
      _pending = (current: currentCity, detected: detectedCity);
    } catch (_) {
      // При недоступности свежей позиции оставляем выбранный город.
    } finally {
      if (_checkingSession == session) _checkingSession = null;
    }
  }

  Future<void> presentPending({
    required BuildContext context,
    required AppState app,
    required ValueChanged<City> onCitySelected,
  }) async {
    final pending = _pending;
    if (pending == null || _presenting || !canPresentPrompt(context)) return;
    _pending = null;
    if (_cityKey(app.city) != _cityKey(pending.current)) return;
    _presenting = true;
    try {
      final selectedCity = await _showLocationPrompt(
        context: context,
        currentCity: pending.current,
        detectedCity: pending.detected,
      );
      if (!context.mounted || _cityKey(app.city) != _cityKey(pending.current)) {
        return;
      }
      _dismissedCityKey = selectedCity == null
          ? _cityKey(pending.detected)
          : null;
      if (selectedCity != null) onCitySelected(selectedCity);
    } finally {
      _presenting = false;
    }
  }

  static Future<City?> _showLocationPrompt({
    required BuildContext context,
    required City currentCity,
    required City detectedCity,
  }) {
    final lang = AppScope.of(context).lang;
    final palette = dauamSettingsPalette(context);
    final accent = dauamSettingsAccent(context);

    return showModalBottomSheet<City>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      useSafeArea: false,
      barrierColor: Colors.black.withValues(alpha: .34),
      builder: (ctx) {
        return LocationChangePrompt(
          currentCity: currentCity,
          detectedCity: detectedCity,
          abroad: detectedCity.isLocalCalc,
          lang: lang,
          palette: palette,
          accent: accent,
          onKeepCurrent: () {
            HapticFeedback.selectionClick();
            Navigator.of(ctx).pop();
          },
          onUpdate: () {
            HapticFeedback.mediumImpact();
            Navigator.of(ctx).pop(detectedCity);
          },
        );
      },
    );
  }
}
