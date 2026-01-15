/**
 * NFT Service
 * Сервис для работы с NFT в TON блокчейне
 */

const { Address } = require('@ton/ton');
const tonService = require('./tonService');

class NFTService {
  constructor() {
    this.client = null;
    // Инициализация клиента из tonService
    if (tonService && tonService.client) {
      this.client = tonService.client;
    }
  }

  /**
   * Получить информацию о NFT
   */
  async getNFTInfo(nftAddress) {
    try {
      if (!this.client) {
        throw new Error('TON client not initialized');
      }
      
      const address = Address.parse(nftAddress);
      const nftData = await this.client.runMethod(address, 'get_nft_data');
      
      return {
        address: nftAddress,
        initialized: nftData.stack.readBoolean(),
        index: Number(nftData.stack.readBigNumber()),
        collection: nftData.stack.readAddress()?.toString(),
        owner: nftData.stack.readAddress()?.toString(),
        individualContent: nftData.stack.readCell()?.toString(),
      };
    } catch (error) {
      console.error('Error getting NFT info:', error);
      throw error;
    }
  }

  /**
   * Получить NFT коллекцию
   */
  async getCollectionInfo(collectionAddress) {
    try {
      if (!this.client) {
        throw new Error('TON client not initialized');
      }
      
      const address = Address.parse(collectionAddress);
      const collectionData = await this.client.runMethod(address, 'get_collection_data');
      
      return {
        address: collectionAddress,
        nextItemIndex: Number(collectionData.stack.readBigNumber()),
        collectionContent: collectionData.stack.readCell()?.toString(),
        owner: collectionData.stack.readAddress()?.toString(),
      };
    } catch (error) {
      console.error('Error getting collection info:', error);
      throw error;
    }
  }

  /**
   * Получить NFT по индексу в коллекции
   */
  async getNFTByIndex(collectionAddress, index) {
    try {
      if (!this.client) {
        throw new Error('TON client not initialized');
      }
      
      const address = Address.parse(collectionAddress);
      const nftAddress = await this.client.runMethod(address, 'get_nft_address_by_index', [
        { type: 'int', value: BigInt(index) }
      ]);
      
      const nftAddr = nftAddress.stack.readAddress();
      return await this.getNFTInfo(nftAddr.toString());
    } catch (error) {
      console.error('Error getting NFT by index:', error);
      throw error;
    }
  }

  /**
   * Получить все NFT пользователя
   */
  async getUserNFTs(userAddress, collectionAddress = null) {
    try {
      // Это упрощенная версия - в реальности нужно использовать индексеры
      // или API от TON Center/Getgems
      const nfts = [];
      
      // Здесь можно интегрировать с TON API или индексером
      // Например, через https://tonapi.io или https://getgems.io
      
      return nfts;
    } catch (error) {
      console.error('Error getting user NFTs:', error);
      throw error;
    }
  }

  /**
   * Создать NFT коллекцию (требует кошелек)
   */
  async createCollection(name, description, imageUrl, ownerAddress) {
    try {
      // Это требует развертывания смарт-контракта
      // В реальности нужно использовать готовые контракты или развернуть свой
      throw new Error('NFT collection creation not implemented yet');
    } catch (error) {
      console.error('Error creating collection:', error);
      throw error;
    }
  }

  /**
   * Передать NFT другому пользователю
   */
  async transferNFT(nftAddress, newOwnerAddress, fromWallet) {
    try {
      // Требует подпись транзакции от текущего владельца
      // Используется стандартный NFT transfer
      throw new Error('NFT transfer not implemented yet');
    } catch (error) {
      console.error('Error transferring NFT:', error);
      throw error;
    }
  }

  /**
   * Получить метаданные NFT
   */
  async getNFTMetadata(nftAddress) {
    try {
      const nftInfo = await this.getNFTInfo(nftAddress);
      
      // Парсинг метаданных из individualContent
      // В реальности нужно декодировать Cell с метаданными
      
      return {
        ...nftInfo,
        metadata: {
          name: 'NFT Name',
          description: 'NFT Description',
          image: 'https://example.com/image.png',
        },
      };
    } catch (error) {
      console.error('Error getting NFT metadata:', error);
      throw error;
    }
  }

  /**
   * Проверить владение NFT
   */
  async checkOwnership(nftAddress, userAddress) {
    try {
      const nftInfo = await this.getNFTInfo(nftAddress);
      return nftInfo.owner?.toLowerCase() === userAddress.toLowerCase();
    } catch (error) {
      console.error('Error checking ownership:', error);
      return false;
    }
  }
}

module.exports = new NFTService();

