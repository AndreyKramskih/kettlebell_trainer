import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _ageController;
  late TextEditingController _weightController;
  bool _soundEnabled = true;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();

    _ageController = TextEditingController(text: '${settings.age}');
    _weightController = TextEditingController(text: '${settings.weight}');
    _soundEnabled = settings.soundEnabled;
  }

  @override
  void dispose() {
    _ageController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _saveAll() async {
    final settings = context.read<SettingsProvider>();

    final age = int.tryParse(_ageController.text);
    final weight = double.tryParse(_weightController.text.replaceAll(',', '.'));

    debugPrint('=== [SETTINGS SCREEN] Сохраняем: age=$age, weight=$weight ===');

    if (age != null) settings.setAge(age);
    if (weight != null) settings.setWeight(weight);
    settings.setSoundEnabled(_soundEnabled);

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Настройки сохранены!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Настройки'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: 'Сохранить',
            onPressed: _saveAll,
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Пульсовые зоны рассчитываются автоматически от максимального пульса (220 − возраст).',
            style: TextStyle(color: Colors.grey),
          ),
          const Divider(height: 32),

          const Text(
            'Профиль',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 16),
          _buildIntField(
            controller: _ageController,
            label: 'Возраст',
            icon: Icons.person,
          ),
          const SizedBox(height: 16),
          _buildDoubleField(
            controller: _weightController,
            label: 'Вес (кг)',
            icon: Icons.monitor_weight,
          ),
          const Divider(height: 32),

          const Text(
            'Звуки',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SwitchListTile(
            title: const Text('Звуковые сигналы'),
            subtitle: const Text(
              'Свисток и предупреждение при смене зоны пульса',
            ),
            value: _soundEnabled,
            onChanged: (v) => setState(() => _soundEnabled = v),
            secondary: Icon(_soundEnabled ? Icons.volume_up : Icons.volume_off),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: _saveAll,
            icon: const Icon(Icons.save),
            label: const Text('Сохранить настройки'),
            style: ElevatedButton.styleFrom(
              minimumSize: const Size.fromHeight(50),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIntField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _buildDoubleField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: const OutlineInputBorder(),
      ),
    );
  }
}
