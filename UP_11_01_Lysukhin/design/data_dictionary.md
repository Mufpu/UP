# Словарь данных

**База данных:** `scdb` (Service Center Database)
**Схема:** `sc`
**СУБД:** PostgreSQL 17.12
**Учебная работа:** УП.11.01 «Разработка, администрирование и защита баз данных»
**Автор:** Лысухин Никита, ИС 24/9-3П
**Предметная область:** Сервисный центр по ремонту техники

---

## 1. Обзор схемы

База данных предназначена для учёта заказов на ремонт техники, клиентов, принадлежащих им устройств, сотрудников сервисного центра и оказываемых услуг. Схема `sc` содержит 6 связанных таблиц, нормализованных до третьей нормальной формы (3НФ).

| № | Таблица | Назначение | Тип связи |
|---|---|---|---|
| 1 | `clients` | Клиенты сервисного центра | Справочник |
| 2 | `employees` | Сотрудники (мастера, приёмщики) | Справочник |
| 3 | `services` | Каталог услуг с текущей ценой | Справочник |
| 4 | `devices` | Устройства клиентов | 1:N от `clients` |
| 5 | `orders` | Заказы на ремонт | 1:N от `devices` и `employees` |
| 6 | `order_items` | Позиции заказа (услуги в заказе) | M:N `orders` ↔ `services` |

**Связи:**
- `clients` 1:N `devices` (у клиента несколько устройств)
- `devices` 1:N `orders` (на устройство может быть несколько заказов в разные даты)
- `employees` 1:N `orders` (сотрудник ведёт несколько заказов)
- `orders` 1:N `order_items` (в заказе несколько позиций)
- `services` 1:N `order_items` (услуга входит в разные заказы)
- `orders` M:N `services` через `order_items` (связь многие-ко-многим)

---

## 2. Описание таблиц

### 2.1. `sc.clients` — Клиенты

Хранит сведения о клиентах сервисного центра. У клиента может быть несколько устройств и несколько заказов.

| Поле | Тип | Обяз. | Ключ | Default | Описание |
|---|---|---|---|---|---|
| `client_id` | `BIGSERIAL` | NOT NULL | **PK** | auto | Уникальный идентификатор клиента |
| `full_name` | `VARCHAR(150)` | NOT NULL | — | — | ФИО клиента |
| `phone` | `VARCHAR(20)` | NOT NULL | — | — | Контактный телефон |
| `email` | `VARCHAR(120)` | NULL | **UQ** (частичный) | — | Электронная почта |
| `address` | `VARCHAR(255)` | NULL | — | — | Адрес клиента |
| `created_at` | `TIMESTAMPTZ` | NOT NULL | — | `now()` | Дата регистрации |

**Ограничения:**
- `clients_email_unique` — UNIQUE(email)
- `clients_phone_chk` — CHECK(phone ~ '^\+?[0-9 ()-]{6,20}$')

---

### 2.2. `sc.employees` — Сотрудники

Сотрудники сервисного центра: приёмщики, мастера, старшие мастера, администраторы.

| Поле | Тип | Обяз. | Ключ | Default | Описание |
|---|---|---|---|---|---|
| `employee_id` | `BIGSERIAL` | NOT NULL | **PK** | auto | Идентификатор сотрудника |
| `full_name` | `VARCHAR(150)` | NOT NULL | — | — | ФИО сотрудника |
| `position` | `VARCHAR(80)` | NOT NULL | — | `'мастер'` | Должность |
| `phone` | `VARCHAR(20)` | NOT NULL | — | — | Телефон сотрудника |
| `hired_at` | `DATE` | NOT NULL | — | `CURRENT_DATE` | Дата приёма на работу |
| `is_active` | `BOOLEAN` | NOT NULL | — | `TRUE` | Активный сотрудник |

**Ограничения:**
- `employees_position_chk` — CHECK(position IN ('приёмщик','мастер','старший мастер','администратор'))

---

### 2.3. `sc.services` — Каталог услуг

Каталог оказываемых услуг с текущей ценой. Цена хранится как `NUMERIC(10,2)` для точного представления денежных величин.

| Поле | Тип | Обяз. | Ключ | Default | Описание |
|---|---|---|---|---|---|
| `service_id` | `BIGSERIAL` | NOT NULL | **PK** | auto | Идентификатор услуги |
| `name` | `VARCHAR(120)` | NOT NULL | **UQ** | — | Наименование услуги |
| `description` | `TEXT` | NULL | — | — | Описание |
| `price` | `NUMERIC(10,2)` | NOT NULL | — | — | Текущая цена, >= 0 |
| `is_active` | `BOOLEAN` | NOT NULL | — | `TRUE` | Доступна ли услуга |

