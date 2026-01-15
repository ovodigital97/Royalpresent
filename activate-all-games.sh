#!/bin/bash

# Скрипт для активации всех игр в БД через Docker
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔧 АКТИВАЦИЯ ВСЕХ ИГР В БД (DOCKER VERSION)"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Параметры подключения
DB_CONTAINER="casminiapp-db"
DB_NAME="casminiapp"
DB_USER="casminiapp_user"

# Функция для выполнения SQL
exec_sql() {
    docker exec -i $DB_CONTAINER psql -U $DB_USER -d $DB_NAME -t -c "$1"
}

echo "1️⃣  Активируем рулетки..."
exec_sql "UPDATE roulettes SET is_active = true;"
echo "2️⃣  Активируем слоты..."
exec_sql "UPDATE slot_machines SET is_active = true;"
echo "3️⃣  Активируем яйца..."
exec_sql "UPDATE eggs SET is_active = true;"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ ГОТОВО! Проверяем API..."
curl -s http://localhost:3000/api/games/slots | grep -o '"id"' | wc -l | xargs echo "Найдено слотов:"
curl -s http://localhost:3000/api/games/roulettes | grep -o '"id"' | wc -l | xargs echo "Найдено рулеток:"
