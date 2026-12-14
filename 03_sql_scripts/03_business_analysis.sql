-- =============================================
-- PROJECT: Digital Wallet Transaction
--          & User Retention Analysis
-- Q1: Monthly KPI & Growth Analysis
-- =============================================

USE MoMo_Analytics;
GO

-- CTE 1: Aggregate monthly business KPIs

WITH monthly_kpi AS (
    SELECT
        DATEFROMPARTS(
            YEAR(transaction_date),
            MONTH(transaction_date),
            1
        ) AS transaction_month,

        COUNT(*) AS total_transactions,

        SUM(CASE
            WHEN status = 'Successful'
            THEN 1 ELSE 0
        END) AS successful_transactions,

        SUM(CASE
            WHEN status = 'Successful'
            THEN amount ELSE 0
        END) AS total_payment_volume,

        COUNT(DISTINCT CASE
            WHEN status = 'Successful'
            THEN user_id
        END) AS monthly_active_users

    FROM dbo.clean_transactions

    GROUP BY
        DATEFROMPARTS(
            YEAR(transaction_date),
            MONTH(transaction_date),
            1
        )
),

-- CTE 2: Identify partial observation months

month_quality AS (
    SELECT *,
        CASE
            WHEN transaction_month IN (
                '20230801', '20240801'
            )
            THEN 1 ELSE 0
        END AS is_partial_month

    FROM monthly_kpi
),

-- CTE 3: Retrieve previous month KPIs

previous_month AS (
    SELECT *,

        LAG(transaction_month) OVER (
            ORDER BY transaction_month
        ) AS prev_month,

        LAG(successful_transactions) OVER (
            ORDER BY transaction_month
        ) AS prev_transactions,

        LAG(total_payment_volume) OVER (
            ORDER BY transaction_month
        ) AS prev_tpv,

        LAG(monthly_active_users) OVER (
            ORDER BY transaction_month
        ) AS prev_mau,

        LAG(is_partial_month) OVER (
            ORDER BY transaction_month
        ) AS prev_partial_month

    FROM month_quality
)

-- Final output: Monthly KPIs and MoM Growth

SELECT
    transaction_month,
    total_transactions,
    successful_transactions,
    total_payment_volume,
    monthly_active_users,
    is_partial_month,

    CAST(
        100.0 * successful_transactions
        / NULLIF(total_transactions, 0)
        AS DECIMAL(10,2)
    ) AS payment_success_rate_pct,

    CASE
        WHEN is_partial_month = 0
            AND prev_partial_month = 0
            AND DATEDIFF(
                MONTH, prev_month, transaction_month
            ) = 1
        THEN CAST(
            100.0 *
            (successful_transactions - prev_transactions)
            / NULLIF(prev_transactions, 0)
            AS DECIMAL(10,2)
        )
    END AS transaction_mom_growth_pct,

    CASE
        WHEN is_partial_month = 0
            AND prev_partial_month = 0
            AND DATEDIFF(
                MONTH, prev_month, transaction_month
            ) = 1
        THEN CAST(
            100.0 *
            (total_payment_volume - prev_tpv)
            / NULLIF(prev_tpv, 0)
            AS DECIMAL(10,2)
        )
    END AS tpv_mom_growth_pct,

    CASE
        WHEN is_partial_month = 0
            AND prev_partial_month = 0
            AND DATEDIFF(
                MONTH, prev_month, transaction_month
            ) = 1
        THEN CAST(
            100.0 *
            (monthly_active_users - prev_mau)
            / NULLIF(prev_mau, 0)
            AS DECIMAL(10,2)
        )
    END AS mau_mom_growth_pct

FROM previous_month

ORDER BY transaction_month;

-- =============================================
-- Q3: User Retention & Repeat Behavior
-- Objective: Measure repeat transactions,
-- time to second transaction and early retention.
-- =============================================

USE MoMo_Analytics;
GO

-- CTE 1: Determine observation cutoff

WITH observation_window AS (
    SELECT
        MAX(transaction_datetime) AS observation_end
    FROM dbo.clean_transactions
),

-- CTE 2: Sequence successful transactions

