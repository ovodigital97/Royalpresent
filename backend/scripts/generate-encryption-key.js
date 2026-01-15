/**
 * Скрипт для генерации ключа шифрования
 * Использование: node scripts/generate-encryption-key.js
 */

const crypto = require('crypto');

const key = crypto.randomBytes(32).toString('hex');

console.log('Сгенерированный ключ шифрования:');
console.log(key);
console.log('\nДобавьте его в .env файл:');
console.log(`ENCRYPTION_KEY=${key}`);

