# Kettlebell Trainer — контекст проекта

> Сжатый «снимок» состояния проекта и договорённостей.
> Вставлять в начало нового чата, если этот диалог недоступен.

## 1. О проекте

- **Что**: Android-приложение на Flutter для тренировок с гирями.
- **Кто**: пользователь — новичок во Flutter; код пишется постепенно, с объяснениями.
- **Среда**: VS Code, Windows, устройство TECNO CL6 (Android), отладка через `flutter run`.
- **Пакет**: `com.example.kettlebell_trainer_new`.
- **БД**: `sqflite`, файл `kettlebell.db`.
- **Состояние**: `provider`.
- **Bluetooth**: `flutter_blue_plus` (Heart Rate Service 0x180D, Measurement 0x2A37), автопереподключение.
- **Звук**: `audioplayers`, ассеты `assets/sounds/`: `whistle.mp3`, `warning.mp3`, `prepare.mp3`, `pulse_normal.mp3`, `work.mp3`, `rest.mp3`, `metronome.mp3`, `ten_seconds.mp3`, `stop.mp3`.
- **Графики**: `fl_chart`.
- **Экран не гаснет**: `wakelock_plus`.

## 2. Типы тренировок

- **Тип 1** (`WorkoutSessionScreen` / `WorkoutSessionProvider`) — по пульсу: упражнение начинается при достижении зелёной зоны; отдых до падения пульса; упражнения, повторы, круги. **Самозавершения нет** — всегда завершает пользователь кнопкой «Завершить».
- **Тип 2** (`WorkoutSessionType2Screen` / `WorkoutSessionType2Provider`) — по минутам: упражнение стартует с новой минуты, работа / отдых до конца минуты, круги, пауза между кругами; подготовка `prepSeconds`.
- **Тип 3** (`WorkoutSessionType3Screen` / `WorkoutSessionType3Provider`) — интервальный: фазы `prep / work / rest / restBetweenRounds / finished`, метроном по BPM упражнения (`WorkoutExercise.metronomeBpm`), счётчик повторений по ударам метронома, фиолетовая вспышка на удар.

## 3. Структура `lib/`

```
lib/
  main.dart
  data/
    database_helper.dart
    metronome_presets.dart
    seed_exercises.dart
  models/
    exercise.dart
    workout_exercise.dart      // metronomeBpm (0 = не использовать)
    workout.dart
    workout_report.dart        // zone1Seconds / zone2Seconds / zone3Seconds, heartRateHistory
    heart_rate_zones.dart      // пороги и цвета зон
  providers/
    exercise_provider.dart
    settings_provider.dart
    workout_builder_provider.dart
    workout_provider.dart
    workout_session_provider.dart          // Тип 1
    workout_session_type2_provider.dart    // Тип 2
    workout_session_type3_provider.dart    // Тип 3
  screens/
    exercise_list_screen.dart
    heart_rate_test_screen.dart
    report_detail_screen.dart
    reports_screen.dart
    settings_screen.dart
    workout_builder_screen.dart
    workout_list_screen.dart
    workout_session_screen.dart            // Тип 1
    workout_session_type2_screen.dart      // Тип 2
    workout_session_type3_screen.dart      // Тип 3
    workout_summary_screen.dart            // Тип 1
    workout_summary_type2_screen.dart      // общий для Тип 2 и Тип 3
  services/
    audio_service.dart
    heart_rate_service.dart
```

## 4. Пульсовые зоны — принятое решение

Max HR = `220 − возраст` (в `SettingsProvider` есть `maxHeartRate => 220 - _age`).

Файл `lib/models/heart_rate_zones.dart`:

```dart
class HeartRateZones {
  final int maxHr;
  HeartRateZones({required this.maxHr});

  int get restMax   => (maxHr * 0.50).round();
  int get greenMax  => (maxHr * 0.70).round();
  int get yellowMax => (maxHr * 0.80).round();
  int get orangeMax => (maxHr * 0.90).round();

  String zoneKey(int bpm) {         // 'rest' | 'green' | 'yellow' | 'orange' | 'red'
    if (bpm <= 0) return 'rest';
    if (bpm < restMax) return 'rest';
    if (bpm <= greenMax) return 'green';
    if (bpm <= yellowMax) return 'yellow';
    if (bpm <= orangeMax) return 'orange';
    return 'red';
  }

  Color colorFor(int bpm) { ... }   // grey / green / yellow700 / orange / red
  Color bgColorFor(int bpm) { ... } // shade50 / shade100
}
```

