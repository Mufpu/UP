
\echo '=========================================================='
\echo 'D01: Создание заказа и позиций в одной транзакции (COMMIT)'
\echo '=========================================================='
BEGIN;

INSERT INTO sc.orders (device_id, employee_id, received_at, planned_complete_at, status, problem_desc)
VALUES (1, 2, now(), (CURRENT_DATE + INTERVAL '5 days')::date, 'received', 'D01: тестовый заказ в транзакции.')
RETURNING order_id AS new_order_id;
\gset

INSERT INTO sc.order_items (order_id, service_id, quantity, unit_price)
VALUES
    (:new_order_id, 1, 1, (SELECT price FROM sc.services WHERE service_id = 1)),
    (:new_order_id, 4, 1, (SELECT price FROM sc.services WHERE service_id = 4));

COMMIT;

\echo ''
\echo 'Проверка: созданный заказ и его позиции:'
SELECT o.order_id, o.status, o.problem_desc,
       COUNT(oi.order_item_id) AS items,
       SUM(oi.quantity * oi.unit_price) AS total
FROM sc.orders o
JOIN sc.order_items oi ON oi.order_id = o.order_id
WHERE o.order_id = :new_order_id
GROUP BY o.order_id, o.status, o.problem_desc;

\echo ''
\echo '=========================================================='
\echo 'D02: Изменение статуса заказа и завершающих полей'
\echo '=========================================================='

UPDATE sc.orders
SET status       = 'completed',
    completed_at = now()
WHERE order_id = :new_order_id;

\echo 'Проверка: заказ после обновления статуса:'
SELECT order_id, status, received_at, completed_at
FROM sc.orders
WHERE order_id = :new_order_id;

\echo ''
\echo '=========================================================='
\echo 'D03: Удаление тестовой записи со ссылочной целостностью'
\echo '=========================================================='

DELETE FROM sc.order_items WHERE order_id = :new_order_id;
DELETE FROM sc.orders      WHERE order_id = :new_order_id;

\echo 'Проверка: заказ удалён (ожидается 0 строк):'
SELECT count(*) AS remaining FROM sc.orders WHERE order_id = :new_order_id;

\echo ''
\echo '=========================================================='
\echo 'D04: Транзакция с ROLLBACK (исходные данные сохранены)'
\echo '=========================================================='
\echo 'ДО изменения:'
SELECT order_id, status FROM sc.orders
WHERE order_id = (SELECT order_id FROM sc.orders
                  WHERE status IN ('received','in_progress')
                    AND completed_at IS NULL
                  ORDER BY order_id LIMIT 1);

BEGIN;
UPDATE sc.orders
SET status = 'received'
WHERE order_id = (SELECT order_id FROM sc.orders
                  WHERE status IN ('received','in_progress')
                    AND completed_at IS NULL
                  ORDER BY order_id LIMIT 1);
UPDATE sc.orders
SET problem_desc = 'D04: временное изменение в транзакции'
WHERE order_id = (SELECT order_id FROM sc.orders
                  WHERE status IN ('received','in_progress')
                    AND completed_at IS NULL
                  ORDER BY order_id LIMIT 1);
\echo 'ВНУТРИ транзакции (после UPDATE):'
SELECT order_id, status, problem_desc FROM sc.orders
WHERE order_id = (SELECT min(order_id) FROM sc.orders
                  WHERE status IN ('received','in_progress')
                    AND completed_at IS NULL);
ROLLBACK;

\echo 'ПОСЛЕ ROLLBACK (исходные данные сохранены):'
SELECT order_id, status, problem_desc FROM sc.orders
WHERE order_id = (SELECT order_id FROM sc.orders
                  WHERE status IN ('received','in_progress')
                    AND completed_at IS NULL
                  ORDER BY order_id LIMIT 1);

\echo ''
\echo '=========================================================='
\echo 'Все операции D01-D04 выполнены успешно.'
\echo '=========================================================='
