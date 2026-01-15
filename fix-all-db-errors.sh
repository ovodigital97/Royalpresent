#!/bin/bash
set -e

echo "=== 🔧 ИСПРАВЛЕНИЕ ВСЕХ ОШИБОК БД ==="
echo ""

echo "1️⃣ Создаём таблицу user_rate_limits..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOF'
CREATE TABLE IF NOT EXISTS user_rate_limits (
  id SERIAL PRIMARY KEY,
  user_id VARCHAR(36) NOT NULL,
  action_type VARCHAR(50) NOT NULL,
  last_action TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  action_count INTEGER NOT NULL DEFAULT 1,
  reset_at TIMESTAMP NOT NULL,
  UNIQUE(user_id, action_type)
);

CREATE INDEX IF NOT EXISTS idx_user_rate_limits_user_action 
  ON user_rate_limits(user_id, action_type);

\echo '✅ Таблица user_rate_limits создана'
EOF

echo ""
echo "2️⃣ Добавляем колонку prize_id в user_prizes..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOF'
ALTER TABLE user_prizes 
ADD COLUMN IF NOT EXISTS prize_id INTEGER;

\echo '✅ Колонка prize_id добавлена'
EOF

echo ""
echo "3️⃣ Проверяем структуру таблиц..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOF'
\echo ''
\echo '=== user_prizes ==='
\d user_prizes

\echo ''
\echo '=== user_rate_limits ==='
\d user_rate_limits

\echo ''
\echo '=== game_history ==='
\d game_history
EOF

echo ""
echo "4️⃣ Перезапускаем backend..."
docker-compose restart backend

echo ""
echo "=== ✅ ВСЁ ГОТОВО! ==="
echo ""
echo "Теперь попробуйте сыграть в игру в приложении."
echo "Для мониторинга логов:"
echo "  docker-compose logs -f backend"

