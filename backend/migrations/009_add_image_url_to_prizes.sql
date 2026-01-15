-- Добавление image_url для NFT призов

ALTER TABLE slot_prizes ADD COLUMN IF NOT EXISTS image_url TEXT;
ALTER TABLE roulette_prizes ADD COLUMN IF NOT EXISTS image_url TEXT;

