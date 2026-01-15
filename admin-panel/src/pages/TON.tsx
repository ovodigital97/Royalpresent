import { useState } from 'react';
import { tonService } from '../services/tonService';

export default function TON() {
  const [address, setAddress] = useState('');
  const [balance, setBalance] = useState<any>(null);
  const [loading, setLoading] = useState(false);
  const [sendForm, setSendForm] = useState({
    toAddress: '',
    amount: '',
    comment: '',
  });
  const [sending, setSending] = useState(false);

  const handleCheckBalance = async () => {
    if (!address.trim()) {
      alert('Введите адрес кошелька');
      return;
    }

    setLoading(true);
    try {
      const isValid = await tonService.validateAddress(address);
      if (!isValid.isValid) {
        alert('Неверный адрес TON');
        return;
      }

      const data = await tonService.getBalance(address);
      setBalance(data);
    } catch (error: any) {
      console.error('Error checking balance:', error);
      alert(error.response?.data?.error || 'Ошибка при проверке баланса');
    } finally {
      setLoading(false);
    }
  };

  const handleSend = async (e: React.FormEvent) => {
    e.preventDefault();
    setSending(true);
    try {
      const result = await tonService.sendTon(
        sendForm.toAddress,
        sendForm.amount,
        sendForm.comment
      );
      alert(`Транзакция отправлена! Seqno: ${result.transaction.seqno}`);
      setSendForm({ toAddress: '', amount: '', comment: '' });
    } catch (error: any) {
      console.error('Error sending TON:', error);
      alert(error.response?.data?.error || 'Ошибка при отправке TON');
    } finally {
      setSending(false);
    }
  };

  return (
    <div className="p-6">
      <h1 className="text-3xl font-bold mb-6">TON Управление</h1>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        {/* Проверка баланса */}
        <div className="bg-white p-6 rounded-lg shadow">
          <h2 className="text-xl font-semibold mb-4">Проверка баланса</h2>
          <div className="mb-4">
            <input
              type="text"
              value={address}
              onChange={(e) => setAddress(e.target.value)}
              placeholder="Введите адрес кошелька"
              className="w-full px-3 py-2 border rounded mb-2"
            />
            <button
              onClick={handleCheckBalance}
              disabled={loading}
              className="w-full px-4 py-2 bg-blue-500 text-white rounded hover:bg-blue-600 disabled:opacity-50"
            >
              {loading ? 'Проверка...' : 'Проверить баланс'}
            </button>
          </div>

          {balance && (
            <div className="bg-gray-50 p-4 rounded">
              <p className="text-sm mb-2">
                <strong>Адрес:</strong> {balance.address}
              </p>
              <p className="text-lg font-semibold">
                <strong>Баланс:</strong> {balance.balance.ton} TON
              </p>
              <p className="text-sm text-gray-600">
                ({balance.balance.nano} nanoTON)
              </p>
            </div>
          )}
        </div>

        {/* Отправка TON */}
        <div className="bg-white p-6 rounded-lg shadow">
          <h2 className="text-xl font-semibold mb-4">Отправить TON</h2>
          <form onSubmit={handleSend}>
            <div className="mb-4">
              <label className="block text-sm font-medium mb-2">Адрес получателя</label>
              <input
                type="text"
                value={sendForm.toAddress}
                onChange={(e) => setSendForm({ ...sendForm, toAddress: e.target.value })}
                className="w-full px-3 py-2 border rounded"
                required
              />
            </div>
            <div className="mb-4">
              <label className="block text-sm font-medium mb-2">Сумма (TON)</label>
              <input
                type="number"
                step="0.000000001"
                value={sendForm.amount}
                onChange={(e) => setSendForm({ ...sendForm, amount: e.target.value })}
                className="w-full px-3 py-2 border rounded"
                required
              />
            </div>
            <div className="mb-4">
              <label className="block text-sm font-medium mb-2">Комментарий (опционально)</label>
              <input
                type="text"
                value={sendForm.comment}
                onChange={(e) => setSendForm({ ...sendForm, comment: e.target.value })}
                className="w-full px-3 py-2 border rounded"
              />
            </div>
            <button
              type="submit"
              disabled={sending}
              className="w-full px-4 py-2 bg-green-500 text-white rounded hover:bg-green-600 disabled:opacity-50"
            >
              {sending ? 'Отправка...' : 'Отправить TON'}
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}

