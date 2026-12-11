
\echo '=========================================================='
\echo 'Q01: Активные заказы за заданный период (WHERE, ORDER BY)'
\echo '=========================================================='
SELECT
    o.order_id,
    o.received_at,
    o.planned_complete_at,
    o.status,
    o.problem_desc
FROM sc.orders o
WHERE o.status IN ('received', 'in_progress')
  AND o.received_at >= '2024-11-01'::timestamptz
  AND o.received_at <  '2024-12-01'::timestamptz
ORDER BY o.received_at DESC;

\echo ''
\echo '=========================================================='
\echo 'Q02: Поиск клиента/устройства по части наименования (ILIKE)'
\echo '=========================================================='
SELECT
    c.client_id,
    c.full_name,
    d.device_id,
    d.device_type,
    d.brand,
    d.model
FROM sc.clients c
JOIN sc.devices d ON d.client_id = c.client_id
WHERE c.full_name ILIKE '%Иван%'
   OR d.model ILIKE '%iphone%'
ORDER BY c.client_id, d.device_id;

\echo ''
\echo '=========================================================='
\echo 'Q03: Заказы с клиентом, устройством и сотрудником (JOIN >=3)'
\echo '=========================================================='
SELECT
    o.order_id,
    o.received_at,
    o.status,
    c.full_name   AS client,
    d.device_type || ' ' || COALESCE(d.brand || ' ', '') || COALESCE(d.model, '') AS device,
    e.full_name   AS employee
FROM sc.orders o
JOIN sc.devices   d ON d.device_id   = o.device_id
JOIN sc.clients   c ON c.client_id   = d.client_id
JOIN sc.employees e ON e.employee_id = o.employee_id
ORDER BY o.order_id
LIMIT 15;

\echo ''
\echo '=========================================================='
\echo 'Q04: Все клиенты, включая без заказов (LEFT JOIN, COUNT, GROUP BY)'
\echo '=========================================================='
SELECT
    c.client_id,
    c.full_name,
    COUNT(o.order_id) AS orders_count
FROM sc.clients c
LEFT JOIN sc.devices d ON d.client_id = c.client_id
LEFT JOIN sc.orders o ON o.device_id = d.device_id
GROUP BY c.client_id, c.full_name
ORDER BY orders_count DESC, c.client_id;

\echo ''
\echo '=========================================================='
\echo 'Q05: Стоимость каждого заказа (SUM, GROUP BY)'
\echo '=========================================================='
SELECT
    o.order_id,
    o.status,
    SUM(oi.quantity * oi.unit_price) AS total_cost
FROM sc.orders o
JOIN sc.order_items oi ON oi.order_id = o.order_id
GROUP BY o.order_id, o.status
ORDER BY total_cost DESC;

\echo ''
\echo '=========================================================='
\echo 'Q06: Сотрудники с >= N завершённых заказов (GROUP BY, HAVING)'
\echo '=========================================================='
SELECT
    e.employee_id,
    e.full_name,
    COUNT(o.order_id) AS completed_orders
FROM sc.employees e
JOIN sc.orders o ON o.employee_id = e.employee_id
WHERE o.status = 'completed'
GROUP BY e.employee_id, e.full_name
HAVING COUNT(o.order_id) >= 5
ORDER BY completed_orders DESC;

\echo ''
\echo '=========================================================='
\echo 'Q07: Заказы дороже средней стоимости (подзапрос/CTE, агрегат)'
\echo '=========================================================='
WITH order_totals AS (
    SELECT
        oi.order_id,
        SUM(oi.quantity * oi.unit_price) AS total_cost
    FROM sc.order_items oi
    GROUP BY oi.order_id
),
avg_cost AS (
    SELECT AVG(total_cost) AS avg_value FROM order_totals
)
SELECT
    ot.order_id,
    ot.total_cost,
    ac.avg_value AS avg_total
FROM order_totals ot
CROSS JOIN avg_cost ac
WHERE ot.total_cost > ac.avg_value
ORDER BY ot.total_cost DESC;

\echo ''
\echo '=========================================================='
\echo 'Q08: Просроченные незавершённые заказы (сравнение дат, фильтр)'
\echo '=========================================================='
SELECT
    o.order_id,
    o.received_at,
    o.planned_complete_at,
    o.status,
    CURRENT_DATE - o.planned_complete_at AS days_overdue
FROM sc.orders o
WHERE o.status IN ('received', 'in_progress')
  AND o.planned_complete_at IS NOT NULL
  AND o.planned_complete_at < CURRENT_DATE
ORDER BY o.planned_complete_at;

\echo ''
\echo '=========================================================='
\echo 'Q09: Наиболее востребованные услуги (JOIN, GROUP BY, ORDER BY, LIMIT)'
\echo '=========================================================='
SELECT
    s.service_id,
    s.name,
    COUNT(oi.order_item_id) AS times_used,
    SUM(oi.quantity)        AS total_qty
FROM sc.services s
JOIN sc.order_items oi ON oi.service_id = s.service_id
GROUP BY s.service_id, s.name
ORDER BY times_used DESC, total_qty DESC
LIMIT 5;

\echo ''
\echo '=========================================================='
\echo 'Q10: Сводка по заказам за месяц (CASE / FILTER, агрегат)'
\echo '=========================================================='
SELECT
    to_char(date_trunc('month', o.received_at), 'YYYY-MM') AS month,
    COUNT(*) FILTER (WHERE o.status = 'received')    AS received_cnt,
    COUNT(*) FILTER (WHERE o.status = 'in_progress') AS in_progress_cnt,
    COUNT(*) FILTER (WHERE o.status = 'completed')   AS completed_cnt,
    COUNT(*) FILTER (WHERE o.status = 'cancelled')   AS cancelled_cnt,
    COALESCE(SUM(oi.quantity * oi.unit_price)
             FILTER (WHERE o.status = 'completed'), 0) AS completed_revenue
FROM sc.orders o
LEFT JOIN sc.order_items oi ON oi.order_id = o.order_id
WHERE o.received_at >= '2024-11-01'::timestamptz
  AND o.received_at <  '2024-12-01'::timestamptz
GROUP BY 1
ORDER BY 1;
