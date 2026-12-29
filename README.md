# Medical Insurance Cost & Risk Stratification Analysis

## Executive Brief

### Objective & Scope
An end-to-end actuarial and public health evaluation of **1,338 policyholder records** (`$17.76M` total claim pool) designed to identify non-linear cost drivers, quantify compounding lifestyle risks, and inform targeted intervention strategies across underwriting and regional public health teams.

### Core Analytical Takeaways
* **Interaction Risk (`4.70x` Cost Multiplier):** Elevated BMI alone increases non-smoker medical costs modestly (`$7,685.66` Normal vs. `$8,842.69` Obese). However, concurrent smoking and obesity (`BMI >= 30`) triggers a severe non-linear cost spike to **$41,557.99**—a **4.70x multiplier** over obese non-smokers.
* **Macro Spend Concentration:** Policyholders classified as **Obese** represent **52.84%** of the population (`n = 707`) yet consume **61.93% ($11.00M)** of total healthcare expenditures. Combined with the **Overweight** cohort (`28.85%`), elevated BMI tiers account for **85.82% ($15.24M)** of all medical charges.
* **Geographic Risk Divergence:** The **Southeast** carries the highest combined chronic-disease burden, leading all regions in both obesity prevalence (**66.76%**) and smoking rate (**25.00%**), generating **$5.36M** in total spend (`$14,735.41` average). Conversely, the **Northeast** ranks second in average cost (**$13,406.38**) despite having the lowest obesity rate (**44.14%**), driven by elevated smoking prevalence (**20.68%**).
* **Demographic & Sample-Size :** Across statistically robust cohorts (`n >= 30`), **Obese Males** exhibit the highest dual-risk prevalence (**24.93%**, `93/373`). Apparent cost spikes in Underweight Female smokers (`33.33%`, `n = 12`) and sharp cost drops in 5-dependent households (`$8,786.04`, `n = 18`) reflect **small-sample variance** and should not be generalized for pricing models.

---

## Technical Architecture & Syntax Implementation

```text
medical-insurance-cost-analysis/
├── data/
│   └── Insurance.csv             # Standardized flat file exported post-ETL
├── notebooks/
│   └── 01_data_cleaning_eda.ipynb      # Python data validation, feature binning & SQL load
├── sql/
│   └── 02_stakeholder_analysis.sql     # T-SQL view definition & stakeholder aggregations
├── powerbi/
│   ├── insurance_dashboard.pbix        # Interactive Power BI model (Import mode)
│   └── medical_insurance_report.pdf    # Static 2-page executive export
└── README.md                           # Technical documentation & analytical report
```

### 1. Data Engineering & Feature Standardization (`Python`)
Python (`pandas`, `sqlalchemy`, `pyodbc`) was used for initial schema validation, dimensionality reduction, and clinical discretization prior to relational storage:

* **Data Integrity Validation:** Executed `df.isnull().sum()` and `df.duplicated().sum()` to verify zero missing values and ensure record uniqueness across all 1,338 observations.
* **Schema & Key Management:**
  * Eliminated the redundant `obesity` indicator column via `df.drop(columns=['obesity'], errors='ignore')` to prevent collinearity and model clutter.
  * Generated a deterministic surrogate primary key (`customer_id` starting at `1`) using `df.reset_index(drop=True)` and `df.insert(0, 'customer_id', df.index + 1)`.
* **Domain-Driven Discretization (`pd.cut`):**
  * Mapped continuous `bmi` values into WHO clinical classifications (`Underweight`, `Normal`, `Overweight`, `Obese`) using `pd.cut(df['bmi'], bins=[0, 18.5, 24.9, 29.9, 100], labels=...)`.
  * Replaced arbitrary 15-year age intervals with actuarial/clinical life stages (`18-25 (Young Adult)`, `26-39 (Early Career)`, `40-49 (Mid-Life)`, `50-64 (Pre-Retirement)`) via `pd.cut()`.
* **Relational Ingestion:** Loaded the transformed DataFrame into Microsoft SQL Server using `df.to_sql('Insurance', con=engine, if_exists='replace', index=False)` to suppress index duplication.

### 2. Relational Modeling & Stakeholder Queries (`SQL Server / T-SQL`)
Business logic was centralized in a database view (`dbo.vw_Insurance_Analysis`) to ensure a single source of truth before BI consumption:

 **Semantic View Layer (`CREATE OR ALTER VIEW`):** Standardized `CASE WHEN` conditional logic and `ROUND(charges, 2)` precision at the database layer so downstream tools inherit uniform definitions.
 **Skewness & Outlier Control (`PERCENTILE_CONT`):** Because medical claim distributions are heavily right-skewed (`$13,270` mean vs. `$9,382` median), `PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY charges) OVER (...)` was used inside Common Table Expressions (`WITH`) to evaluate median claims alongside mean claims.
 **Conditional Pivoting & Ratio Math (`CASE WHEN`, `NULLIF`, `CAST`):**
   Calculated group-level smoking prevalence and cost multipliers using `SUM(CASE WHEN smoker = 'yes' THEN 1.0 ELSE 0 END)` to enforce floating-point division and `NULLIF(..., 0)` to prevent division-by-zero exceptions.
  *Enforced strict output precision using `CAST(ROUND(..., 2) AS DECIMAL(5,2))`.
 **Cohort Prioritization (`RANK() OVER`):** Applied window ranking (`RANK() OVER (ORDER BY ... DESC)`) across `bmi_category` and `sex` intersections to rank dual-risk populations while flagging low-volume cohorts (`n < 30`).

