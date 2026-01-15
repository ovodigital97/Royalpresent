#!/bin/bash

# Скрипт для диагностики контейнеров и переменных окружения

echo "🔍 Диагностика системы..."

echo -e "\n1. Проверка контейнеров:"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo -e "\n2. Проверка переменных в backend:"
docker exec casminiapp-backend env | grep -E "TELEGRAM_BOT_USERNAME|WEBAPP_URL|TELEGRAM_BOT_TOKEN" || echo "❌ Переменные не найдены в контейнере"

echo -e "\n3. Проверка содержимого backend/.env (на хосте):"
cat backend/.env | grep -E "TELEGRAM_BOT_USERNAME|WEBAPP_URL" || echo "❌ Файл backend/.env не найден или пуст"

echo -e "\n4. Проверка API рефералов (локально):"
docker exec casminiapp-backend wget -qO- http://localhost:3000/api/referrals/bot-username || echo "❌ API /api/referrals/bot-username не отвечает"

echo -e "\n5. Логи бэкенда (последние 20 строк):"
docker logs --tail 20 casminiapp-backend

echo -e "\n✅ Диагностика завершена."
