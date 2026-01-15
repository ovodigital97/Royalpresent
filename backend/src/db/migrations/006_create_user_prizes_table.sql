-- Создание таблицы user_prizes для хранения выигранных призов
-- Если таблица уже существует, ничего не делаем

CREATE TABLE IF NOT EXISTS user_prizes (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(50) NOT NULL, -- telegram_id пользователя
    prize_id INTEGER NOT NULL, -- ID приза из slot_prizes/roulette_prizes/egg_prizes
    prize_type VARCHAR(20) NOT NULL, -- 'slot', 'roulette', 'egg'
    prize_name VARCHAR(255) NOT NULL,
    prize_icon VARCHAR(50) NOT NULL,
    prize_value INTEGER NOT NULL DEFAULT 0,
    game_id INTEGER NOT NULL, -- ID игры (slot_machine_id, roulette_id, egg_id)
    won_at TIMESTAMP NOT NULL DEFAULT NOW(),
    delivered BOOLEAN NOT NULL DEFAULT FALSE,
    delivered_at TIMESTAMP,
    delivery_status VARCHAR(20) NOT NULL DEFAULT 'pending', -- 'pending', 'processing', 'delivered', 'failed'
    delivery_method VARCHAR(50), -- 'email', 'telegram', 'physical', etc
    delivery_notes TEXT,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Индексы для быстрого поиска
CREATE INDEX IF NOT EXISTS idx_user_prizes_user_id ON user_prizes(user_id);
CREATE INDEX IF NOT EXISTS idx_user_prizes_prize_type ON user_prizes(prize_type);
CREATE INDEX IF NOT EXISTS idx_user_prizes_delivery_status ON user_prizes(delivery_status);
CREATE INDEX IF NOT EXISTS idx_user_prizes_won_at ON user_prizes(won_at DESC);

-- Внешний ключ на users (telegram_id)
ALTER TABLE user_prizes 
    DROP CONSTRAINT IF EXISTS user_prizes_user_id_fkey;

ALTER TABLE user_prizes 
    ADD CONSTRAINT user_prizes_user_id_fkey 
    FOREIGN KEY (user_id) REFERENCES users(telegram_id) ON DELETE CASCADE;

-- Триггер для обновления updated_at
CREATE OR REPLACE FUNCTION update_user_prizes_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_user_prizes_updated_at ON user_prizes;

CREATE TRIGGER trigger_user_prizes_updated_at
    BEFORE UPDATE ON user_prizes
    FOR EACH ROW
    EXECUTE FUNCTION update_user_prizes_updated_at();

-- Комментарии
COMMENT ON TABLE user_prizes IS 'Выигранные призы пользователей из всех игр';
COMMENT ON COLUMN user_prizes.user_id IS 'Telegram ID пользователя (VARCHAR) - ссылка на users.telegram_id';
COMMENT ON COLUMN user_prizes.prize_type IS 'Тип игры: slot, roulette, egg';
COMMENT ON COLUMN user_prizes.delivery_status IS 'Статус доставки: pending, processing, delivered, failed';

