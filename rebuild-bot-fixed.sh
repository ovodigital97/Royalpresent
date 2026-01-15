#!/bin/bash

echo "🔧 Полная пересборка бота (исправленная версия)..."
echo ""

# Шаг 1: Остановить и удалить контейнеры
echo "1. Остановка контейнера..."
docker stop rich-bot-telegram 2>/dev/null || true
docker rm rich-bot-telegram 2>/dev/null || true
echo "✅ Контейнер удалён"
echo ""

# Шаг 2: Удалить ВСЕ старые образы бота
echo "2. Удаление старых образов..."
docker images | grep 'telegram-bot\|rich.*bot' | awk '{print $3}' | xargs -r docker rmi -f 2>/dev/null || true
docker image prune -f
echo "✅ Образы удалены"
echo ""

# Шаг 3: Пересобрать БЕЗ КЭША
echo "3. Пересборка образа без кэша..."
docker-compose build --no-cache telegram-bot

if [ $? -ne 0 ]; then
    echo "❌ Ошибка сборки!"
    exit 1
fi

echo "✅ Образ пересобран"
echo ""

# Шаг 4: Запустить контейнер через docker-compose (не через docker run!)
echo "4. Запуск контейнера..."
docker-compose up -d telegram-bot

if [ $? -ne 0 ]; then
    echo "❌ Ошибка запуска!"
    exit 1
fi

echo "✅ Контейнер запущен"
echo ""

# Шаг 5: Ждём запуска
echo "5. Ожидание запуска (5 секунд)..."
sleep 5

# Шаг 6: Проверка
echo ""
echo "════════════════════════════════════════════"
echo "📊 ДИАГНОСТИКА"
echo "════════════════════════════════════════════"
echo ""

echo "Переменные окружения:"
docker exec rich-bot-telegram env | grep "DB_"

echo ""
echo "Последние 30 строк логов:"
docker logs --tail 30 rich-bot-telegram

echo ""
echo "════════════════════════════════════════════"
echo "✅ ГОТОВО!"
echo "════════════════════════════════════════════"
echo ""
echo "Для просмотра полных логов:"
echo "  docker logs -f rich-bot-telegram"
echo ""

