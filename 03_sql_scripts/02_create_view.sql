
-- =========================================
-- PROJECT: Digital Wallet Transaction
--          & User Retention Analysis
-- STEP 6: Create Analytics-ready View
-- =========================================

USE MoMo_Analytics;
GO

CREATE OR ALTER VIEW dbo.clean_transactions
AS

-- CTE 1: Standardize data types

WITH standardized AS (
    SELECT
        NULLIF(TRIM(transaction_id), '')
            AS transaction_id,

        NULLIF(TRIM(user_id), '')
            AS user_id,

        TRY_CONVERT(
            DATETIME2(0),
            transaction_datetime, 120
        ) AS transaction_datetime,

        TRY_CONVERT(
            DATE,
            transaction_date, 23
        ) AS transaction_date,

        TRY_CONVERT(
            DECIMAL(18,2),
            NULLIF(TRIM(amount), '')
        ) AS amount,

        CASE UPPER(TRIM(status))
            WHEN 'SUCCESSFUL' THEN 'Successful'
            WHEN 'FAILED' THEN 'Failed'
            WHEN 'PENDING' THEN 'Pending'
            ELSE NULL
        END AS status,

        NULLIF(TRIM(product_category), '')
            AS product_category,

        NULLIF(TRIM(payment_method), '')
            AS payment_method,

        TRY_CONVERT(
            DECIMAL(18,2),
            NULLIF(TRIM(transaction_fee), '')
        ) AS transaction_fee,

        TRY_CONVERT(
            DECIMAL(18,2),
            NULLIF(TRIM(cashback), '')
        ) AS cashback

    FROM dbo.stg_transactions
),

-- CTE 2: Identify duplicate IDs

duplicate_check AS (
    SELECT *,
        COUNT(*) OVER (
            PARTITION BY transaction_id
        ) AS id_count
    FROM standardized
)

-- Final output: Valid transactions

SELECT
    transaction_id,
    user_id,
    transaction_datetime,
    transaction_date,
    amount,
    status,
    product_category,
    payment_method,
    transaction_fee,
    cashback

FROM duplicate_check

WHERE transaction_id IS NOT NULL
    AND user_id IS NOT NULL
    AND transaction_datetime IS NOT NULL
    AND transaction_date IS NOT NULL
    AND CAST(transaction_datetime AS DATE)
        = transaction_date
    AND amount > 0
    AND status IS NOT NULL
    AND product_category IS NOT NULL
    AND payment_method IS NOT NULL
    AND transaction_fee >= 0
    AND cashback >= 0
    AND id_count = 1;
GO

-- Step 6.1: Preview analytics-ready data

SELECT TOP 10 *
FROM dbo.clean_transactions
ORDER BY transaction_datetime, transaction_id;

-- Step 6.2: Validate data completeness

SELECT
    (SELECT COUNT(*)
     FROM dbo.stg_transactions)
        AS staging_rows,

    (SELECT COUNT(*)
     FROM dbo.clean_transactions)
        AS clean_rows,

    (SELECT COUNT(*)
     FROM dbo.stg_transactions)
    -
    (SELECT COUNT(*)
     FROM dbo.clean_transactions)
        AS excluded_rows;

-- Step 6.3: Verify analytics view data types

SELECT
    ORDINAL_POSITION AS column_order,
    COLUMN_NAME AS column_name,
    DATA_TYPE AS data_type,
    NUMERIC_PRECISION AS numeric_precision,
    NUMERIC_SCALE AS numeric_scale
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
    AND TABLE_NAME = 'clean_transactions'
ORDER BY ORDINAL_POSITION;