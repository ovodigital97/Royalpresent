/**
 * Fragment NFT Parser
 * Парсинг NFT коллекций и цен с Telegram Fragment
 * 
 * Features:
 * - Автоматическое обновление цен
 * - Кэширование данных
 * - Обработка rate limits
 * - Логирование изменений цен
 */

const axios = require('axios');
const { pool } = require('../db');

// Configuration
const FRAGMENT_API_URL = process.env.FRAGMENT_API_URL || 'https://fragment.com';
const UPDATE_INTERVAL = parseInt(process.env.FRAGMENT_UPDATE_INTERVAL || '3600') * 1000; // Default: 1 hour
const TON_TO_STARS_RATE = parseInt(process.env.FRAGMENT_TON_TO_STARS || '1000');

// Cache
let collectionsCache = null;
let lastUpdateTime = null;

/**
 * Парсинг HTML Fragment.com для извлечения NFT данных
 */
async function parseFragmentHTML(html) {
  try {
    console.log('[FRAGMENT] Parsing HTML...');
    
    // Парсим название из span.tm-section-header-domain
    let pageTitle = null;
    const titleMatch = html.match(/<span[^>]*class="[^"]*tm-section-header-domain[^"]*"[^>]*>([^<]+)<\/span>/i);
    if (titleMatch) {
      pageTitle = titleMatch[1].trim();
      console.log(`[FRAGMENT] Page title: ${pageTitle}`);
    }
    
    // Ищем JSON данные в HTML (Fragment часто встраивает данные в <script>)
    const scriptMatch = html.match(/<script[^>]*>[\s\S]*?window\.__PRELOADED_STATE__\s*=\s*({[\s\S]*?});?[\s\S]*?<\/script>/i);
    
    if (scriptMatch && scriptMatch[1]) {
      try {
        const data = JSON.parse(scriptMatch[1]);
        console.log('[FRAGMENT] Found embedded JSON data in HTML');
        
        // Обрабатываем структуру данных
        if (data.nft && data.nft.collections) {
          return data.nft.collections;
        }
        if (data.collections) {
          return data.collections;
        }
      } catch (e) {
        console.log('[FRAGMENT] Failed to parse embedded JSON:', e.message);
      }
    }
    
    // Если JSON не найден, парсим HTML напрямую
    console.log('[FRAGMENT] Parsing HTML structure...');
    const collections = [];
    
    // Более гибкие паттерны для извлечения данных
    // Ищем все ссылки вида /number/, /username/, /gift/
    const linkPattern = /href="\/([^"]+)"/gi;
    
    // Паттерны для изображений
    const imagePatterns = [
      /<img[^>]*src="([^"]*(?:gift|img|static)[^"]*)"[^>]*>/gi,  // Изображения gifts
      /<img[^>]*src="(https?:\/\/[^"]+)"[^>]*>/gi,  // Абсолютные URLs
      /<div[^>]*class="[^"]*tm-section-pic[^"]*"[^>]*>[\s\S]*?<img[^>]*src="([^"]+)"[^>]*>/gi  // Изображения в tm-section-pic
    ];
    
    // Паттерны для цен (на основе реальной структуры Fragment.com)
    // Цены находятся в: <div class="table-cell-value tm-value icon-before icon-ton">48,000</div>
    const pricePatterns = [
      /<div[^>]*class="[^"]*table-cell-value[^"]*tm-value[^"]*icon-ton[^"]*"[^>]*>\s*([\d,]+(?:\.\d+)?)\s*<\/div>/gi,  // Основной паттерн
      /<div[^>]*class="[^"]*table-cell-value[^"]*"[^>]*>\s*([\d,]+(?:\.\d+)?)\s*<\/div>/gi,  // Упрощённый
      /<i[^>]*>([\d,]+(?:\.\d+)?)<\/i>/gi,  // Запасной: цены в <i> тегах
      /([\d,]+(?:\.\d+)?)\s*(?:TON|₮)/gi  // Запасной: с текстом TON
    ];
    
    // Собираем все ссылки по типам
    const itemsByType = {
      number: [],
      username: [],
      anonymous: [],
      gifts: []  // Добавили gifts (Berry Box, Ice Heart и т.д.)
    };
    
    let match;
    let allLinks = [];
    
    // Находим все ссылки
    while ((match = linkPattern.exec(html)) !== null) {
      const link = match[1];
      if (link.startsWith('number/') || link.startsWith('username/') || 
          link.startsWith('anonymous/') || link.startsWith('gift/')) {
        allLinks.push(link);
      }
    }
    
    console.log(`[FRAGMENT] Found ${allLinks.length} total links in HTML`);
    
    // Находим все изображения
    let allImages = [];
    imagePatterns.forEach(pattern => {
      let m;
      while ((m = pattern.exec(html)) !== null) {
        const imgUrl = m[1];
        if (imgUrl && !imgUrl.includes('data:image')) {
          // Конвертируем относительные URL в абсолютные
          const fullUrl = imgUrl.startsWith('http') ? imgUrl : `${FRAGMENT_API_URL}${imgUrl}`;
          allImages.push(fullUrl);
        }
      }
    });
    
    // Убираем дубликаты
    allImages = [...new Set(allImages)];
    console.log(`[FRAGMENT] Found ${allImages.length} images in HTML`);
    
    // Находим все цены используя все паттерны
    let allPrices = [];
    pricePatterns.forEach(pattern => {
      let m;
      while ((m = pattern.exec(html)) !== null) {
        const priceStr = m[1].replace(/,/g, '');
        const price = parseFloat(priceStr);
        if (!isNaN(price) && price > 0 && price < 100000) { // Фильтр: разумные цены
          allPrices.push(price);
        }
      }
    });
    
    // Убираем дубликаты
    allPrices = [...new Set(allPrices)];
    
    console.log(`[FRAGMENT] Found ${allPrices.length} prices in HTML`);
    
    // Группируем ссылки по типам
    allLinks.forEach(link => {
      if (link.startsWith('number/')) {
        itemsByType.number.push(link.replace('number/', ''));
      } else if (link.startsWith('username/')) {
        itemsByType.username.push(link.replace('username/', ''));
      } else if (link.startsWith('anonymous/')) {
        itemsByType.anonymous.push(link.replace('anonymous/', ''));
      } else if (link.startsWith('gift/')) {
        itemsByType.gifts.push(link.replace('gift/', ''));
      }
    });
    
    console.log(`[FRAGMENT] Grouped: ${itemsByType.number.length} numbers, ${itemsByType.username.length} usernames, ${itemsByType.anonymous.length} anonymous, ${itemsByType.gifts.length} gifts`);
    
    // Если нашли хоть что-то, создаём коллекции
    if (itemsByType.number.length > 0) {
      const minPrice = allPrices.length > 0 ? Math.min(...allPrices) : 100;
      collections.push({
        id: 'telegram-numbers',
        name: 'Telegram Numbers',
        description: 'Уникальные номера пользователей Telegram',
        icon_url: 'https://fragment.com/static/numbers-icon.png',
        contract_address: null,
        total_supply: itemsByType.number.length,
        floor_price: minPrice
      });
      console.log(`[FRAGMENT] ✅ Created collection: Telegram Numbers (${itemsByType.number.length} items, floor: ${minPrice} TON)`);
    }
    
    if (itemsByType.username.length > 0) {
      const minPrice = allPrices.length > 0 ? Math.min(...allPrices) : 50;
      collections.push({
        id: 'telegram-usernames',
        name: 'Telegram Usernames',
        description: 'Премиум юзернеймы Telegram',
        icon_url: 'https://fragment.com/static/usernames-icon.png',
        contract_address: null,
        total_supply: itemsByType.username.length,
        floor_price: minPrice
      });
      console.log(`[FRAGMENT] ✅ Created collection: Telegram Usernames (${itemsByType.username.length} items, floor: ${minPrice} TON)`);
    }
    
    if (itemsByType.anonymous.length > 0) {
      const minPrice = allPrices.length > 0 ? Math.min(...allPrices) : 30;
      collections.push({
        id: 'anonymous-numbers',
        name: 'Anonymous Numbers',
        description: 'Анонимные номера для звонков',
        icon_url: 'https://fragment.com/static/anonymous-icon.png',
        contract_address: null,
        total_supply: itemsByType.anonymous.length,
        floor_price: minPrice
      });
      console.log(`[FRAGMENT] ✅ Created collection: Anonymous Numbers (${itemsByType.anonymous.length} items, floor: ${minPrice} TON)`);
    }
    
    if (itemsByType.gifts.length > 0) {
      const minPrice = allPrices.length > 0 ? Math.min(...allPrices) : 100;
      // Используем первое найденное изображение как иконку коллекции
      const iconUrl = allImages.length > 0 ? allImages[0] : 'https://fragment.com/static/gifts-icon.png';
      
      collections.push({
        id: 'telegram-gifts',
        name: 'Telegram Gifts',
        description: 'Коллекционные подарки Telegram (Berry Box, Ice Heart и др.)',
        icon_url: iconUrl,
        contract_address: null,
        total_supply: itemsByType.gifts.length,
        floor_price: minPrice
      });
      console.log(`[FRAGMENT] ✅ Created collection: Telegram Gifts (${itemsByType.gifts.length} items, floor: ${minPrice} TON, icon: ${iconUrl})`);
    }
    
    if (collections.length === 0) {
      console.log('[FRAGMENT] ⚠️  No collections found in HTML');
      console.log('[FRAGMENT] Sample HTML (first 1000 chars):');
      console.log(html.substring(0, 1000));
      return [];
    } else {
      console.log(`[FRAGMENT] ✅ Successfully parsed ${collections.length} collections from HTML`);
    }
    
    return collections;
    
  } catch (error) {
    console.error('[FRAGMENT] Error parsing HTML:', error.message);
    return [];
  }
}

