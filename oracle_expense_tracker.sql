-- PROJECT 09: PERSONAL EXPENSE TRACKER AND BUDGET DASHBOARD
-- Oracle SQL / PL-SQL | Run in SQL Developer as your project schema user

CREATE TABLE expense_transactions (
    transaction_id   VARCHAR2(20) PRIMARY KEY,
    expense_date     DATE NOT NULL,
    description      VARCHAR2(120),
    category         VARCHAR2(40),
    transaction_type VARCHAR2(10) CHECK (transaction_type IN ('Expense','Refund')),
    amount           NUMBER(12,2) CHECK (amount >= 0),
    payment_method   VARCHAR2(30)
);

CREATE TABLE monthly_budgets (
    budget_month DATE PRIMARY KEY,
    budget_amount NUMBER(12,2) NOT NULL CHECK (budget_amount >= 0)
);

-- Example monthly budget for every month in the sample year.
INSERT INTO monthly_budgets
SELECT ADD_MONTHS(DATE '2026-01-01', LEVEL-1), 15000
FROM dual CONNECT BY LEVEL <= 12;
COMMIT;

-- Import expenses_raw.csv into EXPENSE_TRANSACTIONS using SQL Developer:
-- Right-click table > Import Data > select CSV > map columns.
-- Map date column using YYYY-MM-DD and use EXPENSE_DATE as the target DATE column.

CREATE OR REPLACE VIEW v_monthly_expense_summary AS
SELECT TRUNC(t.expense_date, 'MM') AS expense_month,
       SUM(CASE WHEN t.transaction_type='Expense' THEN t.amount ELSE 0 END) AS gross_expenses,
       SUM(CASE WHEN t.transaction_type='Refund' THEN t.amount ELSE 0 END) AS refunds,
       SUM(CASE WHEN t.transaction_type='Expense' THEN t.amount ELSE -t.amount END) AS net_spend,
       COUNT(*) AS transaction_count
FROM expense_transactions t
GROUP BY TRUNC(t.expense_date, 'MM');

CREATE OR REPLACE VIEW v_category_expense_summary AS
SELECT NVL(category, 'Uncategorised') AS category,
       SUM(CASE WHEN transaction_type='Expense' THEN amount ELSE -amount END) AS net_spend,
       COUNT(*) AS transaction_count
FROM expense_transactions
GROUP BY NVL(category, 'Uncategorised');

CREATE OR REPLACE PROCEDURE check_monthly_budget(p_month IN DATE) AS
    v_spend  NUMBER(12,2);
    v_budget NUMBER(12,2);
BEGIN
    SELECT NVL(SUM(CASE WHEN transaction_type='Expense' THEN amount ELSE -amount END),0)
      INTO v_spend
      FROM expense_transactions
     WHERE expense_date >= TRUNC(p_month,'MM')
       AND expense_date < ADD_MONTHS(TRUNC(p_month,'MM'),1);

    SELECT budget_amount INTO v_budget
      FROM monthly_budgets
     WHERE budget_month = TRUNC(p_month,'MM');

    IF v_spend > v_budget THEN
        DBMS_OUTPUT.PUT_LINE('BUDGET BREACH: Net spend = '||TO_CHAR(v_spend,'FM9999990.00')||
                             ', Budget = '||TO_CHAR(v_budget,'FM9999990.00'));
    ELSE
        DBMS_OUTPUT.PUT_LINE('WITHIN BUDGET: Net spend = '||TO_CHAR(v_spend,'FM9999990.00')||
                             ', Budget = '||TO_CHAR(v_budget,'FM9999990.00'));
    END IF;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('No budget configured for '||TO_CHAR(p_month,'YYYY-MM'));
END;
/

-- Useful analysis queries
-- 1. Monthly spend vs budget
SELECT s.expense_month, s.gross_expenses, s.refunds, s.net_spend,
       b.budget_amount,
       CASE WHEN s.net_spend > b.budget_amount THEN 'OVER BUDGET' ELSE 'WITHIN BUDGET' END AS budget_status
FROM v_monthly_expense_summary s
LEFT JOIN monthly_budgets b ON b.budget_month = s.expense_month
ORDER BY s.expense_month;

-- 2. Category-wise spending
SELECT * FROM v_category_expense_summary ORDER BY net_spend DESC;

-- 3. Payment method analysis
SELECT payment_method,
       SUM(CASE WHEN transaction_type='Expense' THEN amount ELSE -amount END) AS net_spend,
       COUNT(*) AS transaction_count
FROM expense_transactions
GROUP BY payment_method
ORDER BY net_spend DESC;

-- 4. Transactions that fall on month-end dates (boundary test)
SELECT transaction_id, expense_date, amount, transaction_type
FROM expense_transactions
WHERE expense_date = LAST_DAY(expense_date)
ORDER BY expense_date;

-- 5. Run the budget check for December 2026
SET SERVEROUTPUT ON;
BEGIN
    check_monthly_budget(DATE '2026-12-01');
END;
/
