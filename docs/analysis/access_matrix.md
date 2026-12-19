# Матрица доступа

Групповые роли PostgreSQL создаются с NOLOGIN. Все получают USAGE на схему credit. Индивидуальной учётной записи в учебной базе выдаётся членство в одной группе. Владелец схемы разворачивает базу и выполняет проверки. Назначение каждой роли определено внутренними правилами модели.

- М1. Кредитный менеджер ведёт контакты и обеспечение, оформляет договоры, корректирует остаток. Доступ к истории других кредиторов и аудиту исключён.
- М2. Риск-менеджер анализирует числовые показатели и историю. Имена, контакты, журнал и изменения записей ему не требуются.
- М3. Аналитик строит показатели по представлениям. В выгрузке отсутствуют имена и адреса, остаются технические номера.
- М4. Аудитор читает журнал с историческими снимками и проверяет действия. Право изменять журнал исключено.
- М5. Администратор справочника управляет продуктами и обновляет витрину через функцию без права читать её содержимое. Установку схемы и настройку сервера выполняет владелец стенда.

Основания М1-М5 представляют внутренние правила разграничения доступа. Их связь с законодательством описана в [требованиях к защите](protection.md). В строках с ограниченным UPDATE все остальные столбцы защищены. В представлениях изменение данных запрещено для всех групп.

| Сущность | Категория данных | Роль | Разрешённые операции | Запрещённые операции | Основание ограничения |
|---|---|---|---|---|---|
| borrowers | КТ | hc_manager | SELECT | INSERT, UPDATE, DELETE | М1 |
| borrowers | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| borrowers | КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| borrowers | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| borrowers | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| contacts | ПДн | hc_manager | SELECT, INSERT, UPDATE (email) | DELETE, UPDATE остальных полей | М1 |
| contacts | ПДн | hc_risk | Нет | SELECT, INSERT, UPDATE, DELETE | М2 |
| contacts | ПДн | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| contacts | ПДн | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| contacts | ПДн | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| products | Открытые | hc_manager | SELECT | INSERT, UPDATE, DELETE | М1 |
| products | Открытые | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| products | Открытые | hc_analyst | SELECT | INSERT, UPDATE, DELETE | М3 |
| products | Открытые | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| products | Открытые | hc_admin | SELECT, INSERT, UPDATE, DELETE | Нет | М5 |
| applications | КТ | hc_manager | SELECT | INSERT, UPDATE, DELETE | М1 |
| applications | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| applications | КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| applications | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| applications | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| previous_applications | КТ | hc_manager | Нет | SELECT, INSERT, UPDATE, DELETE | М1 |
| previous_applications | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| previous_applications | КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| previous_applications | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| previous_applications | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| bureau_loans | КТ | hc_manager | Нет | SELECT, INSERT, UPDATE, DELETE | М1 |
| bureau_loans | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| bureau_loans | КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| bureau_loans | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| bureau_loans | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| payments | КТ | hc_manager | Нет | SELECT, INSERT, UPDATE, DELETE | М1 |
| payments | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| payments | КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| payments | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| payments | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| financial_reports | КТ | hc_manager | Нет | SELECT, INSERT, UPDATE, DELETE | М1 |
| financial_reports | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| financial_reports | КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| financial_reports | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| financial_reports | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| contracts | КТ | hc_manager | SELECT, INSERT, UPDATE (outstanding) | DELETE, UPDATE остальных полей | М1 |
| contracts | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| contracts | КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| contracts | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| contracts | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| collateral | КТ | hc_manager | SELECT, INSERT, UPDATE, DELETE | Нет | М1 |
| collateral | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| collateral | КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| collateral | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| collateral | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| guarantors | ПДн | hc_manager | SELECT, INSERT | UPDATE, DELETE | М1 |
| guarantors | ПДн | hc_risk | Нет | SELECT, INSERT, UPDATE, DELETE | М2 |
| guarantors | ПДн | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| guarantors | ПДн | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| guarantors | ПДн | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| audit_log | ПДн и КТ | hc_manager | Нет | SELECT, INSERT, UPDATE, DELETE | М1 |
| audit_log | ПДн и КТ | hc_risk | Нет | SELECT, INSERT, UPDATE, DELETE | М2 |
| audit_log | ПДн и КТ | hc_analyst | Нет | SELECT, INSERT, UPDATE, DELETE | М3 |
| audit_log | ПДн и КТ | hc_auditor | SELECT | INSERT, UPDATE, DELETE | М4 |
| audit_log | ПДн и КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| v_portfolio | КТ | hc_manager | Нет | SELECT, INSERT, UPDATE, DELETE | М1 |
| v_portfolio | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| v_portfolio | КТ | hc_analyst | SELECT | INSERT, UPDATE, DELETE | М3 |
| v_portfolio | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| v_portfolio | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |
| mv_risk | КТ | hc_manager | Нет | SELECT, INSERT, UPDATE, DELETE | М1 |
| mv_risk | КТ | hc_risk | SELECT | INSERT, UPDATE, DELETE | М2 |
| mv_risk | КТ | hc_analyst | SELECT | INSERT, UPDATE, DELETE | М3 |
| mv_risk | КТ | hc_auditor | Нет | SELECT, INSERT, UPDATE, DELETE | М4 |
| mv_risk | КТ | hc_admin | Нет | SELECT, INSERT, UPDATE, DELETE | М5 |

## Дополнительные права

У hc_manager есть USAGE на последовательности договоров, залогов и поручителей, у hc_admin на последовательность продуктов. Для hc_risk доступны borrower_risk(integer) и risk_band(numeric, numeric), для hc_admin доступна refresh_mart(). Триггерные функции вызываются сервером. Общие права PUBLIC на схему, таблицы, последовательности и функции проекта отозваны.

Проверка выполняется в sql/tests.sql через SET LOCAL ROLE. Ожидаемые отказы проверяются по коду 42501. Реальный вывод сохранён в [протоколе](../performance/tests.txt).
