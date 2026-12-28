import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../services/heart_rate_service.dart';
import '../services/audio_service.dart';
import 'package:fl_chart/fl_chart.dart'; // <-- добавьте
import '../models/heart_rate_zones.dart';

enum PulseZone { rest, green, yellow, orange, red }

class WorkoutSessionProvider extends ChangeNotifier {
  final HeartRateService _hrService;
  Workout? _workout;
  List<WorkoutExercise> _exercises = [];

  int _minPulse = 120;
  int _maxPulse = 160;
  bool _soundEnabled = true;

  // Профиль для калорий
  int _age = 30;
  double _weight = 80.0;

  HeartRateZones? _zones;
  int _maxHr = 0;
  PulseZone? _previousZone; // для «однократного» свистка при входе в зелёную

  PulseZone _currentZone = PulseZone.green;
  bool _isActive = false;
  bool _isPaused = false;

  // Три зоны для аналитики (в секундах)
  int _zone1Seconds = 0; // Зелёная (50–70% от maxHR)
  int _zone2Seconds = 0; // Жёлтая (70–85%)
  int _zone3Seconds = 0; // Красная (>85%)

  // Статистика
  final List<int> _heartRateHistory = []; // Только значения пульса
  final List<FlSpot> _chartData =
      []; // Точки для графика (x = секунда, y = пульс)
  int _elapsedSeconds = 0;
  double _calories = 0.0;

  // Время в зонах (в секундах)
  int _greenZoneSeconds = 0;
  int _redZoneSeconds = 0;

  Timer? _timer;

  WorkoutSessionProvider(this._hrService) {
    _hrService.addListener(_onHeartRateChanged);
  }

  // Геттеры
  Workout? get workout => _workout;
  List<WorkoutExercise> get exercises => _exercises;
  int get minPulse => _minPulse;
  int get maxPulse => _maxPulse;
  PulseZone get currentZone => _currentZone;
  bool get isActive => _isActive;
  bool get isPaused => _isPaused;
  List<int> get heartRateHistory => List.unmodifiable(_heartRateHistory);
  List<FlSpot> get chartData => List.unmodifiable(_chartData);
  int get elapsedSeconds => _elapsedSeconds;
  double get calories => _calories;
  int get greenZoneSeconds => _greenZoneSeconds;
  int get redZoneSeconds => _redZoneSeconds;
  int get currentHeartRate => _hrService.currentHeartRate;

  int get zone1Seconds => _zone1Seconds;
  int get zone2Seconds => _zone2Seconds;
  int get zone3Seconds => _zone3Seconds;

  HeartRateZones? get zones => _zones;

  HeartRateService get hrService => _hrService;

  Future<void> startSession(
    Workout workout,
    List<WorkoutExercise> exercises, {
    int minPulse = 125,
    int maxPulse = 160,
    bool soundEnabled = true,
    int age = 51,
    double weight = 103.0,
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

    _heartRateHistory.clear();
    _chartData.clear();
    _elapsedSeconds = 0;
    _calories = 0.0;
    _greenZoneSeconds = 0;
    _redZoneSeconds = 0;

    _zone1Seconds = 0;
    _zone2Seconds = 0;
    _zone3Seconds = 0;

    _isActive = true;
    _isPaused = false;
    _currentZone = PulseZone.green;

    _currentZone = PulseZone.rest; // до первого измерения — нейтрально

    await AudioService.instance.warmUp();
    _startTimer();
    notifyListeners();
  }

  void _onHeartRateChanged() {
    if (!_isActive || _isPaused) return;
    final hr = _hrService.currentHeartRate;
    if (hr <= 0) return;

    print(
      '=== [SESSION] Пульс: $hr, зона: $_currentZone, min: $_minPulse, max: $_maxPulse ===',
    );

    // 1. Сохраняем для графика
    _heartRateHistory.add(hr);
    _chartData.add(FlSpot(_elapsedSeconds.toDouble(), hr.toDouble()));

    // 2. Расчёт калорий
    final caloriesPerMinute =
        (-55.0969 + (0.6309 * hr) + (0.1988 * _weight) + (0.2017 * _age)) /
        4.184;
    if (caloriesPerMinute > 0) {
      _calories += caloriesPerMinute / 60.0;
    }

    // 3. Определяем зону по стандартным % от Max HR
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

    // 4. Если зона изменилась — переключаем и (опционально) звук
    if (newZone != _currentZone) {
      _currentZone = newZone;
      if (_soundEnabled) {
        // Свисток — один раз при входе в зелёную, если до этого пульс был
        // в жёлтой, оранжевой или красной (т.е. опустился после нагрузки).
        // При переходе из серой (rest) в зелёную — тишина.
        if (newZone == PulseZone.green &&
            (_previousZone == PulseZone.yellow ||
                _previousZone == PulseZone.orange ||
                _previousZone == PulseZone.red)) {
          AudioService.instance.playWhistle();
        }
        // Предупреждение — один раз при входе в красную зону
        if (newZone == PulseZone.red && _previousZone != PulseZone.red) {
          AudioService.instance.playWarning();
        }
      }
      debugPrint('Зона изменилась: $_currentZone, звук: $_soundEnabled');
    }
    _previousZone = newZone;

    notifyListeners();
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

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_isActive && !_isPaused) {
        _elapsedSeconds++;
        // Начисляем время в зону тренировки (для графика)
        if (_currentZone == PulseZone.green || _currentZone == PulseZone.rest) {
          _greenZoneSeconds++;
        } else if (_currentZone == PulseZone.red) {
          _redZoneSeconds++;
        }
        // Начисляем время в аналитические зоны (по % от макс. пульса)
        // Начисляем время в аналитические зоны по тем же порогам,
        // что и на экране (HeartRateZones)
        final currentHR = _hrService.currentHeartRate;
        if (currentHR > 0 && _zones != null) {
          final key = _zones!.zoneKey(currentHR);
          switch (key) {
            case 'rest':
            case 'green':
              _zone1Seconds++; // до 70% Max HR
              break;
            case 'yellow':
            case 'orange':
              _zone2Seconds++; // 70–90% Max HR
              break;
            case 'red':
              _zone3Seconds++; // >90% Max HR
              break;
          }
        }
        notifyListeners();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _hrService.removeListener(_onHeartRateChanged);
    super.dispose();
  }
}
