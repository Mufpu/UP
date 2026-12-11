# Учебная практика УП.11.01 — База данных сервисного центра

**Проект:** `UP_11_01_Lysukhin`
**Тема:** Проектирование, реализация и защита базы данных сервисного центра по ремонту техники.
**СУБД:** PostgreSQL 17.12 (Debian 17.12-0+deb13u1)
**Автор:** Лысухин Никита, группа ИС 24/9-3П
**Период практики:** 08.12–14.12.2026
**Место практики:** АНПОО «СИЭУиП», г. Сургут
**Публичный репозиторий:** https://github.com/Mufpu/UP

---

## 1. Описание предметной области

База данных `scdb` предназначена для учёта заказов на ремонт техники в сервисном центре. В ней хранятся сведения о клиентах и принадлежащих им устройствах, сотрудниках сервисного центра, каталоге услуг и заказах на ремонт. Один заказ может содержать несколько услуг, одна услуга может входить в разные заказы (связь многие-ко-многим через таблицу позиций заказа).

**Бизнес-правила (по ТЗ):**

- У клиента может быть несколько устройств; каждое устройство принадлежит одному клиенту.
- Для каждого устройства может быть оформлено несколько заказов в разные даты; каждый заказ относится к одному устройству.
- Заказ содержит дату приёма, плановую дату завершения (если известна), статус и ответственного сотрудника.
- Каталог услуг хранит наименование и текущую стоимость.
- Один заказ может содержать несколько услуг, одна услуга — входить в разные заказы. Для каждой позиции учитываются количество и стоимость на момент оформления заказа.
- Общая стоимость заказа вычисляется по его позициям.
- Статусы: принятый (`received`), выполняемый (`in_progress`), завершённый (`completed`), отменённый (`cancelled`). Завершённый заказ обязан иметь фактическую дату завершения.

---

## 2. Структура проекта

```
UP_11_01_Lysukhin/
├── README.md                 ← этот файл
├── design/
│   ├── erd.png               ← ER-диаграмма (png)
│   ├── erd.drawio            ← ER-диаграмма (drawio)
│   └── data_dictionary.md    ← словарь данных
├── sql/
│   ├── 01_create_database.sql
│   ├── 02_schema.sql
│   ├── 03_seed.sql
│   ├── 04_queries.sql
│   ├── 05_dml_transactions.sql
│   ├── 06_benchmark_data.sql
│   ├── 07_indexes.sql
│   └── 08_roles.sql
├── evidence/
│   ├── plans_before.txt      ← EXPLAIN (ANALYZE, BUFFERS) до индексов
│   ├── plans_after.txt       ← EXPLAIN (ANALYZE, BUFFERS) после индексов
│   └── acceptance.md         ← таблица проверок A01–A13
├── backup/
│   └── database.dump         ← резервная копия (pg_dump, custom format)
└── report/
    └── Lysukhin_Nikita_IS24-9-3P_Otchet_UP.11.01.pdf
```

---

## 3. Параметры подключения

| Параметр | Значение |
|---|---|
| СУБД | PostgreSQL 17.12 |
| Имя базы данных | `scdb` |
| Схема | `sc` |
| Порт (по умолчанию) | `5432` (в учебной среде может отличаться) |
| Хост | `localhost` |
| Роль владельца | `postgres` (или роль, выданная преподавателем) |
| Прикладные роли | `sc_operator`, `sc_observer` |

**Подключение под суперпользователем для развёртывания:**
```bash
psql -U postgres -h localhost -p 5432 -d postgres
```

> Пароли в файлах проекта НЕ хранятся. См. раздел «Назначение паролей».

---

## 4. Порядок развёртывания с нуля

Все скрипты выполняются `psql` на чистом учебном экземпляре PostgreSQL 17.x. Требуются полномочия `SUPERUSER` (или `CREATEDB` + `CREATEROLE`) на этапе развёртывания.

