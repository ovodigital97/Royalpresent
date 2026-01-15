-- Миграция для инвентаря пользователей

CREATE TABLE IF NOT EXISTS inventory (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    
    -- Информация о призе
    prize_type VARCHAR(50) NOT NULL, -- 'slot', 'roulette', 'upgrade', 'case'
    prize_name VARCHAR(255) NOT NULL,
    prize_icon VARCHAR(50) NOT NULL,
    prize_value INTEGER NOT NULL DEFAULT 0, -- значение в звёздах
    rarity VARCHAR(50) DEFAULT 'common', -- common, rare, epic, legendary
    
    -- Статус
    status VARCHAR(50) DEFAULT 'pending', -- pending, withdrawal_requested, withdrawn
    won_at TIMESTAMP DEFAULT NOW(),
    withdrawal_requested_at TIMESTAMP,
    withdrawal_comment TEXT,
    withdrawn_at TIMESTAMP,
    
    -- Дополнительные данные
    source_game_id INTEGER, -- ID игры из которой получен приз
    
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Индексы для быстрого поиска
CREATE INDEX IF NOT EXISTS idx_inventory_user_id ON inventory(user_id);
CREATE INDEX IF NOT EXISTS idx_inventory_status ON inventory(status);
CREATE INDEX IF NOT EXISTS idx_inventory_rarity ON inventory(rarity);
CREATE INDEX IF NOT EXISTS idx_inventory_won_at ON inventory(won_at DESC);

-- Комментарии
COMMENT ON TABLE inventory IS 'Инвентарь пользователей - все полученные призы';
COMMENT ON COLUMN inventory.status IS 'pending - в инвентаре, withdrawal_requested - запрошен вывод, withdrawn - выведен';

