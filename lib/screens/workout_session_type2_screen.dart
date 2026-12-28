import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import '../providers/workout_session_type2_provider.dart';
//import '../services/heart_rate_service.dart';
import '../models/workout.dart';
//import '../models/workout_exercise.dart';
import '../data/database_helper.dart';
import '../providers/settings_provider.dart';
import '../models/workout_report.dart';
//import '../data/database_helper.dart';
//import 'workout_summary_screen.dart';
import 'workout_summary_type2_screen.dart';

class WorkoutSessionType2Screen extends StatefulWidget {
  final Workout workout;
  const WorkoutSessionType2Screen({super.key, required this.workout});

  @override
  State<WorkoutSessionType2Screen> createState() =>
      _WorkoutSessionType2ScreenState();
}

class _WorkoutSessionType2ScreenState extends State<WorkoutSessionType2Screen> {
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
      // Уберите: _exercises = exercises;
    });
    await context.read<WorkoutSessionType2Provider>().startSession(
      widget.workout,
      exercises,

      soundEnabled: settings.soundEnabled,
      age: settings.age,
      weight: settings.weight,
      prepSeconds: 10, // <-- добавьте
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.workout.name)),
      body: Consumer<WorkoutSessionType2Provider>(
        builder: (context, session, _) {
          final bpm = session.currentHeartRate;
          final zones = session.zones;
          final bgColor = zones != null
              ? zones.bgColorFor(bpm)
              : Colors.grey.shade100;
          final pulseColor = zones != null ? zones.colorFor(bpm) : Colors.grey;

          final currentEx = session.currentExercise;
          final exerciseName = currentEx != null
              ? (_exerciseNames[currentEx.exerciseId] ?? 'Упражнение')
              : 'Конец круга';
          final reps = currentEx?.reps ?? 0;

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
                        // Верхняя панель со статистикой (компактная)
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
                              _buildStat(
                                'Секунда',
                                '${session.secondsInMinute}/60',
                              ),
                              if (session.isPrep)
                                _buildStat(
                                  'Подготовка',
                                  '${session.prepSecondsRemaining}с',
                                ),
                            ],
                          ),
                        ),

                        // Пульс (уменьшен)
                        Expanded(
                          flex: 2,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${session.currentHeartRate}',
                                  style: TextStyle(
                                    fontSize: 80,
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
                          ),
                        ),

                        // Упражнение (компактное)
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
                                    !session.isActive && !session.isPrep
                                        ? 'ТРЕНИРОВКА ЗАВЕРШЕНА'
                                        : (session.isPrep
                                              ? 'ПОДГОТОВКА'
                                              : (session.isBetweenRounds
                                                    ? 'ОТДЫХ МЕЖДУ КРУГАМИ'
                                                    : (session.isResting
                                                          ? 'ОТДЫХ'
                                                          : 'РАБОТА'))),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    !session.isActive && !session.isPrep
                                        ? '—'
                                        : (session.isPrep
                                              ? 'Приготовьтесь...'
                                              : exerciseName),
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  const SizedBox(height: 8),
                                  if (!session.isPrep && session.isActive)
                                    Text(
                                      'Повторений: $reps',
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
                                  final session = context
                                      .read<WorkoutSessionType2Provider>();
                                  session.stopSession();
                                  await WakelockPlus.disable();
                                  // 1. Объявляем report ДО if, чтобы он был виден дальше
                                  WorkoutReport? report;

                                  // Сохраняем отчёт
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
                                    // Переходим на экран результатов, как в Типе 1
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
                                    // Если по какой-то причине отчёта нет — просто закрываем экран
                                    Navigator.pop(context);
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
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey)),
        Text(
          value,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
