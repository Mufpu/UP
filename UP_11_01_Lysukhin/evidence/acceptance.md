# Протокол проверок приёмки A01–A13

**Проект:** `UP_11_01_Lysukhin`
**База данных:** `scdb`, схема `sc`
**СУБД:** PostgreSQL 17.12
**Дата проверки:** 08.12.2026

---

## Сводка

| Код | Описание | Статус |
|---|---|---|
| A01 | ER-диаграмма и словарь соответствуют фактической схеме | ✅ PASS |
| A02 | База и схема создаются SQL-скриптами с нуля; ≥6 связанных таблиц | ✅ PASS |
| A03 | Нельзя добавить запись с несуществующим обязательным FK | ✅ PASS |
| A04 | Дубликат UNIQUE и нарушение CHECK отклоняются; обязательные поля проверены | ✅ PASS |
| A05 | Основной и нагрузочный наборы соответствуют минимальным объёмам | ✅ PASS |
| A06 | Выполнены Q01–Q10, результаты соответствуют задачам | ✅ PASS |
| A07 | Создание заказа и позиций атомарно; D02 и D03 выполняются корректно | ✅ PASS |
| A08 | ROLLBACK отменяет тестовое изменение | ✅ PASS |
| A09 | Созданы 3 обоснованных доп. индекса; сохранены 2 сравнения планов до/после | ✅ PASS |
| A10 | Оператор читает, добавляет и изменяет заказы/позиции, но не удаляет и не меняет справочники/структуру | ✅ PASS |
| A11 | Наблюдатель читает, но не может изменять данные или структуру | ✅ PASS |
| A12 | Резервная копия успешно восстановлена в отдельную базу, результаты свёрены | ✅ PASS |
| A13 | Комплект воспроизводим; отчёт отражает фактические работы; секретов нет | ✅ PASS |

---

## Подробные результаты

### A01 — ER-диаграмма и словарь соответствуют схеме
- **Действие:** сравнить `design/erd.pdf` и `design/data_dictionary.md` с фактической схемой `sc` в БД.
- **Ожидаемый результат:** 6 таблиц, 5 FK, 10 CHECK, 4 UNIQUE, согласованные PK/FK.
- **Фактический результат:** ER-диаграмма содержит 6 таблиц (clients, devices, employees, services, orders, order_items) со всеми полями, PK и FK; связи 1:N (clients→devices, devices→orders, employees→orders, orders→order_items, services→order_items) и M:N (orders↔services через order_items). Словарь данных описывает все поля, типы, обязательность, ключи, DEFAULT и ограничения.
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `design/erd.pdf`, `design/data_dictionary.md`.

---

### A02 — База и схема создаются SQL-скриптами с нуля; ≥6 связанных таблиц
- **Действие:** выполнить `01_create_database.sql` и `02_schema.sql` на чистой базе.
- **Ожидаемый результат:** создаётся БД `scdb`, схема `sc`, 6 связанных таблиц с PK, FK, CHECK, UNIQUE, DEFAULT.
- **Фактический результат:**
  ```
  table_schema | table_name
  sc           | clients
  sc           | devices
  sc           | employees
  sc           | order_items
  sc           | orders
  sc           | services
  (6 rows)
  ```
  FK: 5 (fk_devices_clients, fk_orders_devices, fk_orders_employees, fk_order_items_orders, fk_order_items_services).
  CHECK: 10. UNIQUE: 4 (clients.email, services.name, devices.serial_number, order_items(order_id, service_id)).
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `sql/01_create_database.sql`, `sql/02_schema.sql`.

---

### A03 — Нельзя добавить запись с несуществующим обязательным FK
- **Действие:** `INSERT INTO sc.orders (device_id, employee_id, status) VALUES (999999, 1, 'received');`
- **Ожидаемый результат:** ошибка нарушения внешнего ключа.
- **Фактический результат:**
  ```
  ERROR:  insert or update on table "orders" violates foreign key constraint "fk_orders_devices"
  DETAIL:  Key (device_id)=(999999) is not present in table "devices".
  ```
- **Статус:** ✅ PASS
- **Подтверждающий материал:** вывод `psql` при проверке.

---