### 3. Semantic Modeling & Interactive BI (`Power BI`)
 **Power Query Transformations:** Standardized raw Boolean/text flags (`yes`/`no`) into presentation-ready attributes (`smoker`, `non smoker`) via `Table.ReplaceValue` and enforced explicit numeric data types.
 **Custom Sort Architecture:** Created numeric helper columns (`BMI Sort Order`, `Age Tier Sort Order`) via `SWITCH()` and applied **Sort by Column** metadata so ordinal categories render clinically rather than alphabetically.
 **Dynamic DAX Measure Layer (`_Key Measures`):** Isolated all aggregations into a dedicated measure table using `DIVIDE()`, `CALCULATE()`, and `ALL()` to ensure context-aware recalculation across regional, gender, and life-stage slicers.

---

## Detailed Empirical Findings & Strategic Recommendations

### 1. Actuarial Pricing: Compounding Risk of Smoking & BMI

| BMI Category | Non-Smoker Policies | Smoker Policies | Non-Smoker Avg Cost | Smoker Avg Cost | Cost Multiplier |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Obese** | 562 | 145 | $8,842.69 | **$41,557.99** | **4.70x** |
| **Underweight** | 15 | 5 | $5,532.99 | $18,809.83 | 3.40x *(n < 30)* |
| **Overweight** | 312 | 74 | $8,257.96 | $22,495.87 | 2.72x |
| **Normal** | 175 | 50 | $7,685.66 | $19,942.22 | 2.59x |

 **Strategic Action:** Transition from flat smoker surcharges to **interaction-weighted risk tiers**. Subsidizing combined smoking-cessation and metabolic weight-loss interventions for the `145` obese smokers targets the highest-severity claim tier in the portfolio.

### 2. Macro Policy: Healthcare Spend Concentration by Weight Class

| BMI Category | Population | Population Share | Total Healthcare Spend | Spend Share | Avg Cost / Capita |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Obese** | 707 | 52.84% | **$10,995,501.27** | **61.93%** | **$15,552.34** |
| **Overweight** | 386 | 28.85% | $4,241,178.74 | 23.89% | $10,987.51 |
| **Normal** | 225 | 16.82% | $2,342,100.97 | 13.19% | $10,409.34 |
| **Underweight** | 20 | 1.49% | $177,044.03 | 1.00% | $8,852.20 |

 **Strategic Action:** Focus preventative health budgets on shifting high-risk cohorts from `Obese` (`$15,552.34`) to `Overweight` (`$10,987.51`), yielding an estimated **$4,564.83 in annual per-capita claim reduction**.

### 3. Regional Surveillance: Geographic Disease & Spend Burden

| Region | Population | Obesity Rate | Smoking Rate | Avg Regional Cost | Total Regional Spend |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Southeast** | 364 | **66.76%** | **25.00%** | **$14,735.41** | **$5,363,689.78** |
| **Northeast** | 324 | 44.14% | 20.68% | $13,406.38 | $4,343,668.61 |
| **Northwest** | 325 | 45.54% | 17.85% | $12,417.58 | $4,035,711.93 |
| **Southwest** | 325 | 53.23% | 17.85% | $12,346.94 | $4,012,754.69 |

 **Strategic Action:** Deploy dual-intervention funding (nutrition + tobacco cessation) in the **Southeast**, while prioritizing targeted anti-smoking outreach in the **Northeast**, where tobacco use drives second-highest regional costs despite lower obesity prevalence.

### 4. Public Health Targeting: Dual-Risk Demographic Ranking

| Rank | BMI Category | Gender | Cohort Size | Smokers | Smoking Prevalence |
| :---: | :--- | :--- | :---: | :---: | :---: |
| **1** | Underweight | Female | 12 | 4 | 33.33% *(Low sample)* |
| **2** | **Obese** | **Male** | **373** | **93** | **24.93%** |
| **3** | Normal | Female | 117 | 28 | 23.93% |
| **4** | Overweight | Male | 187 | 43 | 22.99% |
| **5** | Normal | Male | 108 | 22 | 20.37% |
| **6** | Overweight | Female | 199 | 31 | 15.58% |
| **7** | Obese | Female | 334 | 52 | 15.57% |
| **8** | Underweight | Male | 8 | 1 | 12.50% *(Low sample)* |

 **Strategic Action:** Prioritize male-focused cessation outreach across **Overweight and Obese brackets**, where smoking prevalence remains near `23–25%` compared to `~15.6%` among women in the same weight categories.

### 5. Product Structure: Household Dependents vs. Lifestyle Risk

| Dependents | Households | Overall Avg Cost | Non-Smoker Avg | Smoker Avg | Total Pool Spend |
| :---: | :---: | :---: | :---: | :---: | :---: |
| **0** | 574 | $12,365.98 | $7,611.79 | $31,341.36 | $7,098,070.02 |
| **1** | 324 | $12,731.17 | $8,303.11 | $31,822.65 | $4,124,899.63 |
| **2** | 240 | $15,073.56 | $9,493.09 | $33,844.24 | $3,617,655.32 |
| **3** | 157 | $15,355.32 | $9,614.52 | $32,724.92 | $2,410,784.98 |
| **4** | 25 | $13,850.66 | $12,121.34 | $26,532.28 | $346,266.42 |
| **5** | 18 | $8,786.04 | $8,183.85 | $19,023.26 | $158,148.64 |


# medical-insurance-cost-analysis
