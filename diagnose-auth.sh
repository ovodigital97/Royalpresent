#!/bin/bash

echo "=== 🔍 ДИАГНОСТИКА АУТЕНТИФИКАЦИИ ==="
echo ""

echo "1️⃣ Проверяем пользователя в БД:"
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp -c "SELECT telegram_id, username, stars, id FROM users WHERE telegram_id = '671854770';"
echo ""

echo "2️⃣ Проверяем логи бэкенда (последние 100 строк с фильтром по AUTH):"
docker-compose logs --tail=100 backend | grep -i "auth" | tail -20
echo ""

echo "3️⃣ Проверяем WEBAPP_URL в боте:"
docker-compose logs --tail=50 telegram-bot | grep -i "webapp_url"
echo ""

echo "4️⃣ Проверяем переменные окружения бота:"
docker exec rich-bot-telegram env | grep -E "WEBAPP_URL|BACKEND_API"
echo ""

echo "5️⃣ Проверяем переменные окружения бэкенда:"
docker exec casminiapp-backend env | grep -E "PORT|NODE_ENV"
echo ""

echo "=== Теперь откройте Mini App и посмотрите логи в реальном времени ==="
echo "Выполните: docker-compose logs -f backend | grep -E 'AUTH|telegram|671854770'"

