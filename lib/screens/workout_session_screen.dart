import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/workout_session_provider.dart';

import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../data/database_helper.dart';

import 'package:wakelock_plus/wakelock_plus.dart'; // <-- добавьте импорт
import '../providers/settings_provider.dart';
import 'workout_summary_screen.dart'; // <-- добавьте импорт

class WorkoutSessionScreen extends StatefulWidget {
  final Workout workout;

  const WorkoutSessionScreen({super.key, required this.workout});

  @override
  State<WorkoutSessionScreen> createState() => _WorkoutSessionScreenState();
}

class _WorkoutSessionScreenState extends State<WorkoutSessionScreen> {
  bool _showDetails = false;
  List<WorkoutExercise> _exercises = [];
  Map<int, String> _exerciseNames = {}; // id -> name

  @override
  void initState() {
    super.initState();
    _loadWorkoutData();
    WakelockPlus.enable(); // <-- держим экран включённым
  }

  @override
  void dispose() {
    WakelockPlus.disable(); // <-- отпускаем экран
    super.dispose();
  }

  Future<void> _loadWorkoutData() async {
    final exercises = await DatabaseHelper.instance.getWorkoutExercises(
      widget.workout.id!,
    );
    final allExercises = await DatabaseHelper.instance.getAllExercises();
    final nameMap = {for (var ex in allExercises) ex.id!: ex.name};

    if (!mounted) return;

    // Получаем настройки ПЕРЕД запуском сессии
    final settings = context.read<SettingsProvider>();
    print(
      '=== [SESSION] Запуск с настройками: sound=${settings.soundEnabled} ===',
    );

    setState(() {
      _exercises = exercises;
      _exerciseNames = nameMap;
    });

    // Запускаем сессию с настройками
    await context.read<WorkoutSessionProvider>().startSession(
      widget.workout,
      exercises,

      soundEnabled: settings.soundEnabled,
      age: settings.age,
      weight: settings.weight,
    );
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _zoneLabel(PulseZone z) {
    switch (z) {
      case PulseZone.rest:
        return '⚪ ВОССТАНОВЛЕНИЕ';
      case PulseZone.green:
        return '🟢 МОЖНО НАЧИНАТЬ';
      case PulseZone.yellow:
        return '🟡 ЛЁГКАЯ НАГРУЗКА';
      case PulseZone.orange:
        return '🟠 ПОРОГОВАЯ ЗОНА';
      case PulseZone.red:
        return '🔴 ПУЛЬС ВЫСОКИЙ';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.workout.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'Информация о тренировке',
            onPressed: () => setState(() => _showDetails = !_showDetails),
          ),
        ],
      ),
      body: Consumer<WorkoutSessionProvider>(
        builder: (context, session, _) {
          final bpm = session.currentHeartRate;
          final zones = session.zones;
          final bgColor = zones != null
              ? zones.bgColorFor(bpm)
              : Colors.grey.shade100;
          final pulseColor = zones != null ? zones.colorFor(bpm) : Colors.grey;
          final zone = session.currentZone;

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
                        // Верхняя панель со статистикой
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              _buildStat(
                                'Время',
                                _formatTime(session.elapsedSeconds),
                              ),
                              _buildStat(
                                'Калории',
                                session.calories.toStringAsFixed(1),
                              ),
                            ],
                          ),
                        ),

                        // Большой пульс
                        Expanded(
                          flex: 2,
                          child: Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${session.currentHeartRate}',
                                  style: TextStyle(
                                    fontSize: 120,
                                    fontWeight: FontWeight.bold,
                                    color: pulseColor,
                                  ),
                                ),
                                const Text(
                                  'уд/мин',
                                  style: TextStyle(fontSize: 20),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  _zoneLabel(zone),
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: pulseColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Блок с упражнениями (по кнопке)
                        if (_showDetails)
                          Expanded(
                            flex: 1,
                            child: Card(
                              margin: const EdgeInsets.all(8),
                              child: ListView.builder(
                                itemCount: _exercises.length,
                                itemBuilder: (context, index) {
                                  final ex = _exercises[index];
                                  return ListTile(
                                    dense: true,
                                    leading: CircleAvatar(
                                      child: Text('${index + 1}'),
                                    ),
                                    title: Text(
                                      _exerciseNames[ex.exerciseId] ??
                                          'Упражнение',
                                    ),
                                    trailing: Text('${ex.reps} раз'),
                                  );
                                },
                              ),
                            ),
                          ),

                        // Кнопки управления
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              ElevatedButton.icon(
                                onPressed: session.pauseSession,
                                icon: Icon(
                                  session.isPaused
                                      ? Icons.play_arrow
                                      : Icons.pause,
                                ),
                                label: Text(
                                  session.isPaused ? 'Продолжить' : 'Пауза',
                                ),
                              ),
                              ElevatedButton.icon(
                                onPressed: () async {
                                  session.stopSession();
                                  await WakelockPlus.disable();
                                  if (mounted) {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const WorkoutSummaryScreen(),
                                      ),
                                    );
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.red,
                                ),
                                icon: const Icon(Icons.stop),
                                label: const Text('Завершить'),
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
