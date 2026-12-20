import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/exercise.dart';
import 'seed_exercises.dart';
import '../models/workout.dart';
import '../models/workout_exercise.dart';
import '../models/workout_report.dart';
import 'package:flutter/material.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('kettlebell.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    // Закрываем старое соединение, если оно есть
    if (_database != null && _database!.isOpen) {
      await _database!.close();
      _database = null;
    }

    // ПРИНУДИТЕЛЬНО удаляем старую базу (временно, для отладки)
    //await deleteDatabase(path);

    debugPrint('=== [DB] Открываем базу: $path ===');
    return await openDatabase(
      path,
      version: 3, // <-- увеличили версию с 1 до 2
      onCreate: _createDB,
      onUpgrade: _upgradeDB,
    );
  }

  Future _createDB(Database db, int version) async {
    debugPrint('=== [DB] onCreate вызван (версия $version) ===');

    // Таблица упражнений
    await db.execute('''
CREATE TABLE exercises (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  description TEXT NOT NULL,
  category TEXT NOT NULL
)
''');

    // Таблица тренировок
    await db.execute('''
CREATE TABLE workouts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  rounds INTEGER NOT NULL,
  rest_between_exercises INTEGER NOT NULL DEFAULT 30,
  rest_between_rounds INTEGER NOT NULL DEFAULT 60

)
''');

    // Таблица упражнений внутри тренировки
    await db.execute('''
CREATE TABLE workout_exercises (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  workout_id INTEGER NOT NULL,
  exercise_id INTEGER NOT NULL,
  reps INTEGER NOT NULL DEFAULT 10,
  duration_seconds INTEGER NOT NULL DEFAULT 60,
  order_index INTEGER NOT NULL,
  metronome_bpm INTEGER NOT NULL DEFAULT 0,  -- <-- новый
  FOREIGN KEY (workout_id) REFERENCES workouts (id) ON DELETE CASCADE,
  FOREIGN KEY (exercise_id) REFERENCES exercises (id)
)
''');

    // Таблица отчётов
    await db.execute('''
CREATE TABLE workout_reports (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  workout_id INTEGER NOT NULL,
  workout_name TEXT NOT NULL,
  date TEXT NOT NULL,
  duration_seconds INTEGER NOT NULL,
  calories REAL NOT NULL,
  zone1_seconds INTEGER NOT NULL,
  zone2_seconds INTEGER NOT NULL,
  zone3_seconds INTEGER NOT NULL,
  heart_rate_history TEXT NOT NULL
)
''');

    // Заполняем упражнениями
    for (final ex in seedExercises) {
      await db.insert('exercises', ex);
    }
    debugPrint(
      '=== [DB] onCreate: вставлено ${seedExercises.length} упражнений ===',
    );
  }

  Future _upgradeDB(Database db, int oldVersion, int newVersion) async {
    debugPrint('=== [DB] onUpgrade: $oldVersion -> $newVersion ===');

    // Если база была версии 2, добавляем колонку metronome_bpm в workouts
    if (oldVersion < 3) {
      debugPrint('=== [DB] Добавляем колонку metronome_bpm в workouts ===');
      try {
        await db.execute(
          'ALTER TABLE workouts ADD COLUMN metronome_bpm INTEGER NOT NULL DEFAULT 20',
        );
      } catch (e) {
        // Если колонка уже есть (например, при повторном запуске) — игнорируем
        debugPrint(
          '=== [DB] Колонка metronome_bpm уже существует или ошибка: $e ===',
        );
      }

      // Также проверяем, есть ли metronome_bpm в workout_exercises
      try {
        await db.execute(
          'ALTER TABLE workout_exercises ADD COLUMN metronome_bpm INTEGER NOT NULL DEFAULT 0',
        );
      } catch (e) {
        debugPrint(
          '=== [DB] Колонка metronome_bpm в workout_exercises уже существует или ошибка: $e ===',
        );
      }
    }

    // Создаём все таблицы, если их нет (безопасно, т.к. IF NOT EXISTS)
    await db.execute('''
CREATE TABLE IF NOT EXISTS exercises (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  description TEXT NOT NULL,
  category TEXT NOT NULL
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS workouts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  type TEXT NOT NULL,
  rounds INTEGER NOT NULL,
  rest_between_exercises INTEGER NOT NULL DEFAULT 30,
  rest_between_rounds INTEGER NOT NULL DEFAULT 60

)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS workout_exercises (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  workout_id INTEGER NOT NULL,
  exercise_id INTEGER NOT NULL,
  reps INTEGER NOT NULL DEFAULT 10,
  duration_seconds INTEGER NOT NULL DEFAULT 60,
  order_index INTEGER NOT NULL,
  metronome_bpm INTEGER NOT NULL DEFAULT 0,  -- <-- новый
  FOREIGN KEY (workout_id) REFERENCES workouts (id) ON DELETE CASCADE,
  FOREIGN KEY (exercise_id) REFERENCES exercises (id)
)
''');

    await db.execute('''
CREATE TABLE IF NOT EXISTS workout_reports (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  workout_id INTEGER NOT NULL,
  workout_name TEXT NOT NULL,
  date TEXT NOT NULL,
  duration_seconds INTEGER NOT NULL,
  calories REAL NOT NULL,
  zone1_seconds INTEGER NOT NULL,
  zone2_seconds INTEGER NOT NULL,
  zone3_seconds INTEGER NOT NULL,
  heart_rate_history TEXT NOT NULL
)
''');

    // Проверяем, есть ли упражнения. Если нет — заполняем
    final count = await db.rawQuery('SELECT COUNT(*) as c FROM exercises');
    final numExercises = count.first['c'] as int? ?? 0;
    if (numExercises == 0) {
      debugPrint('=== [DB] onUpgrade: заполняем упражнения ===');
      for (final ex in seedExercises) {
        await db.insert('exercises', ex);
      }
      debugPrint(
        '=== [DB] onUpgrade: вставлено ${seedExercises.length} упражнений ===',
      );
    } else {
      debugPrint('=== [DB] onUpgrade: упражнения уже есть ($numExercises) ===');
    }
  }

  // Добавить упражнение (пригодится, когда вы пришлете список)
  Future<int> createExercise(Exercise exercise) async {
    final db = await instance.database;
    return await db.insert('exercises', exercise.toMap());
  }

  // Получить все упражнения
  Future<List<Exercise>> getAllExercises() async {
    final db = await instance.database;
    final result = await db.query('exercises');
    return result.map((json) => Exercise.fromMap(json)).toList();
  }

  // Сохранить тренировку со всеми упражнениями
  Future<int> createWorkout(Workout workout) async {
    final db = await instance.database;

    // <-- ДОБАВЬТЕ ЭТУ СТРОКУ
    debugPrint(
      '=== [DB] createWorkout: name=${workout.name}, type=${workout.type}, '
      'restEx=${workout.restBetweenExercises}, restRounds=${workout.restBetweenRounds}, ',
    );

    final workoutId = await db.insert('workouts', workout.toMap());
    print(
      '=== [DB] createWorkout: вставлена тренировка id=$workoutId, name=${workout.name} ===',
    );

    for (final ex in workout.exercises) {
      final map = ex.toMap();
      map['workout_id'] = workoutId;
      await db.insert('workout_exercises', map);
    }
    print(
      '=== [DB] createWorkout: вставлено ${workout.exercises.length} упражнений ===',
    );
    return workoutId;
  }

  // Получить все тренировки (без упражнений — для списка)
  Future<List<Workout>> getAllWorkouts() async {
    final db = await instance.database;
    final result = await db.query('workouts');
    print('=== [DB] getAllWorkouts вернул ${result.length} записей ===');
    for (final row in result) {
      print('  -> id=${row['id']}, name=${row['name']}');
    }
    return result.map((json) => Workout.fromMap(json)).toList();
  }

  // Получить упражнения для конкретной тренировки
  Future<List<WorkoutExercise>> getWorkoutExercises(int workoutId) async {
    final db = await instance.database;
    final result = await db.query(
      'workout_exercises',
      where: 'workout_id = ?',
      whereArgs: [workoutId],
      orderBy: 'order_index ASC',
    );
    return result.map((json) => WorkoutExercise.fromMap(json)).toList();
  }

  // Удалить тренировку (и её упражнения благодаря ON DELETE CASCADE)
  Future<void> deleteWorkout(int workoutId) async {
    final db = await instance.database;
    await db.delete('workouts', where: 'id = ?', whereArgs: [workoutId]);
  }

  Future<int> saveWorkoutReport(WorkoutReport report) async {
    final db = await instance.database;
    return await db.insert('workout_reports', report.toMap());
  }

  Future<List<WorkoutReport>> getAllReports() async {
    final db = await instance.database;
    final result = await db.query('workout_reports', orderBy: 'date DESC');
    return result.map((json) => WorkoutReport.fromMap(json)).toList();
  }

  Future<void> deleteWorkoutReport(int reportId) async {
    final db = await instance.database;
    await db.delete('workout_reports', where: 'id = ?', whereArgs: [reportId]);
  }
}