successful_sequence AS (
    SELECT
        user_id,
        transaction_id,
        transaction_datetime,

        ROW_NUMBER() OVER (
            PARTITION BY user_id
            ORDER BY transaction_datetime,
                     transaction_id
        ) AS transaction_number,

        LEAD(transaction_datetime) OVER (
            PARTITION BY user_id
            ORDER BY transaction_datetime,
                     transaction_id
        ) AS next_transaction_datetime,

        COUNT(*) OVER (
            PARTITION BY user_id
        ) AS user_transaction_count

    FROM dbo.clean_transactions

    WHERE status = 'Successful'
),

-- CTE 3: Identify first and second transactions

user_journey AS (
    SELECT
        user_id,

        transaction_datetime
            AS first_transaction,

        next_transaction_datetime
            AS second_transaction,

        user_transaction_count,

        DATEDIFF_BIG(
            SECOND,
            transaction_datetime,
            next_transaction_datetime
        ) / 86400.0 AS days_to_second_transaction

    FROM successful_sequence

    WHERE transaction_number = 1
),

-- CTE 4: Evaluate repeat behavior

retention_flags AS (
    SELECT
        u.*,

        CASE
            WHEN user_transaction_count >= 2
            THEN 1 ELSE 0
        END AS is_repeat_user,

        CASE
            WHEN DATEADD(DAY, 7, first_transaction)
                <= o.observation_end
            THEN 1 ELSE 0
        END AS eligible_7d,

        CASE
            WHEN DATEADD(DAY, 30, first_transaction)
                <= o.observation_end
            THEN 1 ELSE 0
        END AS eligible_30d,

        CASE
            WHEN second_transaction
                <= DATEADD(DAY, 7, first_transaction)
            THEN 1 ELSE 0
        END AS repeated_within_7d,

        CASE
            WHEN second_transaction
                <= DATEADD(DAY, 30, first_transaction)
            THEN 1 ELSE 0
        END AS repeated_within_30d

    FROM user_journey AS u

    CROSS JOIN observation_window AS o
),

-- CTE 5: Aggregate retention metrics

retention_summary AS (
    SELECT
        COUNT(*) AS successful_transacting_users,

        SUM(user_transaction_count)
            AS successful_transactions,

        SUM(CASE
            WHEN is_repeat_user = 0
            THEN 1 ELSE 0
        END) AS one_time_users,

        SUM(is_repeat_user)
            AS repeat_users,

        AVG(days_to_second_transaction)
            AS avg_days_to_second_transaction,

        SUM(eligible_7d)
            AS eligible_users_7d,

        SUM(CASE
            WHEN eligible_7d = 1
                AND repeated_within_7d = 1
            THEN 1 ELSE 0
        END) AS retained_users_7d,

        SUM(eligible_30d)
            AS eligible_users_30d,

        SUM(CASE
            WHEN eligible_30d = 1
                AND repeated_within_30d = 1
            THEN 1 ELSE 0
        END) AS retained_users_30d

    FROM retention_flags
)

-- Final output: User retention KPIs

SELECT
    successful_transacting_users,
    successful_transactions,
    one_time_users,
    repeat_users,

    CAST(
        100.0 * repeat_users
        / NULLIF(successful_transacting_users, 0)
        AS DECIMAL(10,2)
    ) AS repeat_user_rate_pct,

    CAST(
        avg_days_to_second_transaction
        AS DECIMAL(10,2)
    ) AS avg_days_to_second_transaction,

    eligible_users_7d,
    retained_users_7d,

    CAST(
        100.0 * retained_users_7d
        / NULLIF(eligible_users_7d, 0)
        AS DECIMAL(10,2)
    ) AS repeat_rate_7d_pct,

    eligible_users_30d,
    retained_users_30d,

    CAST(
        100.0 * retained_users_30d
        / NULLIF(eligible_users_30d, 0)
        AS DECIMAL(10,2)
    ) AS repeat_rate_30d_pct

FROM retention_summary;

-- =============================================
-- Q4: Monthly Cohort Retention Analysis
-- Objective: Analyze monthly user retention
-- across first-transaction cohorts.
-- =============================================

USE MoMo_Analytics;
GO

-- CTE 1: Identify observation boundaries

WITH observation_window AS (
    SELECT
        MIN(transaction_date) AS observation_start,
        MAX(transaction_date) AS observation_end
    FROM dbo.clean_transactions
),

-- CTE 2: Create user-level monthly activity

