import { useEffect, useState } from 'react';
import { tonService } from '../services/tonService';
import { nftService } from '../services/nftService';

export default function Dashboard() {
  const [tonInfo, setTonInfo] = useState<any>(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    loadData();
  }, []);

  const loadData = async () => {
    try {
      const info = await tonService.getInfo();
      setTonInfo(info);
    } catch (error) {
      console.error('Error loading dashboard data:', error);
    } finally {
      setLoading(false);
    }
  };

  if (loading) {
    return <div className="p-6">Загрузка...</div>;
  }

  return (
    <div className="p-6">
      <h1 className="text-3xl font-bold mb-6">Панель управления</h1>
      
      <div className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-6">
        <div className="bg-white p-6 rounded-lg shadow">
          <h2 className="text-xl font-semibold mb-2">TON Network</h2>
          <p className="text-gray-600">{tonInfo?.network || 'N/A'}</p>
        </div>
        
        <div className="bg-white p-6 rounded-lg shadow">
          <h2 className="text-xl font-semibold mb-2">Wallet Status</h2>
          <p className="text-gray-600">
            {tonInfo?.walletInitialized ? 'Инициализирован' : 'Не инициализирован'}
          </p>
        </div>
        
        <div className="bg-white p-6 rounded-lg shadow">
          <h2 className="text-xl font-semibold mb-2">Wallet Address</h2>
          <p className="text-gray-600 text-sm break-all">
            {tonInfo?.walletAddress || 'Не настроен'}
          </p>
        </div>
      </div>

      <div className="bg-white p-6 rounded-lg shadow">
        <h2 className="text-xl font-semibold mb-4">Быстрые действия</h2>
        <div className="flex gap-4">
          <a
            href="/admin/nft-collections"
            className="px-4 py-2 bg-blue-500 text-white rounded hover:bg-blue-600"
          >
            NFT Коллекции
          </a>
          <a
            href="/admin/nfts"
            className="px-4 py-2 bg-green-500 text-white rounded hover:bg-green-600"
          >
            NFT Токены
          </a>
          <a
            href="/admin/ton"
            className="px-4 py-2 bg-purple-500 text-white rounded hover:bg-purple-600"
          >
            TON Транзакции
          </a>
        </div>
      </div>
    </div>
  );
}

