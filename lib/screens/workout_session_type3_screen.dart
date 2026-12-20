import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../providers/workout_session_type3_provider.dart';
import '../models/workout.dart';
import '../data/database_helper.dart';
import '../providers/settings_provider.dart';
import '../models/workout_report.dart';
import 'workout_summary_type2_screen.dart';

class WorkoutSessionType3Screen extends StatefulWidget {
  final Workout workout;
  const WorkoutSessionType3Screen({super.key, required this.workout});

  @override
  State<WorkoutSessionType3Screen> createState() =>
      _WorkoutSessionType3ScreenState();
}

class _WorkoutSessionType3ScreenState extends State<WorkoutSessionType3Screen> {
  Map<int, String> _exerciseNames = {};

  @override
  void initState() {
    super.initState();
    WakelockPlus.enable();
    _loadWorkoutData();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    super.dispose();
  }

  Future<void> _loadWorkoutData() async {
    final exercises = await DatabaseHelper.instance.getWorkoutExercises(
      widget.workout.id!,
    );
    final allExercises = await DatabaseHelper.instance.getAllExercises();
    final nameMap = {for (var ex in allExercises) ex.id!: ex.name};
    if (!mounted) return;
    final settings = context.read<SettingsProvider>();
    setState(() {
      _exerciseNames = nameMap;
    });
    await context.read<WorkoutSessionType3Provider>().startSession(
      widget.workout,
      exercises,

      soundEnabled: settings.soundEnabled,
      age: settings.age,
      weight: settings.weight,
      prepSeconds: 10, // <-- добавьте
    );
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.workout.name)),
      body: Consumer<WorkoutSessionType3Provider>(
        builder: (context, session, _) {
          //final zone = session.currentZone;
          final bpm = session.currentHeartRate;
          final zones = session.zones;
          final pulseColor = zones != null ? zones.colorFor(bpm) : Colors.grey;

          Color bgColor;
          if (session.purpleFlash) {
            bgColor = Colors.purple.shade50;
          } else if (session.phase == IntervalPhase.rest ||
              session.phase == IntervalPhase.restBetweenRounds) {
            bgColor = Colors.blue.shade50;
          } else {
            bgColor = zones != null
                ? zones.bgColorFor(bpm)
                : Colors.green.shade50;
          }

          final currentEx = session.currentExercise;
          String exerciseName;
          if (session.phase == IntervalPhase.restBetweenRounds) {
            // Отдых между кругами — показываем первое упражнение следующего круга
            final firstEx = session.exercises.isNotEmpty
                ? session.exercises[0]
                : null;
            exerciseName = firstEx != null
                ? (_exerciseNames[firstEx.exerciseId] ?? 'Упражнение')
                : 'Новый круг';
          } else if (session.phase == IntervalPhase.rest) {
            // Отдых между упражнениями — показываем следующее упражнение
            final nextEx = session.nextExercise;
            exerciseName = nextEx != null
                ? (_exerciseNames[nextEx.exerciseId] ?? 'Упражнение')
                : 'Конец круга';
          } else if (session.phase == IntervalPhase.prep) {
            // Подготовка — показываем первое упражнение
            final firstEx = session.exercises.isNotEmpty
                ? session.exercises[0]
                : null;
            exerciseName = firstEx != null
                ? (_exerciseNames[firstEx.exerciseId] ?? 'Упражнение')
                : 'Приготовьтесь';
          } else {
            // Работа — текущее упражнение
            exerciseName = currentEx != null
                ? (_exerciseNames[currentEx.exerciseId] ?? 'Упражнение')
                : 'Конец круга';
          }

          final phaseText = session.phase == IntervalPhase.prep
              ? 'ПОДГОТОВКА'
              : (session.phase == IntervalPhase.work
                    ? 'РАБОТА'
                    : (session.phase == IntervalPhase.rest
                          ? 'ОТДЫХ'
                          : (session.phase == IntervalPhase.restBetweenRounds
                                ? 'МЕЖДУ КРУГАМИ'
                                : 'ЗАВЕРШЕНО')));

          return Column(
            children: [
              // === ИНДИКАТОР ПЕРЕПОДКЛЮЧЕНИЯ ===
              if (session.hrService.isReconnecting)
                Container(
                  color: Colors.orange.shade100,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.orange,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          session.hrService.statusMessage,
                          style: const TextStyle(
                            color: Colors.orange,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              if (!session.hrService.isConnected &&
                  !session.hrService.isReconnecting)
                Container(
                  color: Colors.red.shade100,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.bluetooth_disabled,
                        color: Colors.red,
                        size: 18,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Пульсометр отключён. Пульс: --',
                          style: const TextStyle(
                            color: Colors.red,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              // === ОСНОВНОЙ КОНТЕНТ ===
              Expanded(
                child: SafeArea(
                  child: Container(
                    color: bgColor,
                    child: Column(
                      children: [
                        // Статистика
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildStat(
                                'Круг',
                                '${session.currentRound}/${widget.workout.rounds}',
                              ),
                              _buildStat('Фаза', phaseText),
                              _buildStat(
                                'Осталось',
                                _formatTime(session.phaseSecondsRemaining),
                              ),
                            ],
                          ),
                        ),

                        // Пульс и метроном
                        Expanded(
                          flex: 3,
                          child: Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                // Пульс
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${session.currentHeartRate}',
                                      style: TextStyle(
                                        fontSize: 72,
                                        fontWeight: FontWeight.bold,
                                        color: pulseColor,
                                      ),
                                    ),
                                    const Text(
                                      'уд/мин',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ],
                                ),
                                // Повторения
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${session.repCount}',
                                      style: const TextStyle(
                                        fontSize: 72,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue,
                                      ),
                                    ),
                                    const Text(
                                      'повторений',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ],
                                ),
                                // Таймер (обратный отсчёт фазы)
                                Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      _formatTime(
                                        session.phaseSecondsRemaining,
                                      ),
                                      style: TextStyle(
                                        fontSize: 42,
                                        fontWeight: FontWeight.bold,
                                        color:
                                            session.phase == IntervalPhase.work
                                            ? Colors.green
                                            : Colors.grey,
                                      ),
                                    ),
                                    const Text(
                                      'осталось',
                                      style: TextStyle(fontSize: 14),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Упражнение
                        Expanded(
                          flex: 2,
                          child: Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    phaseText,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    session.phase == IntervalPhase.rest
                                        ? 'Следующее: ${session.nextExercise != null ? (_exerciseNames[session.nextExercise!.exerciseId] ?? 'Упражнение') : 'Конец круга'}'
                                        : exerciseName,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (session.phase == IntervalPhase.work)
                                    Text(
                                      'Работа: ${session.phaseSecondsRemaining} сек',
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),

                        // Кнопки
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              ElevatedButton.icon(
                                onPressed: session.pauseSession,
                                icon: Icon(
                                  session.isPaused
                                      ? Icons.play_arrow
                                      : Icons.pause,
                                  size: 18,
                                ),
                                label: Text(
                                  session.isPaused ? 'Продолжить' : 'Пауза',
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  session.stopSession();
                                  await WakelockPlus.disable();

                                  WorkoutReport? report;
                                  if (session.workout != null) {
                                    report = WorkoutReport(
                                      workoutId: session.workout!.id!,
                                      workoutName: session.workout!.name,
                                      date: DateTime.now(),
                                      durationSeconds: session.elapsedSeconds,
                                      calories: session.calories,
                                      zone1Seconds: session.zone1Seconds,
                                      zone2Seconds: session.zone2Seconds,
                                      zone3Seconds: session.zone3Seconds,
                                      heartRateHistory:
                                          session.heartRateHistory,
                                    );
                                    try {
                                      await DatabaseHelper.instance
                                          .saveWorkoutReport(report);
                                      debugPrint(
                                        'Отчёт сохранён: ${report.workoutName}',
                                      );
                                    } catch (e) {
                                      debugPrint(
                                        'Ошибка сохранения отчёта: $e',
                                      );
                                    }
                                  }

                                  if (mounted) {
                                    if (report != null) {
                                      Navigator.pushReplacement(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              WorkoutSummaryType2Screen(
                                                report: report!,
                                              ),
                                        ),
                                      );
                                    } else {
                                      Navigator.pop(context);
                                    }
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                ),
                                icon: const Icon(Icons.stop, size: 18),
                                label: const Text(
                                  'Завершить',
                                  style: TextStyle(fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStat(String label, String value) {
    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        Text(
          value,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
