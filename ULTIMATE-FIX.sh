#!/bin/bash
set -e

echo "=== 🚀 ОКОНЧАТЕЛЬНОЕ ИСПРАВЛЕНИЕ ВСЕХ ПРОБЛЕМ ==="
echo ""

docker exec -i casminiapp-db psql -U casminiapp_user -d casminiapp << 'EOSQL'

-- ========================================
-- 1. Добавляем delivery_status в user_prizes
-- ========================================
ALTER TABLE user_prizes ADD COLUMN IF NOT EXISTS delivery_status VARCHAR(20) DEFAULT 'pending';

\echo '✅ delivery_status добавлен'

-- ========================================
-- 2. Создаём таблицу transactions
-- ========================================
CREATE TABLE IF NOT EXISTS transactions (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(50) NOT NULL,
    type VARCHAR(20) NOT NULL,
    amount INTEGER NOT NULL,
    status VARCHAR(20) DEFAULT 'pending',
    provider VARCHAR(50),
    metadata JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_transactions_user ON transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_provider ON transactions(provider);

\echo '✅ Таблица transactions создана'

-- ========================================
-- 3. Создаём таблицу user_stats (или view)
-- ========================================
CREATE TABLE IF NOT EXISTS user_stats (
    user_id VARCHAR(50) PRIMARY KEY,
    total_games INTEGER DEFAULT 0,
    total_spent INTEGER DEFAULT 0,
    total_won INTEGER DEFAULT 0,
    biggest_win INTEGER DEFAULT 0,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

\echo '✅ Таблица user_stats создана'

-- ========================================
-- 4. Проверяем финальное состояние
-- ========================================
\echo ''
\echo '=== ФИНАЛЬНАЯ ПРОВЕРКА ==='

\echo '1. user_prizes:'
SELECT column_name FROM information_schema.columns 
WHERE table_name='user_prizes' 
ORDER BY ordinal_position;

\echo ''
\echo '2. Существующие таблицы:'
SELECT table_name FROM information_schema.tables 
WHERE table_schema='public' AND table_type='BASE TABLE'
ORDER BY table_name;

\echo ''
\echo '✅ ВСЕ ТАБЛИЦЫ И КОЛОНКИ СОЗДАНЫ!'

EOSQL

echo ""
echo "=== ✅ БАЗА ДАННЫХ ПОЛНОСТЬЮ ИСПРАВЛЕНА! ==="
echo ""
echo "Теперь перезапускаем backend..."
docker-compose restart backend

echo ""
echo "=== 🎉 ВСЁ ГОТОВО! ==="
echo ""
echo "Проверьте приложение:"
echo "  1. Инвентарь - должны отображаться призы"
echo "  2. Рефералы - должна быть ссылка"  
echo "  3. Слоты - должны работать"
echo "  4. Профиль - должна быть статистика"

