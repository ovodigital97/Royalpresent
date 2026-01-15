#!/bin/bash

# Скрипт для обновления структуры базы данных (через Docker)
# Это решает проблему отсутствия psql на хосте

DB_CONTAINER="casminiapp-db"
DB_NAME="rich_bot_db"
DB_USER="rich_bot_user"

echo "🚀 Обновление структуры базы данных в контейнере $DB_CONTAINER..."

# 1. Добавляем колонки в game_history
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -c "ALTER TABLE game_history ADD COLUMN IF NOT EXISTS user_prize_id INTEGER REFERENCES user_prizes(id);"
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -c "ALTER TABLE game_history ADD COLUMN IF NOT EXISTS played_at TIMESTAMP DEFAULT NOW();"

# 2. Убеждаемся, что в users есть total_spins (для реферальной статистики)
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -c "ALTER TABLE users ADD COLUMN IF NOT EXISTS total_spins INTEGER DEFAULT 0;"

# 3. Добавляем индекс для ускорения лайв-ленты
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -c "CREATE INDEX IF NOT EXISTS idx_gh_played_at ON game_history(played_at DESC);"

echo "✅ Структура обновлена!"
