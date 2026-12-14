# Digital Wallet Transaction & User Retention Analytics

## 1. Project Overview

An independent fintech data analytics portfolio project analyzing 5,000 digital wallet transactions to evaluate payment performance, customer retention, customer segmentation, and product category performance.

The project demonstrates an end-to-end analytics workflow, from data preparation and SQL analysis to interactive dashboard development and business recommendations.

**Reporting period:** August 19, 2023 – August 18, 2024

**Tools:** SQL, Google Sheets, Looker Studio

## 2. Business Objectives

- Evaluate transaction performance and payment reliability.
- Identify customer retention and repeat transaction patterns.
- Segment customers based on Recency, Frequency, and Monetary Value (RFM).
- Assess product category performance and cashback intensity.
- Translate analytical findings into actionable business recommendations.

## 3. Dataset

- Source: [Digital Wallet Transactions – Kaggle](https://www.kaggle.com/datasets/harunrai/digital-wallet-transactions)
- Total transactions: 5,000
- Distinct users: 3,932
- Payment methods: 5
- Product categories: 20

This project uses a synthetic dataset for educational and portfolio purposes. It does not represent proprietary MoMo transaction data.

Raw and cleaned datasets are not redistributed in this repository.

## 4. Technical Skills Demonstrated

- Data cleaning and validation
- SQL aggregations and conditional logic
- Common Table Expressions (CTEs)
- Window functions
- SQL views
- KPI development
- Cohort retention analysis
- RFM customer segmentation
- Data visualization and business storytelling

## 5. Analytical Workflow

1. Data preparation and quality validation
2. SQL view creation
3. Business performance analysis
4. Export of analytical outputs
5. Google Sheets data integration
6. Interactive dashboard development
7. Business insights and recommendations

## 6. Key Performance Indicators

| Metric | Result |
|---|---:|
| Total Transactions | 5,000 |
| Successful Transactions | 4,755 |
| Total Payment Volume | 23.56M |
| Payment Success Rate | 95.10% |
| Total Users | 3,932 |
| Successful Transacting Users | 3,783 |
| Repeat Users | 835 |
| Repeat User Rate | 22.07% |
| 7-Day Repeat Rate | 0.73% |
| 30-Day Repeat Rate | 3.36% |
| Average Days to Second Transaction | 120.44 |

## 7. Dashboard

[View Full Dashboard (PDF)](05_dashboard/digital_wallet_dashboard.pdf)

[View Interactive Dashboard](https://datastudio.google.com/reporting/e3db260b-b794-4bc8-928b-25b29b67c2c9)

The dashboard consists of four analytical pages:

### Page 01 – Transaction & Payment Overview

- Monthly payment volume
- Transaction performance
- Monthly active users
- Payment success and failure rates
- Payment volume by method

### Page 02 – User Retention & Cohort Analysis

- One-time versus repeat users
- Early repeat rates
- Monthly cohort retention heatmap
- Retention insights and recommendations

### Page 03 – RFM Customer Segmentation

- Five customer segments
- Customer share versus payment volume share
- Recency, frequency, and monetary performance
- Customer reactivation and loyalty opportunities

### Page 04 – Product Category Performance

- Top 10 categories by payment volume
- Categories with the lowest payment success rates
- Category performance breakdown
- Cashback-to-payment-volume analysis

## 8. Key Business Findings

### Transaction Reliability

The overall payment success rate reached 95.10%. Credit Card recorded the highest failure rate among payment methods at 3.53%.

### Customer Retention

77.93% of successful transacting users completed only one successful transaction. The 30-day repeat rate was 3.36%, highlighting limited early engagement within the observation period.

### Customer Segmentation

High-Value Active Repeat Users represented only 8.12% of successful transacting users but contributed 16.82% of total payment volume.

At-Risk Repeat Users contributed 19.27% of total payment volume, indicating a potential customer reactivation opportunity.

### Product Category Performance

Streaming Service generated the highest payment volume at approximately 1.39M.

Gaming Credits recorded the lowest payment success rate at 92.64%, followed by Internet Bill at 92.70%.

## 9. Business Recommendations

- Investigate payment failures across low-performing payment methods and categories.
- Test second-transaction incentives to improve early customer engagement.
- Develop targeted win-back campaigns for at-risk repeat users.
- Test loyalty programs for high-value active customers.
- Evaluate incremental cashback effectiveness before reallocating promotional budgets.

These recommendations are analytical hypotheses that require further business validation and experimentation.

## 10. Repository Structure

    digital-wallet-analytics/
    ├── 03_sql_scripts/
    │   ├── 01_data_validation.sql
    │   ├── 02_create_view.sql
    │   └── 03_business_analysis.sql
    ├── 04_sql_outputs/
    │   ├── category_performance.csv
    │   ├── cohort_retention.csv
    │   ├── monthly_performance.csv
    │   ├── overview_kpis.csv
    │   ├── payment_performance.csv
    │   ├── rfm_segmentation.csv
    │   └── user_retention.csv
    ├── 05_dashboard/
    │   └── digital_wallet_dashboard.pdf
    └── README.md

## 11. Methodological Notes

- Monthly trend analysis excludes incomplete boundary months.
- Repeat user rate is calculated using successful transacting users.
- Early repeat rates account for eligible observation windows.
- Average time to second transaction is measured among repeat users.
- Total payment volume represents transaction value, not platform revenue.
- Cashback-to-TPV ratio measures promotional spending intensity, not return on investment.
- Findings from synthetic data should not be generalized directly to real-world fintech customers.

## 12. Conclusion

This project demonstrates the application of SQL, customer analytics, and business intelligence techniques to transform digital payment transaction data into meaningful insights and business recommendations.

It was developed as an independent portfolio project with a focus on fintech data analytics and business decision support.
