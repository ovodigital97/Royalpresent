#!/bin/bash

# Скрипт для полного обновления БД (v3.1)
# Добавляет транзакции, историю и исправляет статистику

DB_CONTAINER="casminiapp-db"
DB_NAME="rich_bot_db"
DB_USER="rich_bot_user"

echo "🚀 Начинаем обновление базы данных..."

run_sql() {
    docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -c "$1"
}

echo "1. Обновляем таблицу game_history..."
run_sql "ALTER TABLE game_history ADD COLUMN IF NOT EXISTS user_prize_id INTEGER REFERENCES user_prizes(id);"
run_sql "ALTER TABLE game_history ADD COLUMN IF NOT EXISTS played_at TIMESTAMP DEFAULT NOW();"
run_sql "ALTER TABLE game_history ADD COLUMN IF NOT EXISTS game_name VARCHAR(255);"

echo "2. Обновляем таблицу users..."
run_sql "ALTER TABLE users ADD COLUMN IF NOT EXISTS total_spins INTEGER DEFAULT 0;"
run_sql "ALTER TABLE users RENAME COLUMN balance TO stars;" 2>/dev/null || echo "Колонка stars уже существует или balance отсутствует"

echo "3. Создаем таблицу транзакций (для TON Connect)..."
run_sql "CREATE TABLE IF NOT EXISTS transactions (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(255) NOT NULL,
    type VARCHAR(50) NOT NULL,
    amount_stars INTEGER NOT NULL,
    status VARCHAR(50) DEFAULT 'pending',
    tx_hash VARCHAR(500) UNIQUE,
    wallet_address VARCHAR(500),
    created_at TIMESTAMP DEFAULT NOW()
);"

echo "4. Создаем индексы..."
run_sql "CREATE INDEX IF NOT EXISTS idx_gh_played_at ON game_history(played_at DESC);"
run_sql "CREATE INDEX IF NOT EXISTS idx_gh_user_id ON game_history(user_id);"
run_sql "CREATE INDEX IF NOT EXISTS idx_tx_user_id ON transactions(user_id);"

echo "5. Пересоздаем представление user_stats..."
run_sql "DROP VIEW IF EXISTS user_stats;"
run_sql "CREATE OR REPLACE VIEW user_stats AS
SELECT 
    u.telegram_id,
    u.username,
    u.stars as balance,
    u.stars,
    COUNT(DISTINCT gh.id) as total_games,
    COALESCE(SUM(gh.cost), 0) as total_spent,
    COALESCE(SUM(gh.prize_value), 0) as total_won,
    COALESCE(SUM(gh.prize_value), 0) - COALESCE(SUM(gh.cost), 0) as net_profit,
    (SELECT COUNT(*) FROM user_prizes WHERE user_id = u.telegram_id::text) as total_prizes,
    (SELECT COUNT(*) FROM user_prizes WHERE user_id = u.telegram_id::text AND delivered = true) as delivered_prizes,
    MAX(gh.played_at) as last_game
FROM users u
LEFT JOIN game_history gh ON u.telegram_id = gh.user_id::text
GROUP BY u.id, u.telegram_id, u.username, u.stars;"

echo "✅ База данных успешно обновлена!"
