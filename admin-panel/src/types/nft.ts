/**
 * NFT Types
 * Типы для работы с NFT
 */

export interface NFT {
  address: string;
  initialized: boolean;
  index: number;
  collection?: string;
  owner?: string;
  individualContent?: string;
  metadata?: {
    name?: string;
    description?: string;
    image?: string;
  };
}

export interface NFTCollection {
  address: string;
  nextItemIndex: number;
  collectionContent?: string;
  owner?: string;
  name?: string;
  description?: string;
  imageUrl?: string;
}

export interface NFTMetadata {
  name: string;
  description: string;
  image: string;
  attributes?: Array<{
    trait_type: string;
    value: string | number;
  }>;
}

