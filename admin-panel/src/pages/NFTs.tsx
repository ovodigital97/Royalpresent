import { useEffect, useState } from 'react';
import { nftService } from '../services/nftService';
import type { NFT } from '../types/nft';
import { Link } from 'react-router-dom';

export default function NFTs() {
  const [nfts, setNfts] = useState<NFT[]>([]);
  const [loading, setLoading] = useState(true);
  const [searchAddress, setSearchAddress] = useState('');

  const handleSearch = async () => {
    if (!searchAddress.trim()) {
      alert('Введите адрес NFT');
      return;
    }

    try {
      const nft = await nftService.getNFT(searchAddress);
      setNfts([nft]);
    } catch (error) {
      console.error('Error loading NFT:', error);
      alert('Ошибка при загрузке NFT');
    }
  };

  const handleViewNFT = async (address: string) => {
    try {
      const nft = await nftService.getNFTMetadata(address);
      console.log('NFT:', nft);
      // Можно открыть модальное окно с деталями
    } catch (error) {
      console.error('Error loading NFT:', error);
      alert('Ошибка при загрузке NFT');
    }
  };

  return (
    <div className="p-6">
      <h1 className="text-3xl font-bold mb-6">NFT Токены</h1>

      <div className="bg-white p-6 rounded-lg shadow mb-6">
        <div className="flex gap-2">
          <input
            type="text"
            value={searchAddress}
            onChange={(e) => setSearchAddress(e.target.value)}
            placeholder="Введите адрес NFT"
            className="flex-1 px-3 py-2 border rounded"
            onKeyPress={(e) => e.key === 'Enter' && handleSearch()}
          />
          <button
            onClick={handleSearch}
            className="px-4 py-2 bg-blue-500 text-white rounded hover:bg-blue-600"
          >
            Поиск
          </button>
        </div>
      </div>

      {nfts.length === 0 ? (
        <div className="bg-white p-6 rounded-lg shadow text-center">
          <p className="text-gray-600">Используйте поиск для загрузки NFT</p>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {nfts.map((nft) => (
            <div key={nft.address} className="bg-white p-6 rounded-lg shadow">
              {nft.metadata?.image && (
                <img
                  src={nft.metadata.image}
                  alt={nft.metadata.name}
                  className="w-full h-48 object-cover rounded mb-4"
                />
              )}
              <h3 className="text-xl font-semibold mb-2">
                {nft.metadata?.name || `NFT #${nft.index}`}
              </h3>
              <p className="text-gray-600 text-sm mb-4">
                {nft.metadata?.description || 'Описание отсутствует'}
              </p>
              <p className="text-xs text-gray-500 mb-2 break-all">{nft.address}</p>
              <div className="mb-2">
                <p className="text-sm">
                  <strong>Индекс:</strong> {nft.index}
                </p>
                <p className="text-sm">
                  <strong>Владелец:</strong> {nft.owner || 'Не указан'}
                </p>
                <p className="text-sm">
                  <strong>Коллекция:</strong> {nft.collection || 'Не указана'}
                </p>
              </div>
              <div className="flex gap-2">
                <button
                  onClick={() => handleViewNFT(nft.address)}
                  className="px-3 py-1 bg-blue-500 text-white text-sm rounded hover:bg-blue-600"
                >
                  Просмотр
                </button>
                <Link
                  to={`/admin/nfts/${nft.address}/edit`}
                  className="px-3 py-1 bg-green-500 text-white text-sm rounded hover:bg-green-600"
                >
                  Редактировать
                </Link>
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}

