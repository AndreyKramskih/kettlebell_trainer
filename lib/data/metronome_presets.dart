class MetronomePreset {
  final String name;
  final int bpm;
  const MetronomePreset(this.name, this.bpm);
}

class ExerciseMetronomePresets {
  // Ключ — название упражнения из базы (или часть названия)
  static const Map<String, List<MetronomePreset>> presets = {
    'Рывок гири': [
      MetronomePreset('Начальный', 10),
      MetronomePreset('Средний', 12),
      MetronomePreset('Продвинутый', 15),
      MetronomePreset('Профессиональный', 18),
    ],
    'Толчок гири': [
      MetronomePreset('Начальный', 8),
      MetronomePreset('Средний', 10),
      MetronomePreset('Продвинутый', 12),
      MetronomePreset('Профессиональный', 15),
    ],
    'Толчок по длинному циклу': [
      MetronomePreset('Начальный', 6),
      MetronomePreset('Средний', 8),
      MetronomePreset('Продвинутый', 10),
      MetronomePreset('Профессиональный', 12),
    ],
  };

  static List<MetronomePreset>? forExercise(String exerciseName) {
    for (final key in presets.keys) {
      if (exerciseName.toLowerCase().contains(key.toLowerCase())) {
        return presets[key];
      }
    }
    return null;
  }
}
