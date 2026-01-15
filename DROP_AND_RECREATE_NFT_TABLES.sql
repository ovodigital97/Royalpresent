-- Удаление старых NFT таблиц
DROP TABLE IF EXISTS user_nfts CASCADE;
DROP TABLE IF EXISTS nfts CASCADE;
DROP TABLE IF EXISTS nft_collections CASCADE;
DROP TABLE IF EXISTS nft_transactions CASCADE;
DROP TABLE IF EXISTS nft_price_history CASCADE;

-- Теперь применяем миграцию 004
\i /docker-entrypoint-initdb.d/migrations/004_create_nft_tables.sql

