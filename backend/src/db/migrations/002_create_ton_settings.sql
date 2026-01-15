-- Миграция для создания таблицы настроек TON кошелька

CREATE TABLE IF NOT EXISTS ton_settings (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    network VARCHAR(20) DEFAULT 'mainnet' CHECK (network IN ('mainnet', 'testnet')),
    api_key VARCHAR(255),
    wallet_mnemonic TEXT, -- Зашифрованная мнемоника
    wallet_address VARCHAR(48),
    is_active BOOLEAN DEFAULT true,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id)
);

-- Индекс для быстрого поиска активных настроек
CREATE INDEX IF NOT EXISTS idx_ton_settings_active ON ton_settings(is_active) WHERE is_active = true;

-- Функция для обновления updated_at
CREATE TRIGGER update_ton_settings_updated_at BEFORE UPDATE ON ton_settings
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