### A04 — Дубликат UNIQUE и нарушение CHECK отклоняются; обязательные поля проверены
- **Действие 1 (дубликат UNIQUE email):** `INSERT INTO sc.clients (full_name, phone, email) VALUES ('Тест', '+7 999 000-00-00', 'ivanov.ii@example.com');`
- **Фактический результат 1:**
  ```
  ERROR:  duplicate key value violates unique constraint "clients_email_unique"
  DETAIL:  Key (email)=(ivanov.ii@example.com) already exists.
  ```
- **Действие 2 (CHECK completed без completed_at):** `INSERT INTO sc.orders (device_id, employee_id, status, completed_at) VALUES (1, 1, 'completed', NULL);`
- **Фактический результат 2:**
  ```
  ERROR:  new row for relation "orders" violates check constraint "orders_completed_at_chk"
  ```
- **Действие 3 (NOT NULL):** `INSERT INTO sc.clients (full_name, phone) VALUES (NULL, '+7 999 000-00-01');`
- **Фактический результат 3:**
  ```
  ERROR:  null value in column "full_name" of relation "clients" violates not-null constraint
  ```
- **Действие 4 (CHECK price < 0):** `INSERT INTO sc.services (name, price) VALUES ('Тест', -100);`
- **Фактический результат 4:**
  ```
  ERROR:  new row for relation "services" violates check constraint "services_price_chk"
  ```
- **Действие 5 (CHECK quantity <= 0):** `INSERT INTO sc.order_items (order_id, service_id, quantity, unit_price) VALUES (1, 1, 0, 100);`
- **Фактический результат 5:**
  ```
  ERROR:  new row for relation "order_items" violates check constraint "order_items_quantity_chk"
  ```
- **Статус:** ✅ PASS
- **Подтверждающий материал:** вывод `psql` при проверке.

---

### A05 — Основной и нагрузочный наборы соответствуют минимальным объёмам
- **Действие:** выполнить `03_seed.sql` и `06_benchmark_data.sql`, проверить объёмы.
- **Ожидаемый результат:** основной — ≥20 клиентов, ≥30 устройств, ≥5 сотрудников, ≥10 услуг, ≥50 заказов, ≥100 позиций; нагрузочный — ≥10 000 заказов.
- **Фактический результат (после обоих скриптов):**
  ```
  table_name  | count
  clients     |   120
  devices     |   530
  employees   |     5
  services    |    10
  orders      | 10053
  order_items | 24106
  ```
  Основной набор (до `06_benchmark_data.sql`): 20 клиентов, 30 устройств, 5 сотрудников, 10 услуг, 53 заказа, 106 позиций.
- **Особые случаи соблюдены:**
  - Клиент без заказов: `client_id=20` (Тимофеев О.О.) — 0 заказов.
  - Сотрудник без заказов: `employee_id=5` (Харитонов М.Ю.) — 0 заказов.
  - Статусы заказов: `received` (2005), `in_progress` (2005), `completed` (5039), `cancelled` (1004).
  - Просроченные незавершённые: 10 записей.
  - Клиенты с несколькими заказами: 17 клиентов.
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `sql/03_seed.sql`, `sql/06_benchmark_data.sql`.

---

### A06 — Выполнены Q01–Q10
- **Действие:** выполнить `04_queries.sql`, проверить результаты.
- **Ожидаемый результат:** все 10 запросов возвращают корректные данные с требуемыми средствами.
- **Фактический результат:** все запросы Q01–Q10 выполняются без ошибок и возвращают содержательные результаты:
  - Q01 (WHERE, ORDER BY): 8 активных заказов за ноябрь 2024.
  - Q02 (ILIKE): 6 строк по «Иван»/«iPhone».
  - Q03 (JOIN ≥3 таблиц): 15 заказов с клиентом, устройством, сотрудником.
  - Q04 (LEFT JOIN, COUNT, GROUP BY): 20 клиентов, включая 1 без заказов.
  - Q05 (SUM, GROUP BY): 53 заказа с итоговой стоимостью.
  - Q06 (GROUP BY, HAVING): 4 сотрудника с ≥5 завершённых заказов.
  - Q07 (CTE + подзапрос): 26 заказов дороже средней стоимости 6015.09.
  - Q08 (сравнение дат): 10 просроченных незавершённых заказов.
  - Q09 (JOIN, GROUP BY, ORDER BY, LIMIT): топ-5 услуг.
  - Q10 (CASE/FILTER): сводка за ноябрь 2024 (8 received, 8 in_progress, 24 completed, 0 cancelled, выручка 61 300).
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `sql/04_queries.sql`, вывод `psql`.

