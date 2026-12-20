import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/workout_builder_provider.dart';
import '../providers/exercise_provider.dart';
import '../data/database_helper.dart';
import '../models/exercise.dart';
import '../data/metronome_presets.dart';
import '../models/workout_exercise.dart';

class WorkoutBuilderScreen extends StatefulWidget {
  const WorkoutBuilderScreen({super.key});

  @override
  State<WorkoutBuilderScreen> createState() => _WorkoutBuilderScreenState();
}

class _WorkoutBuilderScreenState extends State<WorkoutBuilderScreen> {
  final _nameController = TextEditingController();
  final _restExController = TextEditingController(); // <-- новый
  final _restRoundsController = TextEditingController(); // <-- новый
  //final _metronomeBpmController = TextEditingController(); // <-- новый

  @override
  void initState() {
    super.initState();
    final builder = context.read<WorkoutBuilderProvider>();
    _restExController.text = '${builder.restBetweenExercises}';
    _restRoundsController.text = '${builder.restBetweenRounds}';
    //_metronomeBpmController.text = '${builder.metronomeBpm}';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _restExController.dispose();
    _restRoundsController.dispose();
    //_metronomeBpmController.dispose();
    super.dispose();
  }

  Future<void> _saveWorkout() async {
    final provider = context.read<WorkoutBuilderProvider>();

    // <-- ДОБАВЬТЕ
    debugPrint(
      '=== [BUILDER] Сохраняем: restEx=${provider.restBetweenExercises}, restRounds=${provider.restBetweenRounds}, ',
    );

    if (!provider.isValid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Введите название и добавьте упражнения')),
      );
      return;
    }

