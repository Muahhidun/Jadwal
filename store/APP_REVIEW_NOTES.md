# Ответ Apple: Guideline 2.1 — Information Needed (10.11.2026)

Apple просит добавить в поле **Notes** (App Store Connect → версия 1.0 → App Review Information)
шесть пунктов и запись экрана, затем отправить версию на проверку заново.

## 1. Текст для поля Notes (английский, до 4000 символов)

```
Dauam is a free worship-reminder app for Muslims (Russian and Kazakh interface, Kazakhstan-first). No account, login, sign-up, sample files, in-app purchases, ads, analytics or user-generated content exist, so there are no credentials to provide and nothing to delete or report.

1. PURPOSE AND AUDIENCE
Problem: it is easy to miss prayer times and the recommended windows of worship in a busy day. Dauam shows prayer times for the user's city and reminds about: prayer times, morning and evening adhkar, Surah Al-Kahf and the special hour of dua on Friday. It also has a Qibla compass and map, and a simple consistency calendar where the user ticks a completed item (no counters, points or ratings). Audience: Muslims, mainly in Kazakhstan, Russian- and Kazakh-speaking. Everything is stored on the device; there is no backend.

2. HOW TO USE THE MAIN FEATURES
- Launch the app, pick the language, then pick a city (or allow location, which is optional).
- Allow notifications when asked, so reminders can be delivered.
- Home screen: prayer times for today and the countdown to the next prayer. Tap a prayer to turn its reminder on or off.
- Reminders: choose which worship windows to be reminded about and the notification sound in Settings > Sounds.
- Qibla: open the Qibla screen; allow location "While Using" to show the compass and map direction to the Kaaba.
- Surah Al-Kahf: opens in the built-in reader.
- Consistency: tick an item once it is done; the calendar shows the history.
Also included: home-screen and lock-screen widgets and an Apple Watch app.

3. EXTERNAL SERVICES
- api.muftyat.kz: official prayer times of the Spiritual Administration of Muslims of Kazakhstan (DUMK), requested by the coordinates of the selected city from its own city list, then cached on the device for the whole year (works offline afterwards).
- api.aladhan.com: open prayer-times API, used only outside Kazakhstan and only if the user agrees to local calculation.
- nominatim.openstreetmap.org: reverse geocoding to name a place; coordinates are rounded to about 1 km. Used only outside Kazakhstan.
- tile.openstreetmap.org: map tiles for the Qibla map.
- api.quran.com / quran.foundation: only as a fallback if the bundled text of Surah Al-Kahf cannot be loaded.
- Apple frameworks: Core Location, local notifications, WidgetKit, WatchKit. No payment, authentication or AI services.

4. REGIONAL DIFFERENCES
The app works the same everywhere. The only difference is the source of prayer times: DUMK for places in Kazakhstan; for places elsewhere, the method of the local authority through Aladhan (Hanafi Asr in both cases). The interface language is Russian or Kazakh.

5. REGULATED INDUSTRY / THIRD-PARTY MATERIAL
None. The app is not in a regulated industry. Religious texts are shown with their source (collection and hadith number) and were compiled and approved by the app owner.

6. SCREEN RECORDING
A recording made on a physical iPhone, starting with the app launch and showing the typical flow, is here: <ССЫЛКА НА ВИДЕО>
```

## 2. Запись экрана — делает владелец на iPhone (последняя iOS)

Apple требует запись **на физическом устройстве**, начиная с **запуска приложения**.
Входа, регистрации, платного контента и пользовательского контента в приложении нет —
об этом сказано в заметках, в записи их показывать не нужно.

Сценарий (2–3 минуты, Пункт управления → «Запись экрана»):
1. Закрыть приложение полностью, открыть его с иконки.
2. Выбор языка и города; разрешить уведомления.
3. Главный экран: времена намазов, обратный отсчёт.
4. Нажать намаз → включить напоминание.
5. Настройки → Звуки → выбрать звук (прозвучит в записи).
6. Экран Киблы (разрешить геолокацию «При использовании»).
7. Сура аль-Кахф (читалка).
8. Отметка выполненного и календарь постоянства.
9. Виджет на экране «Домой» / Apple Watch — по желанию, 10 секунд.

Видео залить на YouTube с доступом «по ссылке» и вставить ссылку в пункт 6 заметок.
(Можно и прикрепить файл в App Review Information, если ссылка неудобна.)
