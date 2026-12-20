import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/workout_provider.dart';
import '../providers/workout_builder_provider.dart';
import 'workout_builder_screen.dart';
import '../main.dart'; // <-- Импортируем routeObserver из main.dart
import 'workout_session_screen.dart'; // <-- добавьте импорт
import 'workout_session_type2_screen.dart'; // для Типа 2
import 'workout_session_type3_screen.dart'; // для Типа 3

class WorkoutListScreen extends StatefulWidget {
  const WorkoutListScreen({super.key});

  @override
  State<WorkoutListScreen> createState() => _WorkoutListScreenState();
}

class _WorkoutListScreenState extends State<WorkoutListScreen> with RouteAware {
  @override
  void initState() {
    super.initState();
    // Загружаем при первом открытии
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<WorkoutProvider>().loadWorkouts();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Подписываемся на события навигации
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    super.dispose();
  }

  // Этот метод вызывается, когда мы возвращаемся на этот экран
  @override
  void didPopNext() {
    super.didPopNext();
    // Обновляем список, как только вернулись с другого экрана
    context.read<WorkoutProvider>().loadWorkouts();
  }

  Future<void> _openBuilderAndRefresh() async {
    context.read<WorkoutBuilderProvider>().reset();

    // Открываем конструктор и ждём результат
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const WorkoutBuilderScreen()),
    );

    // Если конструктор вернул true, обновляем список
    if (result == true && mounted) {
      // Явно вызываем загрузку
      await context.read<WorkoutProvider>().loadWorkouts();
      // Принудительно перерисовываем (на случай, если провайдер не уведомил)
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои тренировки'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () async {
              await context.read<WorkoutProvider>().loadWorkouts();
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
      body: Consumer<WorkoutProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.error != null) {
            return Center(
              child: Text(
                '⚠️ ${provider.error}',
                style: const TextStyle(color: Colors.red),
              ),
            );
          }
          if (provider.workouts.isEmpty) {
            return const Center(
              child: Text('Пока нет тренировок.\nСоздайте первую!'),
            );
          }

          return ListView.builder(
            itemCount: provider.workouts.length,
            itemBuilder: (context, index) {
              final workout = provider.workouts[index];
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: ListTile(
                  title: Text(
                    workout.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    'Тип: ${workout.type == 'pulse' ? 'По пульсу' : 'По времени'} | '
                    'Кругов: ${workout.rounds}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.play_arrow, color: Colors.green),
                        tooltip: 'Начать тренировку',
                        onPressed: () {
                          if (workout.type == 'pulse') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    WorkoutSessionScreen(workout: workout),
                              ),
                            );
                          } else if (workout.type == 'minute') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    WorkoutSessionType2Screen(workout: workout),
                              ),
                            );
                          } else if (workout.type == 'interval') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    WorkoutSessionType3Screen(workout: workout),
                              ),
                            );
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Неизвестный тип тренировки'),
                              ),
                            );
                          }
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (context) => AlertDialog(
                              title: const Text('Удалить тренировку?'),
                              content: Text(
                                'Вы уверены, что хотите удалить "${workout.name}"?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text('Отмена'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text('Удалить'),
                                ),
                              ],
                            ),
                          );
                          if (confirm == true && context.mounted) {
                            await provider.deleteWorkout(workout.id!);
                            if (mounted) setState(() {});
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openBuilderAndRefresh,
        child: const Icon(Icons.add),
      ),
    );
  }
}
