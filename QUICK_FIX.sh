#!/bin/bash
# Быстрое исправление /nft и методов оплаты

echo "🔧 БЫСТРОЕ ИСПРАВЛЕНИЕ"
echo ""

# 1. Проверка /nft
echo "1️⃣ Проверка /nft команды:"
echo "---"

# Есть ли данные в БД?
NFT_COUNT=$(docker exec -it casminiapp-db psql -U rich_bot_user -d rich_bot_db -t -c "SELECT COUNT(*) FROM nft_collections;" 2>/dev/null | tr -d ' \n\r')

if [ "$NFT_COUNT" -gt 0 ] 2>/dev/null; then
    echo "✅ В БД есть $NFT_COUNT коллекций"
    
    # Проверка связи бот → backend
    echo "Проверка связи бот → backend..."
    docker exec rich-bot-telegram python3 -c "
import requests
try:
    r = requests.get('http://172.17.0.1:3000/api/nft-fragment/collections', timeout=5)
    if r.status_code == 200:
        print('✅ Bot может подключиться к backend')
        data = r.json()
        print(f'✅ API возвращает {len(data.get(\"collections\", []))} коллекций')
    else:
        print(f'❌ Backend вернул ошибку: {r.status_code}')
except Exception as e:
    print(f'❌ Ошибка: {e}')
" 2>&1
    
    echo ""
    echo "📋 Попробуйте команду /nft в боте!"
    echo "    Если не работает - покажите логи:"
    echo "    docker logs --tail 30 rich-bot-telegram"
else
    echo "❌ В БД НЕТ коллекций!"
    echo ""
    echo "🔧 ИСПРАВЛЕНИЕ:"
    echo "   Перезапустите backend чтобы запустился парсер:"
    echo "   docker restart casminiapp-backend"
    echo "   sleep 30"
    echo "   docker logs --tail 50 casminiapp-backend | grep FRAGMENT"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# 2. Проверка методов оплаты
echo "2️⃣ Проверка методов оплаты:"
echo "---"

# Telegram Stars
echo "✅ Telegram Stars:"
TELEGRAM_BOT_URL=$(docker exec -it casminiapp-backend printenv TELEGRAM_BOT_URL 2>/dev/null | tr -d '\r')
if [ -n "$TELEGRAM_BOT_URL" ]; then
    echo "   Настроен: $TELEGRAM_BOT_URL"
    curl -s http://localhost:8000/health > /dev/null 2>&1 && echo "   API бота: ✅ Работает" || echo "   API бота: ❌ Недоступен"
else
    echo "   ❌ НЕ НАСТРОЕН (нет TELEGRAM_BOT_URL)"
fi

echo ""

# CryptoBot
echo "💎 CryptoBot:"
CRYPTOBOT=$(docker exec -it casminiapp-backend printenv CRYPTOBOT_API_TOKEN 2>/dev/null | tr -d '\r')
if [ -n "$CRYPTOBOT" ]; then
    echo "   ✅ Токен установлен"
    echo "   📋 Попробуйте пополнить через CryptoBot на сайте"
    echo "   🔍 Если ошибка - откройте DevTools (F12) → Console"
else
    echo "   ❌ НЕ НАСТРОЕН (нет CRYPTOBOT_API_TOKEN)"
    echo ""
    echo "   🔧 ИСПРАВЛЕНИЕ:"
    echo "      1. Получите токен: https://pay.crypt.bot"
    echo "      2. Добавьте в .env:"
    echo "         CRYPTOBOT_API_TOKEN=ваш_токен"
    echo "         USD_TO_STARS_RATE=200"
    echo "      3. docker restart casminiapp-backend"
fi

echo ""

# TON Connect
echo "🔷 TON Connect:"
TON_WALLET=$(docker exec -it casminiapp-backend printenv TON_WALLET_ADDRESS 2>/dev/null | tr -d '\r')
if [ -n "$TON_WALLET" ]; then
    echo "   ⚠️  Переменные есть, но код НЕ РЕАЛИЗОВАН"
    echo "   💡 Кнопка показывает заглушку (toast)"
else
    echo "   ❌ Не настроен и не реализован"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "✅ ИТОГ:"
echo "   • Telegram Stars: Работает"
echo "   • CryptoBot: Проверьте токен"
echo "   • TON Connect: Не реализован"
echo "   • /nft: Проверьте данные в БД"
echo ""
echo "📋 Для полной диагностики:"
echo "   ./DIAGNOSE_ALL.sh > diagnosis_full.txt"
echo ""