monthly_activity AS (
    SELECT DISTINCT
        user_id,

        DATEFROMPARTS(
            YEAR(transaction_date),
            MONTH(transaction_date),
            1
        ) AS activity_month

    FROM dbo.clean_transactions

    WHERE status = 'Successful'
),

-- CTE 3: Assign users to their first cohort

user_cohorts AS (
    SELECT
        user_id,
        activity_month,

        MIN(activity_month) OVER (
            PARTITION BY user_id
        ) AS cohort_month

    FROM monthly_activity
),

-- CTE 4: Calculate cohort size

cohort_sizes AS (
    SELECT
        cohort_month,
        COUNT(*) AS cohort_size

    FROM user_cohorts

    WHERE activity_month = cohort_month

    GROUP BY cohort_month
),

-- CTE 5: Count active users by cohort and month

cohort_activity AS (
    SELECT
        cohort_month,
        activity_month,

        DATEDIFF(
            MONTH,
            cohort_month,
            activity_month
        ) AS month_number,

        COUNT(DISTINCT user_id)
            AS active_users

    FROM user_cohorts

    GROUP BY
        cohort_month,
        activity_month
),

-- CTE 6: Generate month offsets (M0-M12)

month_offsets AS (
    SELECT month_number
    FROM (
        VALUES
            (0), (1), (2), (3),
            (4), (5), (6), (7),
            (8), (9), (10), (11),
            (12)
    ) AS m(month_number)
),

-- CTE 7: Create complete cohort-month grid

cohort_grid AS (
    SELECT
        c.cohort_month,
        c.cohort_size,
        m.month_number,

        DATEADD(
            MONTH,
            m.month_number,
            c.cohort_month
        ) AS activity_month

    FROM cohort_sizes AS c

    CROSS JOIN month_offsets AS m
),

-- CTE 8: Retain observable periods only

observable_grid AS (
    SELECT
        g.*,

        CASE
            WHEN g.cohort_month
                < o.observation_start

              OR EOMONTH(g.cohort_month)
                > o.observation_end

            THEN 1 ELSE 0
        END AS is_partial_cohort

    FROM cohort_grid AS g

    CROSS JOIN observation_window AS o

    WHERE g.month_number = 0

       OR (
            g.activity_month >= o.observation_start
            AND EOMONTH(g.activity_month)
                <= o.observation_end
       )
)

-- Final output: Cohort retention metrics

SELECT
    g.cohort_month,
    g.activity_month,
    g.month_number,
    g.cohort_size,

    COALESCE(a.active_users, 0)
        AS active_users,

    CAST(
        100.0 * COALESCE(a.active_users, 0)
        / NULLIF(g.cohort_size, 0)
        AS DECIMAL(10,2)
    ) AS retention_rate_pct,

    g.is_partial_cohort

FROM observable_grid AS g

LEFT JOIN cohort_activity AS a
    ON g.cohort_month = a.cohort_month
    AND g.activity_month = a.activity_month

ORDER BY
    g.cohort_month,
    g.month_number;

-- =============================================
-- Q5: RFM Customer Segmentation
-- Objective: Segment users based on transaction
-- recency, frequency and monetary value.
-- =============================================

USE MoMo_Analytics;
GO

-- CTE 1: Determine the reference date

WITH reference_date AS (
    SELECT
        MAX(transaction_date) AS analysis_date
    FROM dbo.clean_transactions
),

-- CTE 2: Calculate user-level RFM metrics

user_rfm AS (
    SELECT
        t.user_id,

        DATEDIFF(
            DAY,
            MAX(t.transaction_date),
            r.analysis_date
        ) AS recency,

        COUNT(*) AS frequency,

        SUM(t.amount) AS monetary

    FROM dbo.clean_transactions AS t

    CROSS JOIN reference_date AS r

    WHERE t.status = 'Successful'

    GROUP BY
        t.user_id,
        r.analysis_date
),

-- CTE 3: Calculate monetary percentile

monetary_distribution AS (
    SELECT *,

        CUME_DIST() OVER (
            ORDER BY monetary ASC
        ) AS monetary_percentile

    FROM user_rfm
),

-- CTE 4: Assign RFM scores

