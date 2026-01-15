#!/bin/bash

# Скрипт для жесткой перезагрузки проекта с обновлением всех данных

echo "🛑 Останавливаем контейнеры..."
docker-compose down

echo "🏗️ Сборка фронтенда..."
cd tgapp
npm run build
cd ..

echo "🚀 Запуск контейнеров с пересборкой бэкенда..."
docker-compose up -d --build backend nginx

echo "📊 Проверка статуса..."
docker ps

echo "🔔 Не забудьте запустить ./update-db-v3.sh если вы еще этого не сделали!"

