-- Таблица транзакций (пополнения и списания)
CREATE TABLE IF NOT EXISTS transactions (
    id SERIAL PRIMARY KEY,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type VARCHAR(20) NOT NULL CHECK (type IN ('deposit', 'withdrawal', 'spin', 'refund')),
    amount INTEGER NOT NULL,
    currency VARCHAR(10) DEFAULT 'STARS' CHECK (currency IN ('STARS', 'TICKETS', 'TON', 'USDT')),
    external_id VARCHAR(255) UNIQUE, -- ID платежа от Telegram/CryptoBot
    status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'completed', 'failed', 'refunded')),
    metadata JSONB, -- Дополнительная информация (например, ID кейса, детали платежа)
    created_at TIMESTAMP DEFAULT NOW(),
    updated_at TIMESTAMP DEFAULT NOW()
);

-- Индексы для быстрого поиска
CREATE INDEX IF NOT EXISTS idx_transactions_user_id ON transactions(user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_type ON transactions(type);
CREATE INDEX IF NOT EXISTS idx_transactions_status ON transactions(status);
CREATE INDEX IF NOT EXISTS idx_transactions_external_id ON transactions(external_id);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON transactions(created_at DESC);

-- Триггер для обновления updated_at
CREATE OR REPLACE FUNCTION update_transactions_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trigger_transactions_updated_at
    BEFORE UPDATE ON transactions
    FOR EACH ROW
    EXECUTE FUNCTION update_transactions_updated_at();

-- Комментарии
COMMENT ON TABLE transactions IS 'История всех транзакций пользователей';
COMMENT ON COLUMN transactions.type IS 'Тип транзакции: deposit (пополнение), withdrawal (вывод), spin (открытие кейса), refund (возврат)';
COMMENT ON COLUMN transactions.external_id IS 'Уникальный ID от платёжной системы (Telegram Stars, CryptoBot, TON)';
COMMENT ON COLUMN transactions.metadata IS 'JSON с дополнительной информацией о транзакции';