rfm_scores AS (
    SELECT *,

        CASE
            WHEN recency <= 30 THEN 5
            WHEN recency <= 60 THEN 4
            WHEN recency <= 90 THEN 3
            WHEN recency <= 180 THEN 2
            ELSE 1
        END AS r_score,

        CASE
            WHEN frequency = 1 THEN 1
            WHEN frequency = 2 THEN 3
            ELSE 5
        END AS f_score,

        CASE
            WHEN monetary_percentile <= 0.20 THEN 1
            WHEN monetary_percentile <= 0.40 THEN 2
            WHEN monetary_percentile <= 0.60 THEN 3
            WHEN monetary_percentile <= 0.80 THEN 4
            ELSE 5
        END AS m_score

    FROM monetary_distribution
),

-- CTE 5: Assign customer segments

customer_segments AS (
    SELECT *,

        CONCAT(
            r_score,
            f_score,
            m_score
        ) AS rfm_code,

        CASE
            WHEN f_score >= 3
                AND r_score >= 3
                AND m_score >= 4
            THEN 'High-Value Active Repeat Users'

            WHEN f_score >= 3
                AND r_score >= 3
            THEN 'Other Active Repeat Users'

            WHEN f_score >= 3
                AND r_score <= 2
            THEN 'At-Risk Repeat Users'

            WHEN f_score = 1
                AND r_score = 5
            THEN 'Recent One-time Users'

            ELSE 'Older One-time Users'
        END AS customer_segment

    FROM rfm_scores
),

-- CTE 6: Aggregate segment-level metrics

segment_summary AS (
    SELECT
        customer_segment,

        COUNT(*) AS total_users,

        SUM(frequency)
            AS total_successful_transactions,

        SUM(monetary)
            AS total_payment_volume,

        AVG(CAST(recency AS DECIMAL(18,2)))
            AS avg_recency,

        AVG(CAST(frequency AS DECIMAL(18,2)))
            AS avg_frequency,

        AVG(monetary)
            AS avg_monetary

    FROM customer_segments

    GROUP BY customer_segment
)

-- Final output: Segment KPIs and contribution

SELECT
    customer_segment,
    total_users,
    total_successful_transactions,
    total_payment_volume,

    CAST(
        avg_recency AS DECIMAL(10,2)
    ) AS avg_recency_days,

    CAST(
        avg_frequency AS DECIMAL(10,2)
    ) AS avg_transactions_per_user,

    CAST(
        avg_monetary AS DECIMAL(18,2)
    ) AS avg_payment_volume_per_user,

    CAST(
        100.0 * total_users
        / NULLIF(SUM(total_users) OVER (), 0)
        AS DECIMAL(10,2)
    ) AS user_share_pct,

    CAST(
        100.0 * total_payment_volume
        / NULLIF(
            SUM(total_payment_volume) OVER (), 0
        )
        AS DECIMAL(10,2)
    ) AS tpv_share_pct,

    DENSE_RANK() OVER (
        ORDER BY total_payment_volume DESC
    ) AS tpv_rank

FROM segment_summary

ORDER BY tpv_rank, customer_segment;

-- =============================================
-- Q5: RFM Customer Segmentation
-- Objective: Segment users based on transaction
-- recency, frequency and monetary value.
-- =============================================

USE MoMo_Analytics;
GO

-- CTE 1: Determine the reference date

WITH reference_date AS (
    SELECT
        MAX(transaction_date) AS analysis_date
    FROM dbo.clean_transactions
),

-- CTE 2: Calculate user-level RFM metrics

user_rfm AS (
    SELECT
        t.user_id,

        DATEDIFF(
            DAY,
            MAX(t.transaction_date),
            r.analysis_date
        ) AS recency,

        COUNT(*) AS frequency,

        SUM(t.amount) AS monetary

    FROM dbo.clean_transactions AS t

    CROSS JOIN reference_date AS r

    WHERE t.status = 'Successful'

    GROUP BY
        t.user_id,
        r.analysis_date
),

-- CTE 3: Calculate monetary percentile

monetary_distribution AS (
    SELECT *,

        CUME_DIST() OVER (
            ORDER BY monetary ASC
        ) AS monetary_percentile

    FROM user_rfm
),

-- CTE 4: Assign RFM scores

