#!/bin/bash
# Диагностика проблемы с оплатой

echo "=========================================="
echo "🔍 ДИАГНОСТИКА СИСТЕМЫ ОПЛАТЫ"
echo "=========================================="
echo ""

# 1. Проверка переменных окружения
echo "1️⃣ Переменные окружения в backend контейнере:"
echo "---"
docker exec casminiapp-backend printenv | grep TELEGRAM
echo ""

# 2. Проверка .env файла
echo "2️⃣ Содержимое корневого .env:"
echo "---"
grep TELEGRAM .env || echo "❌ Переменных TELEGRAM нет в .env"
echo ""

# 3. Проверка backend/.env
echo "3️⃣ Содержимое backend/.env:"
echo "---"
grep TELEGRAM backend/.env || echo "❌ Переменных TELEGRAM нет в backend/.env"
echo ""

# 4. Проверка docker-compose.yml
echo "4️⃣ Переменные в docker-compose.yml (секция backend):"
echo "---"
grep -A 15 "container_name: casminiapp-backend" docker-compose.yml | grep TELEGRAM
echo ""

# 5. Проверка связи
echo "5️⃣ Проверка связи backend → bot:"
echo "---"
docker exec casminiapp-backend node -e "
const http = require('http');
http.get('http://rich-bot-telegram:8000/health', (res) => {
  let data = '';
  res.on('data', (chunk) => { data += chunk; });
  res.on('end', () => { console.log('✅ Связь работает:', data); });
}).on('error', (e) => { console.error('❌ Ошибка:', e.message); });
" 2>&1
echo ""

# 6. Проверка через localhost (должно НЕ работать)
echo "6️⃣ Проверка через localhost (должно НЕ работать):"
echo "---"
docker exec casminiapp-backend node -e "
const http = require('http');
http.get('http://localhost:8000/health', (res) => {
  let data = '';
  res.on('data', (chunk) => { data += chunk; });
  res.on('end', () => { console.log('Ответ:', data); });
}).on('error', (e) => { console.error('❌ Ошибка (ожидается):', e.message); });
" 2>&1
echo ""

# 7. Проверка кода payment.js
echo "7️⃣ Код в payment.js (строка с TELEGRAM_BOT_URL):"
echo "---"
grep -n "TELEGRAM_BOT_URL" backend/src/routes/payment.js || echo "❌ Не найдено"
echo ""

# 8. Проверка логов backend
echo "8️⃣ Последние PAYMENT логи backend:"
echo "---"
docker logs --tail 30 casminiapp-backend 2>&1 | grep "Bot URL:" | tail -5
echo ""

# 9. Проверка статуса контейнеров
echo "9️⃣ Статус контейнеров:"
echo "---"
docker ps | grep -E "backend|telegram"
echo ""

# 10. Итоговая диагностика
echo "=========================================="
echo "📊 ИТОГИ:"
echo "=========================================="

# Проверяем переменные
TELEGRAM_BOT_URL=$(docker exec casminiapp-backend printenv TELEGRAM_BOT_URL 2>/dev/null)
TELEGRAM_WEBHOOK_SECRET=$(docker exec casminiapp-backend printenv TELEGRAM_WEBHOOK_SECRET 2>/dev/null)

if [ -z "$TELEGRAM_BOT_URL" ]; then
    echo "❌ TELEGRAM_BOT_URL не установлена в контейнере!"
    echo ""
    echo "🔧 РЕШЕНИЕ:"
    echo "1. Добавьте в .env:"
    echo "   TELEGRAM_BOT_URL=http://rich-bot-telegram:8000"
    echo "   TELEGRAM_WEBHOOK_SECRET=dev-secret-123"
    echo ""
    echo "2. Пересоздайте backend:"
    echo "   docker-compose stop backend"
    echo "   docker-compose rm -f backend"
    echo "   docker-compose up -d backend"
else
    echo "✅ TELEGRAM_BOT_URL установлена: $TELEGRAM_BOT_URL"
    
    if [ "$TELEGRAM_BOT_URL" = "http://localhost:8000" ]; then
        echo "⚠️  НО используется localhost! Должно быть:"
        echo "   http://rich-bot-telegram:8000"
        echo ""
        echo "🔧 ИСПРАВЬТЕ в .env и пересоздайте контейнер"
    fi
fi

if [ -z "$TELEGRAM_WEBHOOK_SECRET" ]; then
    echo "❌ TELEGRAM_WEBHOOK_SECRET не установлена!"
else
    echo "✅ TELEGRAM_WEBHOOK_SECRET установлена"
fi

echo ""
echo "=========================================="
echo "Диагностика завершена!"
echo "=========================================="

