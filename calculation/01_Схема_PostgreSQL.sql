-- Курсовая работа по проектированию автоматизированных систем. Схема PostgreSQL.
-- Выполнять в новой пустой базе; существующие объекты не удаляются.
BEGIN;

CREATE TABLE users (
  id integer NOT NULL,
  name varchar(100) NOT NULL,
  goals text,
  preferences text,
  target_kcal numeric(8,2),
  target_protein numeric(8,2),
  target_fat numeric(8,2),
  target_carbs numeric(8,2),
  PRIMARY KEY (id),
  CHECK (length(btrim(name)) > 0),
  CHECK (target_kcal BETWEEN 0.01 AND 999999.99),
  CHECK (target_protein BETWEEN 0.01 AND 999999.99),
  CHECK (target_fat BETWEEN 0.01 AND 999999.99),
  CHECK (target_carbs BETWEEN 0.01 AND 999999.99)
);

CREATE TABLE nutrients (
  id integer NOT NULL,
  name varchar(100) NOT NULL,
  unit varchar(10) NOT NULL,
  category varchar(20) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (name),
  CHECK (length(btrim(name)) > 0),
  CHECK (length(btrim(unit)) > 0),
  CHECK (category IN ('energy','macro','fiber','vitamin','mineral'))
);

CREATE TABLE meals (
  id integer NOT NULL,
  user_id integer NOT NULL,
  request_id integer NOT NULL,
  name varchar(200) NOT NULL,
  mass_g numeric(8,2) NOT NULL,
  eaten_at timestamptz NOT NULL,
  meal_type varchar(20) NOT NULL,
  photo_path text,
  confirmed boolean NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (request_id),
  CHECK (length(btrim(name)) > 0),
  CHECK (mass_g BETWEEN 0.01 AND 999999.99),
  CHECK (meal_type IN ('breakfast','lunch','dinner','snack')),
  CHECK (photo_path IS NULL OR length(btrim(photo_path)) > 0),
  CHECK (confirmed IS TRUE),
  FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
);

CREATE TABLE meal_nutrients (
  id integer NOT NULL,
  meal_id integer NOT NULL,
  nutrient_id integer NOT NULL,
  value numeric(14,6),
  source varchar(100) NOT NULL,
  model_version varchar(100) NOT NULL,
  PRIMARY KEY (id),
  UNIQUE (meal_id, nutrient_id),
  CHECK (value BETWEEN 0 AND 99999999.999999),
  CHECK (length(btrim(source)) > 0),
  CHECK (length(btrim(model_version)) > 0),
  FOREIGN KEY (meal_id) REFERENCES meals (id) ON DELETE CASCADE,
  FOREIGN KEY (nutrient_id) REFERENCES nutrients (id) ON DELETE RESTRICT
);

CREATE TABLE meal_advice (
  id integer NOT NULL,
  meal_id integer NOT NULL,
  text text NOT NULL,
  model_version varchar(100) NOT NULL,
  created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE (meal_id),
  CHECK (length(btrim(text)) > 0),
  CHECK (length(btrim(model_version)) > 0),
  FOREIGN KEY (meal_id) REFERENCES meals (id) ON DELETE CASCADE
);

CREATE TABLE consultations (
  id integer NOT NULL,
  user_id integer NOT NULL,
  dish_name varchar(200) NOT NULL,
  question text NOT NULL,
  answer text,
  created_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP,
  status varchar(16) NOT NULL DEFAULT 'pending',
  PRIMARY KEY (id),
  CHECK (length(btrim(dish_name)) > 0),
  CHECK (length(btrim(question)) > 0),
  CHECK (status IN ('pending','completed','failed')),
  CHECK ((status = 'completed' AND answer IS NOT NULL AND length(btrim(answer)) > 0) OR (status IN ('pending','failed') AND answer IS NULL)),
  FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
);

CREATE INDEX meals_user_eaten_idx ON meals (user_id, eaten_at);

CREATE INDEX consultations_user_created_idx ON consultations (user_id, created_at);

CREATE INDEX meal_nutrients_nutrient_idx ON meal_nutrients (nutrient_id);

COMMIT;
