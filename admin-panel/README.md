# Admin Panel

Админ-панель для управления CasMiniApp с поддержкой TON и NFT.

## Возможности

- 📊 **Dashboard** - обзор системы и статистика
- 🖼️ **NFT Коллекции** - управление NFT коллекциями
- 💎 **NFT Токены** - просмотр и редактирование NFT
- 💰 **TON Управление** - работа с TON блокчейном

## Установка

```bash
npm install
```

## Разработка

```bash
npm run dev
```

Приложение будет доступно по адресу `http://localhost:5173`

## Сборка

```bash
npm run build
```

## Структура проекта

```
src/
├── components/     # Переиспользуемые компоненты
├── pages/          # Страницы приложения
├── services/       # API сервисы
├── types/          # TypeScript типы
└── App.tsx         # Главный компонент
```

## API Endpoints

Админ-панель использует следующие API endpoints:

### TON API
- `GET /api/ton/balance/:address` - баланс кошелька
- `POST /api/ton/send` - отправка TON
- `POST /api/ton/validate-address` - проверка адреса
- `GET /api/ton/info` - информация о TON сервисе

### NFT API
- `GET /api/nft/:address` - информация о NFT
- `GET /api/nft/:address/metadata` - метаданные NFT
- `GET /api/nft/collection/:address` - информация о коллекции
- `POST /api/nft/collection/create` - создание коллекции
- `POST /api/nft/:address/check-ownership` - проверка владения

## Переменные окружения

Создайте файл `.env`:

```env
VITE_API_URL=http://localhost:3000/api
```

## Авторизация

Для доступа к защищенным endpoints требуется JWT токен, который должен быть сохранен в `localStorage` под ключом `auth_token`.
