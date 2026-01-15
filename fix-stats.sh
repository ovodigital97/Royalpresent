#!/bin/bash
set -e

echo "=== 🔧 ИСПРАВЛЕНИЕ СТАТИСТИКИ ==="
echo ""

echo "Проверяем что именно не работает со статистикой..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOSQL'

-- Проверяем существование таблиц
\echo '=== Проверка таблиц ==='
SELECT table_name FROM information_schema.tables 
WHERE table_schema='public' AND table_name IN ('user_stats', 'game_history', 'user_prizes')
ORDER BY table_name;

\echo ''
\echo '=== Проверка данных в game_history ==='
SELECT COUNT(*) as total_games FROM game_history;
SELECT user_id, game_type, prize_value, cost FROM game_history LIMIT 3;

\echo ''
\echo '=== Проверка user_stats ==='
SELECT * FROM user_stats LIMIT 3;

EOSQL

echo ""
echo "Перезапускаем backend..."
docker-compose restart backend

echo ""
echo "=== ✅ ГОТОВО ==="
echo "Откройте профиль и покажите что отображается"
echo "Также выполните: docker-compose logs backend | grep STATS"

