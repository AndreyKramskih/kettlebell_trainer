import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../services/heart_rate_service.dart';
import '../services/audio_service.dart';
import 'package:fl_chart/fl_chart.dart'; // <-- добавьте эту строку
import '../models/heart_rate_zones.dart';

enum PulseZone { rest, green, yellow, orange, red }

class WorkoutSessionType2Provider extends ChangeNotifier {
  final HeartRateService _hrService;
  Workout? _workout;
  List<WorkoutExercise> _exercises = [];

  int _minPulse = 120;
  int _maxPulse = 160;
  bool _soundEnabled = true;
  int _age = 30;
  double _weight = 80.0;

  HeartRateZones? _zones;
  int _maxHr = 0;
  PulseZone? _previousZone;

  // Гистерезис: 5 ударов
  //static const int _hysteresis = 5;

  // Состояние
  int _currentRound = 1;
  int _currentExerciseIndex = 0;
  int _secondsInMinute = 0; // 0..59
  bool _isResting = false; // отдых до конца минуты
  bool _isBetweenRounds = false; // отдых между кругами
  bool _isActive = false;
  bool _isPaused = false;
  PulseZone _currentZone = PulseZone.green;

  // Статистика
  final List<int> _heartRateHistory = [];
  final List<FlSpot> _chartData = [];
  int _elapsedSeconds = 0;
  double _calories = 0.0;
  int _zone1Seconds = 0;
  int _zone2Seconds = 0;
  int _zone3Seconds = 0;

  Timer? _timer;

  WorkoutSessionType2Provider(this._hrService) {
    _hrService.addListener(_onHeartRateChanged);
  }

  // Подготовка
  int _prepSeconds = 10; // по умолчанию 10 секунд
  int _prepSecondsRemaining = 0;
  bool _isPrep = false;
  bool _firstMinuteStarted = false;

  bool _warningPlayed = false; // флаг, что предупреждение за 5 сек уже сыграло

  // Геттеры
  Workout? get workout => _workout;
  List<WorkoutExercise> get exercises => _exercises;
  int get minPulse => _minPulse;
  int get maxPulse => _maxPulse;
  PulseZone get currentZone => _currentZone;
  bool get isActive => _isActive;
  bool get isPaused => _isPaused;
  int get currentRound => _currentRound;
  int get currentExerciseIndex => _currentExerciseIndex;
  int get secondsInMinute => _secondsInMinute;
  bool get isResting => _isResting;
  bool get isBetweenRounds => _isBetweenRounds;
  List<int> get heartRateHistory => List.unmodifiable(_heartRateHistory);
  List<FlSpot> get chartData => List.unmodifiable(_chartData);
  int get elapsedSeconds => _elapsedSeconds;
  double get calories => _calories;
  int get zone1Seconds => _zone1Seconds;
  int get zone2Seconds => _zone2Seconds;
  int get zone3Seconds => _zone3Seconds;
  int get currentHeartRate => _hrService.currentHeartRate;

  WorkoutExercise? get currentExercise {
    if (_currentExerciseIndex < _exercises.length)
      return _exercises[_currentExerciseIndex];
    return null;
  }

  bool get isPrep => _isPrep;
  int get prepSecondsRemaining => _prepSecondsRemaining;
  int get prepSeconds => _prepSeconds;

  HeartRateService get hrService => _hrService;

  HeartRateZones? get zones => _zones;

  Future<void> startSession(
    Workout workout,
    List<WorkoutExercise> exercises, {
    int minPulse = 120,
    int maxPulse = 160,
    bool soundEnabled = true,
    int age = 30,
    double weight = 80.0,
    int prepSeconds = 10, // <-- новый параметр
  }) async {
    _workout = workout;
    _exercises = exercises;
    _minPulse = minPulse;
    _maxPulse = maxPulse;
    _soundEnabled = soundEnabled;
    _age = age;
    _weight = weight;
    _maxHr = 220 - _age;
    _zones = HeartRateZones(maxHr: _maxHr);
    _previousZone = null;
    _prepSeconds = prepSeconds;
    _prepSecondsRemaining = prepSeconds;
    _isPrep = prepSeconds > 0;
    _firstMinuteStarted = false;

    _currentRound = 1;
    _currentExerciseIndex = 0;
    _secondsInMinute = 0;
    _isResting = false;
    _isBetweenRounds = false;
    _isActive = true;
    _isPaused = false;
    _currentZone = PulseZone.green;
    _heartRateHistory.clear();
    _chartData.clear();
    _elapsedSeconds = 0;
    _calories = 0.0;
    _zone1Seconds = 0;
    _zone2Seconds = 0;
    _zone3Seconds = 0;

    await AudioService.instance.warmUp();

    _startTimer();
    notifyListeners();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isActive || _isPaused) return;

      // Если идёт подготовка
      if (_isPrep) {
        _prepSecondsRemaining--;

        // За 5 секунд до конца подготовки — сигнал готовности
        if (_prepSecondsRemaining == 5 && _soundEnabled) {
          AudioService.instance.playPrepare();
          debugPrint('🟡 Осталось 5 секунд до начала первой минуты');
        }

        if (_prepSecondsRemaining <= 0) {
          _isPrep = false;
          _warningPlayed = false;
          if (_soundEnabled) AudioService.instance.playWhistle();
          debugPrint('🟢 Подготовка завершена, начинаем первую минуту');
          _onMinuteEnd();
        }
        notifyListeners();
        return;
      }

      _elapsedSeconds++;
      _secondsInMinute++;

      // Предупреждение за 5 секунд до конца минуты —
      // только если после этой минуты будет ещё что-то (не последняя минута)
      final isLastMinute =
          _currentRound == (_workout?.rounds ?? 1) &&
          _currentExerciseIndex == (_exercises.length - 1) &&
          !_isResting &&
          !_isBetweenRounds;

