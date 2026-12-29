CREATE OR ALTER VIEW dbo.vw_Insurance_Analysis AS
SELECT 
    age,
    CASE 
        WHEN age <= 25 THEN '18-25 (Young Adult)'
        WHEN age BETWEEN 26 AND 39 THEN '26-39 (Early Career)'
        WHEN age BETWEEN 40 AND 49 THEN '40-49 (Mid-Life)'
        ELSE '50-64 (Pre-Retirement)'
    END AS age_tier,
    sex,
    bmi,
    CASE 
        WHEN bmi < 18.5 THEN 'Underweight'
        WHEN bmi >= 18.5 AND bmi < 25 THEN 'Normal'
        WHEN bmi >= 25 AND bmi < 30 THEN 'Overweight'
        ELSE 'Obese'
    END AS bmi_category,
    children,
    smoker,
    region,
    ROUND(charges, 2) AS charges
FROM dbo.Insurance;

-----Which gender and weight groups show the highest smoking prevalence, and
------where should we target smoking cessation or nutrition campaigns?


   SELECT 
    bmi_category,
    sex,
    COUNT(*) AS total_population,
    SUM(CASE WHEN smoker = 'yes' THEN 1 ELSE 0 END) AS smoker_count,
    CAST(
        ROUND(
            SUM(CASE WHEN smoker = 'yes' THEN 1.0 ELSE 0 END) * 100.0 / COUNT(*), 
        2) AS DECIMAL(5,2)
    ) AS smoking_prevalence_pct,
    -- Ranks every BMI + Gender group from highest smoking % (#1) to lowest
    RANK() OVER (
        ORDER BY SUM(CASE WHEN smoker = 'yes' THEN 1.0 ELSE 0 END) * 100.0 / COUNT(*) DESC
    ) AS overall_risk_rank
FROM dbo.vw_Insurance_Analysis
GROUP BY bmi_category, sex
ORDER BY overall_risk_rank;


-----How much does smoking amplify medical costs across different BMI tiers,
-----and how should we structure wellness incentives or risk-adjusted premiums?
WITH RiskSummary AS (
    SELECT 
        bmi_category,
        smoker,
        COUNT(*) AS policy_count,
        ROUND(AVG(charges), 2) AS avg_claim,
        ROUND(MAX(median_val), 2) AS median_claim
    FROM (
        SELECT 
            bmi_category,
            smoker,
            charges,
            PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY charges) OVER (PARTITION BY bmi_category, smoker) AS median_val
        FROM dbo.vw_Insurance_Analysis
    ) sub
    GROUP BY bmi_category, smoker
)
SELECT 
    bmi_category,
    MAX(CASE WHEN smoker = 'no' THEN policy_count END) AS nonsmoker_policies,
    MAX(CASE WHEN smoker = 'yes' THEN policy_count END) AS smoker_policies,
    MAX(CASE WHEN smoker = 'no' THEN avg_claim END) AS nonsmoker_avg_cost,
    MAX(CASE WHEN smoker = 'yes' THEN avg_claim END) AS smoker_avg_cost,
    -- Shows how many times higher smoker costs are vs. non-smokers in the same BMI group
    CAST(
        ROUND(
            MAX(CASE WHEN smoker = 'yes' THEN avg_claim END) / 
            NULLIF(MAX(CASE WHEN smoker = 'no' THEN avg_claim END), 0), 
        2) AS DECIMAL(5,2)
    ) AS smoker_cost_multiplier
FROM RiskSummary
GROUP BY bmi_category
ORDER BY smoker_cost_multiplier DESC;


-----Does covering more dependents significantly increase claim payouts,
-----or is household size less predictive than lifestyle habits?

SELECT 
    children AS dependents_count,
    COUNT(*) AS total_households,
    ROUND(AVG(charges), 2) AS overall_avg_cost,
    ROUND(AVG(CASE WHEN smoker = 'no' THEN charges END), 2) AS nonsmoker_household_avg,
    ROUND(AVG(CASE WHEN smoker = 'yes' THEN charges END), 2) AS smoker_household_avg,
    ROUND(SUM(charges), 2) AS total_pool_cost
FROM dbo.vw_Insurance_Analysis
GROUP BY children
ORDER BY children ASC;


----Which demographic segments consume the largest share of total healthcare spending,
----and are specific regions carrying a disproportionate chronic-disease burden

SELECT 
    bmi_category,
    COUNT(*) AS population_count,
    CAST(ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER(), 2) AS DECIMAL(5,2)) AS pct_of_population,
    ROUND(SUM(charges), 2) AS total_healthcare_spend,
    CAST(ROUND(SUM(charges) * 100.0 / SUM(SUM(charges)) OVER(), 2) AS DECIMAL(5,2)) AS pct_of_total_spend,
    ROUND(AVG(charges), 2) AS avg_cost_per_citizen
FROM dbo.vw_Insurance_Analysis
GROUP BY bmi_category
ORDER BY total_healthcare_spend DESC;




----Regional Health Burden (Obesity & Smoking Rates by Region)

SELECT 
    region,
    COUNT(*) AS total_citizens,
    CAST(ROUND(SUM(CASE WHEN bmi_category = 'Obese' THEN 1.0 ELSE 0 END) * 100.0 / COUNT(*), 2) AS DECIMAL(5,2)) AS obesity_rate_pct,
    CAST(ROUND(SUM(CASE WHEN smoker = 'yes' THEN 1.0 ELSE 0 END) * 100.0 / COUNT(*), 2) AS DECIMAL(5,2)) AS smoking_rate_pct,
    ROUND(AVG(charges), 2) AS avg_regional_cost,
    ROUND(SUM(charges), 2) AS total_regional_spend
FROM dbo.vw_Insurance_Analysis
GROUP BY region
ORDER BY total_regional_spend DESC;


