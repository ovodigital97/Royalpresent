-- =====================================================
-- МИГРАЦИЯ 013: Игровая механика
-- =====================================================
-- Создание таблиц для полноценной работы игр

-- 1. Таблица выигранных призов пользователей
CREATE TABLE IF NOT EXISTS user_prizes (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    prize_id INTEGER NOT NULL,
    prize_type VARCHAR(50) NOT NULL, -- 'slot', 'roulette', 'egg'
    prize_name VARCHAR(255) NOT NULL,
    prize_icon VARCHAR(50),
    prize_value INTEGER NOT NULL,
    game_id INTEGER NOT NULL, -- ID слота/рулетки/яйца
    won_at TIMESTAMP DEFAULT NOW(),
    delivered BOOLEAN DEFAULT false,
    delivered_at TIMESTAMP,
    delivery_status VARCHAR(50) DEFAULT 'pending', -- 'pending', 'delivered', 'failed'
    delivery_method VARCHAR(100), -- 'telegram_gift', 'nft_transfer', 'manual'
    delivery_notes TEXT,
    FOREIGN KEY (user_id) REFERENCES users(telegram_id) ON DELETE CASCADE
);

CREATE INDEX idx_user_prizes_user ON user_prizes(user_id);
CREATE INDEX idx_user_prizes_delivered ON user_prizes(delivered);
CREATE INDEX idx_user_prizes_won_at ON user_prizes(won_at DESC);

-- 2. Таблица истории игр
CREATE TABLE IF NOT EXISTS game_history (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    game_type VARCHAR(50) NOT NULL, -- 'slot', 'roulette', 'egg'
    game_id INTEGER NOT NULL,
    game_name VARCHAR(255),
    cost INTEGER NOT NULL,
    prize_id INTEGER,
    prize_value INTEGER,
    user_prize_id INTEGER, -- Ссылка на user_prizes
    played_at TIMESTAMP DEFAULT NOW(),
    client_seed VARCHAR(255), -- Для provably fair
    server_seed_hash VARCHAR(255),
    FOREIGN KEY (user_id) REFERENCES users(telegram_id) ON DELETE CASCADE,
    FOREIGN KEY (user_prize_id) REFERENCES user_prizes(id) ON DELETE SET NULL
);

CREATE INDEX idx_game_history_user ON game_history(user_id);
CREATE INDEX idx_game_history_played_at ON game_history(played_at DESC);
CREATE INDEX idx_game_history_game ON game_history(game_type, game_id);

-- 3. Таблица для rate limiting
CREATE TABLE IF NOT EXISTS user_rate_limits (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    action_type VARCHAR(50) NOT NULL, -- 'play_game', 'withdraw', etc
    last_action TIMESTAMP DEFAULT NOW(),
    action_count INTEGER DEFAULT 1,
    reset_at TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(telegram_id) ON DELETE CASCADE,
    UNIQUE(user_id, action_type)
);

CREATE INDEX idx_rate_limits_user ON user_rate_limits(user_id);

-- 4. Добавляем поля для блокировки пользователей (если еще нет)
DO $$ 
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name='users' AND column_name='is_banned') THEN
        ALTER TABLE users ADD COLUMN is_banned BOOLEAN DEFAULT false;
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name='users' AND column_name='ban_reason') THEN
        ALTER TABLE users ADD COLUMN ban_reason TEXT;
    END IF;
    
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns 
                   WHERE table_name='users' AND column_name='banned_at') THEN
        ALTER TABLE users ADD COLUMN banned_at TIMESTAMP;
    END IF;
END $$;

-- 5. Добавляем индексы для производительности
CREATE INDEX IF NOT EXISTS idx_users_banned ON users(is_banned) WHERE is_banned = true;
CREATE INDEX IF NOT EXISTS idx_users_balance ON users(balance);

-- 6. Создаем представление для статистики игр
CREATE OR REPLACE VIEW game_stats AS
SELECT 
    game_type,
    game_id,
    COUNT(*) as total_plays,
    SUM(cost) as total_spent,
    SUM(prize_value) as total_won,
    AVG(prize_value) as avg_prize,
    COUNT(DISTINCT user_id) as unique_players,
    MAX(played_at) as last_played
FROM game_history
GROUP BY game_type, game_id;

-- 7. Создаем представление для статистики пользователей
CREATE OR REPLACE VIEW user_stats AS
WITH user_game_stats AS (
    SELECT 
        user_id,
        COUNT(id) as total_games,
        COALESCE(SUM(cost), 0) as total_spent,
        COALESCE(SUM(prize_value), 0) as total_won,
        MAX(played_at) as last_game
    FROM game_history
    GROUP BY user_id
),
user_prize_stats AS (
    SELECT 
        user_id,
        COUNT(id) as total_prizes,
        COUNT(CASE WHEN delivered = true THEN 1 END) as delivered_prizes
    FROM user_prizes
    GROUP BY user_id
)
SELECT 
    u.telegram_id,
    u.username,
    u.stars as balance,
    u.tickets,
    COALESCE(gs.total_games, 0) as total_games,
    COALESCE(gs.total_spent, 0) as total_spent,
    COALESCE(gs.total_won, 0) as total_won,
    COALESCE(gs.total_won, 0) - COALESCE(gs.total_spent, 0) as net_profit,
    COALESCE(ps.total_prizes, 0) as total_prizes,
    COALESCE(ps.delivered_prizes, 0) as delivered_prizes,
    gs.last_game
FROM users u
LEFT JOIN user_game_stats gs ON u.telegram_id::text = gs.user_id::text
LEFT JOIN user_prize_stats ps ON u.telegram_id::text = ps.user_id::text;

COMMENT ON TABLE user_prizes IS 'Выигранные пользователями призы';
COMMENT ON TABLE game_history IS 'История всех игр пользователей';
COMMENT ON TABLE user_rate_limits IS 'Rate limiting для защиты от абьюза';
COMMENT ON VIEW game_stats IS 'Статистика по играм';
COMMENT ON VIEW user_stats IS 'Статистика по пользователям';

