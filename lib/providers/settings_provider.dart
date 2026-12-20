import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsProvider extends ChangeNotifier {
  static const _keyAge = 'age';
  static const _keyWeight = 'weight';
  static const _keySoundEnabled = 'soundEnabled';

  int _age = 30;
  double _weight = 80.0;
  bool _soundEnabled = true;

  int get age => _age;
  double get weight => _weight;
  bool get soundEnabled => _soundEnabled;
  int get maxHeartRate => 220 - _age;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();

    _age = prefs.getInt(_keyAge) ?? 30;
    _weight = prefs.getDouble(_keyWeight) ?? 80.0;
    _soundEnabled = prefs.getBool(_keySoundEnabled) ?? true;
    notifyListeners();
    debugPrint(
      '=== [SETTINGS] Загружено: age=$_age, weight=$_weight, sound=$_soundEnabled ===',
    );
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();

    await prefs.setInt(_keyAge, _age);
    await prefs.setDouble(_keyWeight, _weight);
    await prefs.setBool(_keySoundEnabled, _soundEnabled);
  }

  void setAge(int value) {
    _age = value;
    _save();
    notifyListeners();
  }

  void setWeight(double value) {
    _weight = value;
    _save();
    notifyListeners();
  }

  void setSoundEnabled(bool value) {
    _soundEnabled = value;
    _save();
    notifyListeners();
  }
}