`enum PulseZone { rest, green, yellow, orange, red }` — расширен в каждом из трёх провайдеров.

### Логика звука пульса

- **Тип 1** (`workout_session_provider.dart`):
  - **Свисток** (`playWhistle`) — один раз при входе в зелёную зону **из жёлтой, оранжевой или красной** (т.е. пульс опустился после нагрузки). При переходе из `rest` (серой) в `green` — тишина. Условие:
    ```dart
    if (newZone == PulseZone.green &&
        (_previousZone == PulseZone.yellow ||
         _previousZone == PulseZone.orange ||
         _previousZone == PulseZone.red)) {
      AudioService.instance.playWhistle();
    }
    ```
  - **Предупреждение** (`playWarning`) — один раз при входе в красную зону (`newZone == PulseZone.red && _previousZone != PulseZone.red`).
- **Тип 2** (`workout_session_type2_provider.dart`):
  - **Свисток при входе в зелёную — НЕ используется** (убрано по просьбе).
  - **Предупреждение** (`playWarning`) — при входе в красную зону.
- **Тип 3** (`workout_session_type3_provider.dart`):
  - Свисток при входе в зелёную (из любой, кроме `green`) и предупреждение при входе в красную — как было.
  - Звуки пульса не играют, если `_trainingSoundPlaying` (тренировочный звук).
- `_previousZone` сбрасывается в `startSession`.

### Цвет в UI

- Цифра пульса: `zones.colorFor(bpm)`.
- Фон: `zones.bgColorFor(bpm)` (в Тип 3 приоритет: `purpleFlash` → rest/restBetweenRounds синий → зона).
- В Тип 1 подпись под пульсом — по `session.currentZone`:
  `⚪ ВОССТАНОВЛЕНИЕ / 🟢 МОЖНО НАЧИНАТЬ / 🟡 ЛЁГКАЯ НАГРУЗКА / 🟠 ПОРОГОВАЯ ЗОНА / 🔴 ПУЛЬС ВЫСОКИЙ`.
- В каждом провайдере есть геттер `HeartRateZones? get zones => _zones;`.

## 5. Пульс после окончания тренировки (самозавершение)

**Требование**: после самозавершения тренировки (Тип 2 и Тип 3) пульс на экране тренировки продолжает меняться, пока пользователь не нажмёт «Завершить». На экране итогов пульс не нужен.

**Решение**: в `_onHeartRateChanged()` каждого провайдера `notifyListeners()` вызывается **в начале метода — до проверки `if (!_isActive || _isPaused) return;`**. Тренировочная логика (история, зоны, калории, звуки) считается только когда активна и не на паузе.

```dart
void _onHeartRateChanged() {
  final hr = _hrService.currentHeartRate;
  if (hr <= 0) return;

  // ВСЕГДА обновляем UI (цифра пульса) — даже после самозавершения тренировки
  notifyListeners();

  if (!_isActive || _isPaused) return;

  // ... остальная логика: история, калории, зоны, звуки ...
}
```

**Тип 1** — самозавершения нет, правка не требуется (но перенос `notifyListeners()` вверх не помешает).

**`stopSession()`** — останавливает таймер и тренировочную логику, но **не отключает** `_hrService` и не снимает listener. Пульсометр отпускается в `dispose()` провайдера.

## 6. Метроном (Тип 3) — исправлено

Было: `Timer.periodic` от «сейчас», первый удар не на первой секунде → на один удар меньше.
Стало: привязка к `_metronomeStart = DateTime.now()`, первый тик синхронно в `_startMetronome()`, следующие — от `_metronomeStart + tickIndex * interval` (дрейф не накапливается). `_stopMetronome()` сбрасывает `_metronomeStart` и `_metronomeTickIndex`. При снятии паузы в фазе `work` — перезапуск с первого удара.

