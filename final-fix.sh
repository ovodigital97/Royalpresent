#!/bin/bash
set -e

echo "=== 🔥 ФИНАЛЬНОЕ ИСПРАВЛЕНИЕ ВСЕХ ПРОБЛЕМ ==="
echo ""

# 1. Исправляем БД
echo "1️⃣ Создаём все недостающие таблицы и колонки в БД..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOSQL'
-- user_prizes
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS prize_id INTEGER;
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS prize_type VARCHAR(20);
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS game_id INTEGER;
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS rarity VARCHAR(20);
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS won_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS delivered BOOLEAN DEFAULT FALSE;
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS delivery_status VARCHAR(20) DEFAULT 'pending';

-- game_history  
ALTER TABLE game_history ADD COLUMN IF NOT EXISTS game_id INTEGER;
ALTER TABLE game_history ADD COLUMN IF NOT EXISTS cost INTEGER DEFAULT 0;
ALTER TABLE game_history ADD COLUMN IF NOT EXISTS user_prize_id INTEGER;

-- users
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_banned BOOLEAN DEFAULT FALSE;

-- user_rate_limits
CREATE TABLE IF NOT EXISTS user_rate_limits (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL,
    action_type VARCHAR(50) NOT NULL,
    last_action TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    action_count INTEGER NOT NULL DEFAULT 1,
    reset_at TIMESTAMP NOT NULL,
    UNIQUE(user_id, action_type)
);

\echo '✅ БД обновлена'
EOSQL

# 2. Пересобираем фронтенд
echo ""
echo "2️⃣ Пересборка фронтенда..."
cd tgapp
npm run build
cd ..

# 3. Перезапускаем все сервисы
echo ""
echo "3️⃣ Перезапуск сервисов..."
docker-compose restart nginx backend

echo ""
echo "=== ✅ ВСЁ ГОТОВО! ==="
echo ""
echo "Проверьте приложение:"
echo "  1. Инвентарь - должны быть призы"
echo "  2. Рефералы - должна быть ссылка"
echo "  3. Слоты - должны работать"
echo ""
echo "Если всё равно не работает, выполните:"
echo "  docker-compose logs -f backend"
echo "И покажите логи когда открываете инвентарь/рефералы"
