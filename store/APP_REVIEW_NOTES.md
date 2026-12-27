# Ответ Apple: Guideline 2.1 — Information Needed (10.11.2026)

Apple просит добавить в поле **Notes** (App Store Connect → версия 1.0 → App Review Information)
шесть пунктов и запись экрана, затем отправить версию на проверку заново.

## 1. Текст для поля Notes (английский, до 4000 символов)

```
1. Purpose and audience

Dauam helps Russian- and Kazakh-speaking Muslims plan prayer times and daily worship, especially in Kazakhstan. It is free. It has no registration, login, purchases, subscriptions, advertising, public posts or messaging. Reviewers can use the app immediately without credentials or sample files. Personal reminders and completion history stay on the user's devices.

2. How to use the app

- On first launch, select a language and a city. You can select Astana manually and decline location access. Notifications are optional. The guided tour can be skipped.
- Home shows the countdown. Swipe up to see prayer times and today's activities. Tap a prayer to configure its reminder. Tap a morning or evening adhkar item to open the reader. Surah Al-Kahf is available in the Friday activities. Use the circle beside an activity to mark it complete.
- Tap “Добавить напоминание” to create a reminder linked to a prayer or set for a fixed time. Swipe up again from today's page to open the calendar, Reminders and Settings. Swipe down to return one page at a time.
- From Home, swipe down to open the Qibla compass. The map button is at the top right.
- On iOS 26 or later, open Напоминания > Времена молитв, select a prayer and enable Будильник to try the system alarm. The alarm test rings after 10 seconds.
- Optional widgets and the paired Apple Watch show the schedule. In build 36, tap the city name on Home to find “Автосмена города в фоне”. It is off by default. With Always permission, iOS significant location changes can refresh the city and prayer times on widgets and Apple Watch during travel. Choosing a city manually disables this option. No route history is kept. Scheduled reminders and alarms are recalculated when the app opens.

3. External services

- api.muftyat.kz provides cached schedules for cities in the Kazakhstan directory, using the city's published coordinates.
- Outside directory coverage, api.aladhan.com calculates prayer times using rounded coordinates when local calculation is accepted or automatic switching is enabled. The foreground city lookup may use nominatim.openstreetmap.org with rounded coordinates.
- tile.openstreetmap.org supplies Qibla map tiles. api.quran.com and verses.quran.foundation are fallback sources for the bundled Surah reader.
- Apple services include Core Location, local notifications, AlarmKit on supported devices, WidgetKit and WatchConnectivity.

4. Regional differences

Prayer times depend on the selected area and the data sources above. The same features are offered in both interface languages. No regional account is required.

5. Content

The app provides prayer schedules, personal reminders and attributed religious reading material. It has no financial, medical or gambling services. Users cannot publish or share posts within the app.
```

## 2. Запись для Apple

Сборка 1.0.0 (36) из TestFlight на физическом iPhone. Ориентир 1–2 минуты. Переустанавливать приложение и стирать настройки не нужно. Скройте уведомления и личные дела, выберите для показа карты место, которое не раскрывает домашний адрес. Голос за кадром не требуется.

1. Оставьте на экране «Домой» иконку Dauam. Смахните вниз от правого верхнего угла, нажмите «Запись экрана» (круг внутри круга). Если кнопки нет, удерживайте пустое место в Пункте управления и выберите «Добавить элемент управления» → «Запись экрана». Закройте шторку. После отсчёта в три секунды покажите иконку и откройте приложение.
2. Если это первый запуск, покажите выбор языка и города. Покажите таймер, нажмите название города, задержитесь на «Автосмена города в фоне» и закройте панель без изменений.
3. Проведите пальцем вверх. Нажмите «Зухр», покажите настройки уведомлений и вернитесь. Нажмите на название «Утренние зикры», оставив кружок отметки нетронутым. Прокрутите текст и закройте читалку.
4. Откройте «Добавить напоминание», покажите варианты выбора времени и закройте форму без сохранения. Ещё раз проведите вверх до календаря.
5. Под календарём нажмите «Напоминания». В разделе «Еженедельные» нажмите значок книги справа от «Сура аль-Кахф». Этот путь доступен в любой день. Покажите страницу и закройте читалку и напоминания.
6. От календаря проведите пальцем вниз три раза с паузами. Пройдите через расписание и главный экран до Киблы. Покажите компас, нажмите карту справа вверху, затем «На главный экран» под картой.
7. Остановите запись красным индикатором вверху экрана. Проверьте начало и конец в «Фото». Передайте оригинал как файл. Опубликовывать видео в открытом доступе не нужно.

После получения записи прикрепить её к App Review или указать доступную проверяющему ссылку. Добавить шестой пункт в Notes с реальным способом просмотра и ответить на запрос 2.1.

## 3. Запись для Google Play

Снимите Android камерой второго телефона со звуком одним непрерывным дублем. Ориентир 45–90 секунд. Экран должен быть читаемым вместе с рамкой телефона. Заранее скройте личные уведомления и убедитесь, что громкость будильника слышна. Не показывайте PIN-код.

1. Откройте Dauam на Android. Дважды проведите вверх от главного экрана. Под календарём нажмите «Напоминания» → «Времена молитв» → «Зухр».
2. Найдите раздел «Системный будильник». Запомните исходное положение переключателя «Будильник» и включите его. Если Android запросит доступ к уведомлениям, «Будильникам и напоминаниям» или полноэкранным уведомлениям, разрешите соответствующую функцию для Dauam. Вернитесь и убедитесь, что будильник включён.
3. Нажмите «Проверить будильник (10 сек)». Если сначала откроются настройки разрешений, вернитесь и запустите проверку ещё раз. Сразу заблокируйте телефон боковой кнопкой. Оставьте Android в кадре на всё время ожидания.
4. Покажите, как загорится экран и прозвучит сигнал. Через 2–3 секунды нажмите «Остановить будильник». Покажите, что звук прекратился. Остановите запись и верните переключатель в прежнее положение.
5. Если появилось только уведомление или звука нет, передайте запись с моделью Android и версией системы для диагностики. Такой результат нельзя выдавать за успешное полноэкранное срабатывание.

Для передачи достаточно двух файлов в «Загрузках» на Mac или в чате. Для поля Google Play потребуется доступная проверяющему ссылка на демонстрацию будильника.
