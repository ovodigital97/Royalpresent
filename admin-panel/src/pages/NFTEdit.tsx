import { useEffect, useState } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { nftService } from '../services/nftService';
import type { NFT } from '../types/nft';

export default function NFTEdit() {
  const { address } = useParams<{ address: string }>();
  const navigate = useNavigate();
  const [nft, setNft] = useState<NFT | null>(null);
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [formData, setFormData] = useState({
    name: '',
    description: '',
    imageUrl: '',
  });

  useEffect(() => {
    if (address) {
      loadNFT();
    }
  }, [address]);

  const loadNFT = async () => {
    try {
      const data = await nftService.getNFTMetadata(address!);
      setNft(data);
      setFormData({
        name: data.metadata?.name || '',
        description: data.metadata?.description || '',
        imageUrl: data.metadata?.image || '',
      });
    } catch (error) {
      console.error('Error loading NFT:', error);
      alert('Ошибка при загрузке NFT');
    } finally {
      setLoading(false);
    }
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    try {
      await nftService.updateNFT(address!, formData);
      alert('NFT обновлен');
      navigate('/admin/nfts');
    } catch (error: any) {
      console.error('Error updating NFT:', error);
      alert(error.response?.data?.error || 'Ошибка при обновлении NFT');
    } finally {
      setSaving(false);
    }
  };

  if (loading) {
    return <div className="p-6">Загрузка...</div>;
  }

  if (!nft) {
    return <div className="p-6">NFT не найден</div>;
  }

  return (
    <div className="p-6">
      <div className="mb-6">
        <button
          onClick={() => navigate('/admin/nfts')}
          className="text-blue-500 hover:text-blue-700"
        >
          ← Назад к NFT
        </button>
      </div>

      <h1 className="text-3xl font-bold mb-6">Редактировать NFT</h1>

      <div className="bg-white p-6 rounded-lg shadow">
        <form onSubmit={handleSave}>
          <div className="mb-4">
            <label className="block text-sm font-medium mb-2">Адрес NFT</label>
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
            <label className="block text-sm font-medium mb-2">Информация о NFT</label>
            <div className="bg-gray-50 p-4 rounded">
              <p className="text-sm">
                <strong>Индекс:</strong> {nft.index}
              </p>
              <p className="text-sm">
                <strong>Владелец:</strong> {nft.owner || 'Не указан'}
              </p>
              <p className="text-sm">
                <strong>Коллекция:</strong> {nft.collection || 'Не указана'}
              </p>
              <p className="text-sm">
                <strong>Инициализирован:</strong> {nft.initialized ? 'Да' : 'Нет'}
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
              onClick={() => navigate('/admin/nfts')}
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

