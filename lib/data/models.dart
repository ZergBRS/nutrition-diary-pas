const meals = ['Завтрак', 'Обед', 'Ужин', 'Перекус'];
String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
String formatNumber(num value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(1).replaceAll('.', ',');
String displayDate(String value) {
  final d = DateTime.parse(value);
  const months = [
    'января',
    'февраля',
    'марта',
    'апреля',
    'мая',
    'июня',
    'июля',
    'августа',
    'сентября',
    'октября',
    'ноября',
    'декабря',
  ];
  return '${d.day} ${months[d.month - 1]}';
}

class FoodEntry {
  final String id, name, date, meal;
  final double calories, protein, fat, carbs;
  const FoodEntry({
    required this.id,
    required this.name,
    required this.date,
    required this.meal,
    required this.calories,
    required this.protein,
    required this.fat,
    required this.carbs,
  });
  factory FoodEntry.fromJson(Map<String, dynamic> j) => FoodEntry(
    id: j['id'] as String,
    name: j['name'] as String,
    date: j['date'] as String,
    meal: j['meal'] as String,
    calories: (j['calories'] as num).toDouble(),
    protein: (j['protein'] as num).toDouble(),
    fat: (j['fat'] as num).toDouble(),
    carbs: (j['carbs'] as num).toDouble(),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'date': date,
    'meal': meal,
    'calories': calories,
    'protein': protein,
    'fat': fat,
    'carbs': carbs,
  };
}

class Goals {
  final double calories, protein, fat, carbs;
  const Goals({
    this.calories = 2200,
    this.protein = 120,
    this.fat = 70,
    this.carbs = 270,
  });
  factory Goals.fromJson(Map<String, dynamic> j) => Goals(
    calories: (j['calories'] as num).toDouble(),
    protein: (j['protein'] as num).toDouble(),
    fat: (j['fat'] as num).toDouble(),
    carbs: (j['carbs'] as num).toDouble(),
  );
  Map<String, dynamic> toJson() => {
    'calories': calories,
    'protein': protein,
    'fat': fat,
    'carbs': carbs,
  };
}

class Session {
  final String token, server, id, email, name;
  const Session({
    required this.token,
    required this.server,
    required this.id,
    required this.email,
    required this.name,
  });
  // Non-HTTP namespace: no real account can share this device-only diary.
  static const guest = Session(
    server: 'local:',
    id: 'guest',
    token: '',
    name: 'Гость',
    email: '',
  );
  bool get localOnly => server == guest.server;
  String get owner => '$server|$id';
  factory Session.fromJson(Map<String, dynamic> j) => Session(
    token: j['token'] as String,
    server: j['server'] as String,
    id: j['id'] as String,
    email: j['email'] as String,
    name: j['name'] as String,
  );
  Map<String, dynamic> toJson() => {
    'token': token,
    'server': server,
    'id': id,
    'email': email,
    'name': name,
  };
}

class DiarySnapshot {
  final List<FoodEntry> entries;
  final Goals goals;
  const DiarySnapshot(this.entries, this.goals);
  factory DiarySnapshot.fromJson(Map<String, dynamic> j) => DiarySnapshot(
    (j['entries'] as List)
        .map((e) => FoodEntry.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    Goals.fromJson(Map<String, dynamic>.from(j['goals'] as Map)),
  );
}

class PendingOperation {
  final int seq;
  final String opId, kind, entity, body;
  const PendingOperation(
    this.seq,
    this.opId,
    this.kind,
    this.entity,
    this.body,
  );
}
