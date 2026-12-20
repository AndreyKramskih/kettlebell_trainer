import 'workout_exercise.dart';

class Workout {
  final int? id;
  final String name;
  final String type; // 'pulse' | 'minute' | 'interval'
  final int rounds; // количество кругов
  final List<WorkoutExercise> exercises;

  // Поля для Типа 3 (интервалы)
  final int restBetweenExercises; // отдых между упражнениями (сек)
  final int restBetweenRounds; // отдых между кругами (сек)

  // Поля для Типа 3 (метроном)
  //final bool metronomeEnabled;
  //final int metronomeBpm;

  Workout({
    this.id,
    required this.name,
    required this.type,
    required this.rounds,
    this.exercises = const [],
    this.restBetweenExercises = 30,
    this.restBetweenRounds = 60,
    //this.metronomeEnabled = false,
    //this.metronomeBpm = 20,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'rounds': rounds,
      'rest_between_exercises': restBetweenExercises,
      'rest_between_rounds': restBetweenRounds,
      // 'metronome_enabled': metronomeEnabled ? 1 : 0,
      // 'metronome_bpm': metronomeBpm,
    };
  }

  factory Workout.fromMap(Map<String, dynamic> map) {
    return Workout(
      id: map['id'],
      name: map['name'],
      type: map['type'],
      rounds: map['rounds'],
      restBetweenExercises: map['rest_between_exercises'] ?? 30,
      restBetweenRounds: map['rest_between_rounds'] ?? 60,
      // metronomeEnabled: (map['metronome_enabled'] ?? 0) == 1,
      // metronomeBpm: map['metronome_bpm'] ?? 20,
    );
  }
}
