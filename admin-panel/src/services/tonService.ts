/**
 * TON Service
 * Сервис для работы с TON блокчейном
 */

import api from './api';

export interface TonBalance {
  nano: string;
  ton: string;
}

export interface TonInfo {
  network: string;
  walletInitialized: boolean;
  walletAddress: string | null;
}

export const tonService = {
  /**
   * Получить баланс кошелька
   */
  async getBalance(address: string): Promise<{ address: string; balance: TonBalance }> {
    const response = await api.get(`/ton/balance/${address}`);
    return response.data;
  },

  /**
   * Отправить TON
   */
  async sendTon(toAddress: string, amount: string, comment?: string) {
    const response = await api.post('/ton/send', {
      toAddress,
      amount,
      comment,
    });
    return response.data;
  },

  /**
   * Проверить валидность адреса
   */
  async validateAddress(address: string) {
    const response = await api.post('/ton/validate-address', { address });
    return response.data;
  },

  /**
   * Получить информацию о TON сервисе
   */
  async getInfo(): Promise<TonInfo> {
    const response = await api.get('/ton/info');
    return response.data;
  },
};

