import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:fl_chart/fl_chart.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../services/heart_rate_service.dart';
import '../services/audio_service.dart';
import '../models/heart_rate_zones.dart';

enum PulseZone { rest, green, yellow, orange, red }

enum IntervalPhase { prep, work, rest, restBetweenRounds, finished }

class WorkoutSessionType3Provider extends ChangeNotifier {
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

  // Для метронома — привязка к абсолютному времени старта
  DateTime? _metronomeStart;
  int _metronomeTickIndex = 0;

  int _currentRound = 1;
  int _currentExerciseIndex = 0;
  IntervalPhase _phase = IntervalPhase.work;
  int _phaseSecondsRemaining = 0;
  bool _isActive = false;
  bool _isPaused = false;
  PulseZone _currentZone = PulseZone.green;

  // Метроном
  // bool _metronomeEnabled = false;
  // int _metronomeBpm = 20;
  Timer? _metronomeTimer;
  bool _metronomeBeat = false; // для визуального мигания

  // Статистика
  final List<int> _heartRateHistory = [];
  final List<FlSpot> _chartData = [];
  int _elapsedSeconds = 0;
  double _calories = 0.0;
  int _zone1Seconds = 0;
  int _zone2Seconds = 0;
  int _zone3Seconds = 0;

  Timer? _timer;

  WorkoutSessionType3Provider(this._hrService) {
    _hrService.addListener(_onHeartRateChanged);
  }

  //int _prepSeconds = 10;
  int _prepSecondsRemaining = 0;
  bool _isPrep = false;
  bool _warningPlayed = false;

  bool _purpleFlash = false;
  bool get purpleFlash => _purpleFlash;

  Timer? _purpleFlashTimer;

  bool _trainingSoundPlaying = false;
  Timer? _trainingSoundTimer;

  bool _tenSecondsPlayed = false;

  int _repCount = 0;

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
  IntervalPhase get phase => _phase;
  int get phaseSecondsRemaining => _phaseSecondsRemaining;
  // bool get metronomeEnabled => _metronomeEnabled;
  // int get metronomeBpm => _metronomeBpm;
  bool get metronomeBeat => _metronomeBeat;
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

  WorkoutExercise? get nextExercise {
    if (_currentExerciseIndex + 1 < _exercises.length)
      return _exercises[_currentExerciseIndex + 1];
    return null;
  }

  HeartRateService get hrService => _hrService;

  int get repCount => _repCount;

  HeartRateZones? get zones => _zones;

  void _incrementRep() {
    if (_phase == IntervalPhase.work) {
      _repCount++;
      notifyListeners();
    }
  }

  void _resetRepCount() {
    _repCount = 0;
    notifyListeners();
  }

  void _triggerPurpleFlash() {
    _purpleFlash = true;
    notifyListeners();
    _purpleFlashTimer?.cancel();
    _purpleFlashTimer = Timer(const Duration(milliseconds: 150), () {
      _purpleFlash = false;
      notifyListeners();
    });
  }

  /// Проигрывает тренировочный звук и блокирует пульсовые звуки на 2 секунды
  void _playTrainingSound(Future<void> Function() sound) {
    _trainingSoundTimer?.cancel();
    _trainingSoundPlaying = true;
    sound();
    _trainingSoundTimer = Timer(const Duration(seconds: 2), () {
      _trainingSoundPlaying = false;
    });
  }

  Future<void> startSession(
    Workout workout,
    List<WorkoutExercise> exercises, {
    int minPulse = 120,
    int maxPulse = 160,
    bool soundEnabled = true,
    int age = 30,
    double weight = 80.0,
    bool metronomeEnabled = false,
    // int metronomeBpm = 20,
    int prepSeconds = 10,
  }) async {
    // ... все присвоения как были ...
    _workout = workout;

    // <-- ДОБАВЬТЕ ЭТУ СТРОКУ
    debugPrint(
      '=== [SESSION] startSession: name=${workout.name}, type=${workout.type}, '
      'restEx=${workout.restBetweenExercises}, restRounds=${workout.restBetweenRounds}, ',
    );

    _exercises = exercises;
    _minPulse = minPulse;
    _maxPulse = maxPulse;
    _soundEnabled = soundEnabled;
    _age = age;
    _weight = weight;
    _maxHr = 220 - _age;
    _zones = HeartRateZones(maxHr: _maxHr);
    _previousZone = null;

    _currentRound = 1;
    _currentExerciseIndex = 0;
    _phase = IntervalPhase.prep;
    _phaseSecondsRemaining = prepSeconds;
    _isPrep = prepSeconds > 0;
    _prepSecondsRemaining = prepSeconds;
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
    _warningPlayed = false;

    // --- ГЛАВНОЕ: прогреваем звуки и ждём ---
    await AudioService.instance.warmUp();
    debugPrint('=== [SESSION] Прогрев звуков завершён, стартуем таймер ===');

    _resetRepCount(); // <-- добавьте

    _startTimer();
    //if (_metronomeEnabled) _startMetronome();
    notifyListeners();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!_isActive || _isPaused) return;

