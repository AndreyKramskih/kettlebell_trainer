import 'package:flutter/material.dart';

/// Стандартные пульсовые зоны от максимального пульса.
/// Max HR = 220 - возраст (можно заменить на сохранённое значение).
class HeartRateZones {
  final int maxHr;
  HeartRateZones({required this.maxHr});

  int get restMax => (maxHr * 0.50).round();
  int get greenMax => (maxHr * 0.70).round();
  int get yellowMax => (maxHr * 0.80).round();
  int get orangeMax => (maxHr * 0.90).round();

  /// Возвращает строковый ключ зоны: rest / green / yellow / orange / red
  String zoneKey(int bpm) {
    if (bpm <= 0) return 'rest';
    if (bpm < restMax) return 'rest';
    if (bpm <= greenMax) return 'green';
    if (bpm <= yellowMax) return 'yellow';
    if (bpm <= orangeMax) return 'orange';
    return 'red';
  }

  Color colorFor(int bpm) {
    switch (zoneKey(bpm)) {
      case 'rest':
        return Colors.grey;
      case 'green':
        return Colors.green;
      case 'yellow':
        return Colors.yellow.shade700;
      case 'orange':
        return Colors.orange;
      case 'red':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Color bgColorFor(int bpm) {
    switch (zoneKey(bpm)) {
      case 'rest':
        return Colors.grey.shade100;
      case 'green':
        return Colors.green.shade50;
      case 'yellow':
        return Colors.yellow.shade50;
      case 'orange':
        return Colors.orange.shade50;
      case 'red':
        return Colors.red.shade50;
      default:
        return Colors.grey.shade100;
    }
  }
}
