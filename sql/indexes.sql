SET search_path = credit, pg_catalog;
CREATE INDEX ix_profit ON financial_reports (report_year DESC, net_profit DESC, borrower_id);
CREATE INDEX ix_application_owner ON applications (borrower_id) INCLUDE (application_id, target);
CREATE INDEX ix_assets ON collateral (contract_id) INCLUDE (valuation);
CREATE INDEX ix_late_payments ON payments (due_day, previous_id)
    INCLUDE (paid_amount, paid_day) WHERE paid_day - due_day > 30;
CREATE INDEX ix_long_overdue ON bureau_loans (currency, loan_type, borrower_id)
    INCLUDE (debt, overdue_days) WHERE overdue_days > 90;
CREATE INDEX ix_recent_refusal ON previous_applications (borrower_id)
    WHERE decision = 'Refused' AND decision_day BETWEEN -90 AND 0;
