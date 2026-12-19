-- Изолированные тесты. Запуск владельцем стенда с ON_ERROR_STOP.
BEGIN;
SET LOCAL search_path = credit, pg_catalog;
CREATE FUNCTION pg_temp.must_fail(command text, expected text) RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
    BEGIN
        EXECUTE command;
    EXCEPTION WHEN OTHERS THEN
        IF SQLSTATE <> expected THEN RAISE; END IF;
        RAISE NOTICE 'OK % [%] %', current_user, SQLSTATE, SQLERRM;
        RETURN;
    END;
    RAISE EXCEPTION 'Не сработал запрет % для %', command, current_user;
END
$$;

INSERT INTO borrowers VALUES (-1, 'Тест', 0);
INSERT INTO financial_reports VALUES (-1, 2025, 100000, 9000);
INSERT INTO applications
SELECT id, -1, (SELECT min(product_id) FROM products), 10000, 50000, 0
FROM (VALUES (-1),(-2)) v(id);
SELECT pg_temp.must_fail('INSERT INTO borrowers VALUES (-1,''Тест'',0)', '23505');
SELECT pg_temp.must_fail('INSERT INTO contacts VALUES (-99,''Тест'',''x@y'')', '23503');
SELECT pg_temp.must_fail('INSERT INTO borrowers VALUES (-3,NULL,0)', '23502');
SELECT pg_temp.must_fail('INSERT INTO borrowers VALUES (-3,''Тест'',-1)', '23514');
SELECT pg_temp.must_fail('INSERT INTO products(name) SELECT name FROM products LIMIT 1', '23505');

SET LOCAL ROLE hc_manager;
INSERT INTO contacts VALUES (-1, 'Тест', 'test@example.invalid');
UPDATE contacts SET email='new@example.invalid' WHERE borrower_id=-1;
INSERT INTO contracts VALUES (-1,-1,'2026-03-01',50000,30000);
SELECT pg_temp.must_fail('INSERT INTO contracts VALUES (-2,-2,''2026-03-01'',50000.01,1000)', '23514');
SELECT pg_temp.must_fail('UPDATE contracts SET principal=50001 WHERE contract_id=-1','42501');
SELECT pg_temp.must_fail('SELECT * FROM audit_log','42501');
INSERT INTO collateral(contract_id,kind,valuation) VALUES (-1,'Тест',25000);
DELETE FROM collateral WHERE contract_id=-1;
RESET ROLE;

SELECT pg_temp.must_fail('UPDATE contracts SET principal=50000.01 WHERE contract_id=-1','23514');
SELECT pg_temp.must_fail('UPDATE contracts SET issued_on=''2027-01-01'' WHERE contract_id=-1','23514');

SET LOCAL ROLE hc_risk;
DO $$
BEGIN
    IF borrower_risk(-1) IS DISTINCT FROM 'HIGH'
       OR risk_band(15000,100000) <> 'MEDIUM' OR risk_band(14999,100000) <> 'LOW'
       OR risk_band(0,0) <> 'UNKNOWN' THEN
        RAISE EXCEPTION 'Ошибка расчёта риска';
    END IF;
END
$$;
SELECT pg_temp.must_fail('SELECT email FROM contacts', '42501');
RESET ROLE;

SET LOCAL ROLE hc_analyst;
SELECT count(*) AS mart_rows FROM mv_risk;
SELECT count(*) AS portfolio_rows FROM v_portfolio;
SELECT pg_temp.must_fail('SELECT * FROM guarantors', '42501');
SELECT pg_temp.must_fail('SELECT * FROM contacts', '42501');
SELECT pg_temp.must_fail('UPDATE contracts SET outstanding=0 WHERE contract_id=-1', '42501');
SELECT pg_temp.must_fail('SELECT credit.refresh_mart()', '42501');
RESET ROLE;

SET LOCAL ROLE hc_admin;
SELECT count(*) AS product_count FROM products;
SELECT pg_temp.must_fail('SELECT * FROM contacts', '42501');
SELECT pg_temp.must_fail('SELECT * FROM audit_log', '42501');
RESET ROLE;

SET LOCAL ROLE hc_auditor;
SELECT pg_temp.must_fail('DELETE FROM audit_log', '42501');
SELECT pg_temp.must_fail('SELECT * FROM borrowers', '42501');
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM audit_log WHERE table_name='contacts' AND operation='UPDATE'
        AND actor='hc_manager' AND old_data->>'email'='test@example.invalid'
        AND new_data->>'email'='new@example.invalid')
       OR NOT EXISTS (SELECT FROM audit_log WHERE operation='INSERT' AND table_name='contracts'
        AND new_data->>'contract_id'='-1' AND old_data IS NULL)
       OR NOT EXISTS (SELECT FROM audit_log WHERE operation='DELETE' AND table_name='collateral'
        AND old_data->>'contract_id'='-1' AND new_data IS NULL) THEN
        RAISE EXCEPTION 'Аудит неполон';
    END IF;
END
$$;
SELECT actor, table_name, operation, old_data, new_data FROM audit_log
WHERE actor='hc_manager' AND coalesce(new_data,old_data) @> '{"contract_id": -1}'::jsonb
   OR (table_name='contacts' AND new_data->>'borrower_id'='-1')
ORDER BY event_id;
RESET ROLE;
ROLLBACK;
