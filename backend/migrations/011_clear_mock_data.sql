-- Удаление всех mock данных из БД

BEGIN;

-- Удалить все призы
DELETE FROM slot_prizes;
DELETE FROM roulette_prizes;

-- Удалить все слоты
DELETE FROM slot_machines;

-- Удалить все рулетки
DELETE FROM roulettes;

-- Удалить игру "яйца" если есть
-- (предполагаю что она тоже где-то хранится)

-- Сбросить автоинкременты
ALTER SEQUENCE slot_machines_id_seq RESTART WITH 1;
ALTER SEQUENCE slot_prizes_id_seq RESTART WITH 1;
ALTER SEQUENCE roulettes_id_seq RESTART WITH 1;
ALTER SEQUENCE roulette_prizes_id_seq RESTART WITH 1;

COMMIT;

-- Проверка
SELECT 'Слоты:', COUNT(*) FROM slot_machines;
SELECT 'Призы слотов:', COUNT(*) FROM slot_prizes;
SELECT 'Рулетки:', COUNT(*) FROM roulettes;
SELECT 'Призы рулеток:', COUNT(*) FROM roulette_prizes;

