#!/bin/bash

echo "=== 🔍 ДИАГНОСТИКА ТЕКУЩЕГО СОСТОЯНИЯ ==="
echo ""

echo "1️⃣ Проверяем структуру БД..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOF'
\echo '=== user_prizes ==='
SELECT column_name, data_type FROM information_schema.columns WHERE table_name='user_prizes' ORDER BY ordinal_position;

\echo ''
\echo '=== Проверяем данные в user_prizes ==='
SELECT COUNT(*) as total_prizes FROM user_prizes;
SELECT user_id, prize_name, won_at FROM user_prizes ORDER BY won_at DESC LIMIT 3;

\echo ''
\echo '=== Проверяем users ==='
SELECT telegram_id, username, stars, referral_code FROM users LIMIT 3;

\echo ''
\echo '=== game_history ==='
SELECT column_name FROM information_schema.columns WHERE table_name='game_history' AND column_name IN ('user_prize_id', 'game_id', 'cost');
EOF

echo ""
echo "2️⃣ Проверяем состояние фронтенда..."
echo "Дата последней сборки tgapp/dist:"
if [ -d "tgapp/dist" ]; then
  ls -lh tgapp/dist/index.html | awk '{print $6, $7, $8}'
else
  echo "❌ Папка tgapp/dist не найдена!"
fi

echo ""
echo "3️⃣ Проверяем логи backend (последние 30 строк с ошибками)..."
docker-compose logs --tail=100 backend | grep -i "error" | tail -30

echo ""
echo "4️⃣ Проверяем какие контейнеры запущены..."
docker-compose ps

echo ""
echo "5️⃣ Проверяем переменные окружения бота..."
docker exec rich-bot-telegram env | grep -E "TELEGRAM_BOT_USERNAME|WEBAPP_URL"

echo ""
echo "=== ✅ ДИАГНОСТИКА ЗАВЕРШЕНА ==="
echo ""
echo "Теперь откройте приложение в Telegram и выполните:"
echo "  docker-compose logs -f backend"
echo ""
echo "Попробуйте:"
echo "  1. Открыть инвентарь"
echo "  2. Открыть рефералы"
echo "  3. Сыграть в слот"
echo ""
echo "Покажите что выводится в логах!"

