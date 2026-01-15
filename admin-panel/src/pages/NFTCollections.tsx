import { useEffect, useState } from 'react';
import { nftService } from '../services/nftService';
import type { NFTCollection } from '../types/nft';
import { Link } from 'react-router-dom';

export default function NFTCollections() {
  const [collections, setCollections] = useState<NFTCollection[]>([]);
  const [loading, setLoading] = useState(true);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [formData, setFormData] = useState({
    name: '',
    description: '',
    imageUrl: '',
    address: '',
  });

  useEffect(() => {
    loadCollections();
  }, []);

  const loadCollections = async () => {
    try {
      // В реальности здесь будет запрос к API для получения всех коллекций
      // Пока используем пустой массив
      setCollections([]);
    } catch (error) {
      console.error('Error loading collections:', error);
    } finally {
      setLoading(false);
    }
  };

  const handleCreate = async (e: React.FormEvent) => {
    e.preventDefault();
    try {
      await nftService.createCollection({
        name: formData.name,
        description: formData.description,
        imageUrl: formData.imageUrl,
      });
      setShowCreateModal(false);
      setFormData({ name: '', description: '', imageUrl: '', address: '' });
      loadCollections();
    } catch (error) {
      console.error('Error creating collection:', error);
      alert('Ошибка при создании коллекции');
    }
  };

  const handleViewCollection = async (address: string) => {
    try {
      const collection = await nftService.getCollection(address);
      // Можно открыть модальное окно с деталями или перейти на страницу коллекции
      console.log('Collection:', collection);
    } catch (error) {
      console.error('Error loading collection:', error);
      alert('Ошибка при загрузке коллекции');
    }
  };

  if (loading) {
    return <div className="p-6">Загрузка...</div>;
  }

  return (
    <div className="p-6">
      <div className="flex justify-between items-center mb-6">
        <h1 className="text-3xl font-bold">NFT Коллекции</h1>
        <button
          onClick={() => setShowCreateModal(true)}
          className="px-4 py-2 bg-blue-500 text-white rounded hover:bg-blue-600"
        >
          Создать коллекцию
        </button>
      </div>

      {collections.length === 0 ? (
        <div className="bg-white p-6 rounded-lg shadow text-center">
          <p className="text-gray-600 mb-4">Коллекции не найдены</p>
          <button
            onClick={() => setShowCreateModal(true)}
            className="px-4 py-2 bg-blue-500 text-white rounded hover:bg-blue-600"
          >
            Создать первую коллекцию
          </button>
        </div>
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
          {collections.map((collection) => (
            <div key={collection.address} className="bg-white p-6 rounded-lg shadow">
              {collection.imageUrl && (
                <img
                  src={collection.imageUrl}
                  alt={collection.name}
                  className="w-full h-48 object-cover rounded mb-4"
                />
              )}
              <h3 className="text-xl font-semibold mb-2">{collection.name}</h3>
              <p className="text-gray-600 text-sm mb-4">{collection.description}</p>
              <p className="text-xs text-gray-500 mb-2 break-all">
                {collection.address}
              </p>
              <div className="flex gap-2">
                <button
                  onClick={() => handleViewCollection(collection.address)}
                  className="px-3 py-1 bg-blue-500 text-white text-sm rounded hover:bg-blue-600"
                >
                  Просмотр
                </button>
                <Link
                  to={`/admin/nft-collections/${collection.address}/edit`}
                  className="px-3 py-1 bg-green-500 text-white text-sm rounded hover:bg-green-600"
                >
                  Редактировать
                </Link>
              </div>
            </div>
          ))}
        </div>
      )}

      {showCreateModal && (
        <div className="fixed inset-0 bg-black bg-opacity-50 flex items-center justify-center z-50">
          <div className="bg-white p-6 rounded-lg max-w-md w-full">
            <h2 className="text-2xl font-bold mb-4">Создать коллекцию</h2>
            <form onSubmit={handleCreate}>
              <div className="mb-4">
                <label className="block text-sm font-medium mb-2">Название</label>
                <input
                  type="text"
                  value={formData.name}
                  onChange={(e) => setFormData({ ...formData, name: e.target.value })}
                  className="w-full px-3 py-2 border rounded"
                  required
                />
              </div>
              <div className="mb-4">
                <label className="block text-sm font-medium mb-2">Описание</label>
                <textarea
                  value={formData.description}
                  onChange={(e) => setFormData({ ...formData, description: e.target.value })}
                  className="w-full px-3 py-2 border rounded"
                  rows={3}
                  required
                />
              </div>
              <div className="mb-4">
                <label className="block text-sm font-medium mb-2">URL изображения</label>
                <input
                  type="url"
                  value={formData.imageUrl}
                  onChange={(e) => setFormData({ ...formData, imageUrl: e.target.value })}
                  className="w-full px-3 py-2 border rounded"
                />
              </div>
              <div className="flex gap-2">
                <button
                  type="submit"
                  className="px-4 py-2 bg-blue-500 text-white rounded hover:bg-blue-600"
                >
                  Создать
                </button>
                <button
                  type="button"
                  onClick={() => setShowCreateModal(false)}
                  className="px-4 py-2 bg-gray-500 text-white rounded hover:bg-gray-600"
                >
                  Отмена
                </button>
              </div>
            </form>
          </div>
        </div>
      )}
    </div>
  );
}

