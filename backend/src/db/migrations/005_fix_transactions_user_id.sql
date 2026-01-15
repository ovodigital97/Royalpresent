-- Исправление типа user_id в таблице transactions
-- Проблема: user_id был INTEGER, но должен быть VARCHAR (telegram_id пользователя)

-- 1. Удаляем внешний ключ
ALTER TABLE transactions DROP CONSTRAINT IF EXISTS transactions_user_id_fkey;

-- 2. Удаляем индекс
DROP INDEX IF EXISTS idx_transactions_user_id;

-- 3. Изменяем тип поля с INTEGER на VARCHAR
ALTER TABLE transactions ALTER COLUMN user_id TYPE VARCHAR(50);

-- 4. Добавляем внешний ключ на telegram_id
ALTER TABLE transactions 
    ADD CONSTRAINT transactions_user_id_fkey 
    FOREIGN KEY (user_id) REFERENCES users(telegram_id) ON DELETE CASCADE;

-- 5. Создаем индекс заново
CREATE INDEX idx_transactions_user_id ON transactions(user_id);

-- Комментарий
COMMENT ON COLUMN transactions.user_id IS 'Telegram ID пользователя (VARCHAR) - ссылка на users.telegram_id';

