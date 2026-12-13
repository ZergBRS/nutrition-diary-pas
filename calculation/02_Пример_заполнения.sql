-- Учебные вымышленные данные. Нутриенты условные и не являются справочными значениями.
BEGIN;

INSERT INTO users (id, name, goals, preferences, target_kcal, target_protein, target_fat, target_carbs) VALUES
  (101, 'Анна', 'Сбалансированное питание', 'Овощные блюда', 2000, 100, 70, 250),
  (102, 'Иван', 'Регулярное питание', 'Домашняя кухня', NULL, NULL, NULL, NULL);

INSERT INTO nutrients (id, name, unit, category) VALUES
  (301, 'Калорийность', 'ккал', 'energy'),
  (302, 'Белки', 'г', 'macro'),
  (303, 'Жиры', 'г', 'macro'),
  (304, 'Углеводы', 'г', 'macro'),
  (305, 'Клетчатка', 'г', 'fiber'),
  (306, 'Витамин C', 'мг', 'vitamin'),
  (307, 'Железо', 'мг', 'mineral'),
  (308, 'Магний', 'мг', 'mineral');

INSERT INTO meals (id, user_id, request_id, name, mass_g, eaten_at, meal_type, photo_path, confirmed) VALUES
  (201, 101, 901, 'Каша', 200, '2026-11-05 08:30:00+03', 'breakfast', 'photos/201.jpg', TRUE),
  (202, 102, 902, 'Омлет', 150, '2026-11-05 09:00:00+03', 'breakfast', 'photos/202.jpg', TRUE);

INSERT INTO meal_nutrients (id, meal_id, nutrient_id, value, source, model_version) VALUES
  (501, 201, 301, 226, 'Учебный пример', 'demo-1'),
  (502, 201, 302, 8, 'Учебный пример', 'demo-1'),
  (503, 201, 303, 6, 'Учебный пример', 'demo-1'),
  (504, 201, 304, 35, 'Учебный пример', 'demo-1'),
  (505, 201, 305, 4, 'Учебный пример', 'demo-1'),
  (506, 201, 306, NULL, 'Учебный пример', 'demo-1'),
  (507, 201, 307, 1.2, 'Учебный пример', 'demo-1'),
  (508, 201, 308, 80, 'Учебный пример', 'demo-1'),
  (509, 202, 301, 180, 'Учебный пример', 'demo-1'),
  (510, 202, 302, 15, 'Учебный пример', 'demo-1'),
  (511, 202, 303, 12, 'Учебный пример', 'demo-1'),
  (512, 202, 304, 3, 'Учебный пример', 'demo-1'),
  (513, 202, 305, 0, 'Учебный пример', 'demo-1'),
  (514, 202, 306, 0.1, 'Учебный пример', 'demo-1'),
  (515, 202, 307, 2, 'Учебный пример', 'demo-1'),
  (516, 202, 308, 30, 'Учебный пример', 'demo-1');

INSERT INTO meal_advice (id, meal_id, text, model_version, created_at) VALUES
  (601, 201, 'К каше можно подать несладкий чай.', 'demo-1', '2026-11-05 08:31:00+03');

INSERT INTO consultations (id, user_id, dish_name, question, answer, created_at, status) VALUES
  (401, 101, 'Овощи', 'Как запечь овощи?', 'Запечь овощи до готовности.', '2026-11-05 10:00:00+03', 'completed'),
  (402, 102, 'Омлет', 'Как приготовить омлет? ', NULL, '2026-11-05 10:05:00+03', 'pending');

COMMIT;