      // Если идёт подготовка (только для первой фазы)
      if (_isPrep) {
        _prepSecondsRemaining--;
        _phaseSecondsRemaining--; // <-- добавьте эту строку

        // За 7 секунд до конца подготовки
        if (_prepSecondsRemaining == 7 && _soundEnabled) {
          _playTrainingSound(() => AudioService.instance.playPrepare());
          debugPrint('🟡 Осталось 7 секунд до начала работы');
        }

        // За 3 секунды до конца подготовки — ничего не играем (тишина)

        // Когда подготовка закончилась — играем «Работа»
        if (_prepSecondsRemaining <= 0) {
          _isPrep = false;
          _phase = IntervalPhase.work;
          _resetRepCount(); // <-- добавьте
          _phaseSecondsRemaining = _exercises[0].durationSeconds;
          if (_soundEnabled)
            _playTrainingSound(() => AudioService.instance.playWork());
          _startMetronome(); // <-- ДОБАВЬТЕ ЗДЕСЬ
          debugPrint('🟢 Подготовка завершена, начинаем работу');
        }

        // За 7 секунд до конца отдыха
        if ((_phase == IntervalPhase.rest ||
                _phase == IntervalPhase.restBetweenRounds) &&
            _phaseSecondsRemaining == 7 &&
            !_warningPlayed) {
          _warningPlayed = true;
          if (_soundEnabled)
            _playTrainingSound(() => AudioService.instance.playPrepare());
          debugPrint('🟡 Осталось 7 секунд до конца отдыха');
        }

        notifyListeners();
        return;
      }

      _elapsedSeconds++;
      _phaseSecondsRemaining--;

      if (_phase == IntervalPhase.work) {
        // За 10 секунд до конца работы — «10 секунд»
        if (_phaseSecondsRemaining == 10 && !_tenSecondsPlayed) {
          _tenSecondsPlayed = true;
          if (_soundEnabled)
            _playTrainingSound(() => AudioService.instance.playTenSeconds());
          debugPrint('🟡 Осталось 10 секунд до конца работы');
        }
      }

      // Предупреждение за 5 сек до конца отдыха (чтобы приготовиться к работе)
      if ((_phase == IntervalPhase.rest ||
              _phase == IntervalPhase.restBetweenRounds) &&
          _phaseSecondsRemaining == 7 &&
          !_warningPlayed) {
        _warningPlayed = true;
        if (_soundEnabled) AudioService.instance.playPrepare();
        debugPrint('🟡 Осталось 7 секунд до конца отдыха (prepare)');
      }

