import 'package:flutter/foundation.dart';
import '../models/exercise.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';

class WorkoutBuilderProvider extends ChangeNotifier {
  String _name = '';
  String _type = 'pulse'; // 'pulse' | 'minute' | 'interval'
  int _rounds = 1;
  final List<WorkoutExercise> _exercises = [];

  // Поля для Типа 3
  int _restBetweenExercises = 30;
  int _restBetweenRounds = 60;

  // Геттеры
  String get name => _name;
  String get type => _type;
  int get rounds => _rounds;
  List<WorkoutExercise> get exercises => List.unmodifiable(_exercises);
  int get restBetweenExercises => _restBetweenExercises;
  int get restBetweenRounds => _restBetweenRounds;

  bool get isValid => _name.trim().isNotEmpty && _exercises.isNotEmpty;

  // Сеттеры
  void setName(String value) {
    _name = value;
    notifyListeners();
  }

  void setType(String value) {
    _type = value;
    notifyListeners();
  }

  void setRounds(int value) {
    _rounds = value < 1 ? 1 : value;
    notifyListeners();
  }

  void setRestBetweenExercises(int value) {
    _restBetweenExercises = value < 0 ? 0 : value;
    notifyListeners();
  }

  void setRestBetweenRounds(int value) {
    _restBetweenRounds = value < 0 ? 0 : value;
    notifyListeners();
  }

  void addExercise(Exercise exercise) {
    final order = _exercises.length;
    _exercises.add(
      WorkoutExercise(
        workoutId: 0, // Пока 0, реальный ID присвоится при сохранении
        exerciseId: exercise.id!,
        reps: 10, // По умолчанию 10 повторений
        order: order,
      ),
    );
    notifyListeners();
  }

  void updateReps(int index, int reps) {
    if (index < 0 || index >= _exercises.length) return;
    final old = _exercises[index];
    _exercises[index] = WorkoutExercise(
      id: old.id,
      workoutId: old.workoutId,
      exerciseId: old.exerciseId,
      reps: reps < 1 ? 1 : reps,
      order: old.order,
      metronomeBpm: old.metronomeBpm, // <-- ДОБАВЬТЕ
    );
    notifyListeners();
  }

  void removeExercise(int index) {
    if (index < 0 || index >= _exercises.length) return;
    _exercises.removeAt(index);
    // Пересчитываем order
    for (int i = 0; i < _exercises.length; i++) {
      final old = _exercises[i];
      _exercises[i] = WorkoutExercise(
        id: old.id,
        workoutId: old.workoutId,
        exerciseId: old.exerciseId,
        reps: old.reps,
        order: i,
        metronomeBpm: old.metronomeBpm, // <-- ДОБАВЬТЕ
      );
    }
    notifyListeners();
  }

  void reset() {
    _name = '';
    _type = 'pulse';
    _rounds = 1;
    _exercises.clear();
    _restBetweenExercises = 30;
    _restBetweenRounds = 60;
    notifyListeners();
  }

  // Обновление времени упражнения (для Типа 3)
  void updateDuration(int index, int seconds) {
    if (index < 0 || index >= _exercises.length) return;
    final old = _exercises[index];
    _exercises[index] = WorkoutExercise(
      id: old.id,
      workoutId: old.workoutId,
      exerciseId: old.exerciseId,
      reps: old.reps,
      durationSeconds: seconds < 1 ? 1 : seconds,
      order: old.order,
      metronomeBpm: old.metronomeBpm, // <-- ДОБАВЬТЕ
    );
    notifyListeners();
  }

  void updateMetronomeBpm(int index, int bpm) {
    if (index < 0 || index >= _exercises.length) return;
    final old = _exercises[index];
    _exercises[index] = WorkoutExercise(
      id: old.id,
      workoutId: old.workoutId,
      exerciseId: old.exerciseId,
      reps: old.reps,
      durationSeconds: old.durationSeconds, // <-- должно быть
      order: old.order,
      metronomeBpm: bpm < 0 ? 0 : bpm,
    );
    notifyListeners();
    debugPrint('=== [BUILDER] updateMetronomeBpm: index=$index, bpm=$bpm ===');
  }

  Workout buildWorkout() {
    return Workout(
      name: _name.trim(),
      type: _type,
      rounds: _rounds,
      exercises: List.from(_exercises),
      restBetweenExercises: _restBetweenExercises,
      restBetweenRounds: _restBetweenRounds,
    );
  }
}
