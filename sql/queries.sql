SET search_path = credit, pg_catalog;

-- Финансовые показатели и задолженность агрегируются отдельно.
CREATE MATERIALIZED VIEW mv_risk AS
WITH latest AS (
    SELECT DISTINCT ON (borrower_id) borrower_id, report_year, revenue, net_profit
    FROM financial_reports ORDER BY borrower_id, report_year DESC
), balances AS (
    SELECT borrower_id, sum(outstanding) AS debt, count(*) AS contracts_count
    FROM v_portfolio GROUP BY borrower_id
)
SELECT b.borrower_id, f.report_year, f.revenue, f.net_profit,
       coalesce(s.contracts_count, 0) AS contracts_count, coalesce(s.debt, 0) AS debt,
       round(coalesce(s.debt, 0) / nullif(f.revenue, 0), 5) AS debt_ratio,
       risk_band(coalesce(s.debt, 0), f.revenue) AS risk_level
FROM borrowers b
LEFT JOIN latest f USING (borrower_id)
LEFT JOIN balances s USING (borrower_id)
WITH NO DATA;

REFRESH MATERIALIZED VIEW mv_risk;

-- Q1. Пять заёмщиков с максимальной чистой прибылью за последний отчётный год и их долг
WITH leaders AS (
    SELECT borrower_id, report_year, net_profit
    FROM financial_reports
    WHERE report_year = (SELECT max(report_year) FROM financial_reports)
    ORDER BY net_profit DESC, borrower_id LIMIT 5
)
SELECT l.borrower_id, l.report_year, l.net_profit, coalesce(sum(c.outstanding), 0) AS debt
FROM leaders l
LEFT JOIN applications a USING (borrower_id)
LEFT JOIN contracts c USING (application_id)
GROUP BY l.borrower_id, l.report_year, l.net_profit
ORDER BY l.net_profit DESC, l.borrower_id;

-- Q2. Договоры с покрытием ниже 80 процентов, включая договоры без залога
SELECT c.contract_id, c.principal, coalesce(v.amount, 0) AS collateral_total,
       round(100 * coalesce(v.amount, 0) / c.principal, 2) AS coverage_pct,
       rank() OVER (ORDER BY 0.8 * c.principal - coalesce(v.amount, 0) DESC) AS gap_rank
FROM contracts c
LEFT JOIN (
    SELECT contract_id, sum(valuation) AS amount FROM collateral GROUP BY contract_id
) v USING (contract_id)
WHERE coalesce(v.amount, 0) < 0.8 * c.principal
ORDER BY gap_rank, c.contract_id;

-- Q3. Размер портфеля и доля непогашенного остатка по кредитным продуктам
SELECT product, count(*) AS contracts, sum(principal) AS issued, sum(outstanding) AS debt,
       round(100 * sum(outstanding) / sum(principal), 2) AS unpaid_pct
FROM v_portfolio GROUP BY product ORDER BY debt DESC, product;

-- Q4. Сколько платежей внесено более чем на 30 дней позже срока в каждом месяце модели
SELECT date_trunc('month', date '2026-01-01' + due_day)::date AS due_month,
       count(*) AS late_rows, count(DISTINCT previous_id) AS loans,
       sum(paid_amount) AS amount, round(avg(paid_day - due_day), 1) AS avg_delay
FROM payments
WHERE paid_day - due_day > 30
GROUP BY due_month ORDER BY due_month;

-- Q5. Как распределена внутренняя задолженность по уровням риска
SELECT risk_level, count(*) AS borrowers, sum(debt) AS debt,
       round(100 * sum(debt) / nullif(sum(sum(debt)) OVER (), 0), 2) AS debt_pct
FROM mv_risk GROUP BY risk_level ORDER BY debt DESC, risk_level;

-- Q6. Внешние кредиты с просрочкой более 90 дней по валютам и видам кредита
SELECT currency, loan_type, count(*) AS loans, count(DISTINCT borrower_id) AS borrowers,
       count(debt) AS known_balances, sum(debt) AS reported_debt, max(overdue_days) AS max_delay
FROM bureau_loans WHERE overdue_days > 90
GROUP BY currency, loan_type ORDER BY loans DESC, currency, loan_type;

-- Q7. Повторные отказы за последние 90 дней перед текущей заявкой и частота проблем с оплатой
WITH refused AS (
    SELECT borrower_id, count(*) AS refusals
    FROM previous_applications
    WHERE decision = 'Refused' AND decision_day BETWEEN -90 AND 0
    GROUP BY borrower_id HAVING count(*) >= 2
)
SELECT r.refusals, count(*) AS applications, round(100 * avg(a.target), 2) AS problem_pct
FROM refused r JOIN applications a USING (borrower_id)
GROUP BY r.refusals ORDER BY r.refusals;

-- Q8. Доля проблемных заявок по типу дохода и квартилю отношения кредита к доходу
WITH ranked AS (
    SELECT b.income_type, a.target, a.credit_amount / a.income AS ratio,
           ntile(4) OVER (PARTITION BY b.income_type
                          ORDER BY a.credit_amount / a.income, a.application_id) AS quartile
    FROM applications a JOIN borrowers b USING (borrower_id) WHERE a.income > 0
)
SELECT income_type, quartile, count(*) AS applications, round(avg(ratio), 2) AS avg_ratio,
       round(100 * avg(target), 2) AS problem_pct
FROM ranked GROUP BY income_type, quartile ORDER BY income_type, quartile;
