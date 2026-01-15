#!/bin/bash

echo "🔄 ВОССТАНОВЛЕНИЕ ОРИГИНАЛЬНОЙ СТРУКТУРЫ БАЗЫ ДАННЫХ"
echo "====================================================="

# Применяем ВСЕ оригинальные миграции по порядку
DB_CONTAINER="casminiapp-db"
DB_NAME="casminiapp"
DB_USER="casminiapp_user"

echo "1️⃣ Применение базовых таблиц..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < backend/src/db/migrations/000_create_base_tables.sql

echo "2️⃣ Применение NFT таблиц..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < backend/src/db/migrations/001_create_nft_tables.sql

echo "3️⃣ Применение TON настроек..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < backend/src/db/migrations/002_create_ton_settings.sql

echo "4️⃣ Применение таблицы транзакций..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < backend/src/db/migrations/003_create_transactions_table.sql

echo "5️⃣ Загрузка начальных данных..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < backend/src/db/migrations/003_seed_data.sql

echo "6️⃣ Применение дополнительных NFT таблиц..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < backend/src/db/migrations/004_create_nft_tables.sql

echo "7️⃣ Исправление транзакций..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < backend/src/db/migrations/005_fix_transactions_user_id.sql

echo "8️⃣ Создание таблицы user_prizes..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < backend/src/db/migrations/006_create_user_prizes_table.sql

echo "9️⃣ Перезапуск сервисов..."
docker-compose restart backend telegram-bot

echo ""
echo "✅ БАЗА ДАННЫХ ВОССТАНОВЛЕНА В ОРИГИНАЛЬНОЕ СОСТОЯНИЕ"
echo "Проверьте приложение: https://rich-bot.ru"

