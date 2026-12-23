-- ===== Feasibility check: coding and group sizes before building the cohort =====

-- MEPS: how the diabetes flag is coded
SELECT DIABDXY1_M18, COUNT(*) AS n FROM meps_raw GROUP BY 1 ORDER BY 1;

-- MEPS: how heart disease and stroke flags are coded (adults)
SELECT CHDDXY1, ANGIDXY1, MIDXY1, STRKDXY1, COUNT(*) AS n
FROM meps_raw WHERE AGEY1X >= 18 GROUP BY ALL ORDER BY n DESC LIMIT 15;

-- MEPS: Medicare coverage flag
SELECT MCREVY2, COUNT(*) AS n FROM meps_raw GROUP BY 1 ORDER BY 1;

-- MEPS: group sizes among adults with diabetes in all 5 rounds
WITH e AS (
  SELECT (CHDDXY1 = 1 OR ANGIDXY1 = 1 OR MIDXY1 = 1)::INT AS ihd,
         (STRKDXY1 = 1)::INT AS cvd
  FROM meps_raw
  WHERE AGEY1X >= 18 AND DIABDXY1_M18 = 1 AND ALL5RDS = 1)
SELECT ihd + cvd AS group_num, COUNT(*) AS n FROM e GROUP BY 1 ORDER BY 1;

-- Claims: how chronic condition flags are coded
SELECT SP_DIABETES, SP_ISCHMCHT, SP_STRKETIA, COUNT(*) AS n FROM bene08_raw GROUP BY ALL ORDER BY n DESC;

-- Claims: months of Part A coverage (continuous enrollment)
SELECT BENE_HI_CVRAGE_TOT_MONS AS part_a, COUNT(*) AS n FROM bene08_raw GROUP BY 1 ORDER BY 1;

-- Claims: claims split across two rows
SELECT SEGMENT, COUNT(*) AS n FROM ip_raw GROUP BY 1;

-- Claims: rows vs unique claims vs people
SELECT COUNT(*) AS row_count, COUNT(DISTINCT CLM_ID) AS claims,
       COUNT(DISTINCT DESYNPUF_ID) AS beneficiaries FROM ip_raw;

-- Claims: sample of diagnosis, dates and payment
SELECT ICD9_DGNS_CD_1, CLM_ADMSN_DT, NCH_BENE_DSCHRG_DT, CLM_PMT_AMT FROM ip_raw LIMIT 20;

-- Claims: negative payments (corrections)
SELECT COUNT(*) FILTER (WHERE TRY_CAST(CLM_PMT_AMT AS DOUBLE) < 0) AS negative_payments FROM ip_raw;