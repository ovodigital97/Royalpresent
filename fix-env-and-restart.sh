#!/bin/bash

# Скрипт для исправления кодировки .env и перезапуска бэкенда

echo "🧹 Очистка файлов конфигурации от невидимых символов..."

# Удаляем BOM (Byte Order Mark) и исправляем окончания строк в .env файлах
if [ -f "backend/.env" ]; then
    sed -i '1s/^\xEF\xBB\xBF//' backend/.env
    sed -i 's/\r$//' backend/.env
    echo "✅ backend/.env очищен"
fi

if [ -f "telegram-bot/.env" ]; then
    sed -i '1s/^\xEF\xBB\xBF//' telegram-bot/.env
    sed -i 's/\r$//' telegram-bot/.env
    echo "✅ telegram-bot/.env очищен"
fi

echo "🚀 Перезапуск бэкенда для применения изменений..."
docker-compose up -d --build backend

echo "⌛ Ожидание готовности (5 сек)..."
sleep 5

echo "🔍 Проверка переменных окружения в работающем контейнере:"
docker exec casminiapp-backend env | grep -E "TELEGRAM_BOT_USERNAME|TELEGRAM_BOT_TOKEN" || echo "⚠️ Переменные всё еще не видны! Проверьте синтаксис в .env"

echo -e "\n✅ Готово! Если переменные видны выше, то имя бота в приложении обновится."