rfm_scores AS (
    SELECT *,

        CASE
            WHEN recency <= 30 THEN 5
            WHEN recency <= 60 THEN 4
            WHEN recency <= 90 THEN 3
            WHEN recency <= 180 THEN 2
            ELSE 1
        END AS r_score,

        CASE
            WHEN frequency = 1 THEN 1
            WHEN frequency = 2 THEN 3
            ELSE 5
        END AS f_score,

        CASE
            WHEN monetary_percentile <= 0.20 THEN 1
            WHEN monetary_percentile <= 0.40 THEN 2
            WHEN monetary_percentile <= 0.60 THEN 3
            WHEN monetary_percentile <= 0.80 THEN 4
            ELSE 5
        END AS m_score

    FROM monetary_distribution
),

-- CTE 5: Assign customer segments

customer_segments AS (
    SELECT *,

        CONCAT(
            r_score,
            f_score,
            m_score
        ) AS rfm_code,

        CASE
            WHEN f_score >= 3
                AND r_score >= 3
                AND m_score >= 4
            THEN 'High-Value Active Repeat Users'

            WHEN f_score >= 3
                AND r_score >= 3
            THEN 'Other Active Repeat Users'

            WHEN f_score >= 3
                AND r_score <= 2
            THEN 'At-Risk Repeat Users'

            WHEN f_score = 1
                AND r_score = 5
            THEN 'Recent One-time Users'

            ELSE 'Older One-time Users'
        END AS customer_segment

    FROM rfm_scores
),

-- CTE 6: Aggregate segment-level metrics

segment_summary AS (
    SELECT
        customer_segment,

        COUNT(*) AS total_users,

        SUM(frequency)
            AS total_successful_transactions,

        SUM(monetary)
            AS total_payment_volume,

        AVG(CAST(recency AS DECIMAL(18,2)))
            AS avg_recency,

        AVG(CAST(frequency AS DECIMAL(18,2)))
            AS avg_frequency,

        AVG(monetary)
            AS avg_monetary

    FROM customer_segments

    GROUP BY customer_segment
)

-- Final output: Segment KPIs and contribution

SELECT
    customer_segment,
    total_users,
    total_successful_transactions,
    total_payment_volume,

    CAST(
        avg_recency AS DECIMAL(10,2)
    ) AS avg_recency_days,

    CAST(
        avg_frequency AS DECIMAL(10,2)
    ) AS avg_transactions_per_user,

    CAST(
        avg_monetary AS DECIMAL(18,2)
    ) AS avg_payment_volume_per_user,

    CAST(
        100.0 * total_users
        / NULLIF(SUM(total_users) OVER (), 0)
        AS DECIMAL(10,2)
    ) AS user_share_pct,

    CAST(
        100.0 * total_payment_volume
        / NULLIF(
            SUM(total_payment_volume) OVER (), 0
        )
        AS DECIMAL(10,2)
    ) AS tpv_share_pct,

    DENSE_RANK() OVER (
        ORDER BY total_payment_volume DESC
    ) AS tpv_rank

FROM segment_summary

ORDER BY tpv_rank, customer_segment;

-- =============================================
-- Q6: Product Category Performance Analysis
-- Objective: Evaluate service categories,
-- payment volume, user engagement and cashback.
-- =============================================

USE MoMo_Analytics;
GO

-- CTE 1: Aggregate category-level metrics

WITH category_metrics AS (
    SELECT
        product_category,

        COUNT(*) AS total_transactions,

        SUM(CASE
            WHEN status = 'Successful'
            THEN 1 ELSE 0
        END) AS successful_transactions,

        COUNT(DISTINCT CASE
            WHEN status = 'Successful'
            THEN user_id
        END) AS active_users,

        SUM(CASE
            WHEN status = 'Successful'
            THEN amount ELSE 0
        END) AS total_payment_volume,

        SUM(CASE
            WHEN status = 'Successful'
            THEN transaction_fee ELSE 0
        END) AS total_transaction_fees,

        SUM(CASE
            WHEN status = 'Successful'
            THEN cashback ELSE 0
        END) AS total_cashback

    FROM dbo.clean_transactions

    GROUP BY product_category
),

-- CTE 2: Calculate business performance KPIs

category_kpis AS (
    SELECT *,

        100.0 * successful_transactions
        / NULLIF(total_transactions, 0)
            AS success_rate,

        total_payment_volume
        / NULLIF(successful_transactions, 0)
            AS avg_transaction_value,

        100.0 * total_cashback
        / NULLIF(total_payment_volume, 0)
            AS cashback_to_tpv_ratio

    FROM category_metrics
),

