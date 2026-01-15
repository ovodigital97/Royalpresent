-- Миграция для создания таблиц NFT

-- Таблица NFT коллекций
CREATE TABLE IF NOT EXISTS nft_collections (
    id SERIAL PRIMARY KEY,
    address VARCHAR(48) UNIQUE NOT NULL,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    image_url VARCHAR(500),
    owner_address VARCHAR(48),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица NFT
CREATE TABLE IF NOT EXISTS nfts (
    id SERIAL PRIMARY KEY,
    address VARCHAR(48) UNIQUE NOT NULL,
    collection_id INTEGER REFERENCES nft_collections(id),
    token_index INTEGER,
    name VARCHAR(255),
    description TEXT,
    image_url VARCHAR(500),
    metadata JSONB,
    owner_address VARCHAR(48),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Таблица владения NFT пользователями
CREATE TABLE IF NOT EXISTS user_nfts (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    nft_id INTEGER REFERENCES nfts(id) ON DELETE CASCADE,
    acquired_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(user_id, nft_id)
);

-- Таблица транзакций NFT
CREATE TABLE IF NOT EXISTS nft_transactions (
    id SERIAL PRIMARY KEY,
    nft_id INTEGER REFERENCES nfts(id),
    from_address VARCHAR(48),
    to_address VARCHAR(48),
    transaction_hash VARCHAR(255),
    transaction_lt BIGINT,
    amount NUMERIC(20, 9), -- В TON
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Индексы для оптимизации запросов
CREATE INDEX IF NOT EXISTS idx_nfts_collection ON nfts(collection_id);
CREATE INDEX IF NOT EXISTS idx_nfts_owner ON nfts(owner_address);
CREATE INDEX IF NOT EXISTS idx_user_nfts_user ON user_nfts(user_id);
CREATE INDEX IF NOT EXISTS idx_user_nfts_nft ON user_nfts(nft_id);
CREATE INDEX IF NOT EXISTS idx_nft_transactions_nft ON nft_transactions(nft_id);
CREATE INDEX IF NOT EXISTS idx_nft_transactions_hash ON nft_transactions(transaction_hash);

-- Функция для обновления updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Триггеры для автоматического обновления updated_at
CREATE TRIGGER update_nft_collections_updated_at BEFORE UPDATE ON nft_collections
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

CREATE TRIGGER update_nfts_updated_at BEFORE UPDATE ON nfts
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();