```bash
# 1. Создание базы данных (подключение к служебной БД postgres)
psql -U postgres -d postgres -f sql/01_create_database.sql

# 2. Создание схемы, таблиц, ключей, ограничений
psql -U postgres -d scdb -f sql/02_schema.sql

# 3. Демонстрационные данные
psql -U postgres -d scdb -f sql/03_seed.sql

# 4. Запросы Q01–Q10 (демонстрация)
psql -U postgres -d scdb -f sql/04_queries.sql

# 5. DML и транзакции D01–D04
psql -U postgres -d scdb -f sql/05_dml_transactions.sql

# 6. Нагрузочные данные (10 000+ заказов)
psql -U postgres -d scdb -f sql/06_benchmark_data.sql

# 7. Дополнительные индексы (I01–I03)
psql -U postgres -d scdb -f sql/07_indexes.sql

# 8. Роли и права
psql -U postgres -d scdb -f sql/08_roles.sql
```

> Повторный запуск на новой чистой базе даёт эквивалентный результат. Скрипты НЕ идемпотентны по отдельности (кроме `02_schema.sql`, который начинает с `DROP SCHEMA IF EXISTS sc CASCADE`); автоматическое удаление существующих баз не допускается.

---

## 5. Порядок замеров производительности (EXPLAIN до/после)

Замеры выполняются на нагрузочном наборе (после `06_benchmark_data.sql`).

```bash
# Шаг 1. Обновить статистику
psql -U postgres -d scdb -c "ANALYZE;"

# Шаг 2. Снять планы ДО создания доп. индексов
# (выполнять ДО запуска 07_indexes.sql)
psql -U postgres -d scdb -f ../scripts/plans_capture.sql > evidence/plans_before.txt

# Шаг 3. Создать индексы
psql -U postgres -d scdb -f sql/07_indexes.sql
psql -U postgres -d scdb -c "ANALYZE;"

# Шаг 4. Снять планы ПОСЛЕ создания индексов
psql -U postgres -d scdb -f ../scripts/plans_capture.sql > evidence/plans_after.txt
```

Анализ планов — в `evidence/plans_before.txt` и `evidence/plans_after.txt`, сравнение — в отчёте (раздел «Индексирование») и в `evidence/acceptance.md` (A09).

---

## 6. Роли и назначение паролей

В `08_roles.sql` создаются две прикладные роли: `sc_operator` и `sc_observer`. Пароли в SQL-файле НЕ задаются.

**Безопасный порядок назначения паролей:**

```bash
# Назначить пароль оператору (выполнять локально под суперпользователем)
psql -U postgres -d scdb -c "ALTER ROLE sc_operator WITH PASSWORD '<ваш_пароль>';"

# Назначить пароль наблюдателю
psql -U postgres -d scdb -c "ALTER ROLE sc_observer WITH PASSWORD '<ваш_пароль>';"

# Альтернатива — интерактивный ввод:
psql -U postgres -d scdb -c "\password sc_operator"
```

**Правила безопасности:**

- Пароли не публикуются в SQL-файлах, README, резервной копии ролей или скриншотах.
- После назначения паролей при необходимости обновить `pg_hba.conf` для аутентификации `scram-sha-256` (по умолчанию в PostgreSQL 17 уже используется).
- На общем учебном сервере создание ролей и базы выполняется с предоставленными преподавателем полномочиями либо под контролем администратора.

**Матрица прав:**

| Объект | `sc_operator` | `sc_observer` |
|---|---|---|
| Схема `sc` | USAGE | USAGE |
| `clients` | SELECT | SELECT |
| `devices` | SELECT | SELECT |
| `employees` | SELECT | SELECT |
| `services` | SELECT | SELECT |
| `orders` | SELECT, INSERT, UPDATE | SELECT |
| `order_items` | SELECT, INSERT, UPDATE | SELECT |
| Последовательности `orders_order_id_seq`, `order_items_order_item_id_seq` | USAGE, SELECT | — |
| DDL (CREATE/ALTER/DROP) | запрещено | запрещено |
| DELETE | запрещено | запрещено |
| Управление ролями | запрещено | запрещено |

