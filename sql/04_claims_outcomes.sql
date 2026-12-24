-- ===== Claims outcomes: stays, person-level outcomes, KPI table and ICD-9 demo =====

-- 1. One row per claim (segments summed: segment 2 carries its own payment, checked in 03_claims_check)
CREATE OR REPLACE TABLE ip_claims AS
SELECT beneficiary_id, claim_id,
  COUNT(*) AS n_segments,
  MIN(COALESCE(admit_dt, from_dt)) AS admit_dt,
  MAX(COALESCE(dschrg_dt, thru_dt)) AS dschrg_dt,
  MAX(thru_dt) AS thru_dt,
  SUM(COALESCE(pmt_amt, 0)) AS pmt_amt
FROM (SELECT DISTINCT * FROM ip_typed)
GROUP BY beneficiary_id, claim_id;

-- 2. Stays in time order per beneficiary
CREATE OR REPLACE TABLE ip_stays AS
SELECT *,
  ROW_NUMBER() OVER w            AS admission_seq,
  LAG(dschrg_dt) OVER w          AS prev_dschrg_dt,
  LEAD(admit_dt) OVER w          AS next_admit_dt,
  date_diff('day', admit_dt, dschrg_dt) AS los_days,
  date_diff('day', LAG(dschrg_dt) OVER w, admit_dt) AS days_since_prev_discharge,
  CASE WHEN LAG(dschrg_dt) OVER w > admit_dt THEN 1 ELSE 0 END AS overlaps_prev,
  YEAR(admit_dt) AS admit_year
FROM ip_claims
WINDOW w AS (PARTITION BY beneficiary_id ORDER BY admit_dt, claim_id);

-- 3. Stay checks
SELECT COUNT(*) AS claims,
       COUNT(*) FILTER (WHERE dschrg_dt < admit_dt) AS discharge_before_admit,
       COUNT(*) FILTER (WHERE overlaps_prev = 1)    AS overlapping_stays,
       COUNT(*) FILTER (WHERE YEAR(admit_dt) < YEAR(dschrg_dt)) AS spans_year_end,
       COUNT(*) FILTER (WHERE pmt_amt < 0)          AS negative_payment_claims
FROM ip_stays;

-- 4. Person-level outcomes (stays go to the year of admission; LEFT JOIN keeps zero-stay people)
CREATE OR REPLACE TABLE mcr_analytic AS
WITH fu AS (
  SELECT beneficiary_id,
         COUNT(DISTINCT claim_id) AS followup_admissions,
         SUM(los_days)            AS total_inpatient_days,
         SUM(pmt_amt)             AS total_inpatient_payment
  FROM ip_stays WHERE admit_year = 2009 GROUP BY beneficiary_id),
bl AS (
  SELECT beneficiary_id, COUNT(DISTINCT claim_id) AS baseline_admissions
  FROM ip_stays WHERE admit_year = 2008 GROUP BY beneficiary_id)
SELECT c.*,
  COALESCE(bl.baseline_admissions, 0)     AS baseline_admissions,
  COALESCE(fu.followup_admissions, 0)     AS followup_admissions,
  CASE WHEN fu.followup_admissions > 0 THEN 1 ELSE 0 END AS any_hospitalization,
  COALESCE(fu.total_inpatient_days, 0)    AS total_inpatient_days,
  fu.total_inpatient_days / NULLIF(fu.followup_admissions, 0)    AS mean_length_of_stay,
  COALESCE(fu.total_inpatient_payment, 0) AS total_inpatient_payment,
  fu.total_inpatient_payment / NULLIF(fu.followup_admissions, 0) AS mean_payment_per_admission
FROM mcr_cohort c
LEFT JOIN bl USING (beneficiary_id)
LEFT JOIN fu USING (beneficiary_id);

-- 5. KPI table: primary comparison, 3-group side split and everyone
CREATE OR REPLACE TABLE mcr_kpis AS
WITH long AS (
  SELECT 1 AS sort_order, comparison_group AS group_label, * FROM mcr_analytic
  UNION ALL SELECT 2, multimorbidity_group, * FROM mcr_analytic
  UNION ALL SELECT 3, 'All eligible', * FROM mcr_analytic)
SELECT
  sort_order, group_label,
  COUNT(DISTINCT beneficiary_id)                              AS eligible_beneficiaries,
  ROUND(100.0 * AVG(any_hospitalization), 1)                  AS hospitalization_rate_pct,
  ROUND(100.0 * SUM(followup_admissions) / COUNT(*), 1)       AS admissions_per_100,
  ROUND(SUM(total_inpatient_days) / NULLIF(SUM(followup_admissions), 0), 1) AS avg_length_of_stay_days,
  ROUND(SUM(total_inpatient_payment) / COUNT(*), 0)           AS payment_per_beneficiary,
  MEDIAN(total_inpatient_payment)                             AS median_payment_all,
  MEDIAN(total_inpatient_payment) FILTER (WHERE followup_admissions > 0) AS median_payment_hospitalized,
  ROUND(SUM(total_inpatient_payment) / NULLIF(SUM(followup_admissions), 0), 0) AS payment_per_admission,
  SUM(total_inpatient_payment)                                AS total_inpatient_payments
FROM long
GROUP BY sort_order, group_label
ORDER BY sort_order, group_label;

-- 6. ICD-9 demo: diabetes codes (250.xx) on 2008 hospital claims vs the diabetes flag
CREATE OR REPLACE TABLE icd9_demo AS
WITH dx AS (
  SELECT beneficiary_id,
         UNNEST([ICD9_DGNS_CD_1, ICD9_DGNS_CD_2, ICD9_DGNS_CD_3, ICD9_DGNS_CD_4, ICD9_DGNS_CD_5,
                 ICD9_DGNS_CD_6, ICD9_DGNS_CD_7, ICD9_DGNS_CD_8, ICD9_DGNS_CD_9, ICD9_DGNS_CD_10]) AS dx_code
  FROM ip_typed WHERE YEAR(COALESCE(admit_dt, from_dt)) = 2008),
hosp08 AS (SELECT DISTINCT beneficiary_id FROM dx),
dm_dx  AS (SELECT DISTINCT beneficiary_id FROM dx WHERE dx_code LIKE '250%')
SELECT b.sp_diabetes,
       COUNT(*) AS hospitalized_2008,
       COUNT(d.beneficiary_id) AS with_diabetes_inpatient_code
FROM hosp08 h
JOIN bene_typed b ON b.beneficiary_id = h.beneficiary_id AND b.file_year = 2008
LEFT JOIN dm_dx d ON d.beneficiary_id = h.beneficiary_id
GROUP BY b.sp_diabetes ORDER BY 1;

-- 7. Quick QC checks
SELECT (SELECT COUNT(*) FROM mcr_cohort) AS cohort_n, (SELECT COUNT(*) FROM mcr_analytic) AS analytic_n;
SELECT * FROM mcr_kpis;
SELECT * FROM icd9_demo;