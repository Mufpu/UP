DROP SCHEMA IF EXISTS sc CASCADE;
CREATE SCHEMA sc
    AUTHORIZATION postgres;
CREATE TABLE sc.clients (
    client_id      BIGSERIAL    PRIMARY KEY,
    full_name      VARCHAR(150) NOT NULL,
    phone          VARCHAR(20)  NOT NULL,
    email          VARCHAR(120),
    address        VARCHAR(255),
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT clients_email_unique UNIQUE (email),
    CONSTRAINT clients_phone_chk CHECK (phone ~ '^\+?[0-9 ()-]{6,20}$')
);
CREATE TABLE sc.employees (
    employee_id    BIGSERIAL    PRIMARY KEY,
    full_name      VARCHAR(150) NOT NULL,
    position       VARCHAR(80)  NOT NULL DEFAULT 'мастер',
    phone          VARCHAR(20)  NOT NULL,
    hired_at       DATE         NOT NULL DEFAULT CURRENT_DATE,
    is_active      BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT employees_position_chk CHECK (
        position IN ('приёмщик', 'мастер', 'старший мастер', 'администратор')
    )
);
CREATE TABLE sc.services (
    service_id     BIGSERIAL    PRIMARY KEY,
    name           VARCHAR(120) NOT NULL UNIQUE,
    description    TEXT,
    price          NUMERIC(10,2) NOT NULL,
    is_active      BOOLEAN      NOT NULL DEFAULT TRUE,
    CONSTRAINT services_price_chk CHECK (price >= 0)
);
CREATE TABLE sc.devices (
    device_id      BIGSERIAL    PRIMARY KEY,
    client_id      BIGINT       NOT NULL,
    device_type    VARCHAR(80)  NOT NULL,
    brand          VARCHAR(80),
    model          VARCHAR(120),
    serial_number  VARCHAR(80),
    acquired_at    DATE,
    CONSTRAINT fk_devices_clients
        FOREIGN KEY (client_id)
        REFERENCES sc.clients (client_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT devices_serial_unique UNIQUE (serial_number),
    CONSTRAINT devices_type_chk CHECK (length(btrim(device_type)) > 0)
);
CREATE INDEX idx_devices_client_id ON sc.devices (client_id);
CREATE TABLE sc.orders (
    order_id           BIGSERIAL      PRIMARY KEY,
    device_id          BIGINT         NOT NULL,
    employee_id        BIGINT         NOT NULL,
    received_at        TIMESTAMPTZ    NOT NULL DEFAULT now(),
    planned_complete_at DATE,
    completed_at       TIMESTAMPTZ,
    status             VARCHAR(20)    NOT NULL DEFAULT 'received',
    problem_desc       TEXT,
    CONSTRAINT fk_orders_devices
        FOREIGN KEY (device_id)
        REFERENCES sc.devices (device_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_orders_employees
        FOREIGN KEY (employee_id)
        REFERENCES sc.employees (employee_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT orders_status_chk CHECK (
        status IN ('received', 'in_progress', 'completed', 'cancelled')
    ),
    CONSTRAINT orders_completed_at_chk CHECK (
        (status = 'completed'  AND completed_at IS NOT NULL)
        OR
        (status <> 'completed' AND completed_at IS NULL)
    ),
    CONSTRAINT orders_planned_after_received_chk CHECK (
        planned_complete_at IS NULL
        OR planned_complete_at >= received_at::date
    ),
    CONSTRAINT orders_completed_after_received_chk CHECK (
        completed_at IS NULL OR completed_at >= received_at
    )
);
CREATE INDEX idx_orders_device_id   ON sc.orders (device_id);
CREATE INDEX idx_orders_employee_id ON sc.orders (employee_id);
CREATE INDEX idx_orders_status      ON sc.orders (status);
CREATE TABLE sc.order_items (
    order_item_id   BIGSERIAL      PRIMARY KEY,
    order_id        BIGINT         NOT NULL,
    service_id      BIGINT         NOT NULL,
    quantity        INTEGER        NOT NULL DEFAULT 1,
    unit_price      NUMERIC(10,2)  NOT NULL,
    CONSTRAINT fk_order_items_orders
        FOREIGN KEY (order_id)
        REFERENCES sc.orders (order_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_order_items_services
        FOREIGN KEY (service_id)
        REFERENCES sc.services (service_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT order_items_quantity_chk CHECK (quantity > 0),
    CONSTRAINT order_items_unit_price_chk CHECK (unit_price >= 0),
    CONSTRAINT order_items_order_service_unique UNIQUE (order_id, service_id)
);
CREATE INDEX idx_order_items_service_id ON sc.order_items (service_id);
