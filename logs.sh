#!/bin/bash
# Скрипт для просмотра логов

case "$1" in
  backend)
    docker-compose -f docker-compose.prod.yml logs -f --tail=100 backend
    ;;
  bot)
    docker-compose -f docker-compose.prod.yml logs -f --tail=100 telegram-bot
    ;;
  postgres)
    docker-compose -f docker-compose.prod.yml logs -f --tail=100 postgres
    ;;
  nginx)
    docker-compose -f docker-compose.prod.yml logs -f --tail=100 nginx
    ;;
  all)
    docker-compose -f docker-compose.prod.yml logs -f --tail=50
    ;;
  payment)
    docker-compose -f docker-compose.prod.yml logs -f backend telegram-bot | grep -i "payment\|stars\|invoice"
    ;;
  errors)
    docker-compose -f docker-compose.prod.yml logs --tail=200 | grep -i "error\|fail\|exception"
    ;;
  live)
    docker-compose -f docker-compose.prod.yml logs -f backend | grep -i "LIVE\|broadcast"
    ;;
  *)
    echo "Usage: ./logs.sh {backend|bot|postgres|nginx|all|payment|errors|live}"
    echo ""
    echo "Examples:"
    echo "  ./logs.sh backend   - Логи backend"
    echo "  ./logs.sh bot       - Логи Telegram бота"
    echo "  ./logs.sh all       - Все логи"
    echo "  ./logs.sh payment   - Только платежи"
    echo "  ./logs.sh errors    - Только ошибки"
    echo "  ./logs.sh live      - Live-лента"
    exit 1
    ;;
esac