---

## 7. Резервное копирование и восстановление

**Создание резервной копии:**
```bash
pg_dump -U postgres -h localhost -p 5432 -d scdb -Fc -f backup/database.dump
```
Формат `-Fc` (custom) позволяет выборочное восстановление и сжатие.

**Восстановление в отдельную тестовую базу:**
```bash
# 1. Создать пустую тестовую базу
psql -U postgres -d postgres -c "CREATE DATABASE scdb_test OWNER postgres;"

# 2. Восстановить из дампа
pg_restore -U postgres -h localhost -p 5432 -d scdb_test \
    --no-owner --no-privileges backup/database.dump
```

**Сверка после восстановления (количество записей, ограничения, индексы):**
```sql
-- Количество записей
SELECT 'clients' AS t, count(*) FROM sc.clients
UNION ALL SELECT 'devices', count(*) FROM sc.devices
UNION ALL SELECT 'employees', count(*) FROM sc.employees
UNION ALL SELECT 'services', count(*) FROM sc.services
UNION ALL SELECT 'orders', count(*) FROM sc.orders
UNION ALL SELECT 'order_items', count(*) FROM sc.order_items;

-- Количество ограничений
SELECT count(*) FROM pg_constraint WHERE connamespace='sc'::regnamespace;

-- Количество индексов
SELECT count(*) FROM pg_indexes WHERE schemaname='sc';
```

> Скрипт ролей хранится отдельно от дампа (`08_roles.sql`). При восстановлении на другом экземпляре права применяются этим скриптом с учётом доступных ролей. Дамп не содержит паролей.

---

## 8. Негативные проверки ограничений и прав

Проверки, вызывающие ошибки или изменения, выполняются изолированно и не оставляют основную базу в повреждённом состоянии. Подробности — в `evidence/acceptance.md`.

**Проверки ограничений:**

- Вставка заказа с несуществующим `device_id` → ошибка `foreign key violation` (A03).
- Дубликат `UNIQUE(email)` → ошибка `unique constraint violation` (A04).
- Нарушение `CHECK` (например, `status='completed'` без `completed_at`) → ошибка `check constraint violation` (A04).
- Вставка NULL в обязательное поле → ошибка `not-null constraint` (A04).

**Проверки прав:**

- Под ролью `sc_operator`: `DELETE FROM sc.orders` → `permission denied for table orders` (A10).
- Под ролью `sc_operator`: `UPDATE sc.services` → `permission denied for table services` (A10).
- Под ролью `sc_observer`: `INSERT`/`UPDATE`/`DELETE` → `permission denied` (A11).
- Под обеими ролями: `CREATE TABLE sc.hack` → `permission denied for schema sc` (A10, A11).

---

## 9. Версия СУБД

```
PostgreSQL 17.12 (Debian 17.12-0+deb13u1) on x86_64-pc-linux-gnu,
compiled by gcc (Debian 14.2.0-19) 14.2.0, 64-bit
```

Проверить версию:
```bash
psql -U postgres -c "SELECT version();"
```

---

## 10. Источники

1. PostgreSQL Documentation, версия 17 — https://www.postgresql.org/docs/17/
2. Методические указания УП.11.01 «Разработка, администрирование и защита баз данных», АНПОО «СИЭУиП», Сургут, 2026.
3. ГОСТ 7.32-2017 «Отчёт о научно-исследовательской работе. Структура и правила оформления».

## 11. Финальная проверка перед сдачей

- [ ] Репозиторий `https://github.com/Mufpu/UP` открыт для публичного просмотра.
- [ ] В репозитории присутствует каталог `UP_11_01_Lysukhin` со всеми файлами проекта.
- [ ] Отчёт PDF содержит не менее 25 страниц.
- [ ] Дневник и титульный лист распечатаны и подписаны синей ручкой.
- [ ] В форме сдачи проекта прикреплён текстовый файл со ссылкой на GitHub.
- [ ] В форме сдачи отчёта прикреплён PDF-файл отчёта.