Поля в `WorkoutSessionType3Provider`:
```dart
DateTime? _metronomeStart;
int _metronomeTickIndex = 0;
```

## 7. Тип 2 — логика переходов и звуки (исправлено)

- В `_onMinuteEnd()` добавлен флаг `bool _firstMinuteStarted = false;` (сбрасывается в `startSession`). Первая ветка (начало тренировки) срабатывает только один раз:
  ```dart
  if (_currentRound == 1 && _currentExerciseIndex == 0 &&
      !_isResting && !_isBetweenRounds && !_firstMinuteStarted) {
    _firstMinuteStarted = true;
    if (_soundEnabled) AudioService.instance.playWhistle();
    debugPrint('🟢 Первая минута, упражнение 1');
    notifyListeners();
    return;
  }
  ```
- После первой минуты (и каждой последующей) `_onMinuteEnd()` переходит к следующему упражнению (`_currentExerciseIndex++`), либо к отдыху между кругами (`_isBetweenRounds = true; _isResting = true;`), либо к завершению (`_isActive = false; _timer?.cancel(); 🏁 Тренировка завершена`). Логика работает и для 1 упражнения / 1 круга.
- **Звук «готовность»**:
  - Добавлен за 5 секунд до конца подготовки (`_prepSecondsRemaining == 5`) → `playPrepare()`, `debugPrint('🟡 Осталось 5 секунд до начала первой минуты')`.
  - Убран за 5 секунд до конца **последней** минуты: в `_startTimer()` условие `if (_secondsInMinute == 55 && !_warningPlayed && !isLastMinute)`, где `isLastMinute` = последний круг + последнее упражнение + не отдых и не между кругами.
  - На всех промежуточных минутах (упражнения, отдых, отдых между кругами) звук за 5 сек до конца минуты остаётся.
- **Свисток при входе в зелёную зону убран** (см. раздел 4).

## 8. Отображение «ТРЕНИРОВКА ЗАВЕРШЕНА» (Тип 2)

В `lib/screens/workout_session_type2_screen.dart` в карточке упражнения:

- Статус:
  ```dart
  Text(
    !session.isActive && !session.isPrep
        ? 'ТРЕНИРОВКА ЗАВЕРШЕНА'
        : (session.isPrep
              ? 'ПОДГОТОВКА'
              : (session.isBetweenRounds
                    ? 'ОТДЫХ МЕЖДУ КРУГАМИ'
                    : (session.isResting ? 'ОТДЫХ' : 'РАБОТА'))),
    style: const TextStyle(fontSize: 14, color: Colors.grey),
  )
  ```
- Название упражнения при завершении — «—» (или скрыть):
  ```dart
  Text(
    !session.isActive && !session.isPrep
        ? '—'
        : (session.isPrep ? 'Приготовьтесь...' : exerciseName),
    ...
  )
  ```
- Строка «Повторений: $reps» скрывается при завершении:
  ```dart
  if (!session.isPrep && session.isActive)
    Text('Повторений: $reps', ...)
  ```

## 9. Отчёты — зоны и подписи

Пороги в `_startTimer()` каждого провайдера — по `_zones.zoneKey(currentHR)`:

```dart
final currentHR = _hrService.currentHeartRate;
if (currentHR > 0 && _zones != null) {
  final key = _zones!.zoneKey(currentHR);
  switch (key) {
    case 'rest':
    case 'green':  _zone1Seconds++; break; // до 70% Max HR
    case 'yellow':
    case 'orange': _zone2Seconds++; break; // 70–90% Max HR
    case 'red':    _zone3Seconds++; break; // >90% Max HR
  }
}
```

Подписи в отчётах (`workout_summary_screen.dart`, `workout_summary_type2_screen.dart`, `report_detail_screen.dart`):

- `Зелёная / восстановление (до 70%)`
- `Жёлтая / пороговая (70–90%)`
- `Красная (>90%)`

В `report_detail_screen.dart` и `workout_summary_type2_screen.dart` — более короткие подписи `Зелёная (до 70%) / Жёлтая (70–90%) / Красная (>90%)`.

