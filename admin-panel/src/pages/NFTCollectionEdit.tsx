import { useEffect, useState } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { nftService } from '../services/nftService';
import type { NFTCollection } from '../types/nft';

export default function NFTCollectionEdit() {
  const { address } = useParams<{ address: string }>();
  const navigate = useNavigate();
  const [collection, setCollection] = useState<NFTCollection | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [formData, setFormData] = useState({
    name: '',
    description: '',
    imageUrl: '',
  });

  useEffect(() => {
    if (address) {
      loadCollection();
    }
  }, [address]);

  const loadCollection = async () => {
    try {
      const data = await nftService.getCollection(address!);
      setCollection(data);
      // Заполняем форму данными коллекции (если они есть в ответе)
      setFormData({
        name: data.name || '',
        description: data.description || '',
        imageUrl: data.imageUrl || '',
      });
    } catch (error) {
      console.error('Error loading collection:', error);
      alert('Ошибка при загрузке коллекции');
    } finally {
      setLoading(false);
    }
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      await nftService.updateCollection(address!, formData);
      alert('Коллекция обновлена');
      navigate('/admin/nft-collections');
    } catch (error: any) {
      console.error('Error updating collection:', error);
      alert(error.response?.data?.error || 'Ошибка при обновлении коллекции');
    } finally {
      setSaving(false);
    }
  };

  if (loading) {
    return <div className="p-6">Загрузка...</div>;
  }

  if (!collection) {
    return <div className="p-6">Коллекция не найдена</div>;
  }

  return (
    <div className="p-6">
      <div className="mb-6">
        <button
          onClick={() => navigate('/admin/nft-collections')}
          className="text-blue-500 hover:text-blue-700"
        >
          ← Назад к коллекциям
        </button>
      </div>

      <h1 className="text-3xl font-bold mb-6">Редактировать коллекцию</h1>

      <div className="bg-white p-6 rounded-lg shadow">
        <form onSubmit={handleSave}>
          <div className="mb-4">
            <label className="block text-sm font-medium mb-2">Адрес коллекции</label>
            <input
              type="text"
              value={address}
              className="w-full px-3 py-2 border rounded bg-gray-100"
              disabled
            />
          </div>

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
              rows={5}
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
            {formData.imageUrl && (
              <img
                src={formData.imageUrl}
                alt="Preview"
                className="mt-2 w-32 h-32 object-cover rounded"
              />
            )}
          </div>

          <div className="mb-4">
            <label className="block text-sm font-medium mb-2">Информация о коллекции</label>
            <div className="bg-gray-50 p-4 rounded">
              <p className="text-sm">
                <strong>Следующий индекс:</strong> {collection.nextItemIndex}
              </p>
              <p className="text-sm">
                <strong>Владелец:</strong> {collection.owner || 'Не указан'}
              </p>
            </div>
          </div>

          <div className="flex gap-2">
            <button
              type="submit"
              disabled={saving}
              className="px-4 py-2 bg-blue-500 text-white rounded hover:bg-blue-600 disabled:opacity-50"
            >
              {saving ? 'Сохранение...' : 'Сохранить'}
            </button>
            <button
              type="button"
              onClick={() => navigate('/admin/nft-collections')}
              className="px-4 py-2 bg-gray-500 text-white rounded hover:bg-gray-600"
            >
              Отмена
            </button>
          </div>
        </form>
      </div>
    </div>
  );
}

