#!/bin/bash
# Скрипт для быстрой перезагрузки бэкенда

echo "🔄 Перезагрузка бэкенда..."
docker-compose restart backend

echo "⌛ Ожидание готовности (healthcheck)..."
sleep 5

echo "📋 Последние логи бэкенда:"
docker-compose logs --tail=20 backend

echo "✅ Бэкенд перезагружен!"