    try {
      final workout = provider.buildWorkout();
      print(
        'Сохраняем тренировку: ${workout.name}, упражнений: ${workout.exercises.length}',
      );
      final id = await DatabaseHelper.instance.createWorkout(workout);
      print('Сохранено с ID: $id');

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Тренировка сохранена!'),
          backgroundColor: Colors.green,
        ),
      );
      provider.reset();
      _nameController.clear();
      Navigator.pop(context, true); // <-- вернуть true
    } catch (e) {
      print('ОШИБКА СОХРАНЕНИЯ: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка сохранения: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _pickExercise() async {
    final exerciseProvider = context.read<ExerciseProvider>();
    if (exerciseProvider.allExercises.isEmpty) {
      await exerciseProvider.loadExercises();
    }
    if (!mounted) return;

    final selected = await showModalBottomSheet<Exercise>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.3,
        expand: false,
        builder: (context, scrollController) {
          // Группируем упражнения по категориям
          final grouped = exerciseProvider.groupedExercises;
          final categories = grouped.keys.toList();

          return Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Выберите упражнение',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: categories.length,
                  itemBuilder: (context, index) {
                    final category = categories[index];
                    final exercises = grouped[category]!;

                    return ExpansionTile(
                      title: Text(
                        category,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text('${exercises.length} упражнений'),
                      children: exercises.map((ex) {
                        return ListTile(
                          title: Text(ex.name),
                          subtitle: Text(
                            ex.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => Navigator.pop(context, ex),
                        );
                      }).toList(),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );

    if (selected != null && mounted) {
      context.read<WorkoutBuilderProvider>().addExercise(selected);
    }
  }

  Future<void> _showMetronomeDialog(
    BuildContext context,
    int index,
    WorkoutExercise we,
    String exerciseName,
  ) async {
    final builder = context.read<WorkoutBuilderProvider>();
    final presets = ExerciseMetronomePresets.forExercise(exerciseName);

    int? selectedBpm = we.metronomeBpm > 0 ? we.metronomeBpm : null;

    await showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('Метроном: $exerciseName'),
          content: SingleChildScrollView(
            // <-- ДОБАВЬТЕ ЭТО
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (presets != null) ...[
                  const Text(
                    'Пресеты:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  ...presets.map(
                    (p) => RadioListTile<int>(
                      title: Text('${p.name} (${p.bpm} RPM)'),
                      value: p.bpm,
                      groupValue: selectedBpm,
                      onChanged: (v) => setState(() => selectedBpm = v),
                      dense: true, // <-- уменьшает высоту
                    ),
                  ),
                  const Divider(),
                ],
                const Text(
                  'Произвольное значение:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                TextField(
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'BPM',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    final n = int.tryParse(v);
                    setState(() => selectedBpm = n);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                builder.updateMetronomeBpm(index, 0);
                Navigator.pop(context);
              },
              child: const Text('Выключить'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Отмена'),
            ),
            ElevatedButton(
              onPressed: () {
                if (selectedBpm != null && selectedBpm! > 0) {
                  builder.updateMetronomeBpm(index, selectedBpm!);
                }
                Navigator.pop(context);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Новая тренировка'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: _saveWorkout,
            tooltip: 'Сохранить',
          ),
        ],
      ),
      body: Consumer2<WorkoutBuilderProvider, ExerciseProvider>(
        builder: (context, builder, exerciseProvider, _) {
          // Функция для получения названия упражнения по ID
          String getExerciseName(int id) {
            final ex = exerciseProvider.allExercises.firstWhere(
              (e) => e.id == id,
              orElse: () => Exercise(
                id: id,
                name: 'Неизвестно',
                description: '',
                category: '',
              ),
            );
            return ex.name;
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Название
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Название тренировки',
                  border: OutlineInputBorder(),
                ),
                onChanged: builder.setName,
              ),
              const SizedBox(height: 16),

              // Тип
              DropdownButtonFormField<String>(
                value: builder.type,
                decoration: const InputDecoration(
                  labelText: 'Тип тренировки',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'pulse',
                    child: Text('По пульсу (Тип 1)'),
                  ),
                  DropdownMenuItem(
                    value: 'minute',
                    child: Text('По минутам (Тип 2)'),
                  ),
                  DropdownMenuItem(
                    value: 'interval',
                    child: Text('Интервалы (Тип 3)'),
                  ),
                ],
                onChanged: (v) => builder.setType(v!),
              ),
              const SizedBox(height: 16),

              // Круги
              Row(
                children: [
                  const Text(
                    'Количество кругов:',
                    style: TextStyle(fontSize: 16),
                  ),
                  const SizedBox(width: 16),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: () => builder.setRounds(builder.rounds - 1),
                  ),
                  Text(
                    '${builder.rounds}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    onPressed: () => builder.setRounds(builder.rounds + 1),
                  ),
                ],
              ),
              // После Row с кругами:
              if (builder.type == 'interval') ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _restExController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Отдых между упражнениями (сек)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    final n = int.tryParse(v);
                    if (n != null && n >= 0) builder.setRestBetweenExercises(n);
                  },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _restRoundsController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Отдых между кругами (сек)',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) {
                    final n = int.tryParse(v);
                    if (n != null && n >= 0) builder.setRestBetweenRounds(n);
                  },
                ),
                const SizedBox(height: 16),
              ],
              const Divider(height: 32),

              // Список упражнений
              const Text(
                'Упражнения:',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (builder.exercises.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Пока нет упражнений. Добавьте первое!',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              else
                ...builder.exercises.asMap().entries.map((entry) {
                  final index = entry.key;
                  final we = entry.value;
                  return Card(
                    child: ListTile(
                      title: Text(getExerciseName(we.exerciseId)),
                      subtitle: builder.type == 'interval'
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Строка 1: работа
                                Row(
                                  children: [
                                    const Text('Работа: '),

                                    IconButton(
                                      icon: const Icon(Icons.remove, size: 20),
                                      onPressed: () => builder.updateDuration(
                                        index,
                                        we.durationSeconds - 10,
                                      ),
                                    ),
                                    Text(
                                      '${we.durationSeconds} сек',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.add, size: 20),
                                      onPressed: () => builder.updateDuration(
                                        index,
                                        we.durationSeconds + 10,
                                      ),
                                    ),
                                  ],
                                ),
                                // Строка 2: метроном
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.speed,
                                      size: 16,
                                      color: Colors.grey,
                                    ),
                                    const SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        we.metronomeBpm > 0
                                            ? '${we.metronomeBpm} RPM'
                                            : 'Выкл',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    TextButton(
                                      onPressed: () => _showMetronomeDialog(
                                        context,
                                        index,
                                        we,
                                        getExerciseName(we.exerciseId),
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        minimumSize: const Size(0, 32),
                                      ),
                                      child: const Text(
                                        'Настроить',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                const Text('Повторений: '),
                                IconButton(
                                  icon: const Icon(Icons.remove, size: 20),
                                  onPressed: () =>
                                      builder.updateReps(index, we.reps - 1),
                                ),
                                Text(
                                  '${we.reps}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add, size: 20),
                                  onPressed: () =>
                                      builder.updateReps(index, we.reps + 1),
                                ),
                              ],
                            ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () => builder.removeExercise(index),
                      ),
                    ),
                  );
                }).toList(),

              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _pickExercise,
                icon: const Icon(Icons.add),
                label: const Text('Добавить упражнение'),
              ),
            ],
          );
        },
      ),
    );
  }
}
