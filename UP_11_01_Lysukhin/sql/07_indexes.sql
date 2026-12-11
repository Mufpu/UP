
\echo 'Создание дополнительных индексов...'
CREATE INDEX IF NOT EXISTS idx_orders_received_at
    ON sc.orders (received_at);
CREATE INDEX IF NOT EXISTS idx_services_active
    ON sc.services (is_active)
    WHERE is_active = TRUE;
CREATE INDEX IF NOT EXISTS idx_orders_status_planned
    ON sc.orders (status, planned_complete_at);
\echo 'Дополнительные индексы созданы.'
\echo ''
\echo '=== Все индексы схемы sc ==='
SELECT
    schemaname AS schema,
    tablename  AS table,
    indexname  AS index,
    indexdef   AS definition
FROM pg_indexes
WHERE schemaname = 'sc'
ORDER BY tablename, indexname;
