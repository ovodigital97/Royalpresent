-- Миграция для игр (слоты, рулетки, апгрейд)

-- =====================================================
-- СЛОТЫ
-- =====================================================

CREATE TABLE IF NOT EXISTS slot_machines (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    icon VARCHAR(50) NOT NULL,
    cost INTEGER NOT NULL,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS slot_prizes (
    id SERIAL PRIMARY KEY,
    slot_machine_id INTEGER NOT NULL REFERENCES slot_machines(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    icon VARCHAR(50) NOT NULL,
    value INTEGER NOT NULL,
    probability DECIMAL(5,2) NOT NULL DEFAULT 10.00, -- вероятность в процентах
    created_at TIMESTAMP DEFAULT NOW()
);

-- =====================================================
-- РУЛЕТКИ
-- =====================================================

CREATE TABLE IF NOT EXISTS roulettes (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    icon VARCHAR(50) NOT NULL,
    cost INTEGER NOT NULL,
    badges TEXT[], -- массив ['Лимит', 'Новый', 'Беспроигрышный']
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS roulette_prizes (
    id SERIAL PRIMARY KEY,
    roulette_id INTEGER NOT NULL REFERENCES roulettes(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    icon VARCHAR(50) NOT NULL,
    value INTEGER NOT NULL,
    probability DECIMAL(5,2) NOT NULL DEFAULT 10.00,
    created_at TIMESTAMP DEFAULT NOW()
);

-- =====================================================
-- АПГРЕЙД
-- =====================================================

CREATE TABLE IF NOT EXISTS upgrade_recipes (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    source_gift_values TEXT NOT NULL, -- JSON массив требуемых подарков
    target_gift_value INTEGER NOT NULL,
    success_rate DECIMAL(5,2) NOT NULL DEFAULT 50.00, -- шанс успеха
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT NOW()
);

-- =====================================================
-- ИСТОРИЯ ИГР
-- =====================================================

CREATE TABLE IF NOT EXISTS game_history (
    id SERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    game_type VARCHAR(50) NOT NULL, -- 'slot', 'roulette', 'upgrade'
    game_id INTEGER, -- ID слота/рулетки
    cost INTEGER NOT NULL,
    prize_value INTEGER NOT NULL,
    prize_name VARCHAR(255),
    prize_icon VARCHAR(50),
    created_at TIMESTAMP DEFAULT NOW()
);

-- Индексы
CREATE INDEX IF NOT EXISTS idx_slot_machines_active ON slot_machines(is_active);
CREATE INDEX IF NOT EXISTS idx_slot_prizes_machine ON slot_prizes(slot_machine_id);
CREATE INDEX IF NOT EXISTS idx_roulettes_active ON roulettes(is_active);
CREATE INDEX IF NOT EXISTS idx_roulette_prizes_roulette ON roulette_prizes(roulette_id);
CREATE INDEX IF NOT EXISTS idx_game_history_user ON game_history(user_id);
CREATE INDEX IF NOT EXISTS idx_game_history_created ON game_history(created_at);

-- Триггеры для updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS slot_machines_updated_at ON slot_machines;
CREATE TRIGGER slot_machines_updated_at
    BEFORE UPDATE ON slot_machines
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS roulettes_updated_at ON roulettes;
CREATE TRIGGER roulettes_updated_at
    BEFORE UPDATE ON roulettes
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- =====================================================
-- НАЧАЛЬНЫЕ ДАННЫЕ (мок для тестирования)
-- =====================================================

-- Слот машина 1
INSERT INTO slot_machines (name, icon, cost, is_active) 
VALUES ('Классический слот', '🎰', 699, true)
ON CONFLICT DO NOTHING;

-- Призы для слота
INSERT INTO slot_prizes (slot_machine_id, name, icon, value, probability)
SELECT 1, 'Лягушка', '🐸', 49, 25.00 WHERE EXISTS (SELECT 1 FROM slot_machines WHERE id = 1)
ON CONFLICT DO NOTHING;

INSERT INTO slot_prizes (slot_machine_id, name, icon, value, probability)
SELECT 1, 'Сумка', '👜', 129, 20.00 WHERE EXISTS (SELECT 1 FROM slot_machines WHERE id = 1)
ON CONFLICT DO NOTHING;

INSERT INTO slot_prizes (slot_machine_id, name, icon, value, probability)
SELECT 1, 'Пушка', '🔫', 299, 15.00 WHERE EXISTS (SELECT 1 FROM slot_machines WHERE id = 1)
ON CONFLICT DO NOTHING;

INSERT INTO slot_prizes (slot_machine_id, name, icon, value, probability)
SELECT 1, 'Медведь', '🧸', 1099, 5.00 WHERE EXISTS (SELECT 1 FROM slot_machines WHERE id = 1)
ON CONFLICT DO NOTHING;

-- Рулетка 1
INSERT INTO roulettes (name, icon, cost, badges, is_active)
VALUES ('Папаха', '🧢', 299, ARRAY['Лимит', 'Новый'], true)
ON CONFLICT DO NOTHING;

-- Призы для рулетки
INSERT INTO roulette_prizes (roulette_id, name, icon, value, probability)
SELECT 1, 'Лягушка', '🐸', 49, 30.00 WHERE EXISTS (SELECT 1 FROM roulettes WHERE id = 1)
ON CONFLICT DO NOTHING;

INSERT INTO roulette_prizes (roulette_id, name, icon, value, probability)
SELECT 1, 'Сумка', '👜', 129, 25.00 WHERE EXISTS (SELECT 1 FROM roulettes WHERE id = 1)
ON CONFLICT DO NOTHING;

INSERT INTO roulette_prizes (roulette_id, name, icon, value, probability)
SELECT 1, 'Пушка', '🔫', 299, 20.00 WHERE EXISTS (SELECT 1 FROM roulettes WHERE id = 1)
ON CONFLICT DO NOTHING;

