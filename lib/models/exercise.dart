class Exercise {
  final int? id; // ID в базе данных (null, пока не сохранено)
  final String name; // Например, "Махи гирей"
  final String description; // Краткое описание техники
  final String category; // Например, "Гиревой спорт", "Баллистика" и т.д.

  Exercise({
    this.id,
    required this.name,
    required this.description,
    required this.category,
  });

  // Превращаем объект в Map для сохранения в SQLite
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'category': category,
    };
  }

  // Создаем объект из Map, когда читаем из базы
  factory Exercise.fromMap(Map<String, dynamic> map) {
    return Exercise(
      id: map['id'],
      name: map['name'],
      description: map['description'],
      category: map['category'],
    );
  }
}