/**
 * Парсинг списка коллекций с Fragment
 */
async function parseCollections() {
  try {
    console.log('[FRAGMENT] ===== PARSING NFT COLLECTIONS START =====');
    console.log('[FRAGMENT] API URL:', FRAGMENT_API_URL);
    
    // API endpoints Fragment (примерные, нужно проверить актуальные)
    const endpoints = [
      '/nft/collections',
      '/api/nft/collections',
      '/auction/data'
    ];
    
    let collectionsData = null;
    
    // Пробуем разные endpoints
    for (const endpoint of endpoints) {
      try {
        console.log(`[FRAGMENT] Trying endpoint: ${FRAGMENT_API_URL}${endpoint}`);
        const response = await axios.get(`${FRAGMENT_API_URL}${endpoint}`, {
          timeout: 10000,
          headers: {
            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
            'Accept': 'application/json'
          }
        });
        
        console.log(`[FRAGMENT] Response status: ${response.status}`);
        
        if (response.data) {
          collectionsData = response.data;
          console.log(`[FRAGMENT] ✅ Found data at ${endpoint}, size: ${JSON.stringify(response.data).length} bytes`);
          break;
        }
      } catch (err) {
        console.log(`[FRAGMENT] ❌ Endpoint ${endpoint} failed: ${err.message}`);
        // Try next endpoint
        continue;
      }
    }
    
    if (!collectionsData) {
      console.warn('[FRAGMENT] ⚠️  Could not fetch collections from any endpoint');
      collectionsData = [];
    }
    
    // Сохраняем в БД
    console.log('[FRAGMENT] Data structure type:', typeof collectionsData);
    console.log('[FRAGMENT] Is array?', Array.isArray(collectionsData));
    
    // Проверяем: если это HTML (string), парсим его
    if (typeof collectionsData === 'string') {
      console.log('[FRAGMENT] ⚠️  Received HTML instead of JSON. Parsing HTML...');
      collectionsData = await parseFragmentHTML(collectionsData);
      console.log('[FRAGMENT] Parsed from HTML:', collectionsData.length, 'collections');
    } else {
      console.log('[FRAGMENT] Data keys:', Object.keys(collectionsData || {}).slice(0, 10));
      console.log('[FRAGMENT] Sample data:', JSON.stringify(collectionsData).substring(0, 500));
    }
    
    const collections = Array.isArray(collectionsData) ? collectionsData : collectionsData.collections || [];
    
    console.log(`[FRAGMENT] Processing ${collections.length} collections...`);
    
    for (let i = 0; i < collections.length; i++) {
      const collection = collections[i];
      console.log(`[FRAGMENT] Upserting collection ${i + 1}/${collections.length}: ${collection.name || collection.id}`);
      try {
        await upsertCollection(collection);
      } catch (err) {
        console.error(`[FRAGMENT] ❌ Failed to upsert collection ${collection.id}:`, err.message);
      }
    }
    
    collectionsCache = collections;
    lastUpdateTime = Date.now();
    
    console.log(`[FRAGMENT] ✅ Updated ${collections.length} collections successfully`);
    console.log('[FRAGMENT] ===== PARSING NFT COLLECTIONS END =====\n');
    return collections;
    
  } catch (error) {
    console.error('[FRAGMENT] ❌ ERROR parsing collections:', error.message);
    console.error('[FRAGMENT] Stack:', error.stack);
    console.log('[FRAGMENT] ===== PARSING NFT COLLECTIONS END (WITH ERROR) =====\n');
    return [];
  }
}