      // Начисляем время в зоны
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
      if (_phaseSecondsRemaining <= 0) {
        _onPhaseEnd();
      }
      notifyListeners();
    });
  }

  void _onPhaseEnd() {
    if (_phase == IntervalPhase.work) {
      if (_soundEnabled)
        _playTrainingSound(() => AudioService.instance.playStop());

      _tenSecondsPlayed = false; // сброс для следующей работы

      _stopMetronome(); // <-- останавливаем метроном на отдыхе

      if (_currentExerciseIndex < _exercises.length - 1) {
        _phase = IntervalPhase.rest;
        _phaseSecondsRemaining = _workout?.restBetweenExercises ?? 30;
        _warningPlayed = false;

        // НЕ играем rest сразу — он обрывает stop
        // Вместо этого — через 2 секунды
        if (_soundEnabled) {
          Future.delayed(const Duration(milliseconds: 1500), () {
            AudioService.instance.playRest();
          });
        }
        debugPrint('🟡 Отдых между упражнениями');
      } else {
        if (_currentRound < (_workout?.rounds ?? 1)) {
          _phase = IntervalPhase.restBetweenRounds;
          _phaseSecondsRemaining = _workout?.restBetweenRounds ?? 60;
          _warningPlayed = false;
          if (_soundEnabled) {
            Future.delayed(const Duration(milliseconds: 1500), () {
              AudioService.instance.playRest();
            });
          }
          debugPrint('🟡 Отдых между кругами');
        } else {
          _phase = IntervalPhase.finished;
          _isActive = false;
          _timer?.cancel();
          _stopMetronome();
          debugPrint('🏁 Тренировка завершена');
        }
      }
    } else if (_phase == IntervalPhase.rest) {
      _currentExerciseIndex++;
      _phase = IntervalPhase.work;
      _resetRepCount(); // <-- добавьте
      _tenSecondsPlayed = false;
      _phaseSecondsRemaining =
          _exercises[_currentExerciseIndex].durationSeconds;
      _warningPlayed = false;
      if (_soundEnabled)
        _playTrainingSound(() => AudioService.instance.playWork());
      _startMetronome(); // <-- запускаем метроном
      debugPrint('🟢 Упражнение ${_currentExerciseIndex + 1}');
    } else if (_phase == IntervalPhase.restBetweenRounds) {
      _currentRound++;
      _currentExerciseIndex = 0;
      _phase = IntervalPhase.work;
      _resetRepCount(); // <-- добавьте
      _tenSecondsPlayed = false;
      _phaseSecondsRemaining = _exercises[0].durationSeconds;
      _warningPlayed = false;
      if (_soundEnabled)
        _playTrainingSound(() => AudioService.instance.playWork());
      _startMetronome(); // <-- запускаем метроном
      debugPrint('🟢 Новый круг $_currentRound');
    }
    notifyListeners();
  }

  void _onHeartRateChanged() {
    final hr = _hrService.currentHeartRate;
    if (hr <= 0) return;

    // ВСЕГДА обновляем UI (цифра пульса) — даже после самозавершения тренировки
    notifyListeners();

    // Тренировочную логику (зоны, калории, история) считаем только пока активна
    if (!_isActive || _isPaused) return;

    _heartRateHistory.add(hr);
    _chartData.add(FlSpot(_elapsedSeconds.toDouble(), hr.toDouble()));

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
        // Свисток — один раз при входе в зелёную, если до этого пульс был
        // в жёлтой, оранжевой или красной (т.е. опустился после нагрузки).
        // При переходе из серой (rest) в зелёную — тишина.
        if (newZone == PulseZone.orange && _previousZone == PulseZone.red) {
          AudioService.instance.playPulseNormal();
        }
        // Только предупреждение при входе в красную зону.
        if (newZone == PulseZone.red && _previousZone != PulseZone.red) {
          AudioService.instance.playWarning();
        }
      }
      debugPrint('Зона изменилась: $_currentZone, звук: $_soundEnabled');
    }
    _previousZone = newZone;
  }

  void _startMetronome() {
    _stopMetronome();

    final currentBpm = currentExercise?.metronomeBpm ?? 0;
    debugPrint(
      '=== [SESSION] _startMetronome: currentBpm=$currentBpm, currentExercise=${currentExercise?.exerciseId} ===',
    );
    if (currentBpm <= 0) return;

    _metronomeStart = DateTime.now();
    _metronomeTickIndex = 0;

    // Первый удар — ровно на первой секунде (в момент старта)
    _fireMetronomeTick();
    _scheduleNextMetronomeTick(currentBpm);
  }

  void _scheduleNextMetronomeTick(int bpm) {
    final intervalMs = (60000 / bpm).round();
    _metronomeTickIndex++;
    final target = _metronomeStart!.add(
      Duration(milliseconds: intervalMs * _metronomeTickIndex),
    );
    final delay = target.difference(DateTime.now());
    _metronomeTimer = Timer(delay.isNegative ? Duration.zero : delay, () {
      if (!_isActive || _isPaused) return;
      _fireMetronomeTick();
      _scheduleNextMetronomeTick(bpm);
    });
  }

  void _fireMetronomeTick() {
    if (!_isActive || _isPaused) return;
    _metronomeBeat = !_metronomeBeat;
    if (_soundEnabled && !_trainingSoundPlaying) {
      AudioService.instance.playMetronome();
    }
    _incrementRep();
    _triggerPurpleFlash();
    notifyListeners();
  }

  void _stopMetronome() {
    _metronomeTimer?.cancel();
    _metronomeTimer = null;
    _metronomeBeat = false;
    _metronomeStart = null;
    _metronomeTickIndex = 0;
  }

  void pauseSession() {
    _isPaused = !_isPaused;
    if (!_isPaused && _phase == IntervalPhase.work) {
      _startMetronome(); // перезапуск с первого удара
    } else if (_isPaused) {
      _stopMetronome();
    }
    notifyListeners();
  }

  void stopSession() {
    _isActive = false;
    _isPaused = false;
    _timer?.cancel();
    _stopMetronome();
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _stopMetronome();
    _purpleFlashTimer?.cancel();
    _trainingSoundTimer?.cancel(); // <-- добавьте
    _hrService.removeListener(_onHeartRateChanged);
    super.dispose();
  }
}
