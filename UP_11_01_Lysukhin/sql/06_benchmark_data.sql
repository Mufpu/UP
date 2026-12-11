
\echo 'Начало генерации нагрузочных данных...'
INSERT INTO sc.clients (full_name, phone, email, address, created_at)
SELECT
    'Тестовый Клиент ' || gs || ' Тестович',
    '+7 999 ' || lpad((gs % 1000)::text, 3, '0') || '-' || lpad(((gs * 7) % 100)::text, 2, '0') || '-' || lpad(((gs * 13) % 100)::text, 2, '0'),
    'testclient' || gs || '@example.com',
    'г. Сургут, ул. Тестовая, д. ' || gs,
    now() - (gs || ' days')::interval
FROM generate_series(1, 100) AS gs;

\echo 'Добавлено дополнительных клиентов: 100'
INSERT INTO sc.devices (client_id, device_type, brand, model, serial_number, acquired_at)
SELECT
    21 + (gs % 100),
    (ARRAY['смартфон','ноутбук','планшет','моноблок','смартфон','смартфон','ноутбук'])[1 + (gs % 7)],
    (ARRAY['Apple','Samsung','Xiaomi','Lenovo','HP','ASUS','Dell','Huawei','Realme','Honor'])[1 + (gs % 10)],
    'Model-' || (gs % 50),
    'SN-BENCH-' || lpad(gs::text, 6, '0'),
    CURRENT_DATE - (gs % 1095)
FROM generate_series(1, 500) AS gs;

\echo 'Добавлено дополнительных устройств: 500'
INSERT INTO sc.orders (device_id, employee_id, received_at, planned_complete_at, completed_at, status, problem_desc)
SELECT
    CASE WHEN gs % 2 = 0 THEN 1 + (gs % 30)
         ELSE 31 + (gs % 500)
    END,
    1 + (gs % 4),
    received_ts,
    received_ts::date + (5 + (gs % 10)),
    CASE WHEN status_val = 'completed'
         THEN received_ts + ((3 + (gs % 10)) || ' days')::interval
         ELSE NULL
    END,
    status_val,
    'Нагрузочный заказ #' || gs
FROM (
    SELECT
        gs,
        now() - ((gs % 730) || ' days')::interval - ((gs % 24) || ' hours')::interval AS received_ts,
        CASE
            WHEN (gs % 10) IN (0,1,2,3,4) THEN 'completed'
            WHEN (gs % 10) IN (5,6)       THEN 'received'
            WHEN (gs % 10) IN (7,8)       THEN 'in_progress'
            ELSE                                'cancelled'
        END AS status_val
    FROM generate_series(1, 10000) AS gs
) t
ORDER BY gs;

\echo 'Добавлено дополнительных заказов: 10 000'
INSERT INTO sc.order_items (order_id, service_id, quantity, unit_price)
SELECT
    o.order_id,
    s.service_id,
    1 + (o.order_id % 3) AS quantity,
    s.price AS unit_price
FROM sc.orders o
CROSS JOIN LATERAL (
    SELECT s.service_id, s.price
    FROM sc.services s
    WHERE s.service_id IN (
        1 + ((o.order_id) % 10),
        1 + ((o.order_id + 4) % 10),
        1 + ((o.order_id + 7) % 10)
    )
) s
WHERE o.order_id > 53
  AND (o.order_id % 4 <> 0 OR s.service_id <= 2);

\echo 'Добавлено позиций заказов для нагрузочных заказов.'
\echo ''
\echo '=== Итоговые объёмы данных ==='
SELECT 'clients'     AS table_name, count(*) FROM sc.clients
UNION ALL SELECT 'devices',     count(*) FROM sc.devices
UNION ALL SELECT 'employees',   count(*) FROM sc.employees
UNION ALL SELECT 'services',    count(*) FROM sc.services
UNION ALL SELECT 'orders',      count(*) FROM sc.orders
UNION ALL SELECT 'order_items', count(*) FROM sc.order_items
ORDER BY table_name;

\echo ''
\echo '=== Распределение заказов по статусам ==='
SELECT status, count(*) FROM sc.orders GROUP BY status ORDER BY status;
