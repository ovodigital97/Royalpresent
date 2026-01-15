-- Начальные данные для тестирования
-- Призы для кейсов

-- =======================
-- ПРИЗЫ ДЛЯ PREMIUM КЕЙСОВ
-- =======================
INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Legendary NFT',
    'gem',
    'legendary',
    10000,
    50, -- 0.5%
    'nft'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Premium'
LIMIT 1;

INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Epic Reward',
    'trophy',
    'epic',
    5000,
    200, -- 2%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Premium'
LIMIT 1;

INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Rare Item',
    'star',
    'rare',
    2000,
    1000, -- 10%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Premium'
LIMIT 1;

INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Common Stars',
    'coins',
    'common',
    500,
    8750, -- 87.5%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Premium'
LIMIT 1;

-- =======================
-- ПРИЗЫ ДЛЯ NORMIS КЕЙСОВ
-- =======================
INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Epic Prize',
    'gift',
    'epic',
    3000,
    100, -- 1%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Normis'
LIMIT 1;

INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Rare Stars',
    'sparkles',
    'rare',
    1500,
    500, -- 5%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Normis'
LIMIT 1;

INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Common Stars',
    'coins',
    'common',
    300,
    9400, -- 94%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Normis'
LIMIT 1;

-- =======================
-- ПРИЗЫ ДЛЯ СРЕДНИХ КЕЙСОВ
-- =======================
INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Rare Bonus',
    'zap',
    'rare',
    1000,
    300, -- 3%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Средний'
LIMIT 1;

INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Common Stars',
    'coins',
    'common',
    200,
    9700, -- 97%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Средний'
LIMIT 1;

-- =======================
-- ПРИЗЫ ДЛЯ БЕСПЛАТНЫХ КЕЙСОВ
-- =======================
INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Rare Stars',
    'star',
    'rare',
    500,
    100, -- 1%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Бесплатный'
LIMIT 1;

INSERT INTO prizes (case_id, name, icon, rarity, value, drop_rate, prize_type) 
SELECT 
    c.id,
    'Common Stars',
    'coins',
    'common',
    50,
    9900, -- 99%
    'stars'
FROM cases c
JOIN case_categories cc ON c.category_id = cc.id
WHERE cc.name = 'Бесплатный'
LIMIT 1;

-- =======================
-- НАЧАЛЬНЫЕ ЗАДАНИЯ
-- =======================
INSERT INTO tasks (title, description, reward, reward_type, icon, action_type, sort_order) VALUES
('Подписаться на канал', 'Подпишитесь на наш Telegram канал', 100, 'stars', 'bell', 'subscribe_channel', 1),
('Пригласить друга', 'Пригласите друга по реферальной ссылке', 200, 'stars', 'users', 'invite_friends', 2),
('Ежедневный вход', 'Заходите в приложение каждый день', 50, 'tickets', 'calendar', 'daily_login', 3),
('Открыть 5 кейсов', 'Откройте любые 5 кейсов', 500, 'stars', 'package', 'open_cases', 4),
('Пригласить 5 друзей', 'Пригласите 5 друзей', 1000, 'stars', 'user-plus', 'invite_friends', 5)
ON CONFLICT DO NOTHING;

