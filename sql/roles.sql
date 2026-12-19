SET search_path = credit, pg_catalog;
DO $$
DECLARE
    group_name text;
BEGIN
    FOREACH group_name IN ARRAY ARRAY[
        'hc_manager','hc_analyst','hc_risk','hc_auditor','hc_admin'
    ] LOOP
        IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = group_name) THEN
            EXECUTE format('CREATE ROLE %I NOLOGIN', group_name);
        ELSIF EXISTS (SELECT FROM pg_roles WHERE rolname = group_name AND
                     (rolsuper OR rolcanlogin OR rolcreaterole OR rolcreatedb OR rolbypassrls)) THEN
            RAISE EXCEPTION 'Групповая роль % уже имеет расширенные права', group_name;
        END IF;
    END LOOP;
END
$$;
REVOKE ALL ON ALL TABLES IN SCHEMA credit FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA credit FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA credit FROM PUBLIC;
GRANT USAGE ON SCHEMA credit TO hc_manager, hc_analyst, hc_risk, hc_auditor, hc_admin;
GRANT SELECT ON borrowers, contacts, products, applications, contracts, collateral, guarantors
    TO hc_manager;
GRANT INSERT ON contacts, contracts, collateral, guarantors TO hc_manager;
GRANT UPDATE (email) ON contacts TO hc_manager;
GRANT UPDATE (outstanding) ON contracts TO hc_manager;
GRANT DELETE ON collateral TO hc_manager;
GRANT USAGE ON SEQUENCE contracts_contract_id_seq, collateral_asset_id_seq,
    guarantors_guarantor_id_seq TO hc_manager;

GRANT SELECT ON v_portfolio, mv_risk, products TO hc_analyst;
GRANT SELECT ON borrowers, products, applications, previous_applications,
    bureau_loans, payments, financial_reports, contracts, collateral, v_portfolio, mv_risk TO hc_risk;
GRANT EXECUTE ON FUNCTION borrower_risk(integer), risk_band(numeric,numeric) TO hc_risk;
GRANT SELECT ON audit_log TO hc_auditor;
GRANT SELECT, INSERT, UPDATE, DELETE ON products TO hc_admin;
GRANT USAGE ON SEQUENCE products_product_id_seq TO hc_admin;

-- Служебная функция для обновления витрины без передачи владения таблицами.
CREATE FUNCTION refresh_mart() RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, credit AS $$
BEGIN
    REFRESH MATERIALIZED VIEW credit.mv_risk;
END
$$;
REVOKE ALL ON FUNCTION refresh_mart() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION refresh_mart() TO hc_admin;
