class WorkoutReport {
  final int? id;
  final int workoutId;
  final String workoutName;
  final DateTime date;
  final int durationSeconds;
  final double calories;
  final int zone1Seconds;
  final int zone2Seconds;
  final int zone3Seconds;
  final List<int> heartRateHistory; // Сохраняем как JSON-строку в БД

  WorkoutReport({
    this.id,
    required this.workoutId,
    required this.workoutName,
    required this.date,
    required this.durationSeconds,
    required this.calories,
    required this.zone1Seconds,
    required this.zone2Seconds,
    required this.zone3Seconds,
    required this.heartRateHistory,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'workout_id': workoutId,
      'workout_name': workoutName,
      'date': date.toIso8601String(),
      'duration_seconds': durationSeconds,
      'calories': calories,
      'zone1_seconds': zone1Seconds,
      'zone2_seconds': zone2Seconds,
      'zone3_seconds': zone3Seconds,
      'heart_rate_history': heartRateHistory.join(','), // сохраняем как строку
    };
  }

  factory WorkoutReport.fromMap(Map<String, dynamic> map) {
    return WorkoutReport(
      id: map['id'],
      workoutId: map['workout_id'],
      workoutName: map['workout_name'],
      date: DateTime.parse(map['date']),
      durationSeconds: map['duration_seconds'],
      calories: map['calories'],
      zone1Seconds: map['zone1_seconds'],
      zone2Seconds: map['zone2_seconds'],
      zone3Seconds: map['zone3_seconds'],
      heartRateHistory: (map['heart_rate_history'] as String)
          .split(',')
          .where((s) => s.isNotEmpty)
          .map(int.parse)
          .toList(),
    );
  }
}
