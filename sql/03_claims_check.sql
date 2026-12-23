-- ===== Claims check: type the claims and inspect split and duplicate rows =====

-- 1. Typed claims (ICD-9 codes stay as text so leading zeros survive because removing 0s would change disease code)
CREATE OR REPLACE TABLE ip_typed AS
SELECT
  DESYNPUF_ID AS beneficiary_id, CLM_ID AS claim_id,
  TRY_CAST(SEGMENT AS INTEGER) AS segment,
  TRY_STRPTIME(CLM_FROM_DT, '%Y%m%d')::DATE        AS from_dt,
  TRY_STRPTIME(CLM_THRU_DT, '%Y%m%d')::DATE        AS thru_dt,
  TRY_STRPTIME(CLM_ADMSN_DT, '%Y%m%d')::DATE       AS admit_dt,
  TRY_STRPTIME(NCH_BENE_DSCHRG_DT, '%Y%m%d')::DATE AS dschrg_dt,
  TRY_CAST(CLM_PMT_AMT AS DOUBLE)         AS pmt_amt,
  TRY_CAST(CLM_UTLZTN_DAY_CNT AS INTEGER) AS util_days,
  ICD9_DGNS_CD_1, ICD9_DGNS_CD_2, ICD9_DGNS_CD_3, ICD9_DGNS_CD_4, ICD9_DGNS_CD_5,
  ICD9_DGNS_CD_6, ICD9_DGNS_CD_7, ICD9_DGNS_CD_8, ICD9_DGNS_CD_9, ICD9_DGNS_CD_10
FROM ip_raw;

-- 2. Rows and total payment by segment
SELECT segment, COUNT(*) AS n_rows, SUM(pmt_amt) AS total_pmt FROM ip_typed GROUP BY 1 ORDER BY 1;

-- 3. Example split claims, side by side
WITH r AS (
  SELECT *, COUNT(*) OVER (PARTITION BY claim_id) AS n_rows FROM ip_typed)
SELECT claim_id, segment, admit_dt, dschrg_dt, pmt_amt FROM r
WHERE n_rows > 1 ORDER BY claim_id, segment LIMIT 20;

-- 4. Exact duplicate rows
SELECT (SELECT COUNT(*) FROM ip_typed)
     - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM ip_typed)) AS exact_duplicate_rows;

-- 5. Dates that failed to convert
SELECT COUNT(*) FILTER (WHERE admit_dt IS NULL) AS missing_admit,
       COUNT(*) FILTER (WHERE dschrg_dt IS NULL) AS missing_discharge,
       COUNT(*) FILTER (WHERE from_dt IS NULL) AS missing_from
FROM ip_typed;