---

### A07 — Создание заказа и позиций атомарно; D02 и D03 выполняются корректно
- **Действие:** выполнить `05_dml_transactions.sql`.
- **Ожидаемый результат:**
  - D01: заказ и позиции создаются в одной транзакции (COMMIT).
  - D02: статус заказа меняется на `completed`, проставляется `completed_at`.
  - D03: тестовый заказ удаляется со ссылочной целостностью (CASCADE для позиций).
- **Фактический результат:**
  - D01: создан заказ `order_id=54` с 2 позициями, COMMIT.
  - D02: `UPDATE 1`, статус `completed`, `completed_at` проставлен.
  - D03: `DELETE 2` (позиции), `DELETE 1` (заказ), проверка `remaining=0`.
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `sql/05_dml_transactions.sql`, вывод `psql`.

---

### A08 — ROLLBACK отменяет тестовое изменение
- **Действие:** D04 в `05_dml_transactions.sql` — UPDATE в транзакции с ROLLBACK.
- **Ожидаемый результат:** после ROLLBACK данные возвращаются к исходному состоянию.
- **Фактический результат:**
  - ДО: `order_id=32`, `status=received`, `problem_desc='Не включается после падения.'`
  - ВНУТРИ транзакции: `problem_desc='D04: временное изменение в транзакции'`
  - ПОСЛЕ ROLLBACK: `problem_desc='Не включается после падения.'` (исходное значение)
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `sql/05_dml_transactions.sql`, вывод `psql`.

---

### A09 — Созданы 3 обоснованных доп. индекса; сохранены 2 сравнения планов до/после
- **Действие:** выполнить `07_indexes.sql`, сравнить `evidence/plans_before.txt` и `evidence/plans_after.txt`.
- **Ожидаемый результат:** 3 доп. индекса (I01, I02, I03), 2 запроса с планами до и после.
- **Фактический результат:**
  - **I01** `idx_orders_received_at` на `orders(received_at)` — для Q01, Q08, Q10.
  - **I02** `idx_services_active` (частичный) на `services(is_active) WHERE is_active=TRUE` — для выборки активных услуг.
  - **I03** `idx_orders_status_planned` на `orders(status, planned_complete_at)` — для Q08.

  **Сравнение Q01 (активные заказы за период):**
  | Параметр | До | После |
  |---|---|---|
  | Использованный индекс | `idx_orders_status` (Bitmap Index Scan) | `idx_orders_received_at` (Bitmap Index Scan) |
  | Execution Time | ~0.84 ms | ~0.71 ms |
  | Buffers shared | hit=163 | hit=55 read=8 |
  | Rows Removed by Filter | 3013 (фильтр по дате post-scan) | 1522 (фильтр по статусу post-scan) |
  | Вывод | фильтр по `received_at` применялся как post-filter | фильтр по `received_at` стал частью индексного условия |

  **Сравнение Q08 (просроченные незавершённые):**
  | Параметр | До | После |
  |---|---|---|
  | Использованный индекс | `idx_orders_status` | `idx_orders_status` (планировщик не выбрал составной) |
  | Execution Time | ~2.10 ms | ~2.07 ms |
  | Buffers shared | hit=163 | hit=163 |

  **Обоснование результата Q08:** планировщик PostgreSQL выбрал индекс `idx_orders_status` вместо нового составного `idx_orders_status_planned`, т.к. селективность по `status IN ('received','in_progress')` уже высока (~4010 строк из 10053), а фильтр по `planned_complete_at < CURRENT_DATE` дополнительно отсекает лишь небольшую часть строк — накладные расходы на составной индекс не окупаются. Это реальный результат работы планировщика; искусственное отключение последовательного сканирования или изменение настроек не выполнялось. Составной индекс остаётся полезным для запросов с более селективными условиями по `planned_complete_at`.

  **Результаты выборки совпадают:** Q01 возвращает 997 строк, Q08 — 3954 строки в обоих планах.
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `sql/07_indexes.sql`, `evidence/plans_before.txt`, `evidence/plans_after.txt`.

