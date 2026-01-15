#!/bin/bash
set -e

echo "=== 🔧 ПОЛНОЕ ИСПРАВЛЕНИЕ АУТЕНТИФИКАЦИИ ==="
echo ""

echo "1️⃣ Пересборка фронтенда с исправленным кодом..."
cd tgapp
npm run build
cd ..
echo "✅ Фронтенд пересобран"
echo ""

echo "2️⃣ Перезапуск Nginx для применения изменений..."
docker-compose restart nginx
echo "✅ Nginx перезапущен"
echo ""

echo "3️⃣ Проверяем пользователя в БД..."
docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp -c "SELECT telegram_id, username, stars FROM users WHERE telegram_id = '671854770';"
echo ""

echo "4️⃣ Очищаем логи бэкенда..."
docker-compose restart backend
echo "✅ Бэкенд перезапущен"
echo ""

echo "=== ✅ ВСЁ ГОТОВО! ==="
echo ""
echo "СЛЕДУЮЩИЕ ШАГИ:"
echo "1. Откройте приложение в Telegram"
echo "2. В терминале выполните: docker-compose logs -f backend | grep AUTH"
echo "3. Вы должны увидеть строки вида: [AUTH] Начинается авторизация..."
echo ""
echo "Если всё равно 'User not found', выполните в Telegram DevTools:"
echo "  localStorage.clear(); location.reload();"
echo ""