**Ограничения:**
- `services_name_key` — UNIQUE(name)
- `services_price_chk` — CHECK(price >= 0)

---

### 2.4. `sc.devices` — Устройства клиентов

Устройства, принадлежащие клиентам. У клиента может быть несколько устройств.

| Поле | Тип | Обяз. | Ключ | Default | Описание |
|---|---|---|---|---|---|
| `device_id` | `BIGSERIAL` | NOT NULL | **PK** | auto | Идентификатор устройства |
| `client_id` | `BIGINT` | NOT NULL | **FK** → `clients.client_id` | — | Владелец |
| `device_type` | `VARCHAR(80)` | NOT NULL | — | — | Тип: смартфон, ноутбук и т.п. |
| `brand` | `VARCHAR(80)` | NULL | — | — | Производитель |
| `model` | `VARCHAR(120)` | NULL | — | — | Модель |
| `serial_number` | `VARCHAR(80)` | NULL | **UQ** | — | Серийный номер |
| `acquired_at` | `DATE` | NULL | — | — | Дата приобретения |

**Ограничения:**
- `fk_devices_clients` — FOREIGN KEY(client_id) REFERENCES clients ON DELETE RESTRICT ON UPDATE CASCADE
- `devices_serial_unique` — UNIQUE(serial_number)
- `devices_type_chk` — CHECK(length(btrim(device_type)) > 0)

---

### 2.5. `sc.orders` — Заказы на ремонт

Заказы на ремонт техники. Каждый заказ относится к одному устройству и одному ответственному сотруднику.

| Поле | Тип | Обяз. | Ключ | Default | Описание |
|---|---|---|---|---|---|
| `order_id` | `BIGSERIAL` | NOT NULL | **PK** | auto | Идентификатор заказа |
| `device_id` | `BIGINT` | NOT NULL | **FK** → `devices.device_id` | — | Ремонтируемое устройство |
| `employee_id` | `BIGINT` | NOT NULL | **FK** → `employees.employee_id` | — | Ответственный сотрудник |
| `received_at` | `TIMESTAMPTZ` | NOT NULL | — | `now()` | Дата и время приёма |
| `planned_complete_at` | `DATE` | NULL | — | — | Плановая дата завершения |
| `completed_at` | `TIMESTAMPTZ` | NULL | — | — | Фактическая дата завершения |
| `status` | `VARCHAR(20)` | NOT NULL | — | `'received'` | Статус заказа |
| `problem_desc` | `TEXT` | NULL | — | — | Описание неисправности |

**Ограничения:**
- `fk_orders_devices` — FOREIGN KEY(device_id) REFERENCES devices ON DELETE RESTRICT ON UPDATE CASCADE
- `fk_orders_employees` — FOREIGN KEY(employee_id) REFERENCES employees ON DELETE RESTRICT ON UPDATE CASCADE
- `orders_status_chk` — CHECK(status IN ('received','in_progress','completed','cancelled'))
- `orders_completed_at_chk` — CHECK((status='completed' AND completed_at IS NOT NULL) OR (status<>'completed' AND completed_at IS NULL))
- `orders_planned_after_received_chk` — CHECK(planned_complete_at IS NULL OR planned_complete_at >= received_at::date)
- `orders_completed_after_received_chk` — CHECK(completed_at IS NULL OR completed_at >= received_at)

**Статусы заказов:**
| Статус | Описание | completed_at |
|---|---|---|
| `received` | Принят | NULL |
| `in_progress` | Выполняется | NULL |
| `completed` | Завершён | обязательно |
| `cancelled` | Отменён | NULL |

---

### 2.6. `sc.order_items` — Позиции заказа

Позиции заказа — реализация связи многие-ко-многим между заказами и услугами. Хранит количество и цену услуги **на момент оформления заказа** (историческая цена, не зависит от текущей цены в `services`).

| Поле | Тип | Обяз. | Ключ | Default | Описание |
|---|---|---|---|---|---|
| `order_item_id` | `BIGSERIAL` | NOT NULL | **PK** | auto | Идентификатор позиции |
| `order_id` | `BIGINT` | NOT NULL | **FK** → `orders.order_id` | — | Заказ |
| `service_id` | `BIGINT` | NOT NULL | **FK** → `services.service_id` | — | Услуга |
| `quantity` | `INTEGER` | NOT NULL | — | `1` | Количество, > 0 |
| `unit_price` | `NUMERIC(10,2)` | NOT NULL | — | — | Цена на момент оформления, >= 0 |