/**
 * Парсинг NFT из конкретной коллекции
 */
async function parseCollectionNFTs(collectionId) {
  try {
    console.log(`[FRAGMENT] Parsing NFTs for collection: ${collectionId}`);
    
    // Запрос к Fragment API
    const response = await axios.get(`${FRAGMENT_API_URL}/nft/${collectionId}`, {
      timeout: 10000,
      headers: {
        'User-Agent': 'Mozilla/5.0',
        'Accept': 'application/json'
      }
    });
    
    const nfts = response.data.items || response.data.nfts || [];
    
    // Сохраняем каждый NFT
    for (const nft of nfts) {
      await upsertNFT(collectionId, nft);
    }
    
    console.log(`[FRAGMENT] Updated ${nfts.length} NFTs for ${collectionId}`);
    return nfts;
    
  } catch (error) {
    console.error(`[FRAGMENT] Error parsing NFTs for ${collectionId}:`, error.message);
    return [];
  }
}

/**
 * Сохранение/обновление коллекции в БД
 */
async function upsertCollection(collectionData) {
  try {
    const {
      id,
      name,
      description,
      contract_address,
      total_supply,
      floor_price,
      icon_url,
      banner_url
    } = collectionData;
    
    const result = await pool.query(
      `INSERT INTO nft_collections 
       (collection_id, name, description, image_url, owner_address, total_nfts, floor_price_ton, metadata)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8)
       ON CONFLICT (collection_id) 
       DO UPDATE SET
         name = EXCLUDED.name,
         description = EXCLUDED.description,
         image_url = EXCLUDED.image_url,
         owner_address = EXCLUDED.owner_address,
         total_nfts = EXCLUDED.total_nfts,
         floor_price_ton = EXCLUDED.floor_price_ton,
         metadata = EXCLUDED.metadata,
         last_updated = CURRENT_TIMESTAMP
       RETURNING id`,
      [
        id, 
        name, 
        description, 
        icon_url, 
        contract_address, 
        total_supply, 
        floor_price, 
        JSON.stringify({ banner_url })
      ]
    );
    
    return result.rows[0];
    
  } catch (error) {
    console.error('[FRAGMENT] Error upserting collection:', error.message);
    throw error;
  }
}

