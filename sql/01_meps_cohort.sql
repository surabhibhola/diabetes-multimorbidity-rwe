-- ===== MEPS cohort: flags, attrition table and analytic table =====

-- 1. Eligibility flags for every respondent
CREATE OR REPLACE TABLE meps_flags AS
SELECT *,
  AGEY1X >= 18                                    AS f_adult,
  DIABDXY1_M18 = 1                                AS f_diab,
  ALL5RDS = 1                                     AS f_rounds,
  (CHDDXY1 IN (1, 2) AND ANGIDXY1 IN (1, 2)
   AND MIDXY1 IN (1, 2) AND STRKDXY1 IN (1, 2))   AS f_conds,
  (TOTEXPY1 >= 0 AND TOTEXPY2 >= 0 AND LONGWT > 0) AS f_valid
FROM meps_raw;

-- 2. Attrition table: each step adds one rule
CREATE OR REPLACE TABLE meps_attrition AS
SELECT 1 AS step, 'All respondents, Panel 28' AS description, COUNT(*) AS n FROM meps_flags
UNION ALL SELECT 2, 'Age 18 or older at end of 2023', COUNT(*) FILTER (WHERE f_adult) FROM meps_flags
UNION ALL SELECT 3, 'Diabetes diagnosis reported in 2023', COUNT(*) FILTER (WHERE f_adult AND f_diab) FROM meps_flags
UNION ALL SELECT 4, 'In the survey all 5 rounds', COUNT(*) FILTER (WHERE f_adult AND f_diab AND f_rounds) FROM meps_flags
UNION ALL SELECT 5, 'Valid answers for all 4 condition questions', COUNT(*) FILTER (WHERE f_adult AND f_diab AND f_rounds AND f_conds) FROM meps_flags
UNION ALL SELECT 6, 'Valid spending and positive weight', COUNT(*) FILTER (WHERE f_adult AND f_diab AND f_rounds AND f_conds AND f_valid) FROM meps_flags;

-- 3. Analytic table: one row per respondent
CREATE OR REPLACE TABLE meps_analytic AS
WITH d AS (
  SELECT *,
    (f_adult AND f_diab AND f_rounds AND f_conds AND f_valid) AS in_cohort,
    CASE WHEN CHDDXY1 = 1 OR ANGIDXY1 = 1 OR MIDXY1 = 1 THEN 1 ELSE 0 END AS cardiac_disease_flag,
    CASE WHEN STRKDXY1 = 1 THEN 1 ELSE 0 END AS cerebrovascular_disease_flag
  FROM meps_flags)
SELECT
  DUPERSID AS patient_id, VARSTR, VARPSU, LONGWT, in_cohort,
  AGEY1X AS age,
  CASE SEX WHEN 1 THEN 'Male' WHEN 2 THEN 'Female' END AS sex,
  RACETHX AS race_eth,
  CASE RACETHX WHEN 1 THEN 'Hispanic'
               WHEN 2 THEN 'Non-Hispanic White'
               WHEN 3 THEN 'Non-Hispanic Black'
               WHEN 4 THEN 'Non-Hispanic Asian, Other Or Multiple'
               WHEN 5 THEN 'Non-Hispanic Asian, Other Or Multiple' END AS race_eth_grp,
  POVCATY1 AS income_cat, INSCOVY1 AS insurance_cat,
  REGIONY1 AS region,
  CASE REGIONY1 WHEN 1 THEN 'Northeast' WHEN 2 THEN 'Midwest'
                WHEN 3 THEN 'South' WHEN 4 THEN 'West' END AS region_lbl,
  -- Cardiovascular risk factors at baseline (2023); negative MEPS codes = missing
  CASE HIBPDXY1 WHEN 1 THEN 1 WHEN 2 THEN 0 END AS hypertension_flag,
  CASE CHOLDXY1 WHEN 1 THEN 1 WHEN 2 THEN 0 END AS high_cholesterol_flag,
  CASE WHEN DIABDXY1_M18 = 1 THEN 1 ELSE 0 END AS diabetes_flag,
  cardiac_disease_flag, cerebrovascular_disease_flag,
  cardiac_disease_flag + cerebrovascular_disease_flag AS additional_condition_count,
  CASE WHEN cardiac_disease_flag + cerebrovascular_disease_flag >= 1
       THEN '1+ conditions' ELSE '0 conditions' END AS comparison_group,
  CASE cardiac_disease_flag + cerebrovascular_disease_flag
    WHEN 0 THEN 'Group 0: neither selected domain'
    WHEN 1 THEN 'Group 1: one selected domain'
    ELSE        'Group 2: both selected domains' END AS multimorbidity_group,
  CASE WHEN MCREVY1 = 1 THEN 1 ELSE 0 END AS medicare_baseline,
  CASE WHEN MCREVY2 = 1 THEN 1 ELSE 0 END AS medicare_coverage,
  TOTEXPY1 AS baseline_expenditure,
  TOTEXPY2 AS followup_expenditure,
  TOTMCRY2 AS medicare_payment,
  TOTSLFY2 AS out_of_pocket_payment,
  IPTMCRY2 AS medicare_inpatient_payment,
  IPDISY2  AS hospital_discharge_count,
  CASE WHEN IPDISY2 > 0 THEN 1 ELSE 0 END AS any_hospitalization,
  ERTOTY2  AS er_visits,
  IPNGTDY2 AS inpatient_nights,
  CASE WHEN AGEY1X >= 65 AND MCREVY1 = 1 AND MCREVY2 = 1 THEN 1 ELSE 0 END AS medicare_65plus
FROM d;

-- 4. Quick QC checks
SELECT * FROM meps_attrition ORDER BY step;
SELECT COUNT(*) AS row_count, COUNT(DISTINCT patient_id) AS ids,
       COUNT(*) FILTER (WHERE patient_id IS NULL) AS missing_ids FROM meps_analytic;
SELECT comparison_group, COUNT(*) AS n FROM meps_analytic WHERE in_cohort GROUP BY 1 ORDER BY 1;
SELECT multimorbidity_group, COUNT(*) AS n FROM meps_analytic WHERE in_cohort GROUP BY 1 ORDER BY 1;
SELECT COUNT(*) AS bad_counts FROM meps_analytic WHERE cardiac_disease_flag > 1 OR additional_condition_count > 2;
SELECT comparison_group, COUNT(*) AS n_65plus_medicare FROM meps_analytic
WHERE in_cohort AND medicare_65plus = 1 GROUP BY 1 ORDER BY 1;

-- 5. QC for new covariates: missing answers and how common each is, by group
SELECT COUNT(*) FILTER (WHERE hypertension_flag IS NULL)     AS missing_hypertension,
       COUNT(*) FILTER (WHERE high_cholesterol_flag IS NULL) AS missing_cholesterol,
       COUNT(*) FILTER (WHERE race_eth_grp IS NULL)          AS missing_race,
       COUNT(*) FILTER (WHERE region_lbl IS NULL)            AS missing_region
FROM meps_analytic WHERE in_cohort;
SELECT comparison_group,
       ROUND(AVG(hypertension_flag) * 100, 1)     AS pct_hypertension,
       ROUND(AVG(high_cholesterol_flag) * 100, 1) AS pct_high_cholesterol
FROM meps_analytic WHERE in_cohort GROUP BY 1 ORDER BY 1;