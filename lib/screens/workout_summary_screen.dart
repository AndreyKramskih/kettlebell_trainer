import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:provider/provider.dart';
import '../providers/workout_session_provider.dart';
import '../models/workout_report.dart';
import '../data/database_helper.dart';

class WorkoutSummaryScreen extends StatefulWidget {
  const WorkoutSummaryScreen({super.key});

  @override
  State<WorkoutSummaryScreen> createState() => _WorkoutSummaryScreenState();
}

class _WorkoutSummaryScreenState extends State<WorkoutSummaryScreen> {
  @override
  void initState() {
    super.initState();
    _saveReport();
  }

  Future<void> _saveReport() async {
    final session = context.read<WorkoutSessionProvider>();
    if (session.workout == null) return;
    final report = WorkoutReport(
      workoutId: session.workout!.id!,
      workoutName: session.workout!.name,
      date: DateTime.now(),
      durationSeconds: session.elapsedSeconds,
      calories: session.calories,
      zone1Seconds: session.zone1Seconds,
      zone2Seconds: session.zone2Seconds,
      zone3Seconds: session.zone3Seconds,
      heartRateHistory: session.heartRateHistory,
    );
    await DatabaseHelper.instance.saveWorkoutReport(report);
    debugPrint('Отчёт сохранён: ${report.workoutName}');
  }

  String _formatTime(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Результаты тренировки')),
      body: Consumer<WorkoutSessionProvider>(
        builder: (context, session, _) {
          final chartData = session.chartData;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Время и калории
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildStatCard(
                    'Время',
                    _formatTime(session.elapsedSeconds),
                    Icons.timer,
                  ),
                  _buildStatCard(
                    'Калории',
                    session.calories.toStringAsFixed(1),
                    Icons.local_fire_department,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Время в зонах (аналитические, по % от макс. пульса)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Время в пульсовых зонах',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(width: 12, height: 12, color: Colors.green),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Зелёная / восстановление (до 70%): ${_formatTime(session.zone1Seconds)}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 12,
                            height: 12,
                            color: Colors.orange,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Жёлтая / пороговая (70–90%): ${_formatTime(session.zone2Seconds)}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(width: 12, height: 12, color: Colors.red),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Красная (>90%): ${_formatTime(session.zone3Seconds)}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // График пульса
              const Text(
                'График пульса',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 250,
                child: chartData.isEmpty
                    ? const Center(child: Text('Нет данных для графика'))
                    : LineChart(
                        LineChartData(
                          gridData: const FlGridData(show: true),
                          titlesData: FlTitlesData(
                            leftTitles: const AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 40,
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                getTitlesWidget: (value, meta) => Text(
                                  '${value.toInt()}с',
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            ),
                          ),
                          borderData: FlBorderData(show: true),
                          lineBarsData: [
                            LineChartBarData(
                              spots: chartData,
                              isCurved: true,
                              color: Colors.blue,
                              barWidth: 2,
                              dotData: const FlDotData(show: false),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatCard(String label, String value, IconData icon) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Icon(icon, size: 32, color: Colors.blue),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            Text(label, style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
