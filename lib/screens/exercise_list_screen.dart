import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/exercise_provider.dart';
import '../screens/workout_builder_screen.dart';

class ExerciseListScreen extends StatefulWidget {
  const ExerciseListScreen({super.key});

  @override
  State<ExerciseListScreen> createState() => _ExerciseListScreenState();
}

class _ExerciseListScreenState extends State<ExerciseListScreen> {
  @override
  void initState() {
    super.initState();
    // Загружаем упражнения при первом открытии экрана
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ExerciseProvider>().loadExercises();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Упражнения'),
        actions: [
          // Кнопка обновления (на случай, если база изменилась)
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => context.read<ExerciseProvider>().loadExercises(),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Создать тренировку',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const WorkoutBuilderScreen()),
              );
            },
          ),
        ],
      ),
      body: Consumer<ExerciseProvider>(
        builder: (context, provider, _) {
          // 1. Состояние загрузки
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          // 2. Состояние ошибки
          if (provider.error != null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '⚠️ ${provider.error}',
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: () => provider.loadExercises(),
                    child: const Text('Повторить'),
                  ),
                ],
              ),
            );
          }

          // 3. Пустой список
          if (provider.allExercises.isEmpty) {
            return const Center(child: Text('Нет упражнений в базе.'));
          }

          // 4. Группированный список
          final grouped = provider.groupedExercises;
          final categories = grouped.keys.toList(); // Порядок категорий

          return ListView.builder(
            itemCount: categories.length,
            itemBuilder: (context, index) {
              final category = categories[index];
              final exercisesInCategory = grouped[category]!;

              return ExpansionTile(
                // Заголовок категории
                title: Text(
                  category,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                // Количество упражнений в категории
                subtitle: Text('${exercisesInCategory.length} упражнений'),
                // Сами упражнения (отображаются при раскрытии)
                children: exercisesInCategory.map((ex) {
                  return ListTile(
                    title: Text(ex.name),
                    subtitle: Text(
                      ex.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () {
                      // TODO: Позже здесь будет добавление в тренировку
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Выбрано: ${ex.name}')),
                      );
                    },
                  );
                }).toList(),
              );
            },
          );
        },
      ),
    );
  }
}
