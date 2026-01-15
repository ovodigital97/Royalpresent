/**
 * NFT Database Queries
 * SQL запросы для работы с NFT в базе данных
 */

class NFTQueries {
  constructor(pool) {
    this.pool = pool;
  }

  /**
   * Сохранить NFT коллекцию
   */
  async saveCollection(collectionData) {
    const { address, name, description, imageUrl, ownerAddress } = collectionData;
    
    const query = `
      INSERT INTO nft_collections (address, name, description, image_url, owner_address)
      VALUES ($1, $2, $3, $4, $5)
      ON CONFLICT (address) 
      DO UPDATE SET 
        name = EXCLUDED.name,
        description = EXCLUDED.description,
        image_url = EXCLUDED.image_url,
        owner_address = EXCLUDED.owner_address,
        updated_at = CURRENT_TIMESTAMP
      RETURNING *
    `;
    
    const result = await this.pool.query(query, [address, name, description, imageUrl, ownerAddress]);
    return result.rows[0];
  }

  /**
   * Сохранить NFT
   */
  async saveNFT(nftData) {
    const { address, collectionId, tokenIndex, name, description, imageUrl, metadata, ownerAddress } = nftData;
    
    const query = `
      INSERT INTO nfts (address, collection_id, token_index, name, description, image_url, metadata, owner_address)
      VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
      ON CONFLICT (address) 
      DO UPDATE SET 
        collection_id = EXCLUDED.collection_id,
        token_index = EXCLUDED.token_index,
        name = EXCLUDED.name,
        description = EXCLUDED.description,
        image_url = EXCLUDED.image_url,
        metadata = EXCLUDED.metadata,
        owner_address = EXCLUDED.owner_address,
        updated_at = CURRENT_TIMESTAMP
      RETURNING *
    `;
    
    const result = await this.pool.query(query, [
      address, collectionId, tokenIndex, name, description, imageUrl, 
      metadata ? JSON.stringify(metadata) : null, ownerAddress
    ]);
    return result.rows[0];
  }

  /**
   * Получить NFT по адресу
   */
  async getNFTByAddress(address) {
    const query = `
      SELECT n.*, c.name as collection_name, c.image_url as collection_image
      FROM nfts n
      LEFT JOIN nft_collections c ON n.collection_id = c.id
      WHERE n.address = $1
    `;
    
    const result = await this.pool.query(query, [address]);
    return result.rows[0];
  }

  /**
   * Получить NFT пользователя
   */
  async getUserNFTs(userId, collectionId = null) {
    let query = `
      SELECT n.*, c.name as collection_name
      FROM nfts n
      INNER JOIN user_nfts un ON n.id = un.nft_id
      LEFT JOIN nft_collections c ON n.collection_id = c.id
      WHERE un.user_id = $1
    `;
    
    const params = [userId];
    
    if (collectionId) {
      query += ' AND n.collection_id = $2';
      params.push(collectionId);
    }
    
    query += ' ORDER BY un.acquired_at DESC';
    
    const result = await this.pool.query(query, params);
    return result.rows;
  }

  /**
   * Связать NFT с пользователем
   */
  async linkNFTToUser(userId, nftId) {
    const query = `
      INSERT INTO user_nfts (user_id, nft_id)
      VALUES ($1, $2)
      ON CONFLICT (user_id, nft_id) DO NOTHING
      RETURNING *
    `;
    
    const result = await this.pool.query(query, [userId, nftId]);
    return result.rows[0];
  }

  /**
   * Сохранить транзакцию NFT
   */
  async saveTransaction(transactionData) {
    const { nftId, fromAddress, toAddress, transactionHash, transactionLt, amount } = transactionData;
    
    const query = `
      INSERT INTO nft_transactions (nft_id, from_address, to_address, transaction_hash, transaction_lt, amount)
      VALUES ($1, $2, $3, $4, $5, $6)
      RETURNING *
    `;
    
    const result = await this.pool.query(query, [
      nftId, fromAddress, toAddress, transactionHash, transactionLt, amount
    ]);
    return result.rows[0];
  }

  /**
   * Получить коллекцию по адресу
   */
  async getCollectionByAddress(address) {
    const query = 'SELECT * FROM nft_collections WHERE address = $1';
    const result = await this.pool.query(query, [address]);
    return result.rows[0];
  }

  /**
   * Получить все NFT коллекции
   */
  async getAllCollections() {
    const query = 'SELECT * FROM nft_collections ORDER BY created_at DESC';
    const result = await this.pool.query(query);
    return result.rows;
  }
}

module.exports = NFTQueries;


