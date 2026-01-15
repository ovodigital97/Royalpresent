#!/bin/bash
set -e

echo "=== 📊 СОЗДАНИЕ VIEW ДЛЯ СТАТИСТИКИ ==="
echo ""

docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOSQL'

-- Удаляем таблицу user_stats если она есть
DROP TABLE IF EXISTS user_stats CASCADE;

\echo '✅ Старая таблица удалена'

-- Создаём VIEW user_stats
CREATE OR REPLACE VIEW user_stats AS
SELECT 
    u.telegram_id,
    u.username,
    u.first_name,
    u.stars as balance,
    u.stars,
    COALESCE(COUNT(DISTINCT gh.id), 0) as total_games,
    COALESCE(SUM(gh.cost), 0) as total_spent,
    COALESCE(SUM(gh.prize_value), 0) as total_won,
    COALESCE(SUM(gh.prize_value) - SUM(gh.cost), 0) as net_profit,
    (SELECT COUNT(*) FROM user_prizes up WHERE up.user_id = u.telegram_id) as total_prizes,
    (SELECT COUNT(*) FROM user_prizes up WHERE up.user_id = u.telegram_id AND up.delivered = true) as delivered_prizes,
    MAX(gh.played_at) as last_game
FROM users u
LEFT JOIN game_history gh ON gh.user_id = u.telegram_id
GROUP BY u.telegram_id, u.username, u.first_name, u.stars;

\echo '✅ VIEW user_stats создан'

-- Проверяем
\echo ''
\echo '=== Проверка VIEW ==='
SELECT telegram_id, username, total_games, total_spent, total_won FROM user_stats LIMIT 3;

EOSQL

echo ""
echo "Перезапускаем backend..."
docker-compose restart backend

echo ""
echo "=== ✅ СТАТИСТИКА ИСПРАВЛЕНА! ==="
echo "Теперь откройте профиль в приложении"