-- CTE 3: Calculate rankings and running totals

category_rankings AS (
    SELECT *,

        SUM(total_payment_volume) OVER ()
            AS overall_tpv,

        SUM(total_payment_volume) OVER (
            ORDER BY total_payment_volume DESC,
                     product_category
            ROWS BETWEEN UNBOUNDED PRECEDING
                     AND CURRENT ROW
        ) AS cumulative_tpv,

        DENSE_RANK() OVER (
            ORDER BY total_payment_volume DESC
        ) AS tpv_rank,

        DENSE_RANK() OVER (
            ORDER BY active_users DESC
        ) AS user_rank

    FROM category_kpis
)

-- Final output: Category KPIs and Pareto Analysis

SELECT
    product_category,
    total_transactions,
    successful_transactions,
    active_users,

    CAST(
        success_rate AS DECIMAL(10,2)
    ) AS success_rate_pct,

    total_payment_volume,

    CAST(
        avg_transaction_value AS DECIMAL(18,2)
    ) AS avg_transaction_value,

    total_transaction_fees,
    total_cashback,

    CAST(
        cashback_to_tpv_ratio AS DECIMAL(10,2)
    ) AS cashback_to_tpv_pct,

    CAST(
        100.0 * total_payment_volume
        / NULLIF(overall_tpv, 0)
        AS DECIMAL(10,2)
    ) AS tpv_share_pct,

    CAST(
        100.0 * cumulative_tpv
        / NULLIF(overall_tpv, 0)
        AS DECIMAL(10,2)
    ) AS cumulative_tpv_share_pct,

    tpv_rank,
    user_rank

FROM category_rankings

ORDER BY tpv_rank, product_category;

-- =============================================
-- FINAL VALIDATION: PROJECT BENCHMARKS
-- Verify overall transaction and user metrics
-- =============================================

USE MoMo_Analytics;
GO

WITH user_frequency AS (
    SELECT
        user_id,
        COUNT(*) AS frequency
    FROM dbo.clean_transactions
    WHERE status = 'Successful'
    GROUP BY user_id
),

transaction_summary AS (
    SELECT
        COUNT(*) AS total_transactions,

        COUNT(DISTINCT transaction_id)
            AS unique_transaction_ids,

        COUNT(DISTINCT user_id)
            AS distinct_users,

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
            THEN amount ELSE 0 END)
            AS total_payment_volume,

        SUM(CASE WHEN status = 'Successful'
            THEN transaction_fee ELSE 0 END)
            AS total_transaction_fees,

        SUM(CASE WHEN status = 'Successful'
            THEN cashback ELSE 0 END)
            AS total_cashback,

        COUNT(DISTINCT product_category)
            AS total_categories,

        COUNT(DISTINCT payment_method)
            AS total_payment_methods

    FROM dbo.clean_transactions
),

user_summary AS (
    SELECT
        COUNT(*) AS successful_users,

        SUM(CASE WHEN frequency = 1
            THEN 1 ELSE 0 END)
            AS one_time_users,

        SUM(CASE WHEN frequency >= 2
            THEN 1 ELSE 0 END)
            AS repeat_users

    FROM user_frequency
)

SELECT
    t.*,
    u.*,

    CAST(
        100.0 * t.successful_transactions
        / NULLIF(t.total_transactions, 0)
        AS DECIMAL(10,2)
    ) AS payment_success_rate_pct,

    CAST(
        100.0 * u.repeat_users
        / NULLIF(u.successful_users, 0)
        AS DECIMAL(10,2)
    ) AS repeat_user_rate_pct,

    CASE
        WHEN t.total_transactions = 5000
         AND t.unique_transaction_ids = 5000
         AND t.distinct_users = 3932
         AND t.successful_transactions = 4755
         AND t.failed_transactions = 146
         AND t.pending_transactions = 99
         AND t.total_payment_volume = 23559018.92
         AND t.total_transaction_fees = 119920.69
         AND t.total_cashback = 241451.82
         AND t.total_categories = 20
         AND t.total_payment_methods = 5
         AND u.successful_users = 3783
         AND u.one_time_users = 2948
         AND u.repeat_users = 835
        THEN 'PASS'
        ELSE 'CHECK REQUIRED'
    END AS validation_status

FROM transaction_summary AS t
CROSS JOIN user_summary AS u;