// Пример файла для запуска сервера
// Переименуйте этот файл в index.js и настройте под ваши нужды

require('dotenv').config();
const express = require('express');
const cors = require('cors');
const { pool } = require('./db');

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
// Разрешаем запросы с обоих портов (443 и 8443)
const allowedOrigins = [
  'https://rich-bot.ru',
  'https://rich-bot.ru:8443',
  'http://localhost:5173',
  'http://localhost:3000'
];

app.use(cors({
  origin: (origin, callback) => {
    // Разрешаем запросы без origin (например, из Postman) или из списка
    if (!origin || allowedOrigins.includes(origin)) {
      callback(null, true);
    } else {
      callback(null, true); // Для development разрешаем все
    }
  },
  credentials: true
}));
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Проверка подключения к БД
pool.query('SELECT NOW()', (err, res) => {
  if (err) {
    console.error('Ошибка подключения к базе данных:', err);
  } else {
    console.log('Подключение к базе данных установлено:', res.rows[0].now);
  }
});

// Базовые маршруты
app.get('/api/health', (req, res) => {
  res.json({ status: 'ok', timestamp: new Date().toISOString() });
});

// Маршруты авторизации
app.use('/api/auth', require('./routes/auth'));

// Настройки приложения (ВРЕМЕННО ОТКЛЮЧЕНО - файл не существует)
// app.use('/api/settings', require('./routes/settings'));

// Платежи
app.use('/api/payment', require('./routes/payment'));

// Инвентарь пользователя
app.use('/api/inventory', require('./routes/inventory'));

// TON и NFT маршруты (ВРЕМЕННО ОТКЛЮЧЕНО - файлы не существуют)
// app.use('/api/ton', require('./routes/ton'));
// app.use('/api/ton/settings', require('./routes/tonSettings'));
// app.use('/api/nft', require('./routes/nft'));

// NFT Fragment (ОТКЛЮЧЕНО - изображения загружаются админом вручную)
// app.use('/api/nft-fragment', require('./routes/nftFragment'));

// Игры (слоты, рулетки)
app.use('/api/games', require('./routes/games'));

// Live-лента выигрышей
app.use('/api/live', require('./routes/live'));

// Статистика пользователя
app.use('/api/stats', require('./routes/stats'));

// Реферальная система
app.use('/api/referrals', require('./routes/referrals'));

// Обработка ошибок
app.use((err, req, res, next) => {
  console.error(err.stack);
  res.status(500).json({ error: 'Что-то пошло не так!' });
});

// Запуск сервера
app.listen(PORT, async () => {
  console.log(`Сервер запущен на порту ${PORT}`);
  console.log(`Окружение: ${process.env.NODE_ENV || 'development'}`);
  
  // Проверка структуры БД
  try {
    const res = await pool.query(`
      SELECT column_name, data_type 
      FROM information_schema.columns 
      WHERE table_name = 'user_prizes'
    `);
    console.log('[DB] Колонки в user_prizes:', res.rows.map(r => r.column_name).join(', '));
    const hasImg = res.rows.some(r => r.column_name === 'image_url');
    console.log(`[DB] Поле image_url: ${hasImg ? '✅ НАЙДЕНО' : '❌ ОТСУТСТВУЕТ'}`);

    // Проверка game_history
    const resGh = await pool.query(`
      SELECT column_name 
      FROM information_schema.columns 
      WHERE table_name = 'game_history'
    `);
    console.log('[DB] Колонки в game_history:', resGh.rows.map(r => r.column_name).join(', '));
    const hasUpId = resGh.rows.some(r => r.column_name === 'user_prize_id');
    console.log(`[DB] Поле user_prize_id в game_history: ${hasUpId ? '✅ НАЙДЕНО' : '❌ ОТСУТСТВУЕТ'}`);
  } catch (e) {
    console.error('[DB] Ошибка проверки структуры:', e.message);
  }
});

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('SIGTERM получен, закрытие сервера...');
  pool.end(() => {
    console.log('Подключение к БД закрыто');
    process.exit(0);
  });
});


