-- Добавление системы управления запасами призов и расширенного функционала админ-панели

-- 1. Добавляем quantity (количество) для призов
ALTER TABLE slot_prizes ADD COLUMN IF NOT EXISTS quantity INTEGER DEFAULT -1;
ALTER TABLE roulette_prizes ADD COLUMN IF NOT EXISTS quantity INTEGER DEFAULT -1;

-- quantity = -1 означает "бесконечно" (не отслеживается)
-- quantity >= 0 означает реальное количество на складе

-- 2. Добавляем min_quantity_alert (порог уведомления о низком остатке)
ALTER TABLE slot_prizes ADD COLUMN IF NOT EXISTS min_quantity_alert INTEGER DEFAULT 5;
ALTER TABLE roulette_prizes ADD COLUMN IF NOT EXISTS min_quantity_alert INTEGER DEFAULT 5;

-- 3. Добавляем created_at и updated_at для всех таблиц игр и призов
ALTER TABLE slot_machines ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE slot_machines ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

ALTER TABLE roulettes ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE roulettes ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

ALTER TABLE slot_prizes ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE slot_prizes ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

ALTER TABLE roulette_prizes ADD COLUMN IF NOT EXISTS created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;
ALTER TABLE roulette_prizes ADD COLUMN IF NOT EXISTS updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP;

-- 4. Таблица истории изменений запасов
CREATE TABLE IF NOT EXISTS prize_inventory_log (
    id SERIAL PRIMARY KEY,
    prize_type VARCHAR(20) NOT NULL, -- 'slot' или 'roulette'
    prize_id INTEGER NOT NULL,
    admin_id BIGINT NOT NULL,
    action VARCHAR(50) NOT NULL, -- 'refill', 'manual_set', 'auto_deduct', 'won'
    old_quantity INTEGER,
    new_quantity INTEGER,
    change_amount INTEGER,
    comment TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Индекс для быстрого поиска истории по призу
CREATE INDEX IF NOT EXISTS idx_prize_inventory_log_prize 
ON prize_inventory_log(prize_type, prize_id);

-- Индекс для истории по админу
CREATE INDEX IF NOT EXISTS idx_prize_inventory_log_admin 
ON prize_inventory_log(admin_id);

-- 5. Таблица заявок на вывод призов
CREATE TABLE IF NOT EXISTS withdrawal_requests (
    id SERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL,
    prize_type VARCHAR(20) NOT NULL,
    prize_id INTEGER NOT NULL,
    prize_name VARCHAR(255) NOT NULL,
    prize_value INTEGER NOT NULL,
    status VARCHAR(20) DEFAULT 'pending', -- 'pending', 'processing', 'completed', 'rejected'
    admin_id BIGINT,
    admin_comment TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    completed_at TIMESTAMP
);

-- Индексы для заявок на вывод
CREATE INDEX IF NOT EXISTS idx_withdrawal_requests_user 
ON withdrawal_requests(user_id);

CREATE INDEX IF NOT EXISTS idx_withdrawal_requests_status 
ON withdrawal_requests(status);

CREATE INDEX IF NOT EXISTS idx_withdrawal_requests_created 
ON withdrawal_requests(created_at DESC);

-- 6. Таблица действий администратора (audit log)
CREATE TABLE IF NOT EXISTS admin_actions_log (
    id SERIAL PRIMARY KEY,
    admin_id BIGINT NOT NULL,
    action_type VARCHAR(50) NOT NULL, -- 'create_slot', 'edit_slot', 'delete_slot', 'ban_user', etc.
    target_type VARCHAR(50), -- 'slot', 'roulette', 'prize', 'user', 'withdrawal'
    target_id INTEGER,
    details JSONB,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Индексы для audit log
CREATE INDEX IF NOT EXISTS idx_admin_actions_log_admin 
ON admin_actions_log(admin_id);

CREATE INDEX IF NOT EXISTS idx_admin_actions_log_type 
ON admin_actions_log(action_type);

CREATE INDEX IF NOT EXISTS idx_admin_actions_log_created 
ON admin_actions_log(created_at DESC);

-- 7. Добавляем поля для управления пользователями
ALTER TABLE users ADD COLUMN IF NOT EXISTS is_banned BOOLEAN DEFAULT FALSE;
ALTER TABLE users ADD COLUMN IF NOT EXISTS ban_reason TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS banned_at TIMESTAMP;
ALTER TABLE users ADD COLUMN IF NOT EXISTS banned_by BIGINT;

-- 8. Таблица настроек системы
CREATE TABLE IF NOT EXISTS system_settings (
    key VARCHAR(100) PRIMARY KEY,
    value TEXT NOT NULL,
    description TEXT,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_by BIGINT
);

-- Вставляем начальные настройки
INSERT INTO system_settings (key, value, description) VALUES
    ('low_stock_alert_enabled', 'true', 'Включить уведомления о низком остатке'),
    ('auto_hide_zero_quantity', 'true', 'Автоматически скрывать призы с нулевым количеством'),
    ('withdrawal_auto_approve_limit', '0', 'Лимит для автоматического одобрения выводов (0 = выключено)')
ON CONFLICT (key) DO NOTHING;

-- 9. Функция для автоматического обновления updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

-- Триггеры для автоматического обновления updated_at
DROP TRIGGER IF EXISTS update_slot_machines_updated_at ON slot_machines;
CREATE TRIGGER update_slot_machines_updated_at BEFORE UPDATE ON slot_machines
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_roulettes_updated_at ON roulettes;
CREATE TRIGGER update_roulettes_updated_at BEFORE UPDATE ON roulettes
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_slot_prizes_updated_at ON slot_prizes;
CREATE TRIGGER update_slot_prizes_updated_at BEFORE UPDATE ON slot_prizes
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_roulette_prizes_updated_at ON roulette_prizes;
CREATE TRIGGER update_roulette_prizes_updated_at BEFORE UPDATE ON roulette_prizes
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

DROP TRIGGER IF EXISTS update_withdrawal_requests_updated_at ON withdrawal_requests;
CREATE TRIGGER update_withdrawal_requests_updated_at BEFORE UPDATE ON withdrawal_requests
    FOR EACH ROW EXECUTE FUNCTION update_updated_at_column();

-- 10. View для быстрой статистики
CREATE OR REPLACE VIEW admin_stats_summary AS
SELECT
    (SELECT COUNT(*) FROM users) as total_users,
    (SELECT COUNT(*) FROM users WHERE created_at > NOW() - INTERVAL '24 hours') as new_users_24h,
    (SELECT COUNT(*) FROM users WHERE created_at > NOW() - INTERVAL '7 days') as new_users_7d,
    (SELECT COUNT(*) FROM slot_machines WHERE is_active = true) as active_slots,
    (SELECT COUNT(*) FROM roulettes WHERE is_active = true) as active_roulettes,
    (SELECT COUNT(*) FROM withdrawal_requests WHERE status = 'pending') as pending_withdrawals,
    (SELECT COUNT(*) FROM withdrawal_requests WHERE status = 'completed') as completed_withdrawals,
    (SELECT SUM(stars) FROM users) as total_stars_in_system,
    (SELECT COUNT(*) FROM users WHERE is_banned = true) as banned_users;

COMMENT ON TABLE prize_inventory_log IS 'История изменений количества призов';
COMMENT ON TABLE withdrawal_requests IS 'Заявки пользователей на вывод призов';
COMMENT ON TABLE admin_actions_log IS 'Журнал действий администраторов';
COMMENT ON TABLE system_settings IS 'Настройки системы';
COMMENT ON VIEW admin_stats_summary IS 'Сводная статистика для админ-панели';

