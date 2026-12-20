import 'package:flutter/foundation.dart';
import '../models/exercise.dart';
import '../data/database_helper.dart';

class ExerciseProvider extends ChangeNotifier {
  final DatabaseHelper _dbHelper = DatabaseHelper.instance;

  List<Exercise> _allExercises = [];
  bool _isLoading = true;
  String? _error;

  // Геттеры
  List<Exercise> get allExercises => _allExercises;
  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Сгруппированные по категориям упражнения.
  /// Возвращает Map, где ключ — категория, значение — список упражнений.
  Map<String, List<Exercise>> get groupedExercises {
    final Map<String, List<Exercise>> grouped = {};
    for (final ex in _allExercises) {
      grouped.putIfAbsent(ex.category, () => []).add(ex);
    }
    return grouped;
  }

  /// Загрузка упражнений из базы
  Future<void> loadExercises() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _allExercises = await _dbHelper.getAllExercises();
      _isLoading = false;
    } catch (e) {
      _error = 'Ошибка загрузки: $e';
      _isLoading = false;
    }
    notifyListeners();
  }
}