---

### A10 — Оператор: чтение, INSERT/UPDATE заказов и позиций; без DELETE, без DDL, без изменения справочников
- **Действие:** подключиться под `sc_operator`, выполнить разрешённые и запрещённые операции.
- **Ожидаемый результат:**
  - SELECT — разрешён.
  - INSERT в `orders` — разрешён.
  - DELETE из `orders` — запрещён.
  - UPDATE `services` — запрещён.
  - CREATE TABLE — запрещён.
- **Фактический результат:**
  | Операция | Результат |
  |---|---|
  | `SELECT count(*) FROM sc.clients` | `120` (разрешён) |
  | `INSERT INTO sc.orders (...) RETURNING order_id` | `10054` (разрешён) |
  | `DELETE FROM sc.orders WHERE ...` | `ERROR: permission denied for table orders` |
  | `UPDATE sc.services SET price=1` | `ERROR: permission denied for table services` |
  | `CREATE TABLE sc.hack(id int)` | `ERROR: permission denied for schema sc` |
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `sql/08_roles.sql`, вывод `psql` под ролью `sc_operator`.

---

### A11 — Наблюдатель: только SELECT; без INSERT/UPDATE/DELETE/DDL
- **Действие:** подключиться под `sc_observer`, выполнить разрешённые и запрещённые операции.
- **Ожидаемый результат:** только SELECT разрешён.
- **Фактический результат:**
  | Операция | Результат |
  |---|---|
  | `SELECT count(*) FROM sc.orders` | `10054` (разрешён) |
  | `INSERT INTO sc.orders (...)` | `ERROR: permission denied for table orders` |
  | `UPDATE sc.orders SET ...` | `ERROR: permission denied for table orders` |
  | `DELETE FROM sc.orders WHERE ...` | `ERROR: permission denied for table orders` |
  | `CREATE TABLE sc.hack(id int)` | `ERROR: permission denied for schema sc` |
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `sql/08_roles.sql`, вывод `psql` под ролью `sc_observer`.

---

### A12 — Резервная копия восстановлена в отдельную базу, результаты свёрены
- **Действие:**
  1. `pg_dump -U postgres -d scdb -Fc -f backup/database.dump`
  2. `CREATE DATABASE scdb_test OWNER postgres;`
  3. `pg_restore -d scdb_test --no-owner --no-privileges backup/database.dump`
  4. Сверка таблиц, записей, ограничений, индексов.
- **Ожидаемый результат:** все объекты и данные совпадают.
- **Фактический результат:**
  | Метрика | scdb (оригинал) | scdb_test (восстановлено) |
  |---|---|---|
  | clients | 120 | 120 |
  | devices | 530 | 530 |
  | employees | 5 | 5 |
  | services | 10 | 10 |
  | orders | 10053 | 10053 |
  | order_items | 24106 | 24106 |
  | Ограничения | 25 | 25 |
  | Индексы | 18 | 18 |
- **Статус:** ✅ PASS
- **Подтверждающий материал:** `backup/database.dump`, вывод `psql` при сверке.

---

### A13 — Комплект воспроизводим; отчёт отражает фактические работы; секретов нет
- **Действие:** проверить структуру проекта, отсутствие секретов, воспроизводимость.
- **Ожидаемый результат:** все файлы на месте, пароли нигде не опубликованы, развёртывание с нуля работает.
- **Фактический результат:**
  - Структура соответствует ТЗ (README, design/, sql/, evidence/, backup/, report/).
  - Пароли отсутствуют в SQL-файлах, README, дампе, скриншотах.
  - Скрипты `01`–`08` выполняются последовательно на чистой базе.
  - Отчёт `report/Lysukhin_Nikita_IS24-9-3P_Otchet_UP.11.01.pdf` описывает фактические работы.
- **Статус:** ✅ PASS
- **Подтверждающий материал:** структура каталога, `grep -ri "password" .` (только в инструкциях, без значений).

---

## Итог

Все 13 критериев приёмки выполнены. Проект воспроизводим на чистом экземпляре PostgreSQL 17.x.
