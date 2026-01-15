#!/bin/bash

# Скрипт для синхронизации настроек и исправления ошибок подключения
echo "🚀 Начинаем исправление конфигураций..."

# 1. Определяем общие параметры
DB_NAME="casminiapp"
DB_USER="casminiapp_user"
DB_PASS="bmwtop123"
WEBHOOK_SECRET="super_secret_123_qwe"

# Функция для обновления или добавления параметра в .env файл
update_env() {
    local file=$1
    local key=$2
    local value=$3
    
    if [ ! -f "$file" ]; then
        echo "⚠️ Файл $file не найден, пропускаем."
        return
    fi

    if grep -q "^$key=" "$file"; then
        # Если ключ есть, заменяем его значение (используем | как разделитель для путей в URL)
        sed -i "s|^$key=.*|$key=$value|" "$file"
    else
        # Если ключа нет, добавляем в конец
        echo "$key=$value" >> "$file"
    fi
    echo "✅ Обновлено: $key в $file"
}

# 2. Обновляем корневой .env
echo "--- Обработка корневого .env ---"
update_env ".env" "DB_NAME" "$DB_NAME"
update_env ".env" "DB_USER" "$DB_USER"
update_env ".env" "DB_PASSWORD" "$DB_PASS"

# 3. Обновляем backend/.env
echo "--- Обработка backend/.env ---"
update_env "backend/.env" "DB_NAME" "$DB_NAME"
update_env "backend/.env" "DB_USER" "$DB_USER"
update_env "backend/.env" "DB_PASSWORD" "$DB_PASS"
update_env "backend/.env" "TELEGRAM_WEBHOOK_SECRET" "$WEBHOOK_SECRET"
# Также исправим хост базы для докера внутри контейнера
update_env "backend/.env" "DB_HOST" "postgres"

# 4. Обновляем telegram-bot/.env
echo "--- Обработка telegram-bot/.env ---"
update_env "telegram-bot/.env" "DB_NAME" "$DB_NAME"
update_env "telegram-bot/.env" "DB_USER" "$DB_USER"
update_env "telegram-bot/.env" "DB_PASSWORD" "$DB_PASS"
update_env "telegram-bot/.env" "TELEGRAM_WEBHOOK_SECRET" "$WEBHOOK_SECRET"
# Также исправим хост базы для докера внутри контейнера
update_env "telegram-bot/.env" "DB_HOST" "postgres"

# 5. Перезапуск контейнеров с очисткой томов
echo "--- Перезапуск Docker ---"
docker-compose down -v
docker-compose up -d --build

echo "💎 Готово! Проверьте работу приложения через пару секунд."
echo "Если бот будет 'unhealthy', подождите еще 10 секунд и проверьте логи: docker-compose logs telegram-bot"