/**
 * Сохранение/обновление NFT в БД
 */
async function upsertNFT(collectionId, nftData) {
  try {
    // Получаем ID коллекции в нашей БД
    const collectionResult = await pool.query(
      'SELECT id FROM nft_collections WHERE collection_id = $1',
      [collectionId]
    );
    
    if (collectionResult.rows.length === 0) {
      console.warn(`[FRAGMENT] Collection not found: ${collectionId}`);
      return null;
    }
    
    const dbCollectionId = collectionResult.rows[0].id;
    
    const {
      id,
      token_id,
      name,
      description,
      image_url,
      rarity,
      price, // В TON
      fragment_url,
      owner_address,
      attributes,
      metadata_url
    } = nftData;
    
    // Проверяем, изменилась ли цена
    const existingNFT = await pool.query(
      'SELECT price_ton FROM nfts WHERE fragment_id = $1',
      [id]
    );
    
    const oldPrice = existingNFT.rows[0]?.price_ton;
    const newPrice = parseFloat(price);
    
    // Сохраняем NFT
    const result = await pool.query(
      `INSERT INTO nfts 
       (collection_id, token_id, name, description, image_url, rarity, price_ton, fragment_id, fragment_url, owner_address, attributes, metadata_url)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12)
       ON CONFLICT (fragment_id)
       DO UPDATE SET
         name = EXCLUDED.name,
         description = EXCLUDED.description,
         image_url = EXCLUDED.image_url,
         rarity = EXCLUDED.rarity,
         price_ton = EXCLUDED.price_ton,
         owner_address = EXCLUDED.owner_address,
         attributes = EXCLUDED.attributes,
         updated_at = NOW()
       RETURNING id, price_stars`,
      [dbCollectionId, token_id, name, description, image_url, rarity, newPrice, id, fragment_url, owner_address, JSON.stringify(attributes), metadata_url]
    );
    
    const nftId = result.rows[0].id;
    const priceStars = result.rows[0].price_stars;
    
    // Логируем изменение цены
    if (oldPrice && oldPrice !== newPrice) {
      await pool.query(
        'INSERT INTO nft_price_history (nft_id, price_ton, price_stars) VALUES ($1, $2, $3)',
        [nftId, newPrice, priceStars]
      );
      
      console.log(`[FRAGMENT] Price changed for ${name}: ${oldPrice} → ${newPrice} TON`);
    }
    
    return result.rows[0];
    
  } catch (error) {
    console.error('[FRAGMENT] Error upserting NFT:', error.message);
    throw error;
  }
}


