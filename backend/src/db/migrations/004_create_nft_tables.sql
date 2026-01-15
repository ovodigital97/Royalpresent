-- Миграция: 004_create_nft_tables.sql

-- Таблица для коллекций NFT
CREATE TABLE IF NOT EXISTS nft_collections (
    id SERIAL PRIMARY KEY,
    collection_id VARCHAR(255) UNIQUE NOT NULL, -- ID коллекции на Fragment.com (например, 'telegram-numbers')
    name VARCHAR(255) NOT NULL,
    description TEXT,
    image_url TEXT,
    owner_address VARCHAR(255), -- Адрес владельца коллекции на TON
    total_nfts INTEGER DEFAULT 0,
    floor_price_ton DECIMAL(18, 9), -- Минимальная цена в TON
    floor_price_stars DECIMAL(18, 2), -- Минимальная цена в звёздах
    last_updated TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    metadata JSONB -- Дополнительные данные
);

-- Индексы для быстрого поиска
CREATE INDEX IF NOT EXISTS idx_nft_collections_collection_id ON nft_collections (collection_id);
CREATE INDEX IF NOT EXISTS idx_nft_collections_floor_price_ton ON nft_collections (floor_price_ton);

-- Таблица для отдельных NFT
CREATE TABLE IF NOT EXISTS nfts (
    id SERIAL PRIMARY KEY,
    collection_id INTEGER NOT NULL REFERENCES nft_collections(id) ON DELETE CASCADE,
    nft_id VARCHAR(255) UNIQUE NOT NULL, -- ID NFT на Fragment.com
    name VARCHAR(255),
    description TEXT,
    image_url TEXT,
    current_owner_address VARCHAR(255), -- Текущий владелец на TON
    last_sale_price_ton DECIMAL(18, 9),
    current_price_ton DECIMAL(18, 9), -- Текущая цена на Fragment (если выставлен на продажу)
    current_price_stars DECIMAL(18, 2), -- Текущая цена в звёздах
    is_listed BOOLEAN DEFAULT FALSE, -- Выставлен ли на продажу
    last_updated TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    metadata JSONB -- Дополнительные данные
);

-- Индексы
CREATE INDEX IF NOT EXISTS idx_nfts_nft_id ON nfts (nft_id);
CREATE INDEX IF NOT EXISTS idx_nfts_collection_id ON nfts (collection_id);
CREATE INDEX IF NOT EXISTS idx_nfts_current_price_ton ON nfts (current_price_ton);
CREATE INDEX IF NOT EXISTS idx_nfts_is_listed ON nfts (is_listed);

-- Таблица для инвентаря пользователей (если NFT хранятся в приложении до вывода)
CREATE TABLE IF NOT EXISTS user_nfts (
    id SERIAL PRIMARY KEY,
    user_id VARCHAR(50) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    nft_id INTEGER NOT NULL REFERENCES nfts(id) ON DELETE CASCADE,
    status VARCHAR(50) DEFAULT 'in_app', -- 'in_app', 'pending_withdrawal', 'withdrawn'
    withdrawal_transaction_id VARCHAR(255), -- ID транзакции вывода на TON
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (user_id, nft_id) -- Один NFT может быть у пользователя только один раз
);

-- Индексы
CREATE INDEX IF NOT EXISTS idx_user_nfts_user_id ON user_nfts (user_id);
CREATE INDEX IF NOT EXISTS idx_user_nfts_nft_id ON user_nfts (nft_id);
CREATE INDEX IF NOT EXISTS idx_user_nfts_status ON user_nfts (status);

-- Триггеры для автоматического обновления last_updated/updated_at
CREATE OR REPLACE FUNCTION update_nft_collections_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.last_updated = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION update_nfts_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.last_updated = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION update_user_nfts_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trigger_update_nft_collections_timestamp
BEFORE UPDATE ON nft_collections
FOR EACH ROW
EXECUTE FUNCTION update_nft_collections_timestamp();

CREATE OR REPLACE TRIGGER trigger_update_nfts_timestamp
BEFORE UPDATE ON nfts
FOR EACH ROW
EXECUTE FUNCTION update_nfts_timestamp();

CREATE OR REPLACE TRIGGER trigger_update_user_nfts_timestamp
BEFORE UPDATE ON user_nfts
FOR EACH ROW
EXECUTE FUNCTION update_user_nfts_timestamp();

-- Тестовые данные (fallback коллекции)
INSERT INTO nft_collections (collection_id, name, description, floor_price_ton, image_url) VALUES
('telegram-numbers', 'Telegram Numbers', 'Уникальные номера пользователей Telegram', 100.0, 'https://fragment.com/static/numbers-icon.png'),
('telegram-usernames', 'Telegram Usernames', 'Премиум юзернеймы Telegram', 500.0, 'https://fragment.com/static/usernames-icon.png'),
('anonymous-numbers', 'Anonymous Numbers', 'Анонимные номера для звонков', 10.0, 'https://fragment.com/static/anonymous-icon.png')
ON CONFLICT (collection_id) DO NOTHING;
