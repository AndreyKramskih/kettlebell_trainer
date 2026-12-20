import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'services/heart_rate_service.dart';
import 'providers/exercise_provider.dart';
import 'screens/exercise_list_screen.dart';
import 'screens/heart_rate_test_screen.dart';
import 'providers/workout_builder_provider.dart';
import 'providers/workout_provider.dart'; // <-- добавьте
import 'screens/workout_list_screen.dart'; // <-- добавьте
import 'providers/workout_session_provider.dart'; // <-- добавьте импорт
import 'providers/settings_provider.dart'; // <-- добавьте
import 'screens/reports_screen.dart'; // <-- импорт
import 'providers/workout_session_type2_provider.dart'; // <-- импорт
import 'providers/workout_session_type3_provider.dart'; // <-- импорт

final RouteObserver<ModalRoute<void>> routeObserver =
    RouteObserver<ModalRoute<void>>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final settings = SettingsProvider();
  await settings.load(); // <-- загружаем перед запуском

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => HeartRateService()),
        ChangeNotifierProxyProvider<HeartRateService, WorkoutSessionProvider>(
          create: (context) =>
              WorkoutSessionProvider(context.read<HeartRateService>()),
          update: (context, hr, previous) =>
              previous ?? WorkoutSessionProvider(hr),
        ),
        ChangeNotifierProxyProvider<
          HeartRateService,
          WorkoutSessionType2Provider
        >(
          create: (context) =>
              WorkoutSessionType2Provider(context.read<HeartRateService>()),
          update: (context, hr, previous) =>
              previous ?? WorkoutSessionType2Provider(hr),
        ),
        ChangeNotifierProxyProvider<
          HeartRateService,
          WorkoutSessionType3Provider
        >(
          create: (context) =>
              WorkoutSessionType3Provider(context.read<HeartRateService>()),
          update: (context, hr, previous) =>
              previous ?? WorkoutSessionType3Provider(hr),
        ),
        ChangeNotifierProvider(create: (_) => ExerciseProvider()),
        ChangeNotifierProvider(create: (_) => WorkoutBuilderProvider()),
        ChangeNotifierProvider(create: (_) => WorkoutProvider()),
        ChangeNotifierProvider.value(value: settings),
        // <-- передаём загруженный
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kettlebell Trainer',
      navigatorObservers: [routeObserver], // <-- ДОБАВИТЬ ЭТУ СТРОКУ
      theme: ThemeData(primarySwatch: Colors.blue),
      home: const MainScreen(),
    );
  }
}

/// Экран с вкладками внизу
class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _currentIndex = 0;

  // ВАЖНО: порядок экранов должен совпадать с порядком в BottomNavigationBar
  final List<Widget> _screens = [
    const ExerciseListScreen(), // 0 — Упражнения
    const WorkoutListScreen(), // 1 — Тренировки
    const HeartRateTestScreen(), // 2 — Пульсометр
    const ReportsScreen(), // <-- 4-я вкладка
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        type: BottomNavigationBarType.fixed, // <-- важно при 4+ вкладках
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.fitness_center),
            label: 'Упражнения',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.list_alt),
            label: 'Тренировки',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.favorite),
            label: 'Пульсометр',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Отчёты'),
        ],
      ),
    );
  }
}
