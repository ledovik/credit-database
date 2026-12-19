-- Согласованный учебный сценарий для заявок Home Credit. Запуск после загрузки.
SET search_path = credit, pg_catalog;

INSERT INTO contacts (borrower_id, display_name, email)
SELECT borrower_id, 'Клиент ' || borrower_id, 'borrower' || borrower_id || '@example.invalid'
FROM borrowers;

-- Коэффициенты зависят только от ключей. Это модель, а не оценка реальной прибыли.
WITH base AS (
    SELECT borrower_id, sum(credit_amount) AS credit, max(income) AS income
    FROM applications GROUP BY borrower_id
), sales AS (
    SELECT borrower_id,
           round(credit * (2.10 + borrower_id % 37 / 10.0) + income, 2) AS revenue
    FROM base
)
INSERT INTO financial_reports (borrower_id, report_year, revenue, net_profit)
SELECT borrower_id, 2025, revenue, round(revenue * ((borrower_id * 17) % 46 - 10) / 100, 2)
FROM sales;

INSERT INTO contracts (application_id, issued_on, principal, outstanding)
SELECT application_id, date '2026-01-01', round(credit_amount, 2),
       round(credit_amount * ((application_id * 31) % 101) / 100, 2)
FROM applications ORDER BY application_id;

INSERT INTO collateral (contract_id, kind, valuation)
SELECT contract_id, 'Оборудование', round(principal * (0.25 + application_id % 96 / 100.0), 2)
FROM contracts WHERE application_id % 5 <> 0;

INSERT INTO collateral (contract_id, kind, valuation)
SELECT contract_id, 'Транспорт', round(principal * 0.30, 2)
FROM contracts WHERE application_id % 7 = 0;

INSERT INTO guarantors (contract_id, display_name, email)
SELECT contract_id, 'Поручитель ' || application_id, 'surety' || application_id || '@example.invalid'
FROM contracts WHERE application_id % 4 = 0;
