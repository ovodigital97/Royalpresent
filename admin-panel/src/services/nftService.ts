/**
 * NFT Service
 * Сервис для работы с NFT
 */

import api from './api';
import type { NFT, NFTCollection, NFTMetadata } from '../types/nft';

// Re-export types for convenience
export type { NFT, NFTCollection, NFTMetadata };

export const nftService = {
  /**
   * Получить информацию о NFT
   */
  async getNFT(address: string): Promise<NFT> {
    const response = await api.get(`/nft/${address}`);
    return response.data;
  },

  /**
   * Получить метаданные NFT
   */
  async getNFTMetadata(address: string): Promise<NFT & { metadata: NFTMetadata }> {
    const response = await api.get(`/nft/${address}/metadata`);
    return response.data;
  },

  /**
   * Получить информацию о коллекции
   */
  async getCollection(address: string): Promise<NFTCollection> {
    const response = await api.get(`/nft/collection/${address}`);
    return response.data;
  },

  /**
   * Получить NFT по индексу в коллекции
   */
  async getNFTByIndex(collectionAddress: string, index: number): Promise<NFT> {
    const response = await api.get(`/nft/collection/${collectionAddress}/${index}`);
    return response.data;
  },

  /**
   * Получить все NFT пользователя
   */
  async getUserNFTs(userAddress: string, collection?: string) {
    const params = collection ? { collection } : {};
    const response = await api.get(`/nft/user/${userAddress}`, { params });
    return response.data;
  },

  /**
   * Проверить владение NFT
   */
  async checkOwnership(nftAddress: string, userAddress: string) {
    const response = await api.post(`/nft/${nftAddress}/check-ownership`, {
      userAddress,
    });
    return response.data;
  },

  /**
   * Создать NFT коллекцию
   */
  async createCollection(data: {
    name: string;
    description: string;
    imageUrl?: string;
  }): Promise<NFTCollection> {
    const response = await api.post('/nft/collection/create', data);
    return response.data;
  },

  /**
   * Обновить коллекцию
   */
  async updateCollection(address: string, data: {
    name: string;
    description: string;
    imageUrl?: string;
  }): Promise<NFTCollection> {
    const response = await api.put(`/nft/collection/${address}`, data);
    return response.data;
  },

  /**
   * Обновить NFT
   */
  async updateNFT(address: string, data: {
    name: string;
    description: string;
    imageUrl?: string;
  }): Promise<NFT> {
    const response = await api.put(`/nft/${address}`, data);
    return response.data;
  },
};

