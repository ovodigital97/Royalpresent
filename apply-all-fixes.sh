#!/bin/bash
set -e

echo "=== 🔧 ПРИМЕНЕНИЕ ВСЕХ ИСПРАВЛЕНИЙ ==="
echo ""

echo "1️⃣ Исправлено:"
echo "  ✅ InventoryPage.tsx - использует user.telegramId"
echo "  ✅ ReferralsPage.tsx - использует useTelegramAuth и telegramId"
echo "  ✅ ProfilePage.tsx - уже использует telegramId"
echo ""

echo "2️⃣ Пересборка фронтенда..."
cd tgapp
npm run build
cd ..

echo ""
echo "3️⃣ Перезапуск служб..."
docker-compose restart nginx backend

echo ""
echo "=== ✅ ВСЁ ГОТОВО! ==="
echo ""
echo "Теперь проверьте:"
echo "1. Слоты - должны работать без чёрного экрана"
echo "2. Инвентарь - должны отображаться призы"
echo "3. Рефералы - должна появиться реферальная ссылка"
echo "4. Профиль - должна отображаться статистика"
echo ""
echo "Для мониторинга логов:"
echo "  docker-compose logs -f backend | grep -E 'Error|inventory|referrals'"

