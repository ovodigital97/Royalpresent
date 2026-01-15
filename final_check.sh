#!/bin/bash
echo "🔍 ГЛУБОКАЯ ПРОВЕРКА..."

# 1. Проверяем токен
echo -n "Токен в .env: "
grep "TELEGRAM_BOT_TOKEN" backend/.env | cut -d'=' -f2

# 2. Проверяем WEBAPP_URL (он НУЖЕН для CORS)
echo -n "WEBAPP_URL: "
grep "WEBAPP_URL" backend/.env || echo "❌ ОТСУТСТВУЕТ (добавьте его!)"

# 3. Проверяем наличие активного пользователя
echo "Последние 3 пользователя в БД:"
docker exec -i casminiapp-db psql -U rich_bot_user -d rich_bot_db -c "SELECT telegram_id, username, stars FROM users ORDER BY id DESC LIMIT 3;"

# 4. Проверяем наличие игр и призов (связи)
echo "Проверка связи игр и призов:"
echo -n "Рулетки с призами: "
docker exec -i casminiapp-db psql -U rich_bot_user -d rich_bot_db -t -c "SELECT count(DISTINCT roulette_id) FROM roulette_prizes;"
echo -n "Слоты с призами: "
docker exec -i casminiapp-db psql -U rich_bot_user -d rich_bot_db -t -c "SELECT count(DISTINCT slot_machine_id) FROM slot_prizes;"

# 5. Проверяем ошибки авторизации в логах
echo "Ошибки авторизации в логах (последние 100 строк):"
docker logs casminiapp-backend 2>&1 | grep -iE "auth|token|signature|unauthorized" | tail -n 5
