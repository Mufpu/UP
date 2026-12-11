
\echo 'Создание прикладных ролей...'
DROP ROLE IF EXISTS sc_operator;
CREATE ROLE sc_operator
    LOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    CONNECTION LIMIT 20;
DROP ROLE IF EXISTS sc_observer;
CREATE ROLE sc_observer
    LOGIN
    NOSUPERUSER
    NOCREATEDB
    NOCREATEROLE
    NOREPLICATION
    CONNECTION LIMIT 10;
GRANT USAGE ON SCHEMA sc TO sc_operator, sc_observer;
GRANT SELECT ON ALL TABLES IN SCHEMA sc TO sc_observer;
GRANT SELECT ON ALL TABLES IN SCHEMA sc TO sc_operator;
GRANT INSERT, UPDATE ON sc.orders, sc.order_items TO sc_operator;
GRANT USAGE, SELECT ON SEQUENCE sc.orders_order_id_seq       TO sc_operator;
GRANT USAGE, SELECT ON SEQUENCE sc.order_items_order_item_id_seq TO sc_operator;
REVOKE DELETE ON sc.orders, sc.order_items FROM sc_operator;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON sc.clients, sc.devices, sc.employees, sc.services FROM sc_operator;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON ALL TABLES IN SCHEMA sc FROM sc_observer;
REVOKE ALL ON SCHEMA sc FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA sc FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA sc FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA sc
    GRANT SELECT ON TABLES TO sc_observer;
ALTER DEFAULT PRIVILEGES IN SCHEMA sc
    GRANT SELECT ON TABLES TO sc_operator;

\echo ''
\echo 'Права назначены. Пароли НЕ заданы в этом файле.'
\echo 'Назначение паролей: см. README.md, раздел "Назначение паролей".'
\echo '  psql -U postgres -d scdb -c "ALTER ROLE sc_operator WITH PASSWORD '"'"'<...>'"'"';"'
\echo '  psql -U postgres -d scdb -c "ALTER ROLE sc_observer WITH PASSWORD '"'"'<...>'"'"';"'
\echo ''
\echo '=== Прикладные роли (без SUPERUSER/CREATEDB/CREATEROLE) ==='
SELECT rolname, rolcanlogin, rolsuper, rolcreatedb, rolcreaterole
FROM pg_roles
WHERE rolname IN ('sc_operator','sc_observer')
ORDER BY rolname;

\echo ''
\echo '=== Права на таблицы схемы sc ==='
SELECT
    grantee,
    table_name,
    string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privileges
FROM information_schema.role_table_grants
WHERE table_schema = 'sc'
  AND grantee IN ('sc_operator','sc_observer')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;

\echo ''
\echo '=== Проверка PUBLIC: не должно быть прав PUBLIC на таблицы sc ==='
SELECT coalesce(count(*), 0) AS public_grants
FROM information_schema.role_table_grants
WHERE table_schema = 'sc' AND grantee = 'PUBLIC';
