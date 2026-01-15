#!/bin/bash

# Скрипт для полной настройки базы данных: создание таблиц и загрузка данных
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔧 ПОЛНАЯ НАСТРОЙКА БАЗЫ ДАННЫХ (DOCKER)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Параметры подключения
DB_CONTAINER="casminiapp-db"
DB_NAME="casminiapp"
DB_USER="casminiapp_user"
MIGRATIONS_DIR="backend/src/db/migrations"

# Список файлов для применения в правильном порядке
MIGRATIONS=(
    "000_create_base_tables.sql"
    "001_create_nft_tables.sql"
    "002_create_ton_settings.sql"
    "003_create_transactions_table.sql"
    "003_seed_data.sql"
    "004_create_nft_tables.sql"
    "005_fix_transactions_user_id.sql"
    "006_create_user_prizes_table.sql"
)

for file in "${MIGRATIONS[@]}"; do
    echo "📄 Применяем: $file..."
    if [ -f "$MIGRATIONS_DIR/$file" ]; then
        docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME < "$MIGRATIONS_DIR/$file" > /dev/null
        if [ $? -eq 0 ]; then
            echo "   ✅ Успешно"
        else
            echo "   ❌ Ошибка при выполнении $file"
        fi
    else
        echo "   ⚠️ Файл не найден: $MIGRATIONS_DIR/$file"
    fi
done

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ НАСТРОЙКА ЗАВЕРШЕНА!"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Активируем игры
echo "🔄 Активируем все игры..."
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -c "UPDATE roulettes SET is_active = true;" > /dev/null
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -c "UPDATE slot_machines SET is_active = true;" > /dev/null
docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -c "UPDATE eggs SET is_active = true;" > /dev/null

echo "🎯 Теперь проверьте приложение: https://rich-bot.ru"

