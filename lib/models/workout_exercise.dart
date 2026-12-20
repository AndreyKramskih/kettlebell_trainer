class WorkoutExercise {
  final int? id;
  final int workoutId;
  final int exerciseId;
  final int reps;
  final int durationSeconds;
  final int order;
  final int metronomeBpm; // <-- новый

  WorkoutExercise({
    this.id,
    required this.workoutId,
    required this.exerciseId,
    this.reps = 10,
    this.durationSeconds = 60,
    required this.order,
    this.metronomeBpm = 0, // 0 = не использовать метроном
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workout_id': workoutId,
      'exercise_id': exerciseId,
      'reps': reps,
      'duration_seconds': durationSeconds,
      'order_index': order,
      'metronome_bpm': metronomeBpm, // <-- новый
    };
  }

  factory WorkoutExercise.fromMap(Map<String, dynamic> map) {
    return WorkoutExercise(
      id: map['id'],
      workoutId: map['workout_id'],
      exerciseId: map['exercise_id'],
      reps: map['reps'] ?? 10,
      durationSeconds: map['duration_seconds'] ?? 60,
      order: map['order_index'],
      metronomeBpm: map['metronome_bpm'] ?? 0, // <-- новый
    );
  }
}
