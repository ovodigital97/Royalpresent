#!/bin/bash

# Скрипт восстановления базы данных из резервной копии
# Использование: ./scripts/restore.sh <путь_к_файлу_бэкапа>

set -e

if [ -z "$1" ]; then
    echo "Использование: $0 <путь_к_файлу_бэкапа>"
    echo "Пример: $0 backups/backup_20240101_120000.sql.gz"
    exit 1
fi

BACKUP_FILE="$1"
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"
cd "$PROJECT_DIR"

# Загрузка переменных из .env
if [ -f .env ]; then
    export $(cat .env | grep -v '^#' | xargs)
fi

DB_NAME=${DB_NAME:-casminiapp}
DB_USER=${DB_USER:-casminiapp_user}

# Проверка существования файла
if [ ! -f "$BACKUP_FILE" ]; then
    echo "Ошибка: Файл $BACKUP_FILE не найден!"
    exit 1
fi

# Проверка существования контейнера
if ! docker ps | grep -q "casminiapp-db"; then
    echo "Ошибка: Контейнер базы данных не запущен!"
    exit 1
fi

echo "ВНИМАНИЕ: Это действие перезапишет текущую базу данных!"
read -p "Вы уверены? (yes/no): " confirm

if [ "$confirm" != "yes" ]; then
    echo "Восстановление отменено."
    exit 0
fi

echo "Восстановление базы данных из $BACKUP_FILE..."

# Определение типа файла (сжатый или нет)
if [[ "$BACKUP_FILE" == *.gz ]]; then
    gunzip < "$BACKUP_FILE" | docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME"
else
    docker compose exec -T postgres psql -U "$DB_USER" -d "$DB_NAME" < "$BACKUP_FILE"
fi

if [ $? -eq 0 ]; then
    echo "База данных успешно восстановлена!"
    echo "Рекомендуется перезапустить backend: docker compose restart backend"
else
    echo "Ошибка при восстановлении базы данных!"
    exit 1
fi



