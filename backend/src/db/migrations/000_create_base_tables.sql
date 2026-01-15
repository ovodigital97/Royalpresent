-- Базовая миграция: создание основных таблиц приложения
-- Выполняется ПЕРЕД NFT таблицами

-- =======================
-- ТАБЛИЦА ПОЛЬЗОВАТЕЛЕЙ
-- =======================
CREATE TABLE IF NOT EXISTS users (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    telegram_id VARCHAR(50) UNIQUE NOT NULL,
    username VARCHAR(255) NOT NULL,
    first_name VARCHAR(255),
    last_name VARCHAR(255),
    stars INTEGER NOT NULL DEFAULT 1000,
    tickets INTEGER NOT NULL DEFAULT 5,
    referral_code VARCHAR(20) UNIQUE,
    referred_by VARCHAR(20),
    total_spins INTEGER NOT NULL DEFAULT 0,
    total_wins INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    last_login TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- =======================
-- ТАБЛИЦА КАТЕГОРИЙ КЕЙСОВ
-- =======================
CREATE TABLE IF NOT EXISTS case_categories (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    name VARCHAR(100) NOT NULL UNIQUE,
    icon VARCHAR(50) NOT NULL,
    gradient VARCHAR(100) NOT NULL,
    glow_color VARCHAR(50),
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- =======================
-- ТАБЛИЦА КЕЙСОВ
-- =======================
CREATE TABLE IF NOT EXISTS cases (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    category_id VARCHAR(36) REFERENCES case_categories(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    icon VARCHAR(50) NOT NULL,
    cost INTEGER NOT NULL,
    cost_type VARCHAR(20) NOT NULL DEFAULT 'stars', -- 'stars' или 'tickets'
    gradient VARCHAR(100) NOT NULL,
    glow_color VARCHAR(50),
    badges TEXT[], -- Массив бейджей: ['HOT', 'NEW', etc]
    is_active BOOLEAN NOT NULL DEFAULT true,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- =======================
-- ТАБЛИЦА ПРИЗОВ
-- =======================
CREATE TABLE IF NOT EXISTS prizes (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    case_id VARCHAR(36) NOT NULL REFERENCES cases(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    icon VARCHAR(50) NOT NULL,
    rarity VARCHAR(20) NOT NULL, -- 'common', 'rare', 'epic', 'legendary'
    value INTEGER NOT NULL, -- Ценность приза (в stars)
    drop_rate INTEGER NOT NULL, -- Шанс выпадения (0-10000 для 0.00%-100.00%)
    prize_type VARCHAR(20) NOT NULL DEFAULT 'item', -- 'item', 'stars', 'tickets', 'nft'
    metadata JSONB, -- Доп. данные (например, для NFT)
    is_active BOOLEAN NOT NULL DEFAULT true,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- =======================
-- ТАБЛИЦА ИНВЕНТАРЯ
-- =======================
CREATE TABLE IF NOT EXISTS inventory (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    prize_id VARCHAR(36) NOT NULL REFERENCES prizes(id) ON DELETE CASCADE,
    won_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_sold BOOLEAN NOT NULL DEFAULT false,
    sold_at TIMESTAMP,
    sold_price INTEGER,
    status VARCHAR(20) NOT NULL DEFAULT 'received', -- 'received', 'sold', 'withdrawn'
    metadata JSONB
);

-- =======================
-- ТАБЛИЦА ЗАДАНИЙ
-- =======================
CREATE TABLE IF NOT EXISTS tasks (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    title VARCHAR(255) NOT NULL,
    description TEXT NOT NULL,
    reward INTEGER NOT NULL,
    reward_type VARCHAR(20) NOT NULL DEFAULT 'stars', -- 'stars', 'tickets'
    icon VARCHAR(50) NOT NULL,
    action_url TEXT,
    action_type VARCHAR(50), -- 'subscribe_channel', 'invite_friends', 'daily_login', etc
    required_count INTEGER DEFAULT 1, -- Для заданий типа "пригласи X друзей"
    is_active BOOLEAN NOT NULL DEFAULT true,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- =======================
-- ТАБЛИЦА ВЫПОЛНЕННЫХ ЗАДАНИЙ
-- =======================
CREATE TABLE IF NOT EXISTS user_tasks (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    task_id VARCHAR(36) NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
    completed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    progress INTEGER DEFAULT 0, -- Для заданий с required_count
    UNIQUE(user_id, task_id)
);

-- =======================
-- ТАБЛИЦА ИСТОРИИ ОТКРЫТИЙ КЕЙСОВ
-- =======================
CREATE TABLE IF NOT EXISTS spins (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    case_id VARCHAR(36) NOT NULL REFERENCES cases(id) ON DELETE CASCADE,
    prize_id VARCHAR(36) NOT NULL REFERENCES prizes(id) ON DELETE CASCADE,
    spun_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    cost INTEGER NOT NULL,
    cost_type VARCHAR(20) NOT NULL
);

-- =======================
-- ТАБЛИЦА РЕФЕРАЛОВ
-- =======================
CREATE TABLE IF NOT EXISTS referrals (
    id VARCHAR(36) PRIMARY KEY DEFAULT gen_random_uuid()::text,
    referrer_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    referred_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    reward_given BOOLEAN NOT NULL DEFAULT false,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(referred_id)
);

-- =======================
-- ИНДЕКСЫ
-- =======================
CREATE INDEX IF NOT EXISTS idx_users_telegram_id ON users(telegram_id);
CREATE INDEX IF NOT EXISTS idx_users_referral_code ON users(referral_code);
CREATE INDEX IF NOT EXISTS idx_cases_category ON cases(category_id);
CREATE INDEX IF NOT EXISTS idx_cases_active ON cases(is_active) WHERE is_active = true;
CREATE INDEX IF NOT EXISTS idx_prizes_case ON prizes(case_id);
CREATE INDEX IF NOT EXISTS idx_prizes_rarity ON prizes(rarity);
CREATE INDEX IF NOT EXISTS idx_inventory_user ON inventory(user_id);
CREATE INDEX IF NOT EXISTS idx_inventory_prize ON inventory(prize_id);
CREATE INDEX IF NOT EXISTS idx_inventory_status ON inventory(status);
CREATE INDEX IF NOT EXISTS idx_user_tasks_user ON user_tasks(user_id);
CREATE INDEX IF NOT EXISTS idx_user_tasks_task ON user_tasks(task_id);
CREATE INDEX IF NOT EXISTS idx_spins_user ON spins(user_id);
CREATE INDEX IF NOT EXISTS idx_spins_case ON spins(case_id);
CREATE INDEX IF NOT EXISTS idx_spins_date ON spins(spun_at);
CREATE INDEX IF NOT EXISTS idx_referrals_referrer ON referrals(referrer_id);
CREATE INDEX IF NOT EXISTS idx_referrals_referred ON referrals(referred_id);

-- =======================
-- ТРИГГЕРЫ ДЛЯ updated_at
-- =======================
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_cases_updated_at BEFORE UPDATE ON cases
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- =======================
-- НАЧАЛЬНЫЕ ДАННЫЕ: КАТЕГОРИИ КЕЙСОВ
-- =======================
INSERT INTO case_categories (name, icon, gradient, glow_color, sort_order) VALUES
('Premium', 'crown', 'from-yellow-400 to-amber-600', 'glow-amber', 1),
('Normis', 'star', 'from-blue-400 to-cyan-600', 'glow-blue', 2),
('Средний', 'box', 'from-purple-400 to-pink-600', 'glow-purple', 3),
('Бесплатный', 'gift', 'from-green-400 to-emerald-600', 'glow-green', 4)
ON CONFLICT (name) DO NOTHING;

-- =======================
-- НАЧАЛЬНЫЕ ДАННЫЕ: ПРИМЕРЫ КЕЙСОВ
-- =======================
INSERT INTO cases (category_id, name, icon, cost, cost_type, gradient, glow_color, badges, sort_order) 
SELECT 
    id, 
    name || ' Case #1', 
    'package', 
    CASE 
        WHEN name = 'Premium' THEN 1000
        WHEN name = 'Normis' THEN 500
        WHEN name = 'Средний' THEN 250
        WHEN name = 'Бесплатный' THEN 0
    END,
    CASE 
        WHEN name = 'Бесплатный' THEN 'tickets'
        ELSE 'stars'
    END,
    gradient,
    glow_color,
    CASE 
        WHEN name = 'Premium' THEN ARRAY['HOT', 'NEW']::text[]
        WHEN name = 'Бесплатный' THEN ARRAY['FREE']::text[]
        ELSE ARRAY[]::text[]
    END,
    sort_order
FROM case_categories
ON CONFLICT DO NOTHING;

