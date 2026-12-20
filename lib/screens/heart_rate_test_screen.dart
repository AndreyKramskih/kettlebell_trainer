import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/heart_rate_service.dart';
import 'settings_screen.dart'; // <-- добавьте импорт

class HeartRateTestScreen extends StatelessWidget {
  const HeartRateTestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Тест пульсометра'),
        actions: [
          // <-- ДОБАВЬТЕ ЭТОТ БЛОК
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Настройки пульса',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ), // <-- КОНЕЦ БЛОКА),
      body: Consumer<HeartRateService>(
        builder: (context, service, _) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Большая цифра пульса
                  Text(
                    '${service.currentHeartRate}',
                    style: const TextStyle(
                      fontSize: 80,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Text('уд/мин', style: TextStyle(fontSize: 20)),
                  const SizedBox(height: 20),
                  if (service.batteryLevel != null)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          service.batteryLevel! > 20
                              ? Icons.battery_full
                              : Icons.battery_alert,
                          color: service.batteryLevel! > 20
                              ? Colors.green
                              : Colors.red,
                        ),
                        Text(' ${service.batteryLevel}%'),
                      ],
                    ),

                  // Статус
                  Text(
                    service.statusMessage,
                    style: const TextStyle(fontSize: 14, color: Colors.grey),
                    textAlign: TextAlign.center,
                  ),
                  if (service.isScanning)
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: CircularProgressIndicator(),
                    ),
                  if (service.isConnected)
                    const Text(
                      '✅ Подключено',
                      style: TextStyle(color: Colors.green, fontSize: 18),
                    ),
                  if (service.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        '⚠️ ${service.errorMessage}',
                        style: const TextStyle(color: Colors.red),
                        textAlign: TextAlign.center,
                      ),
                    ),

                  const SizedBox(height: 30),

                  // Кнопка поиска
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: service.isScanning || service.isConnected
                          ? null
                          : service.startScan,
                      icon: const Icon(Icons.search),
                      label: const Text('Найти пульсометр'),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Кнопка отключения
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: service.isConnected
                          ? service.disconnect
                          : null,
                      icon: const Icon(Icons.bluetooth_disabled),
                      label: const Text('Отключиться'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
