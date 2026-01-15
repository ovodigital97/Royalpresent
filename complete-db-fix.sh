#!/bin/bash
set -e

echo "=== 🔧 ПОЛНОЕ ИСПРАВЛЕНИЕ ВСЕХ ТАБЛИЦ БД ==="
echo ""

echo "1️⃣ Создаём/обновляем таблицы игр..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOSQL'

-- ========================================
-- ТАБЛИЦЫ ИГР
-- ========================================
CREATE TABLE IF NOT EXISTS slot_machines (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    icon TEXT DEFAULT '🎰',
    cost INTEGER DEFAULT 100,
    description TEXT,
    category VARCHAR(100),
    image_url TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS roulettes (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    icon TEXT DEFAULT '🎡',
    cost INTEGER DEFAULT 200,
    description TEXT,
    category VARCHAR(100),
    image_url TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS eggs (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    icon TEXT DEFAULT '🥚',
    cost INTEGER DEFAULT 500,
    description TEXT,
    category VARCHAR(100),
    image_url TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- ТАБЛИЦЫ ПРИЗОВ
-- ========================================
CREATE TABLE IF NOT EXISTS slot_prizes (
    id SERIAL PRIMARY KEY,
    slot_machine_id INTEGER REFERENCES slot_machines(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    icon TEXT,
    value INTEGER DEFAULT 0,
    probability FLOAT DEFAULT 0.1,
    image_url TEXT,
    rarity VARCHAR(20),
    quantity INTEGER DEFAULT -1,
    min_quantity_alert INTEGER DEFAULT 5,
    prize_type VARCHAR(50),
    prize_value TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS roulette_prizes (
    id SERIAL PRIMARY KEY,
    roulette_id INTEGER REFERENCES roulettes(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    icon TEXT,
    value INTEGER DEFAULT 0,
    probability FLOAT DEFAULT 0.1,
    image_url TEXT,
    rarity VARCHAR(20),
    quantity INTEGER DEFAULT -1,
    min_quantity_alert INTEGER DEFAULT 5,
    prize_type VARCHAR(50),
    prize_value TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS egg_prizes (
    id SERIAL PRIMARY KEY,
    egg_id INTEGER REFERENCES eggs(id) ON DELETE CASCADE,
    name VARCHAR(255) NOT NULL,
    icon TEXT,
    value INTEGER DEFAULT 0,
    probability FLOAT DEFAULT 0.1,
    image_url TEXT,
    rarity VARCHAR(20),
    quantity INTEGER DEFAULT -1,
    min_quantity_alert INTEGER DEFAULT 5,
    prize_type VARCHAR(50),
    prize_value TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- ТАБЛИЦА ИСТОРИИ ИГР (с ПОЛНЫМИ колонками)
-- ========================================
CREATE TABLE IF NOT EXISTS game_history (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(50) NOT NULL,
    user_name VARCHAR(255),
    game_type VARCHAR(50) NOT NULL,
    game_id INTEGER NOT NULL,
    cost INTEGER DEFAULT 0,
    prize_name VARCHAR(255),
    prize_image TEXT,
    prize_icon TEXT,
    prize_value INTEGER DEFAULT 0,
    user_prize_id INTEGER,
    played_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- ТАБЛИЦА ПРИЗОВ ПОЛЬЗОВАТЕЛЕЙ (с ПОЛНЫМИ колонками)
-- ========================================
CREATE TABLE IF NOT EXISTS user_prizes (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(50) NOT NULL,
    prize_id INTEGER NOT NULL,
    prize_type VARCHAR(20) NOT NULL,
    prize_name VARCHAR(255) NOT NULL,
    prize_icon TEXT,
    prize_value INTEGER DEFAULT 0,
    game_id INTEGER NOT NULL,
    image_url TEXT,
    rarity VARCHAR(20),
    won_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    delivered BOOLEAN DEFAULT FALSE,
    delivered_at TIMESTAMP,
    delivery_status VARCHAR(20) DEFAULT 'pending',
    delivery_method VARCHAR(50),
    delivery_notes TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- ========================================
-- ТАБЛИЦА RATE LIMITS
-- ========================================
CREATE TABLE IF NOT EXISTS user_rate_limits (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL,
    action_type VARCHAR(50) NOT NULL,
    last_action TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    action_count INTEGER NOT NULL DEFAULT 1,
    reset_at TIMESTAMP NOT NULL,
    UNIQUE(user_id, action_type)
);

-- ========================================
-- ДОБАВЛЯЕМ НЕДОСТАЮЩИЕ КОЛОНКИ (если таблицы уже существуют)
-- ========================================

-- users
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_banned BOOLEAN DEFAULT FALSE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS ban_reason TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS banned_at TIMESTAMP;
ALTER TABLE users ADD COLUMN IF NOT EXISTS banned_by VARCHAR(50);

-- game_history
DO $$ 
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='game_history' AND column_name='game_id') THEN
        ALTER TABLE game_history ADD COLUMN game_id INTEGER;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='game_history' AND column_name='cost') THEN
        ALTER TABLE game_history ADD COLUMN cost INTEGER DEFAULT 0;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='game_history' AND column_name='user_prize_id') THEN
        ALTER TABLE game_history ADD COLUMN user_prize_id INTEGER;
    END IF;
END $$;

-- user_prizes
DO $$ 
BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='user_prizes' AND column_name='prize_id') THEN
        ALTER TABLE user_prizes ADD COLUMN prize_id INTEGER;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='user_prizes' AND column_name='prize_type') THEN
        ALTER TABLE user_prizes ADD COLUMN prize_type VARCHAR(20);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='user_prizes' AND column_name='game_id') THEN
        ALTER TABLE user_prizes ADD COLUMN game_id INTEGER;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='user_prizes' AND column_name='rarity') THEN
        ALTER TABLE user_prizes ADD COLUMN rarity VARCHAR(20);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='user_prizes' AND column_name='won_at') THEN
        ALTER TABLE user_prizes ADD COLUMN won_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
    END IF;
    IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='user_prizes' AND column_name='delivered') THEN
        ALTER TABLE user_prizes ADD COLUMN delivered BOOLEAN DEFAULT FALSE;
    END IF;
END $$;

-- ========================================
-- ИНДЕКСЫ
-- ========================================
CREATE INDEX IF NOT EXISTS idx_game_history_user ON game_history(user_id);
CREATE INDEX IF NOT EXISTS idx_game_history_played_at ON game_history(played_at);
CREATE INDEX IF NOT EXISTS idx_user_prizes_user ON user_prizes(user_id);
CREATE INDEX IF NOT EXISTS idx_user_prizes_prize ON user_prizes(prize_id, prize_type);
CREATE INDEX IF NOT EXISTS idx_user_rate_limits_user_action ON user_rate_limits(user_id, action_type);

\echo ''
\echo '✅ ВСЕ ТАБЛИЦЫ СОЗДАНЫ/ОБНОВЛЕНЫ'

EOSQL

echo ""
echo "2️⃣ Проверяем структуры таблиц..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOSQL'

\echo ''
\echo '=== user_prizes ==='
SELECT column_name, data_type FROM information_schema.columns WHERE table_name='user_prizes' ORDER BY ordinal_position;

\echo ''
\echo '=== game_history ==='
SELECT column_name, data_type FROM information_schema.columns WHERE table_name='game_history' ORDER BY ordinal_position;

\echo ''
\echo '=== user_rate_limits ==='
SELECT column_name, data_type FROM information_schema.columns WHERE table_name='user_rate_limits' ORDER BY ordinal_position;

\echo ''
\echo '=== users (ban columns) ==='
SELECT column_name, data_type FROM information_schema.columns WHERE table_name='users' AND column_name LIKE '%ban%' ORDER BY ordinal_position;

EOSQL

echo ""
echo "3️⃣ Перезапускаем backend..."
docker-compose restart backend

echo ""
echo "=== ✅ ВСЁ ГОТОВО! ==="
echo ""
echo "Все таблицы созданы с полными структурами."
echo "Попробуйте сыграть в игру!"
echo ""
echo "Для мониторинга:"
echo "  docker-compose logs -f backend"

