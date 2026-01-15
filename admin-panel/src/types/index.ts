/**
 * Общие типы для админ-панели
 */

export interface User {
  id: number;
  email: string;
  name: string;
  role: string;
}

export interface ApiError {
  error: string;
  message?: string;
}