**Ограничения:**
- `fk_order_items_orders` — FOREIGN KEY(order_id) REFERENCES orders ON DELETE CASCADE ON UPDATE CASCADE
- `fk_order_items_services` — FOREIGN KEY(service_id) REFERENCES services ON DELETE RESTRICT ON UPDATE CASCADE
- `order_items_quantity_chk` — CHECK(quantity > 0)
- `order_items_unit_price_chk` — CHECK(unit_price >= 0)
- `order_items_order_service_unique` — UNIQUE(order_id, service_id) — одна услуга не может быть дважды в одном заказе

---

## 3. Обоснование нормализации (3НФ)

**1НФ:** все атрибуты атомарны, в каждой ячейке одно значение. Например, ФИО клиента хранится одним полем `full_name` (не разбито на компоненты, т.к. для бизнес-задачи сервисного центра это не требуется), но нет повторяющихся групп — состав услуг вынесен в отдельную таблицу `order_items`.

**2НФ:** устранена частичная зависимость неключевых атрибутов от части составного ключа. В таблице `order_items` с композитным ключом (order_id, service_id) атрибуты `quantity` и `unit_price` зависят от всей пары, а не от её части. Атрибуты заказа (дата, статус) вынесены в `orders`, атрибуты услуги (наименование, цена) — в `services`.

**3НФ:** устранена транзитивная зависимость. Никакой неключевой атрибут не зависит от другого неключевого атрибута. Например, текущая цена услуги хранится в `services.price`, а цена на момент оформления заказа — в `order_items.unit_price` (это разные атрибуты с разной семантикой, не дублирование). Адрес клиента хранится в `clients`, а не в `orders`, т.к. адрес — атрибут клиента, а не заказа.

**Осознанные отклонения:** в `order_items.unit_price` намеренно дублируется значение цены из `services.price` на момент оформления. Это не нарушение 3НФ: `unit_price` — историческая цена, зафиксированная в момент создания заказа, тогда как `services.price` — текущая цена, которая может меняться со временем. Это разные факты предметной области.

---

## 4. Индексы схемы `sc`

| Индекс | Таблица | Поля | Тип | Назначение |
|---|---|---|---|---|
| `clients_pkey` | clients | client_id | btree, unique | Первичный ключ |
| `clients_email_unique` | clients | email | btree, unique | Уникальность email |
| `employees_pkey` | employees | employee_id | btree, unique | Первичный ключ |
| `services_pkey` | services | service_id | btree, unique | Первичный ключ |
| `services_name_key` | services | name | btree, unique | Уникальность наименования |
| `devices_pkey` | devices | device_id | btree, unique | Первичный ключ |
| `devices_serial_unique` | devices | serial_number | btree, unique | Уникальность серийного номера |
| `idx_devices_client_id` | devices | client_id | btree | FK, ускорение JOIN |
| `orders_pkey` | orders | order_id | btree, unique | Первичный ключ |
| `idx_orders_device_id` | orders | device_id | btree | FK, ускорение JOIN |
| `idx_orders_employee_id` | orders | employee_id | btree | FK, ускорение JOIN |
| `idx_orders_status` | orders | status | btree | Фильтр по статусу |
| `order_items_pkey` | order_items | order_item_id | btree, unique | Первичный ключ |
| `order_items_order_service_unique` | order_items | (order_id, service_id) | btree, unique | Композитный UNIQUE |
| `idx_order_items_service_id` | order_items | service_id | btree | FK, ускорение JOIN |
| **`idx_orders_received_at`** (I01) | orders | received_at | btree | **Доп. индекс** — Q01, Q08, Q10 (фильтр по диапазону дат) |
| **`idx_services_active`** (I02) | services | is_active | btree, partial | **Доп. индекс** — частичный, для выборки активных услуг |
| **`idx_orders_status_planned`** (I03) | orders | (status, planned_complete_at) | btree | **Доп. индекс** — Q08 (просроченные незавершённые) |

Жирным выделены три дополнительных индекса, созданных в `07_indexes.sql` сверх тех, что автоматически создаются первичными ключами и UNIQUE-ограничениями.

---

## 5. Последовательности

| Последовательность | Связана с | Описание |
|---|---|---|
| `sc.clients_client_id_seq` | clients.client_id | BIGSERIAL |
| `sc.employees_employee_id_seq` | employees.employee_id | BIGSERIAL |
| `sc.services_service_id_seq` | services.service_id | BIGSERIAL |
| `sc.devices_device_id_seq` | devices.device_id | BIGSERIAL |
| `sc.orders_order_id_seq` | orders.order_id | BIGSERIAL |
| `sc.order_items_order_item_id_seq` | order_items.order_item_id | BIGSERIAL |