/**
 * Получить коллекции (из кэша или БД)
 */
async function getCollections(forceUpdate = false) {
  try {
    // Проверяем кэш
    if (!forceUpdate && collectionsCache && lastUpdateTime && (Date.now() - lastUpdateTime < UPDATE_INTERVAL)) {
      return collectionsCache;
    }
    
    // Обновляем из Fragment
    if (forceUpdate || !collectionsCache) {
      return await parseCollections();
    }
    
    // Берём из БД
    const result = await pool.query(
      'SELECT * FROM nft_collections WHERE is_active = true ORDER BY name'
    );
    
    return result.rows;
    
  } catch (error) {
    console.error('[FRAGMENT] Error getting collections:', error.message);
    return [];
  }
}

/**
 * Получить NFT из коллекции
 */
async function getNFTsByCollection(collectionId, options = {}) {
  try {
    const {
      limit = 50,
      offset = 0,
      sortBy = 'price_ton',
      sortOrder = 'ASC',
      rarity,
      maxPrice
    } = options;
    
    let query = `
      SELECT n.*, c.name as collection_name
      FROM nfts n
      JOIN nft_collections c ON n.collection_id = c.id
      WHERE c.collection_id = $1 AND n.is_listed = true
    `;
    
    const params = [collectionId];
    let paramIndex = 2;
    
    if (rarity) {
      query += ` AND n.rarity = $${paramIndex}`;
      params.push(rarity);
      paramIndex++;
    }
    
    if (maxPrice) {
      query += ` AND n.price_stars <= $${paramIndex}`;
      params.push(maxPrice);
      paramIndex++;
    }
    
    query += ` ORDER BY n.${sortBy} ${sortOrder}`;
    query += ` LIMIT $${paramIndex} OFFSET $${paramIndex + 1}`;
    params.push(limit, offset);
    
    const result = await pool.query(query, params);
    return result.rows;
    
  } catch (error) {
    console.error('[FRAGMENT] Error getting NFTs:', error.message);
    return [];
  }
}

/**
 * Автоматическое обновление (запускается в фоне)
 */
async function startAutoUpdate() {
  console.log('[FRAGMENT] Starting auto-update service...');
  
  // Первое обновление
  await parseCollections();
  
  // Периодическое обновление
  setInterval(async () => {
    try {
      console.log('[FRAGMENT] Running scheduled update...');
      await parseCollections();
      
      // Обновляем NFT для каждой коллекции
      const collections = await getCollections();
      for (const collection of collections) {
        if (collection.collection_id) {
          await parseCollectionNFTs(collection.collection_id);
          // Задержка между коллекциями (rate limiting)
          await new Promise(resolve => setTimeout(resolve, 5000));
        }
      }
      
      console.log('[FRAGMENT] Scheduled update completed');
    } catch (error) {
      console.error('[FRAGMENT] Error in auto-update:', error.message);
    }
  }, UPDATE_INTERVAL);
}

module.exports = {
  parseCollections,
  parseCollectionNFTs,
  getCollections,
  getNFTsByCollection,
  startAutoUpdate,
  upsertCollection,
  upsertNFT
};

