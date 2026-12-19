SET search_path = credit, pg_catalog;

CREATE FUNCTION risk_band(debt numeric, revenue numeric) RETURNS text
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE
        WHEN revenue IS NULL OR revenue <= 0 THEN 'UNKNOWN'
        WHEN debt >= revenue * 0.30 THEN 'HIGH'
        WHEN debt >= revenue * 0.15 THEN 'MEDIUM'
        ELSE 'LOW'
    END
$$;

CREATE FUNCTION borrower_risk(p_id integer) RETURNS text
LANGUAGE plpgsql STABLE SET search_path = pg_catalog, credit AS $$
DECLARE
    sales numeric;
    balance numeric;
BEGIN
    IF NOT EXISTS (SELECT FROM borrowers WHERE borrower_id = p_id) THEN
        RAISE EXCEPTION 'Заёмщик % отсутствует', p_id USING ERRCODE = 'P0002';
    END IF;
    SELECT revenue INTO sales FROM financial_reports WHERE borrower_id = p_id
    ORDER BY report_year DESC LIMIT 1;
    SELECT coalesce(sum(outstanding), 0) INTO balance
    FROM v_portfolio WHERE borrower_id = p_id;
    RETURN risk_band(balance, sales);
END
$$;

CREATE FUNCTION check_credit_limit() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, credit AS $$
DECLARE
    sales numeric;
    year_needed integer := extract(year FROM NEW.issued_on)::integer - 1;
BEGIN
    SELECT f.revenue INTO sales FROM financial_reports f
    JOIN applications a USING (borrower_id)
    WHERE a.application_id = NEW.application_id AND f.report_year = year_needed
    FOR SHARE OF f, a;
    IF sales IS NULL OR sales <= 0 THEN
        RAISE EXCEPTION 'Нет положительной выручки за % год', year_needed
            USING ERRCODE = '23514';
    END IF;
    IF 2 * NEW.principal > sales THEN
        RAISE EXCEPTION 'Сумма % превышает 50 процентов выручки за % год. Лимит %',
            NEW.principal, year_needed, sales / 2 USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END
$$;

CREATE TRIGGER credit_limit BEFORE INSERT OR UPDATE ON contracts
FOR EACH ROW EXECUTE FUNCTION check_credit_limit();

CREATE FUNCTION log_change() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, credit AS $$
BEGIN
    INSERT INTO audit_log(actor, table_name, operation, old_data, new_data)
    VALUES (coalesce(nullif(current_setting('role'), 'none'), session_user),
            TG_TABLE_NAME, TG_OP, to_jsonb(OLD), to_jsonb(NEW));
    RETURN NULL;
END
$$;

DO $$
DECLARE
    relation_name text;
BEGIN
    FOREACH relation_name IN ARRAY ARRAY[
        'borrowers','contacts','applications','previous_applications',
        'bureau_loans','payments','financial_reports','contracts','collateral','guarantors'
    ] LOOP
        EXECUTE format('CREATE TRIGGER row_audit AFTER INSERT OR UPDATE OR DELETE
                        ON credit.%I FOR EACH ROW EXECUTE FUNCTION credit.log_change()', relation_name);
    END LOOP;
END
$$;
