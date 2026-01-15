#!/bin/bash

echo "🚀 НАЧИНАЕМ ПОЛНОЕ ВОССТАНОВЛЕНИЕ КОНТЕЙНЕРОВ И БАЗЫ"
echo "===================================================="

# 1. Синхронизируем пароли и секреты (на случай если они сбились)
DB_PASS="bmwtop123"
WEBHOOK_SECRET="super_secret_123_qwe"

echo "📝 Синхронизируем .env файлы..."
sed -i "s/^DB_PASSWORD=.*/DB_PASSWORD=$DB_PASS/" backend/.env
sed -i "s/^DB_PASSWORD=.*/DB_PASSWORD=$DB_PASS/" telegram-bot/.env
sed -i "s/^DB_PASSWORD=.*/DB_PASSWORD=$DB_PASS/" .env

sed -i "s/^TELEGRAM_WEBHOOK_SECRET=.*/TELEGRAM_WEBHOOK_SECRET=$WEBHOOK_SECRET/" backend/.env
sed -i "s/^TELEGRAM_WEBHOOK_SECRET=.*/TELEGRAM_WEBHOOK_SECRET=$WEBHOOK_SECRET/" telegram-bot/.env

# 2. Жесткий перезапуск всех контейнеров
echo "🔄 Перезапуск контейнеров..."
docker-compose down
docker-compose up -d

# Ждем запуска базы
echo "⏳ Ждем 5 секунд, пока база поднимется..."
sleep 5

# 3. Полное восстановление структуры базы данных (SQL)
echo "🏗 Восстановление структуры БД..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOF'
-- Создаем все таблицы, которые требуются бэкенду
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    telegram_id VARCHAR(50) UNIQUE NOT NULL,
    username VARCHAR(255),
    first_name VARCHAR(255),
    last_name VARCHAR(255),
    stars INTEGER DEFAULT 1000,
    referral_code VARCHAR(50) UNIQUE,
    referred_by VARCHAR(50),
    total_spins INTEGER DEFAULT 0,
    total_wins INTEGER DEFAULT 0,
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS slot_machines (id SERIAL PRIMARY KEY, name VARCHAR(255), description TEXT, cost INTEGER DEFAULT 100, is_active BOOLEAN DEFAULT TRUE, image_url TEXT);
CREATE TABLE IF NOT EXISTS roulettes (id SERIAL PRIMARY KEY, name VARCHAR(255), description TEXT, cost INTEGER DEFAULT 100, is_active BOOLEAN DEFAULT TRUE, image_url TEXT);
CREATE TABLE IF NOT EXISTS eggs (id SERIAL PRIMARY KEY, name VARCHAR(255), description TEXT, cost INTEGER DEFAULT 100, is_active BOOLEAN DEFAULT TRUE, image_url TEXT);

CREATE TABLE IF NOT EXISTS slot_prizes (id SERIAL PRIMARY KEY, slot_id INTEGER REFERENCES slot_machines(id), name VARCHAR(255), chance FLOAT, prize_type VARCHAR(50), prize_value TEXT, image_url TEXT);
CREATE TABLE IF NOT EXISTS roulette_prizes (id SERIAL PRIMARY KEY, roulette_id INTEGER REFERENCES roulettes(id), name VARCHAR(255), chance FLOAT, prize_type VARCHAR(50), prize_value TEXT, image_url TEXT);
CREATE TABLE IF NOT EXISTS egg_prizes (id SERIAL PRIMARY KEY, egg_id INTEGER REFERENCES eggs(id), name VARCHAR(255), chance FLOAT, prize_type VARCHAR(50), prize_value TEXT, image_url TEXT);

CREATE TABLE IF NOT EXISTS game_history (id SERIAL PRIMARY KEY, user_id VARCHAR(50), user_name TEXT, game_type VARCHAR(20), prize_name VARCHAR(255), prize_image TEXT, created_at TIMESTAMP DEFAULT NOW());
CREATE TABLE IF NOT EXISTS referrals (id UUID PRIMARY KEY DEFAULT gen_random_uuid(), referrer_id UUID REFERENCES users(id), referred_id UUID REFERENCES users(id), reward_given BOOLEAN DEFAULT FALSE, created_at TIMESTAMP DEFAULT NOW());
CREATE TABLE IF NOT EXISTS transactions (id SERIAL PRIMARY KEY, user_id VARCHAR(50), type VARCHAR(20), amount INTEGER, external_id VARCHAR(255) UNIQUE, status VARCHAR(20), provider VARCHAR(50), metadata JSONB, created_at TIMESTAMP DEFAULT NOW());

-- Добавляем колонки, если таблицы уже были
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS image_url TEXT;

-- 4. Наполняем данными если пусто
INSERT INTO slot_machines (name, description, cost, image_url) SELECT 'Classic Slots', 'Удача ждет!', 100, 'slots_bg.png' WHERE NOT EXISTS (SELECT 1 FROM slot_machines);
INSERT INTO roulettes (name, description, cost, image_url) SELECT 'Royal Roulette', 'Крути и выигрывай!', 250, 'roulette_bg.png' WHERE NOT EXISTS (SELECT 1 FROM roulettes);
INSERT INTO eggs (name, description, cost, image_url) SELECT 'Golden Egg', 'Сюрприз внутри!', 500, 'egg_bg.png' WHERE NOT EXISTS (SELECT 1 FROM eggs);
EOF

# 4. Перезапуск бэкенда, чтобы он подхватил всё
echo "♻️ Финальный перезапуск бэкенда..."
docker-compose restart backend

echo "✅ ВСЁ ГОТОВО! Проверьте приложение."

