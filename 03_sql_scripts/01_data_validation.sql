-- PROJECT: Digital Wallet Transaction & Retention Analysis
-- DAY 1: SQL Server Setup & Data Validation

-- Step 1: Verify SQL Server connection
SELECT
    @@SERVERNAME AS server_name,
    DB_NAME() AS current_database,
    @@VERSION AS sql_server_version;
-- Step 2: Create a dedicated project database

USE master;
GO

IF DB_ID('MoMo_Analytics') IS NULL
BEGIN
    CREATE DATABASE MoMo_Analytics;
END;
GO

USE MoMo_Analytics;
GO

-- Verify the current database
SELECT DB_NAME() AS current_database;

-- =========================================
-- Step 3: Create Staging Table
-- Purpose: Store CSV data before validation
-- and data type conversion.
-- =========================================

USE MoMo_Analytics;
GO

IF OBJECT_ID('dbo.stg_transactions', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.stg_transactions (
        transaction_id        NVARCHAR(100),
        user_id               NVARCHAR(100),
        transaction_datetime  NVARCHAR(100),
        transaction_date      NVARCHAR(100),
        amount                NVARCHAR(100),
        status                NVARCHAR(100),
        product_category      NVARCHAR(200),
        payment_method        NVARCHAR(200),
        transaction_fee       NVARCHAR(100),
        cashback              NVARCHAR(100)
    );
END;
GO

-- Verify the staging table
SELECT *
FROM dbo.stg_transactions;

-- Verify staging table structure

SELECT
    ORDINAL_POSITION AS column_order,
    COLUMN_NAME AS column_name,
    DATA_TYPE AS data_type,
    CHARACTER_MAXIMUM_LENGTH AS max_length
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'dbo'
    AND TABLE_NAME = 'stg_transactions'
ORDER BY ORDINAL_POSITION;

-- =========================================
-- Step 4: Import cleaned CSV into SQL Server
-- =========================================

USE MoMo_Analytics;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.stg_transactions)
BEGIN

    BULK INSERT dbo.stg_transactions
    FROM 'D:\MOMO DATA ANALYTICS PROJECT 01 FOR MOMO TALENT 2027\02_clean_data\clean_transactions.csv'
    WITH (
        FORMAT = 'CSV',
        FIRSTROW = 2,
        FIELDTERMINATOR = ',',
        ROWTERMINATOR = '\n',
        CODEPAGE = '65001',
        TABLOCK
    );

END
ELSE
BEGIN
    PRINT 'Staging table already contains data.';
END;
GO

-- Verify imported records

SELECT COUNT(*) AS imported_rows
FROM dbo.stg_transactions;

-- =========================================
-- Step 5.1: Preview imported data
-- =========================================

USE MoMo_Analytics;
GO

SELECT TOP 10 *
FROM dbo.stg_transactions
ORDER BY transaction_datetime, transaction_id;

-- =========================================
-- Step 5.2: Cross-platform Data Reconciliation
-- Compare SQL results with Excel audit results
-- =========================================

SELECT
    COUNT(*) AS total_transactions,

    COUNT(DISTINCT transaction_id)
        AS distinct_transaction_ids,

    COUNT(DISTINCT user_id)
        AS distinct_users,

    SUM(TRY_CONVERT(DECIMAL(18,2), amount))
        AS total_transaction_amount,

    SUM(CASE WHEN status = 'Successful'
        THEN 1 ELSE 0 END)
        AS successful_transactions,

    SUM(CASE WHEN status = 'Failed'
        THEN 1 ELSE 0 END)
        AS failed_transactions,

    SUM(CASE WHEN status = 'Pending'
        THEN 1 ELSE 0 END)
        AS pending_transactions,

    SUM(CASE WHEN status = 'Successful'
        THEN TRY_CONVERT(DECIMAL(18,2), amount)
        ELSE 0 END)
        AS total_payment_volume,

    MIN(TRY_CONVERT(DATETIME2(0),
        transaction_datetime, 120))
        AS earliest_transaction,

    MAX(TRY_CONVERT(DATETIME2(0),
        transaction_datetime, 120))
        AS latest_transaction

FROM dbo.stg_transactions;

-- =========================================
-- Step 5.3: Data Quality Validation
-- Objective: Identify invalid records before
-- creating the analytics-ready view.
-- =========================================

USE MoMo_Analytics;
GO

