import 'data/models.dart';

// Activity estimates describe the whole week, never add exercise calories twice.
class NutritionPlan {
  final double resting, factor;
  final Goals goals;
  const NutritionPlan(this.resting, this.factor, this.goals);
  static NutritionPlan calculate({
    required int age,
    required double height,
    required double weight,
    required bool male,
    required int daily,
    required int weekly,
  }) {
    if (age < 19 ||
        age > 78 ||
        !height.isFinite ||
        height < 120 ||
        height > 230 ||
        !weight.isFinite ||
        weight < 35 ||
        weight > 250 ||
        daily < 0 ||
        daily > 2 ||
        weekly < 0 ||
        weekly > 2) {
      throw const FormatException('Параметры вне диапазона расчёта');
    }
    final resting = 10 * weight + 6.25 * height - 5 * age + (male ? 5 : -161);
    // A simplified mapping, not a measured PAL.
    final factor = const [
      [1.4, 1.5, 1.65],
      [1.55, 1.65, 1.75],
      [1.7, 1.8, 1.9],
    ][daily][weekly];
    final kcal = (resting * factor / 10).round() * 10.0;
    if (kcal < 1200 || kcal > 4500) {
      throw const FormatException(
        'Для этих параметров лучше выбрать нормы со специалистом. Можно ввести их вручную.',
      );
    }
    return NutritionPlan(
      resting,
      factor,
      Goals(
        calories: kcal,
        protein: (kcal * .15 / 4).roundToDouble(),
        fat: (kcal * .30 / 9).roundToDouble(),
        carbs: (kcal * .55 / 4).roundToDouble(),
      ),
    );
  }
}
