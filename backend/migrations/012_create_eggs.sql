-- Миграция: Создание таблиц для яиц (eggs)

-- Таблица яиц (аналогично рулеткам)
CREATE TABLE IF NOT EXISTS eggs (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    icon VARCHAR(50) NOT NULL DEFAULT '🥚',
    cost INTEGER NOT NULL,
    badges TEXT,
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Таблица призов для яиц
CREATE TABLE IF NOT EXISTS egg_prizes (
    id SERIAL PRIMARY KEY,
    egg_id INTEGER NOT NULL REFERENCES eggs(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    icon VARCHAR(50) NOT NULL,
    value INTEGER NOT NULL,
    probability NUMERIC(5,2) NOT NULL DEFAULT 10.00,
    created_at TIMESTAMP DEFAULT NOW(),
    image_url TEXT,
    quantity INTEGER DEFAULT -1,
    min_quantity_alert INTEGER DEFAULT 5,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Индексы
CREATE INDEX IF NOT EXISTS idx_eggs_is_active ON eggs(is_active);
CREATE INDEX IF NOT EXISTS idx_egg_prizes_egg ON egg_prizes(egg_id);

-- Триггер для обновления updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_eggs_updated_at
    BEFORE UPDATE ON eggs
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_egg_prizes_updated_at
    BEFORE UPDATE ON egg_prizes
    FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Комментарии
COMMENT ON TABLE eggs IS 'Таблица яиц (eggs) - аналогично рулеткам';
COMMENT ON TABLE egg_prizes IS 'Призы для яиц';

