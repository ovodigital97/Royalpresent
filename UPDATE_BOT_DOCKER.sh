#!/bin/bash
# Правильное обновление Telegram бота через Docker

echo "🔄 Останавливаем старый контейнер..."
docker stop rich-bot-telegram 2>/dev/null || true
docker rm rich-bot-telegram 2>/dev/null || true

echo "🏗️  Пересобираем образ бота..."
cd /home/contractor/rich_bot
docker build -t rich-bot-telegram:latest -f telegram-bot/Dockerfile telegram-bot/

if [ $? -ne 0 ]; then
  echo "❌ Ошибка сборки! Проверьте Dockerfile"
  exit 1
fi

echo "🚀 Запускаем новый контейнер..."
docker run -d \
  --name rich-bot-telegram \
  --network rich_bot_casminiapp-network \
  --env-file .env \
  -v /home/contractor/rich_bot/telegram-bot:/app \
  -p 8000:8000 \
  --restart unless-stopped \
  rich-bot-telegram:latest

echo "⏳ Ждём запуска (5 сек)..."
sleep 5

echo ""
echo "✅ Проверка статуса:"
docker ps | grep rich-bot-telegram

echo ""
echo "📋 Последние логи:"
docker logs --tail 20 rich-bot-telegram

echo ""
echo "🔍 Полные логи: docker logs -f rich-bot-telegram"