      if (_secondsInMinute == 55 && !_warningPlayed && !isLastMinute) {
        _warningPlayed = true;
        if (_soundEnabled) AudioService.instance.playPrepare();
        debugPrint('🟡 Осталось 5 секунд до конца минуты');
      }

      // Начисляем время в зоны
      final currentHR = _hrService.currentHeartRate;
      if (currentHR > 0 && _zones != null) {
        final key = _zones!.zoneKey(currentHR);
        switch (key) {
          case 'rest':
          case 'green':
            _zone1Seconds++;
            break;
          case 'yellow':
          case 'orange':
            _zone2Seconds++;
            break;
          case 'red':
            _zone3Seconds++;
            break;
        }
      }

      // Конец минуты — переход
      if (_secondsInMinute >= 60) {
        _warningPlayed = false;
        _onMinuteEnd();
      }

      notifyListeners();
    });
  }

  void _onMinuteEnd() {
    _secondsInMinute = 0;

    // Первый запуск после подготовки — начинаем упражнение 1 первого круга.
    // Условие: ещё ничего не начинали (первый вход).
    if (_currentRound == 1 &&
        _currentExerciseIndex == 0 &&
        !_isResting &&
        !_isBetweenRounds &&
        !_firstMinuteStarted) {
      _firstMinuteStarted = true;
      if (_soundEnabled) AudioService.instance.playWhistle();
      debugPrint('🟢 Первая минута, упражнение 1');
      notifyListeners();
      return;
    }

    // Если был отдых между кругами — начинаем новый круг
    if (_isBetweenRounds) {
      _isBetweenRounds = false;
      _currentRound++;
      _currentExerciseIndex = 0;
      _isResting = false;
      if (_soundEnabled) AudioService.instance.playWhistle();
      debugPrint('🟢 Новый круг $_currentRound, упражнение 1');
      notifyListeners();
      return;
    }

    // Если был отдых между упражнениями — переходим к следующему упражнению
    if (_isResting) {
      _isResting = false;
      _currentExerciseIndex++;
      if (_currentExerciseIndex >= _exercises.length) {
        // Конец круга
        if (_currentRound < (_workout?.rounds ?? 1)) {
          _isBetweenRounds = true;
          _isResting = true; // отдых между кругами
          debugPrint('🟡 Отдых между кругами, круг $_currentRound завершён');
        } else {
          // Тренировка завершена
          _isActive = false;
          _timer?.cancel();
          debugPrint('🏁 Тренировка завершена');
        }
      } else {
        if (_soundEnabled) AudioService.instance.playWhistle();
        debugPrint('🟢 Упражнение ${_currentExerciseIndex + 1}');
      }
      notifyListeners();
      return;
    }

    // Иначе — минута только что закончилась, и мы были в упражнении.
    // Переходим к следующему упражнению или к отдыху/концу круга.
    if (_currentExerciseIndex + 1 < _exercises.length) {
      // Есть следующее упражнение — начинаем его
      _currentExerciseIndex++;
      if (_soundEnabled) AudioService.instance.playWhistle();
      debugPrint('🟢 Упражнение ${_currentExerciseIndex + 1}');
    } else {
      // Это было последнее упражнение в круге
      if (_currentRound < (_workout?.rounds ?? 1)) {
        // Есть ещё круги — отдых между кругами
        _isBetweenRounds = true;
        _isResting = true;
        debugPrint('🟡 Отдых между кругами, круг $_currentRound завершён');
      } else {
        // Последний круг, последнее упражнение — завершаем
        _isActive = false;
        _timer?.cancel();
        debugPrint('🏁 Тренировка завершена');
      }
    }
    notifyListeners();
  }

  void _onHeartRateChanged() {
    final hr = _hrService.currentHeartRate;
    if (hr <= 0) return;

    // ВСЕГДА обновляем UI (цифра пульса) — даже после самозавершения тренировки
    notifyListeners();

    // Тренировочную логику считаем только пока активна и не на паузе
    if (!_isActive || _isPaused) return;

    _heartRateHistory.add(hr);
    _chartData.add(FlSpot(_elapsedSeconds.toDouble(), hr.toDouble()));

    // Калории
    final caloriesPerMinute =
        (-55.0969 + (0.6309 * hr) + (0.1988 * _weight) + (0.2017 * _age)) /
        4.184;
    if (caloriesPerMinute > 0) _calories += caloriesPerMinute / 60.0;

    // Гистерезис
    final zones = _zones!;
    final key = zones.zoneKey(hr);
    PulseZone newZone;
    switch (key) {
      case 'rest':
        newZone = PulseZone.rest;
        break;
      case 'green':
        newZone = PulseZone.green;
        break;
      case 'yellow':
        newZone = PulseZone.yellow;
        break;
      case 'orange':
        newZone = PulseZone.orange;
        break;
      default:
        newZone = PulseZone.red;
        break;
    }

    if (newZone != _currentZone) {
      _currentZone = newZone;
      if (_soundEnabled) {
        // Только предупреждение при входе в красную зону.
        // Свисток при входе в зелёную в Тип 2 не нужен.
        if (newZone == PulseZone.red && _previousZone != PulseZone.red) {
          AudioService.instance.playWarning();
        }
      }
      debugPrint('Зона изменилась: $_currentZone, звук: $_soundEnabled');
    }
    _previousZone = newZone;
  }

  void pauseSession() {
    _isPaused = !_isPaused;
    notifyListeners();
  }

  void stopSession() {
    _isActive = false;
    _isPaused = false;
    _timer?.cancel();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _hrService.removeListener(_onHeartRateChanged);
    super.dispose();
  }
}