SELECT
    COUNT(*) - COUNT(DISTINCT transaction_id)
        AS duplicate_or_null_ids,

    SUM(CASE
        WHEN NULLIF(TRIM(user_id), '') IS NULL
        THEN 1 ELSE 0 END)
        AS missing_user_ids,

    SUM(CASE
        WHEN TRY_CONVERT(DECIMAL(18,2),
            NULLIF(TRIM(amount), '')) IS NULL
        THEN 1 ELSE 0 END)
        AS invalid_amounts,

    SUM(CASE
        WHEN TRY_CONVERT(DECIMAL(18,2), amount) <= 0
        THEN 1 ELSE 0 END)
        AS non_positive_amounts,

    SUM(CASE
        WHEN TRY_CONVERT(DATETIME2(0),
            transaction_datetime, 120) IS NULL
        THEN 1 ELSE 0 END)
        AS invalid_datetimes,

    SUM(CASE
        WHEN TRY_CONVERT(DATE,
            transaction_date, 23) IS NULL
        THEN 1 ELSE 0 END)
        AS invalid_dates,

    SUM(CASE
        WHEN CAST(TRY_CONVERT(DATETIME2(0),
            transaction_datetime, 120) AS DATE)
            <> TRY_CONVERT(DATE, transaction_date, 23)
        THEN 1 ELSE 0 END)
        AS date_mismatches,

    SUM(CASE
        WHEN TRY_CONVERT(DECIMAL(18,2),
            NULLIF(TRIM(transaction_fee), '')) IS NULL
        THEN 1 ELSE 0 END)
        AS invalid_fees,

    SUM(CASE
        WHEN TRY_CONVERT(DECIMAL(18,2),
            NULLIF(TRIM(cashback), '')) IS NULL
        THEN 1 ELSE 0 END)
        AS invalid_cashback,

    SUM(CASE
        WHEN status IS NULL
          OR status NOT IN (
            'Successful', 'Failed', 'Pending'
          )
        THEN 1 ELSE 0 END)
        AS invalid_status

FROM dbo.stg_transactions;

-- =============================================
-- DAY 2: ADVANCED SQL & BUSINESS ANALYSIS
-- Verify database and analytics-ready data
-- =============================================

USE MoMo_Analytics;
GO

SELECT
    DB_NAME() AS current_database,
    COUNT(*) AS total_transactions,
    COUNT(DISTINCT user_id) AS distinct_users,
    SUM(CASE
        WHEN status = 'Successful'
        THEN 1 ELSE 0
    END) AS successful_transactions,
    SUM(CASE
        WHEN status = 'Successful'
        THEN amount ELSE 0
    END) AS total_payment_volume
FROM dbo.clean_transactions;

-- =============================================
-- Q2: Payment Method Performance Analysis
-- Business Objective:
-- Evaluate payment efficiency and identify
-- major contributors to payment failures.
-- =============================================

USE MoMo_Analytics;
GO

-- CTE 1: Aggregate payment metrics

WITH payment_metrics AS (
    SELECT
        payment_method,

        COUNT(*) AS total_transactions,

        SUM(CASE
            WHEN status = 'Successful'
            THEN 1 ELSE 0
        END) AS successful_transactions,

        SUM(CASE
            WHEN status = 'Failed'
            THEN 1 ELSE 0
        END) AS failed_transactions,

        SUM(CASE
            WHEN status = 'Pending'
            THEN 1 ELSE 0
        END) AS pending_transactions,

        SUM(CASE
            WHEN status = 'Successful'
            THEN amount ELSE 0
        END) AS total_payment_volume

    FROM dbo.clean_transactions

    GROUP BY payment_method
),

-- CTE 2: Calculate performance rates

payment_rates AS (
    SELECT *,

        100.0 * successful_transactions
        / NULLIF(total_transactions, 0)
            AS success_rate,

        100.0 * failed_transactions
        / NULLIF(total_transactions, 0)
            AS failure_rate

    FROM payment_metrics
),

-- CTE 3: Calculate shares and rankings

payment_rankings AS (
    SELECT *,

        100.0 * total_payment_volume
        / NULLIF(
            SUM(total_payment_volume) OVER (), 0
        ) AS tpv_share,

        100.0 * failed_transactions
        / NULLIF(
            SUM(failed_transactions) OVER (), 0
        ) AS failure_contribution,

        DENSE_RANK() OVER (
            ORDER BY success_rate DESC
        ) AS success_rank,

        DENSE_RANK() OVER (
            ORDER BY total_payment_volume DESC
        ) AS tpv_rank

    FROM payment_rates
)

-- Final output

SELECT
    payment_method,
    total_transactions,
    successful_transactions,
    failed_transactions,
    pending_transactions,
    total_payment_volume,

    CAST(success_rate AS DECIMAL(10,2))
        AS success_rate_pct,

    CAST(failure_rate AS DECIMAL(10,2))
        AS failure_rate_pct,

    CAST(tpv_share AS DECIMAL(10,2))
        AS tpv_share_pct,

    CAST(failure_contribution AS DECIMAL(10,2))
        AS failure_contribution_pct,

    success_rank,
    tpv_rank

FROM payment_rankings

ORDER BY success_rank, payment_method;