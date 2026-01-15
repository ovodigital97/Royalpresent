import { useEffect, useState } from 'react';
import { tonService } from '../services/tonService';
import api from '../services/api';

interface TONSettings {
  id?: number;
  network: string;
  apiKey: string;
  walletAddress: string;
  isActive: boolean;
  hasMnemonic: boolean;
  createdAt?: string;
  updatedAt?: string;
}

export default function TONSettings() {
  const [settings, setSettings] = useState<TONSettings>({
    network: 'mainnet',
    apiKey: '',
    walletAddress: '',
    isActive: false,
    hasMnemonic: false,
  });
  const [walletMnemonic, setWalletMnemonic] = useState('');
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [testing, setTesting] = useState(false);
  const [testResult, setTestResult] = useState<any>(null);
  const [showMnemonic, setShowMnemonic] = useState(false);

  useEffect(() => {
    loadSettings();
  }, []);

  const loadSettings = async () => {
    try {
      const response = await api.get('/ton/settings');
      setSettings(response.data);
    } catch (error: any) {
      if (error.response?.status !== 404) {
        console.error('Error loading settings:', error);
        alert('Ошибка при загрузке настроек');
      }
    } finally {
      setLoading(false);
    }
  };

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setTestResult(null);

    try {
      const data: any = {
        network: settings.network,
        apiKey: settings.apiKey,
        walletAddress: settings.walletAddress,
      };

      if (walletMnemonic.trim()) {
        data.walletMnemonic = walletMnemonic.trim();
      }

      const response = await api.post('/ton/settings', data);
      setSettings(response.data.settings);
      setWalletMnemonic(''); // Очищаем поле после сохранения
      alert('Настройки сохранены успешно');
    } catch (error: any) {
      console.error('Error saving settings:', error);
      alert(error.response?.data?.error || 'Ошибка при сохранении настроек');
    } finally {
      setSaving(false);
    }
  };

  const handleTest = async () => {
    setTesting(true);
    setTestResult(null);

    try {
      const response = await api.post('/ton/settings/test');
      setTestResult({
        success: true,
        message: response.data.message,
        info: response.data.info,
      });
    } catch (error: any) {
      setTestResult({
        success: false,
        error: error.response?.data?.error || 'Ошибка при тестировании настроек',
        details: error.response?.data?.details,
      });
    } finally {
      setTesting(false);
    }
  };

  const handleDelete = async () => {
    if (!confirm('Вы уверены, что хотите удалить настройки TON кошелька?')) {
      return;
    }

    try {
      await api.delete('/ton/settings');
      setSettings({
        network: 'mainnet',
        apiKey: '',
        walletAddress: '',
        isActive: false,
        hasMnemonic: false,
      });
      setWalletMnemonic('');
      setTestResult(null);
      alert('Настройки удалены');
    } catch (error: any) {
      console.error('Error deleting settings:', error);
      alert(error.response?.data?.error || 'Ошибка при удалении настроек');
    }
  };

  if (loading) {
    return <div className="p-6">Загрузка...</div>;
  }

  return (
    <div className="p-6">
      <h1 className="text-3xl font-bold mb-6">Настройки TON кошелька</h1>

      <div className="bg-white p-6 rounded-lg shadow mb-6">
        <form onSubmit={handleSave}>
          <div className="mb-4">
            <label className="block text-sm font-medium mb-2">Сеть</label>
            <select
              value={settings.network}
              onChange={(e) => setSettings({ ...settings, network: e.target.value })}
              className="w-full px-3 py-2 border rounded"
              required
            >
              <option value="mainnet">Mainnet</option>
              <option value="testnet">Testnet</option>
            </select>
          </div>

          <div className="mb-4">
            <label className="block text-sm font-medium mb-2">API Key (опционально)</label>
            <input
              type="text"
              value={settings.apiKey}
              onChange={(e) => setSettings({ ...settings, apiKey: e.target.value })}
              className="w-full px-3 py-2 border rounded"
              placeholder="Ваш API ключ от TON Center"
            />
            <p className="text-xs text-gray-500 mt-1">
              Получите API ключ на{' '}
              <a
                href="https://toncenter.com"
                target="_blank"
                rel="noopener noreferrer"
                className="text-blue-500 hover:underline"
              >
                toncenter.com
              </a>
            </p>
          </div>

          <div className="mb-4">
            <label className="block text-sm font-medium mb-2">
              Мнемоника кошелька (24 слова)
            </label>
            <div className="relative">
              <textarea
                value={walletMnemonic}
                onChange={(e) => setWalletMnemonic(e.target.value)}
                className="w-full px-3 py-2 border rounded"
                rows={3}
                placeholder="word1 word2 word3 ... word24"
                required={!settings.hasMnemonic}
              />
              {settings.hasMnemonic && (
                <div className="mt-2 text-sm text-gray-600">
                  Мнемоника уже сохранена. Введите новую для обновления.
                </div>
              )}
            </div>
            <p className="text-xs text-gray-500 mt-1">
              ⚠️ Мнемоника будет зашифрована и сохранена в базе данных
            </p>
          </div>

          <div className="mb-4">
            <label className="block text-sm font-medium mb-2">Адрес кошелька (опционально)</label>
            <input
              type="text"
              value={settings.walletAddress}
              onChange={(e) => setSettings({ ...settings, walletAddress: e.target.value })}
              className="w-full px-3 py-2 border rounded"
              placeholder="EQAbc123..."
            />
            <p className="text-xs text-gray-500 mt-1">
              Адрес будет автоматически определен из мнемоники, если не указан
            </p>
          </div>

          {settings.hasMnemonic && (
            <div className="mb-4 p-3 bg-green-50 rounded">
              <p className="text-sm text-green-700">
                ✓ Мнемоника сохранена и зашифрована
              </p>
            </div>
          )}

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
              onClick={handleTest}
              disabled={testing || !settings.hasMnemonic}
              className="px-4 py-2 bg-green-500 text-white rounded hover:bg-green-600 disabled:opacity-50"
            >
              {testing ? 'Тестирование...' : 'Протестировать'}
            </button>
            {settings.id && (
              <button
                type="button"
                onClick={handleDelete}
                className="px-4 py-2 bg-red-500 text-white rounded hover:bg-red-600"
              >
                Удалить
              </button>
            )}
          </div>
        </form>
      </div>

      {testResult && (
        <div
          className={`p-6 rounded-lg shadow ${
            testResult.success ? 'bg-green-50' : 'bg-red-50'
          }`}
        >
          <h2 className="text-xl font-semibold mb-2">
            {testResult.success ? '✓ Тест пройден' : '✗ Ошибка теста'}
          </h2>
          {testResult.success ? (
            <div>
              <p className="text-green-700 mb-2">{testResult.message}</p>
              {testResult.info && (
                <div className="mt-4">
                  <p className="text-sm font-medium">Информация о кошельке:</p>
                  <ul className="text-sm text-gray-700 mt-2 space-y-1">
                    <li>Сеть: {testResult.info.network}</li>
                    <li>Кошелек инициализирован: {testResult.info.walletInitialized ? 'Да' : 'Нет'}</li>
                    {testResult.info.walletAddress && (
                      <li>Адрес: {testResult.info.walletAddress}</li>
                    )}
                  </ul>
                </div>
              )}
            </div>
          ) : (
            <div>
              <p className="text-red-700 mb-2">{testResult.error}</p>
              {testResult.details && (
                <p className="text-sm text-red-600 mt-2">{testResult.details}</p>
              )}
            </div>
          )}
        </div>
      )}

      <div className="bg-white p-6 rounded-lg shadow mt-6">
        <h2 className="text-xl font-semibold mb-4">Информация</h2>
        <div className="space-y-2 text-sm">
          <p>
            <strong>Статус:</strong>{' '}
            {settings.isActive ? (
              <span className="text-green-600">Активен</span>
            ) : (
              <span className="text-gray-600">Не активен</span>
            )}
          </p>
          {settings.createdAt && (
            <p>
              <strong>Создано:</strong> {new Date(settings.createdAt).toLocaleString()}
            </p>
          )}
          {settings.updatedAt && (
            <p>
              <strong>Обновлено:</strong> {new Date(settings.updatedAt).toLocaleString()}
            </p>
          )}
        </div>
      </div>
    </div>
  );
}

