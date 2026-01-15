#!/bin/bash

# Скрипт резервного копирования базы данных CasMiniApp
# Использование: ./scripts/backup.sh

set -e

# Конфигурация
BACKUP_DIR="/var/www/CasMiniApp/backups"
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"
cd "$PROJECT_DIR"

# Загрузка переменных из .env
if [ -f .env ]; then
    export $(cat .env | grep -v '^#' | xargs)
fi

DB_NAME=${DB_NAME:-casminiapp}
DB_USER=${DB_USER:-casminiapp_user}
CONTAINER_NAME="casminiapp-db"
RETENTION_DAYS=${RETENTION_DAYS:-7}

# Создание директории для бэкапов
mkdir -p "$BACKUP_DIR"

# Имя файла бэкапа
BACKUP_FILE="$BACKUP_DIR/backup_$(date +%Y%m%d_%H%M%S).sql"

echo "Создание резервной копии базы данных..."

# Проверка существования контейнера
if ! docker ps | grep -q "$CONTAINER_NAME"; then
    echo "Ошибка: Контейнер $CONTAINER_NAME не запущен!"
    exit 1
fi

# Создание бэкапа
docker compose exec -T postgres pg_dump -U "$DB_USER" "$DB_NAME" > "$BACKUP_FILE"

# Проверка успешности создания бэкапа
if [ $? -eq 0 ] && [ -f "$BACKUP_FILE" ] && [ -s "$BACKUP_FILE" ]; then
    # Сжатие бэкапа
    gzip "$BACKUP_FILE"
    echo "Резервная копия создана: $BACKUP_FILE.gz"
    
    # Удаление старых бэкапов
    if [ -n "$RETENTION_DAYS" ]; then
        find "$BACKUP_DIR" -name "backup_*.sql.gz" -mtime +$RETENTION_DAYS -delete
        echo "Удалены бэкапы старше $RETENTION_DAYS дней"
    fi
    
    # Показ размера бэкапа
    BACKUP_SIZE=$(du -h "$BACKUP_FILE.gz" | cut -f1)
    echo "Размер бэкапа: $BACKUP_SIZE"
else
    echo "Ошибка: Не удалось создать резервную копию!"
    rm -f "$BACKUP_FILE"
    exit 1
fi



