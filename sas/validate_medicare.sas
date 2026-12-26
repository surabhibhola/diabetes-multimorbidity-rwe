/* ===== SAS validation: rebuild the Medicare cohort and metrics independently, compare with SQL ===== */
%let path = /home/&sysuserid/rwe_project;   /* project folder on SAS OnDemand */

/* Import the raw CMS files (column types guessed from the first 5,000 rows) */
proc import datafile="&path/DE1_0_2008_Beneficiary_Summary_File_Sample_1.csv" out=bene08 dbms=csv replace; guessingrows=5000; run;
proc import datafile="&path/DE1_0_2009_Beneficiary_Summary_File_Sample_1.csv" out=bene09 dbms=csv replace; guessingrows=5000; run;
proc import datafile="&path/DE1_0_2008_to_2010_Inpatient_Claims_Sample_1.csv" out=ipraw dbms=csv replace; guessingrows=10000; run;

/* 2008 beneficiaries: dates, age on Jan 1 2009, full fee-for-service coverage */
data b08;
  set bene08;
  birth = input(cats(BENE_BIRTH_DT), ?? yymmdd8.);
  death = input(cats(BENE_DEATH_DT), ?? yymmdd8.);
  age_idx = intck('year', birth, '01JAN2009'd, 'continuous');
  ffs08 = (BENE_HI_CVRAGE_TOT_MONS = 12 and BENE_SMI_CVRAGE_TOT_MONS = 12 and BENE_HMO_CVRAGE_TOT_MONS = 0);
  keep DESYNPUF_ID death age_idx ffs08 SP_DIABETES SP_ISCHMCHT SP_STRKETIA;
run;

/* 2009 beneficiaries: full fee-for-service coverage and annual inpatient reimbursement */
data b09;
  set bene09;
  ffs09 = (BENE_HI_CVRAGE_TOT_MONS = 12 and BENE_SMI_CVRAGE_TOT_MONS = 12 and BENE_HMO_CVRAGE_TOT_MONS = 0);
  keep DESYNPUF_ID ffs09 MEDREIMB_IP;
run;
proc sort data=b08; by DESYNPUF_ID; run;
proc sort data=b09; by DESYNPUF_ID; run;

/* Eligibility: alive Jan 1 2009, age 65+, full coverage both years */
data elig;
  merge b08(in=in08) b09(in=in09);
  by DESYNPUF_ID;
  if in08;
  if not in09 then ffs09 = 0;
  alive = (missing(death) or death >= '01JAN2009'd);
  if alive and age_idx >= 65 and ffs08 = 1 and ffs09 = 1;
run;

/* Diabetes cohort and number of condition domains (heart disease, stroke) */
data cohort_sas;
  set elig;
  if SP_DIABETES = 1;
  n_dom = (SP_ISCHMCHT = 1) + (SP_STRKETIA = 1);
run;

/* Claims: dates and payments */
data ip;
  set ipraw;
  admit = input(cats(CLM_ADMSN_DT), ?? yymmdd8.);
  if missing(admit) then admit = input(cats(CLM_FROM_DT), ?? yymmdd8.);
  thru = input(cats(CLM_THRU_DT), ?? yymmdd8.);
  keep DESYNPUF_ID CLM_ID SEGMENT admit thru CLM_PMT_AMT;
run;

/* One row per claim, 2009 outcomes per person, and the 9 metrics */
proc sql;
  create table claims as
    select DESYNPUF_ID, CLM_ID, min(admit) as admit, max(thru) as thru, sum(CLM_PMT_AMT) as pmt
    from (select distinct * from ip) group by DESYNPUF_ID, CLM_ID;
  create table fu as
    select DESYNPUF_ID, count(distinct CLM_ID) as fu_adm, sum(pmt) as fu_pmt
    from claims where year(admit) = 2009 group by DESYNPUF_ID;
  create table sas_bene as
    select c.*, coalesce(f.fu_adm, 0) as fu_adm, coalesce(f.fu_pmt, 0) as fu_pmt
    from cohort_sas c left join fu f on c.DESYNPUF_ID = f.DESYNPUF_ID;
  create table sas_metrics as
    select 'eligible_beneficiaries' as metric length=40, count(*) as value from elig
    union all select 'diabetes_cohort', count(*) from cohort_sas
    union all select 'group_0', sum(n_dom = 0) from cohort_sas
    union all select 'group_1', sum(n_dom = 1) from cohort_sas
    union all select 'group_2', sum(n_dom = 2) from cohort_sas
    union all select 'unique_claims_all', count(distinct CLM_ID) from ip
    union all select 'followup_admissions_cohort', sum(fu_adm) from sas_bene
    union all select 'total_inpatient_payment_cohort', sum(fu_pmt) from sas_bene
    union all select 'mean_payment_per_beneficiary', mean(fu_pmt) from sas_bene;
quit;

/* PROC COMPARE: SQL numbers vs SAS numbers */
proc import datafile="&path/sql_metrics.csv" out=sql_metrics dbms=csv replace; run;
proc sort data=sql_metrics; by metric; run;
proc sort data=sas_metrics; by metric; run;
proc compare base=sql_metrics compare=sas_metrics method=absolute criterion=0.01 listall;
  id metric; var value;
  title 'SQL Vs SAS Validation: 9 Medicare Metrics';
run;

/* Readable group labels for the summary table */
proc format;
  value domf 0 = 'Diabetes Without Heart Disease Or Stroke'
             1 = 'Diabetes With Heart Disease Or Stroke (One)'
             2 = 'Diabetes With Heart Disease And Stroke (Both)';
run;

/* Claim payments vs the annual 2009 reimbursement field */
proc sql;
  create table reimb_check as
    select c.DESYNPUF_ID, c.MEDREIMB_IP, coalesce(t.pmt_thru, 0) as claims_2009,
           c.MEDREIMB_IP - calculated claims_2009 as diff
    from cohort_sas c
    left join (select DESYNPUF_ID, sum(pmt) as pmt_thru from claims
               where year(thru) = 2009 group by DESYNPUF_ID) t
    on c.DESYNPUF_ID = t.DESYNPUF_ID;
quit;
proc means data=reimb_check n mean min max;
  var diff;
  title 'Annual 2009 Reimbursement Minus 2009 Claim Payments, Per Person';
run;

/* PROC REPORT: summary table in group order, saved as HTML */
ods html5 file="&path/medicare_summary.html";
proc report data=sas_bene nowd;
  column n_dom n fu_adm ('Inpatient Payment' fu_pmt=pay_mean fu_pmt=pay_sum);
  define n_dom    / group order=internal format=domf. 'Group';
  define n        / 'Beneficiaries';
  define fu_adm   / analysis sum 'Hospital Admissions' format=comma10.;
  define pay_mean / analysis mean 'Mean Per Person' format=dollar10.;
  define pay_sum  / analysis sum 'Total' format=dollar16.;
  title 'Medicare Beneficiaries 65+ With Diabetes: 2009 Hospital Use By Heart Disease Or Stroke (DE-SynPUF Sample 1)';
  footnote 'DE-SynPUF is synthetic Medicare data: dollar amounts are not real payments and are compared only as ratios between groups.';
run;
ods html5 close;
title; footnote;