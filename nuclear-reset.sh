#!/bin/bash
set -e

echo "🔥 ПОЛНЫЙ СБРОС И ПЕРЕСОЗДАНИЕ БД..."

# 1. Останавливаем и удаляем все контейнеры и volumes
docker-compose down -v

# 2. Запускаем снова
docker-compose up -d

# 3. Ждём БД
echo "⏳ Ожидание PostgreSQL..."
sleep 10

# 4. Создаём ВСЕ таблицы с ПРАВИЛЬНОЙ структурой
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOSQL'
-- Удаляем старые таблицы
DROP TABLE IF EXISTS slot_prizes CASCADE;
DROP TABLE IF EXISTS roulette_prizes CASCADE;
DROP TABLE IF EXISTS egg_prizes CASCADE;
DROP TABLE IF EXISTS slot_machines CASCADE;
DROP TABLE IF EXISTS roulettes CASCADE;
DROP TABLE IF EXISTS eggs CASCADE;
DROP TABLE IF EXISTS game_history CASCADE;
DROP TABLE IF EXISTS user_prizes CASCADE;

-- Создаём таблицы игр
CREATE TABLE slot_machines (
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

CREATE TABLE roulettes (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    icon TEXT DEFAULT '🎡',
    cost INTEGER DEFAULT 250,
    description TEXT,
    category VARCHAR(100),
    image_url TEXT,
    is_active BOOLEAN DEFAULT TRUE,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE eggs (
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

-- Создаём таблицы призов
CREATE TABLE slot_prizes (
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

CREATE TABLE roulette_prizes (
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

CREATE TABLE egg_prizes (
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

-- Таблица истории игр
CREATE TABLE IF NOT EXISTS game_history (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(50) NOT NULL,
    user_name VARCHAR(255),
    game_type VARCHAR(50),
    prize_name VARCHAR(255),
    prize_image TEXT,
    prize_icon TEXT,
    prize_value INTEGER,
    played_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица призов пользователей
CREATE TABLE IF NOT EXISTS user_prizes (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(50) NOT NULL,
    prize_name VARCHAR(255),
    prize_icon TEXT,
    prize_value INTEGER,
    image_url TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Добавляем тестовые данные
INSERT INTO slot_machines (name, icon, cost, is_active, category) VALUES
('Classic Slots', '🎰', 100, true, 'classic'),
('Mega Slots', '💎', 500, true, 'premium'),
('Lucky 7', '🍀', 250, true, 'lucky');

INSERT INTO roulettes (name, icon, cost, is_active, category) VALUES
('European Roulette', '🎡', 200, true, 'european'),
('American Roulette', '🎰', 300, true, 'american');

INSERT INTO eggs (name, icon, cost, is_active, category) VALUES
('Golden Egg', '🥚', 150, true, 'golden'),
('Diamond Egg', '💎', 750, true, 'diamond');

-- Призы для слотов
INSERT INTO slot_prizes (slot_machine_id, name, icon, value, probability, rarity) VALUES
(1, 'Jackpot', '💰', 10000, 0.01, 'legendary'),
(1, 'Big Win', '🎉', 1000, 0.05, 'epic'),
(1, 'Nice Win', '⭐', 500, 0.1, 'rare'),
(1, 'Small Win', '🪙', 100, 0.84, 'common');

-- Призы для рулетки
INSERT INTO roulette_prizes (roulette_id, name, icon, value, probability, rarity) VALUES
(1, 'Mega Win', '💎', 5000, 0.02, 'legendary'),
(1, 'Good Win', '🎁', 800, 0.08, 'epic'),
(1, 'Win', '⭐', 300, 0.2, 'rare'),
(1, 'Try Again', '🎯', 50, 0.7, 'common');

-- Призы для яиц
INSERT INTO egg_prizes (egg_id, name, icon, value, probability, rarity) VALUES
(1, 'Golden Prize', '🏆', 8000, 0.03, 'legendary'),
(1, 'Silver Prize', '🥈', 600, 0.1, 'epic'),
(1, 'Bronze Prize', '🥉', 200, 0.27, 'rare'),
(1, 'Bonus', '🎁', 75, 0.6, 'common');

EOSQL

echo "✅ БД полностью пересоздана!"
docker-compose restart backend telegram-bot
echo "✅ Сервисы перезапущены!"
echo ""
echo "Проверяем таблицы:"
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp -c "\dt"
echo ""
echo "Проверяем количество игр:"
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOF'
SELECT 'slot_machines' as table, COUNT(*) as count FROM slot_machines
UNION ALL
SELECT 'roulettes', COUNT(*) FROM roulettes
UNION ALL
SELECT 'eggs', COUNT(*) FROM eggs;
EOF

