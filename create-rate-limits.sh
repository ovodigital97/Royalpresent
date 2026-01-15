#!/bin/bash
set -e

echo "=== 🔧 СОЗДАНИЕ ТАБЛИЦЫ user_rate_limits ==="
echo ""

echo "Создаём таблицу для rate limiting..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOF'

-- Создаём таблицу для rate limiting
CREATE TABLE IF NOT EXISTS user_rate_limits (
  id SERIAL PRIMARY KEY,
  user_id VARCHAR(36) NOT NULL,
  action_type VARCHAR(50) NOT NULL,
  last_action TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  action_count INTEGER NOT NULL DEFAULT 1,
  reset_at TIMESTAMP NOT NULL,
  UNIQUE(user_id, action_type)
);

-- Создаём индекс для быстрого поиска
CREATE INDEX IF NOT EXISTS idx_user_rate_limits_user_action 
  ON user_rate_limits(user_id, action_type);

-- Проверяем
\d user_rate_limits

EOF

echo ""
echo "✅ Таблица user_rate_limits создана!"
echo ""
echo "Перезапускаем backend..."
docker-compose restart backend

echo ""
echo "✅ ВСЁ ГОТОВО! Теперь попробуйте сыграть в игру."

