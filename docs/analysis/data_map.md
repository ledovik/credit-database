# Карта данных

A = application_train.csv, P = previous_application.csv, B = bureau.csv, I = installments_payments.csv. Источник seed.sql обозначает модельные значения. Примеры взяты из загруженной БД. Для журнала показаны фрагменты теста в транзакции с откатом. Признак уникальности относится к одному столбцу. В financial_reports первичный ключ составной (borrower_id, report_year), в guarantors действует UNIQUE (contract_id, email).

КТ означает условную коммерческую тайну учебного банка, ПДн обозначает поля, которые содержали бы персональные данные в рабочей системе. Привязка по техническому идентификатору и квазиидентификаторы требуют защиты и после исключения контактов. Имена и адреса в проекте синтетические. Категория «Открытые» относится к общему справочнику продуктов. Условия распространения самих файлов Kaggle определяет источник.

| Источник данных | Сущность | Атрибут | Тип данных | Пример значения | Обязательность | Уникальность | Категория данных | Ключ |
|---|---|---|---|---|---|---|---|---|
| A.SK_ID_CURR | borrowers | borrower_id | integer | 100002 | Да | Да | КТ | PK |
| A.NAME_INCOME_TYPE | borrowers | income_type | text | Working | Да | Нет | КТ | - |
| A.CNT_CHILDREN | borrowers | children | smallint | 0 | Да | Нет | КТ | - |
| borrowers.borrower_id | contacts | borrower_id | integer | 100002 | Да | Да | ПДн | PK, FK → borrowers |
| seed.sql | contacts | display_name | text | Клиент 100002 | Да | Нет | ПДн | - |
| seed.sql | contacts | email | text | borrower100002@example.invalid | Да | Да | ПДн | - |
| IDENTITY | products | product_id | smallint | 1 | Да | Да | Открытые | PK |
| A+P.NAME_CONTRACT_TYPE | products | name | text | Cash loans | Да | Да | Открытые | - |
| A.SK_ID_CURR | applications | application_id | integer | 100002 | Да | Да | КТ | PK |
| A.SK_ID_CURR | applications | borrower_id | integer | 100002 | Да | Нет | КТ | FK → borrowers |
| A.NAME_CONTRACT_TYPE→products | applications | product_id | smallint | 1 | Да | Нет | КТ | FK → products |
| A.AMT_INCOME_TOTAL | applications | income | numeric(18,3) | 202500.000 | Да | Нет | КТ | - |
| A.AMT_CREDIT | applications | credit_amount | numeric(18,3) | 406597.500 | Да | Нет | КТ | - |
| A.TARGET | applications | target | smallint | 1 | Да | Нет | КТ | - |
| P.SK_ID_PREV | previous_applications | previous_id | integer | 1000001 | Да | Да | КТ | PK |
| P.SK_ID_CURR | previous_applications | borrower_id | integer | 158271 | Да | Нет | КТ | FK → borrowers |
| P.NAME_CONTRACT_TYPE→products | previous_applications | product_id | smallint | 10 | Да | Нет | КТ | FK → products |
| P.NAME_CONTRACT_STATUS | previous_applications | decision | text | Approved | Да | Нет | КТ | - |
| P.DAYS_DECISION | previous_applications | decision_day | integer | -299 | Да | Нет | КТ | - |
| P.AMT_APPLICATION | previous_applications | requested | numeric(18,3) | 58905.000 | Нет | Нет | КТ | - |
| B.SK_ID_BUREAU | bureau_loans | bureau_id | integer | 5000000 | Да | Да | КТ | PK |
| B.SK_ID_CURR | bureau_loans | borrower_id | integer | 166497 | Да | Нет | КТ | FK → borrowers |
| B.CREDIT_ACTIVE | bureau_loans | status | text | Closed | Да | Нет | КТ | - |
| B.CREDIT_CURRENCY | bureau_loans | currency | text | currency 1 | Да | Нет | КТ | - |
| B.CREDIT_TYPE | bureau_loans | loan_type | text | Consumer credit | Да | Нет | КТ | - |
| B.CREDIT_DAY_OVERDUE | bureau_loans | overdue_days | integer | 0 | Да | Нет | КТ | - |
| B.AMT_CREDIT_SUM_DEBT | bureau_loans | debt | numeric(18,3) | 0.000 | Нет | Нет | КТ | - |
| I.номер_записи | payments | source_row | bigint | 1 | Да | Да | КТ | PK |
| I.SK_ID_PREV | payments | previous_id | integer | 1054186 | Да | Нет | КТ | FK → previous_applications |
| I.NUM_INSTALMENT_VERSION | payments | schedule_version | integer | 1 | Да | Нет | КТ | - |
| I.NUM_INSTALMENT_NUMBER | payments | installment_no | integer | 6 | Да | Нет | КТ | - |
| I.DAYS_INSTALMENT | payments | due_day | integer | -1180 | Да | Нет | КТ | - |
| I.DAYS_ENTRY_PAYMENT | payments | paid_day | integer | -1187 | Нет | Нет | КТ | - |
| I.AMT_INSTALMENT | payments | due_amount | numeric(18,3) | 6948.360 | Да | Нет | КТ | - |
| I.AMT_PAYMENT | payments | paid_amount | numeric(18,3) | 6948.360 | Нет | Нет | КТ | - |
| applications.borrower_id | financial_reports | borrower_id | integer | 100002 | Да | Нет | КТ | часть PK, FK → borrowers |
| seed.sql | financial_reports | report_year | smallint | 2025 | Да | Нет | КТ | часть PK |
| seed.sql | financial_reports | revenue | numeric(18,2) | 2194827.75 | Да | Нет | КТ | - |
| seed.sql | financial_reports | net_profit | numeric(18,2) | 43896.56 | Да | Нет | КТ | - |
| IDENTITY | contracts | contract_id | bigint | 1 | Да | Да | КТ | PK |
| applications.application_id | contracts | application_id | integer | 100002 | Да | Да | КТ | FK → applications |
| seed.sql | contracts | issued_on | date | 2026-01-01 | Да | Нет | КТ | - |
| applications.credit_amount | contracts | principal | numeric(18,2) | 406597.50 | Да | Нет | КТ | - |
| seed.sql | contracts | outstanding | numeric(18,2) | 280552.28 | Да | Нет | КТ | - |
| IDENTITY | collateral | asset_id | bigint | 1 | Да | Да | КТ | PK |
| contracts.contract_id | collateral | contract_id | bigint | 1 | Да | Нет | КТ | FK → contracts |
| seed.sql | collateral | kind | text | Оборудование | Да | Нет | КТ | - |
| seed.sql | collateral | valuation | numeric(18,2) | 370003.73 | Да | Нет | КТ | - |
| IDENTITY | guarantors | guarantor_id | bigint | 1 | Да | Да | ПДн | PK |
| contracts.contract_id | guarantors | contract_id | bigint | 3 | Да | Нет | ПДн | FK → contracts |
| seed.sql | guarantors | display_name | text | Поручитель 100004 | Да | Нет | ПДн | - |
| seed.sql | guarantors | email | text | surety100004@example.invalid | Да | Нет | ПДн | - |
| IDENTITY | audit_log | event_id | bigint | генерируется | Да | Да | ПДн и КТ | PK |
| clock_timestamp() | audit_log | changed_at | timestamp with time zone | момент события | Да | Нет | ПДн и КТ | - |
| session_user | audit_log | login_name | text | postgres | Да | Нет | ПДн и КТ | - |
| роль_сеанса | audit_log | actor | text | hc_manager | Да | Нет | ПДн и КТ | - |
| TG_TABLE_NAME | audit_log | table_name | text | contacts | Да | Нет | ПДн и КТ | - |
| TG_OP | audit_log | operation | text | UPDATE | Да | Нет | ПДн и КТ | - |
| OLD | audit_log | old_data | jsonb | {"email":"test@example.invalid", …} | Нет | Нет | ПДн и КТ | - |
| NEW | audit_log | new_data | jsonb | {"email":"new@example.invalid", …} | Нет | Нет | ПДн и КТ | - |

## Производные объекты

- v_portfolio выводит borrower_id, contract_id, product, issued_on, principal, outstanding и target из applications, contracts и products. Ключ строки определяется договором.
- mv_risk содержит borrower_id, report_year, revenue, net_profit, contracts_count, debt, debt_ratio и risk_level. По заёмщику берётся последний отчёт и отдельно суммируется долг. При отсутствии отчёта поля отчётности и коэффициент могут быть NULL. Обе выборки относятся к КТ.