**Исправлен overflow** в строках зон: `Text(...)` обёрнут в `Expanded(child: Text(...))` в каждом `Row` с цветным квадратиком — в `workout_summary_screen.dart`, `workout_summary_type2_screen.dart`, `report_detail_screen.dart`. Жёлто-чёрной полосы больше нет.

Старые отчёты в БД не пересчитываются — новые считаются по новым порогам.

## 10. Настройки

- `minPulse` / `maxPulse` из `SettingsProvider` **больше не используются в логике зон** (зоны от `220 − age`). Можно удалить их из `settings_provider.dart`, `settings_screen.dart`, экранов и провайдеров — но это необязательно, они не мешают.
- Оставить `age`, `weight`, `soundEnabled`, `maxHeartRate => 220 - _age`.
- В логе настройки загружаются как: `age=51, weight=101.0, sound=true` (min/max уже не читаются/не логируются).

## 11. Что отложено на потом (не делаем сейчас)

Эти вещи пользователь хочет, но решил вернуться к ним позже — в новом чате это можно предложить снова:

- **Кнопка «СТАРТ»** в начале тренировки (`isPrepared`, `beginWorkout`) — чтобы экран открывался, пульс уже шёл, а таймер стартовал по кнопке. Пока не делаем: тренировка стартует сразу при открытии экрана.
- **Фоновая работа** (переключение на камеру во время тренировки, звук метронома/уведомлений в фоне): `flutter_foreground_task`, разрешения в манифесте (`FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `POST_NOTIFICATIONS`, `WAKE_LOCK`), `AudioContext` со `stayAwake: true` в `audio_service.dart`.
- **`finishAndRelease()`** / разделение кнопок «Стоп» и «Показать отчёт» — не делаем. Кнопка «Завершить» работает как раньше: `stopSession()` + переход на экран итогов (`Navigator.pushReplacement`).
- Не менять модель `WorkoutReport` без явного согласования (миграция БД).

## 12. Что уже сделано / проверено по логам

- Зоны переключаются: `rest → green → yellow → orange → yellow → green`.
- Тип 1: свисток — только из `yellow/orange/red` в `green`; из `rest` в `green` — тишина; предупреждение при входе в `red`.
- Тип 2: логика переходов работает (упражнение 1 → упражнение 2 → отдых между кругами → новый круг → завершение), в т.ч. для 1 упражнения / 1 круга; звук за 5 сек до начала первой минуты; нет звука за 5 сек до конца последней минуты; свистка при входе в зелёную нет.
- Тип 3: метроном стартует с первой секунды; после самозавершения пульс продолжает меняться.
- Тип 2: после самозавершения пульс продолжает меняться; статус «ТРЕНИРОВКА ЗАВЕРШЕНА», название «—», «Повторений» скрыто.
- Отчёты: подписи зон обновлены, overflow исправлен (`Expanded`).
- `build.gradle.kts`: `compileSdk = 36`; проблемы с `audioplayers_android` решены.
- SQL-ошибка `near "category": syntax error` (пропущенная запятая в `CREATE TABLE exercises`) — исправлена ранее.
- Настройки загружаются: `age=51, weight=101.0, sound=true`.
- Отчёты сохраняются и загружаются (`Загружено отчётов: N`).

## 13. Открытые вопросы / что осталось

- (Отложено) Кнопка «СТАРТ» и фоновая работа — см. раздел 11.
- (Опционально) Удалить `minPulse` / `maxPulse` из настроек (раздел 10).
- (Опционально) 5 полноценных зон в отчёте (rest/green/yellow/orange/red) — требует миграции `WorkoutReport` и БД.
- (Опционально) Сохранение позиции метронома после паузы (сейчас — с первого удара).
## 14. Как продолжать

- Присылать файлы целиком в блоках кода с именем файла.
- Правки давать точечно: «файл → строки/блок → было/стало».
- Не менять модель `WorkoutReport` без явного согласования.
- Кнопку «СТАРТ» и фоновую работу не добавлять, пока пользователь сам не попросит (отложены, см. раздел 11).