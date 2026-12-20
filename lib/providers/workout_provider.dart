import 'package:flutter/foundation.dart';
import '../models/workout.dart';
import '../data/database_helper.dart';

class WorkoutProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<Workout> _workouts = [];
  bool _isLoading = true;
  String? _error;

  List<Workout> get workouts => _workouts;
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> loadWorkouts() async {
    print('=== [PROVIDER] loadWorkouts() вызван ===');
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _workouts = await _dbHelper.getAllWorkouts();
      print('=== [PROVIDER] Загружено тренировок: ${_workouts.length} ===');
      _isLoading = false;
    } catch (e) {
      print('=== [PROVIDER] Ошибка: $e ===');
      _error = 'Ошибка загрузки: $e';
      _isLoading = false;
    }
    notifyListeners();
  }

  Future<void> deleteWorkout(int id) async {
    await _dbHelper.deleteWorkout(id);
    await loadWorkouts(); // Перезагружаем список
  }
}
