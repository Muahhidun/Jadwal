import 'package:geolocator/geolocator.dart';
import 'aladhan.dart';
import 'city.dart';

/// Авто-определение города по GPS: спрашивает разрешение, берёт координаты,
/// находит пункт справочника ДУМК или, за границей, само место.
class Geo {
  /// Возвращает ближайший город или null (нет разрешения / выключена геолокация).
  static Future<City?> detectCity({required String lang}) async {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      return null;
    }
    Position? pos;
    try {
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (_) {
      // Indoors and on budget Android devices a fresh GPS fix can take too
      // long. A cached fix is still better than failing the city step.
      pos = await Geolocator.getLastKnownPosition();
    }
    if (pos == null) return null;
    return cityAt(pos.latitude, pos.longitude, lang: lang);
  }

  /// Дальше этого от любого пункта справочника ДУМК — человек за пределами
  /// Казахстана (у границы, например в Ташкенте или Бишкеке, ближайшее село
  /// справочника рядом, и его времена практически те же).
  static const abroadKm = 120.0;

  /// Город для точки: в Казахстане — пункт справочника ДУМК с его точными
  /// координатами, за границей — само место с местным расчётом. Без второго
  /// случая человеку в Стамбуле выбирался ближайший город Казахстана.
  static Future<City> cityAt(
    double lat,
    double lng, {
    required String lang,
  }) async {
    final (nearest, km) = await CityRepository.nearestWithDistance(lat, lng);
    if (km <= abroadKm) return nearest;
    final place = await PlaceNameApi.lookup(lat, lng, lang);
    // Координаты места за границей округляем до ~1 км: для времён намаза
    // точнее не нужно, а отправлять точную позицию незачем. (Координаты
    // ДУМК внутри Казахстана НЕ округляются никогда — это другой путь.)
    return City(
      place?.city ?? (lang == 'kz' ? 'Қазіргі орын' : 'Текущее место'),
      lat.toStringAsFixed(2),
      lng.toStringAsFixed(2),
      region: place?.country ?? '',
      source: City.sourceLocal,
    );
  }
}
