-- ===== Medicare cohort: typing, enrollment flags, attrition and cohort =====

-- 1. Stack both years and type the columns (raw tables stay untouched)
CREATE OR REPLACE TABLE bene_typed AS
WITH stacked AS (
  SELECT 2008 AS file_year, * FROM bene08_raw
  UNION ALL BY NAME
  SELECT 2009 AS file_year, * FROM bene09_raw)
SELECT
  file_year,
  DESYNPUF_ID AS beneficiary_id,
  TRY_STRPTIME(NULLIF(BENE_BIRTH_DT, '0'), '%Y%m%d')::DATE AS birth_dt,
  TRY_STRPTIME(NULLIF(BENE_DEATH_DT, ''), '%Y%m%d')::DATE  AS death_dt,
  TRY_CAST(BENE_SEX_IDENT_CD AS INTEGER)        AS sex_cd,
  TRY_CAST(BENE_HI_CVRAGE_TOT_MONS AS INTEGER)  AS part_a_mos,
  TRY_CAST(BENE_SMI_CVRAGE_TOT_MONS AS INTEGER) AS part_b_mos,
  TRY_CAST(BENE_HMO_CVRAGE_TOT_MONS AS INTEGER) AS hmo_mos,
  TRY_CAST(SP_DIABETES AS INTEGER) AS sp_diabetes,
  TRY_CAST(SP_ISCHMCHT AS INTEGER) AS sp_ischmcht,
  TRY_CAST(SP_STRKETIA AS INTEGER) AS sp_strketia,
  TRY_CAST(MEDREIMB_IP AS DOUBLE)  AS medreimb_ip
FROM stacked;

-- 2. One row per 2008 beneficiary with eligibility flags
CREATE OR REPLACE TABLE mcr_flags AS
SELECT
  b08.beneficiary_id, b08.birth_dt, b08.death_dt, b08.sex_cd,
  b08.sp_diabetes, b08.sp_ischmcht, b08.sp_strketia,
  b09.medreimb_ip AS medreimb_ip_2009,
  date_sub('year', b08.birth_dt, DATE '2009-01-01') AS age_at_index,
  (b08.death_dt IS NULL OR b08.death_dt >= DATE '2009-01-01')        AS f_alive_index,
  date_sub('year', b08.birth_dt, DATE '2009-01-01') >= 65              AS f_age65,
  (b08.part_a_mos = 12 AND b08.part_b_mos = 12 AND b08.hmo_mos = 0)   AS f_ffs_2008,
  COALESCE(b09.part_a_mos = 12 AND b09.part_b_mos = 12 AND b09.hmo_mos = 0, FALSE) AS f_ffs_2009,
  b08.sp_diabetes = 1 AS f_diab
FROM (SELECT * FROM bene_typed WHERE file_year = 2008) AS b08
LEFT JOIN (SELECT * FROM bene_typed WHERE file_year = 2009) AS b09
  USING (beneficiary_id);

-- 3. Attrition table: each step adds one rule
CREATE OR REPLACE TABLE mcr_attrition AS
SELECT 1 AS step, 'All 2008 beneficiaries, Sample 1' AS description, COUNT(*) AS n FROM mcr_flags
UNION ALL SELECT 2, 'Alive on Jan 1, 2009', COUNT(*) FILTER (WHERE f_alive_index) FROM mcr_flags
UNION ALL SELECT 3, 'Age 65 or older on Jan 1, 2009', COUNT(*) FILTER (WHERE f_alive_index AND f_age65) FROM mcr_flags
UNION ALL SELECT 4, '12 months Part A and B, no HMO, 2008', COUNT(*) FILTER (WHERE f_alive_index AND f_age65 AND f_ffs_2008) FROM mcr_flags
UNION ALL SELECT 5, 'Same coverage in 2009', COUNT(*) FILTER (WHERE f_alive_index AND f_age65 AND f_ffs_2008 AND f_ffs_2009) FROM mcr_flags
UNION ALL SELECT 6, 'Diabetes flag in 2008', COUNT(*) FILTER (WHERE f_alive_index AND f_age65 AND f_ffs_2008 AND f_ffs_2009 AND f_diab) FROM mcr_flags;

-- 4. Cohort table with comparison groups from 2008 flags
CREATE OR REPLACE TABLE mcr_cohort AS
WITH c AS (
  SELECT *,
    CASE WHEN sp_ischmcht = 1 THEN 1 ELSE 0 END AS cardiac_disease_flag,
    CASE WHEN sp_strketia = 1 THEN 1 ELSE 0 END AS cerebrovascular_disease_flag
  FROM mcr_flags
  WHERE f_alive_index AND f_age65 AND f_ffs_2008 AND f_ffs_2009 AND f_diab)
SELECT
  beneficiary_id, age_at_index,
  CASE sex_cd WHEN 1 THEN 'Male' WHEN 2 THEN 'Female' END AS sex,
  1 AS diabetes_flag, cardiac_disease_flag, cerebrovascular_disease_flag,
  cardiac_disease_flag + cerebrovascular_disease_flag AS additional_condition_count,
  CASE WHEN cardiac_disease_flag + cerebrovascular_disease_flag >= 1
       THEN '1+ conditions' ELSE '0 conditions' END AS comparison_group,
  CASE cardiac_disease_flag + cerebrovascular_disease_flag
    WHEN 0 THEN 'Group 0: neither selected domain'
    WHEN 1 THEN 'Group 1: one selected domain'
    ELSE        'Group 2: both selected domains' END AS multimorbidity_group,
  medreimb_ip_2009
FROM c;

-- 5. Quick QC checks
SELECT * FROM mcr_attrition ORDER BY step;
SELECT COUNT(*) AS row_count, COUNT(DISTINCT beneficiary_id) AS ids FROM mcr_flags;
SELECT comparison_group, COUNT(*) AS n FROM mcr_cohort GROUP BY 1 ORDER BY 1;
SELECT multimorbidity_group, COUNT(*) AS n FROM mcr_cohort GROUP BY 1 ORDER BY 1;
SELECT COUNT(*) AS missing_birth_dates FROM mcr_flags WHERE birth_dt IS NULL;