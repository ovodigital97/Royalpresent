#!/bin/bash

echo "🔍 ДИАГНОСТИКА ПРИЛОЖЕНИЯ"
echo "========================"

# 1. Проверка контейнеров
echo "1. Статус контейнеров:"
docker-compose ps
echo ""

# 2. Проверка таблиц в БД
echo "2. Таблицы в базе данных:"
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp -c "\dt"
echo ""

# 3. Проверка наличия записей в таблицах игр
echo "3. Записи в таблицах игр:"
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp -c "SELECT 'slots' as table, COUNT(*) FROM slot_machines UNION ALL SELECT 'roulettes', COUNT(*) FROM roulettes UNION ALL SELECT 'eggs', COUNT(*) FROM eggs;"
echo ""

# 4. Проверка логов бэкенда на ошибки API
echo "4. Последние ошибки бэкенда:"
docker-compose logs --tail=20 backend
echo ""

# 5. Проверка доступности API напрямую
echo "5. Проверка API (/api/games/slots):"
curl -s http://localhost:3000/api/games/slots | head -c 100
echo ""

# 6. Проверка путей в контейнере бэкенда
echo "6. Содержимое папки /app/src/ в бэкенде:"
docker exec -i casminiapp-backend ls -R /app/src/db
echo ""

