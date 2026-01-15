#!/bin/bash

# Скрипт автоматического развертывания CasMiniApp
# Использование: ./scripts/deploy.sh

set -e  # Остановка при ошибке

# Цвета для вывода
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Функции
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Проверка наличия Docker
if ! command -v docker &> /dev/null; then
    print_error "Docker не установлен. Установите Docker сначала."
    exit 1
fi

# Проверка наличия Docker Compose
if ! command -v docker compose &> /dev/null; then
    print_error "Docker Compose не установлен. Установите Docker Compose сначала."
    exit 1
fi

# Проверка наличия .env файла
if [ ! -f .env ]; then
    print_warn ".env файл не найден. Создаю из примера..."
    if [ -f env.example ]; then
        cp env.example .env
        print_warn "Пожалуйста, отредактируйте .env файл перед продолжением!"
        print_info "Запустите: nano .env"
        exit 1
    else
        print_error "env.example не найден!"
        exit 1
    fi
fi

# Переход в директорию проекта
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
PROJECT_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"
cd "$PROJECT_DIR"

print_info "Начинаю развертывание CasMiniApp..."

# Остановка существующих контейнеров
print_info "Останавливаю существующие контейнеры..."
docker compose down 2>/dev/null || true

# Сборка образов
print_info "Собираю Docker образы..."
docker compose build

# Запуск контейнеров
print_info "Запускаю контейнеры..."
docker compose up -d

# Ожидание запуска сервисов
print_info "Ожидаю запуска сервисов..."
sleep 10

# Проверка статуса
print_info "Проверяю статус контейнеров..."
docker compose ps

# Проверка здоровья backend
print_info "Проверяю здоровье backend..."
for i in {1..30}; do
    if curl -f http://localhost:3000/api/health &> /dev/null; then
        print_info "Backend работает!"
        break
    fi
    if [ $i -eq 30 ]; then
        print_error "Backend не отвечает. Проверьте логи: docker compose logs backend"
        exit 1
    fi
    sleep 2
done

# Выполнение миграций (если есть)
if docker compose exec -T backend npm run migrate &> /dev/null 2>&1; then
    print_info "Выполняю миграции базы данных..."
    docker compose exec -T backend npm run migrate || print_warn "Миграции не выполнены или не требуются"
fi

print_info "Развертывание завершено!"
print_info ""
print_info "Доступ к приложению:"
print_info "  - Telegram App: http://localhost:8081"
print_info "  - Admin Panel:  http://localhost:8080/admin"
print_info "  - Backend API:  http://localhost:3000/api"
print_info ""
print_info "Просмотр логов: docker compose logs -f"
print_info "Остановка: docker compose down"



