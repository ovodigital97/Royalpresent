/**
 * TON Blockchain Service
 * Сервис для работы с TON блокчейном
 */

const { TonClient, WalletContractV4, internal, fromNano, toNano, Address } = require('@ton/ton');
const { mnemonicToWalletKey } = require('@ton/crypto');

class TonService {
  constructor() {
    this.client = null;
    this.wallet = null;
    this.network = process.env.TON_NETWORK || 'mainnet';
    this.init();
  }

  async init() {
    try {
      // Инициализация TON клиента
      const endpoint = this.network === 'testnet' 
        ? 'https://testnet.toncenter.com/api/v2/jsonRPC'
        : 'https://toncenter.com/api/v2/jsonRPC';

      // Используем TonClient.create для новой версии SDK
      this.client = TonClient.create({
        endpoint,
        apiKey: process.env.TON_API_KEY,
      });

      // Инициализация кошелька (если есть мнемоника)
      if (process.env.TON_WALLET_MNEMONIC) {
        await this.initWallet();
      }

      console.log(`TON Service initialized on ${this.network} network`);
    } catch (error) {
      console.error('Error initializing TON service:', error);
      // Не бросаем ошибку, чтобы приложение могло работать без TON
      console.warn('TON service will work in read-only mode');
    }
  }

  async initWallet() {
    try {
      const mnemonic = process.env.TON_WALLET_MNEMONIC.split(' ');
      const key = await mnemonicToWalletKey(mnemonic);
      
      // Используем Wallet V4
      this.wallet = WalletContractV4.create({ 
        workchain: 0, 
        publicKey: key.publicKey 
      });

      console.log('TON Wallet initialized:', this.wallet.address.toString());
    } catch (error) {
      console.error('Error initializing wallet:', error);
      throw error;
    }
  }

  /**
   * Получить баланс кошелька
   */
  async getBalance(address) {
    try {
      if (!this.client) {
        throw new Error('TON client not initialized');
      }
      
      const addr = typeof address === 'string' ? Address.parse(address) : address;
      const balance = await this.client.getBalance(addr);
      return {
        nano: balance.toString(),
        ton: fromNano(balance),
      };
    } catch (error) {
      console.error('Error getting balance:', error);
      throw error;
    }
  }

  /**
   * Отправить TON
   */
  async sendTon(toAddress, amount, comment = '') {
    try {
      if (!this.wallet) {
        throw new Error('Wallet not initialized. Set TON_WALLET_MNEMONIC in .env');
      }

      if (!this.client) {
        throw new Error('TON client not initialized');
      }

      const toAddr = typeof toAddress === 'string' ? Address.parse(toAddress) : toAddress;
      const walletContract = this.client.open(this.wallet);
      const seqno = await walletContract.getSeqno();

      await walletContract.sendTransfer({
        secretKey: await this.getSecretKey(),
        seqno,
        messages: [
          internal({
            to: toAddr,
            value: toNano(amount),
            body: comment,
            bounce: false,
          }),
        ],
      });

      return { success: true, seqno };
    } catch (error) {
      console.error('Error sending TON:', error);
      throw error;
    }
  }

  /**
   * Получить секретный ключ из мнемоники
   */
  async getSecretKey() {
    if (!process.env.TON_WALLET_MNEMONIC) {
      throw new Error('TON_WALLET_MNEMONIC not set');
    }
    const mnemonic = process.env.TON_WALLET_MNEMONIC.split(' ');
    const key = await mnemonicToWalletKey(mnemonic);
    return key.secretKey;
  }

  /**
   * Получить информацию о транзакции
   */
  async getTransaction(address, lt, hash) {
    try {
      const transactions = await this.client.getTransactions(address, {
        limit: 1,
        lt: lt,
        hash: Buffer.from(hash, 'base64'),
      });
      return transactions[0] || null;
    } catch (error) {
      console.error('Error getting transaction:', error);
      throw error;
    }
  }

  /**
   * Проверить валидность адреса TON
   */
  isValidAddress(address) {
    try {
      // Простая проверка формата адреса TON
      return /^[0-9A-Za-z_-]{48}$/.test(address) || address.startsWith('EQ') || address.startsWith('UQ');
    } catch {
      return false;
    }
  }

  /**
   * Конвертировать адрес в формат пользователя
   */
  formatAddress(address) {
    try {
      return address.toString();
    } catch {
      return address;
    }
  }
}

module.exports = new TonService();

