#!/bin/bash

# Скрипт обновления приложения
# Использование: ./scripts/update.sh

set -e

# Цвета для вывода
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"
cd "$PROJECT_DIR"

echo -e "${GREEN}Начинаю обновление приложения...${NC}"

# Создание резервной копии перед обновлением
echo -e "${YELLOW}Создаю резервную копию базы данных...${NC}"
if [ -f "$SCRIPT_DIR/backup.sh" ]; then
    bash "$SCRIPT_DIR/backup.sh"
fi

# Остановка контейнеров
echo "Останавливаю контейнеры..."
docker compose down

# Обновление кода из репозитория
echo "Обновляю код из репозитория..."
if [ -d .git ]; then
    git pull origin main || git pull origin master
else
    echo "Предупреждение: .git директория не найдена. Пропускаю обновление кода."
fi

# Пересборка образов
echo "Пересобираю Docker образы..."
docker compose build --no-cache

# Запуск контейнеров
echo "Запускаю контейнеры..."
docker compose up -d

# Ожидание запуска
echo "Ожидаю запуска сервисов..."
sleep 10

# Проверка статуса
echo "Проверяю статус..."
docker compose ps

# Выполнение миграций (если есть)
if docker compose exec -T backend npm run migrate &> /dev/null 2>&1; then
    echo "Выполняю миграции..."
    docker compose exec -T backend npm run migrate || echo "Миграции не требуются"
fi

echo -e "${GREEN}Обновление завершено!${NC}"
echo "Проверьте логи: docker compose logs -f"



