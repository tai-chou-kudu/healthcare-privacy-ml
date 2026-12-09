-- final_table_v2: corrected cohort for the Privacy-Utility Tradeoffs project
-- Changes from 05_final_dataset (April 2026):
--   1. Organ donor accounts are excluded. MIMIC-III creates these as separate admissions
--      after an in-hospital death, so they were counted as cohort rows and as "readmissions".
--   2. Age uses full years (days / 365.25) instead of DATE_DIFF(..., YEAR), which counts
--      calendar-year boundaries and can add one year.
-- Everything else (first lab value per admission, 30-day readmission via LEAD) is unchanged.

CREATE OR REPLACE TABLE `your-gcp-project-id.capstone_final_dataset.final_table_v2` AS
WITH admissions_clean AS (
  SELECT
    a.subject_id,
    a.hadm_id,
    a.admittime,
    a.dischtime,
    a.hospital_expire_flag,
    a.admission_type,
    a.ethnicity,
    p.gender,
    CAST(FLOOR(DATE_DIFF(DATE(a.admittime), DATE(p.dob), DAY) / 365.25) AS INT64) AS age_at_admission
  FROM `physionet-data.mimiciii_clinical.admissions` a
  JOIN `physionet-data.mimiciii_clinical.patients` p
    ON a.subject_id = p.subject_id
  WHERE FLOOR(DATE_DIFF(DATE(a.admittime), DATE(p.dob), DAY) / 365.25) BETWEEN 18 AND 89
    AND UPPER(IFNULL(a.diagnosis, '')) NOT LIKE '%ORGAN DONOR%'
),
readmission_calc AS (
  SELECT
    subject_id,
    hadm_id,
    admittime,
    dischtime,
    hospital_expire_flag,
    admission_type,
    ethnicity,
    gender,
    age_at_admission,
    LEAD(admittime) OVER (
      PARTITION BY subject_id
      ORDER BY admittime
    ) AS next_admittime
  FROM admissions_clean
),
first_labs AS (
  SELECT
    hadm_id,
    itemid,
    valuenum,
    ROW_NUMBER() OVER (PARTITION BY hadm_id, itemid ORDER BY charttime) AS rn
  FROM `physionet-data.mimiciii_clinical.labevents`
  WHERE itemid IN (50912, 51006, 50813, 50882, 51301, 50983)
    AND valuenum IS NOT NULL
    AND valuenum > 0
),
labs_pivot AS (
  SELECT
    hadm_id,
    MAX(CASE WHEN itemid = 50912 THEN valuenum END) AS creatinine,
    MAX(CASE WHEN itemid = 51006 THEN valuenum END) AS bun,
    MAX(CASE WHEN itemid = 50813 THEN valuenum END) AS lactate,
    MAX(CASE WHEN itemid = 50882 THEN valuenum END) AS bicarbonate,
    MAX(CASE WHEN itemid = 51301 THEN valuenum END) AS wbc,
    MAX(CASE WHEN itemid = 50983 THEN valuenum END) AS sodium
  FROM first_labs
  WHERE rn = 1
  GROUP BY hadm_id
)
SELECT
  r.subject_id,
  r.hadm_id,
  r.age_at_admission,
  r.gender,
  r.ethnicity,
  r.admission_type,
  r.hospital_expire_flag,
  CASE WHEN r.next_admittime <= TIMESTAMP_ADD(r.dischtime, INTERVAL 30 DAY)
    THEN 1 ELSE 0 END AS readmitted_30,
  l.creatinine,
  l.bun,
  l.lactate,
  l.bicarbonate,
  l.wbc,
  l.sodium
FROM readmission_calc r
LEFT JOIN labs_pivot l ON r.hadm_id = l.hadm_id;


-- ---------------------------------------------------------------------------
-- Checks to run after (aggregate counts only; safe to share)
-- ---------------------------------------------------------------------------
-- 1. Organ donor admissions in MIMIC-III (expect a few dozen):
-- SELECT diagnosis, COUNT(*) AS n
-- FROM `physionet-data.mimiciii_clinical.admissions`
-- WHERE UPPER(diagnosis) LIKE '%ORGAN DONOR%'
-- GROUP BY diagnosis;
--
-- 2. Died and "readmitted" (should now be 0 or close to 0):
-- SELECT COUNT(*) AS n
-- FROM `your-gcp-project-id.capstone_final_dataset.final_table_v2`
-- WHERE hospital_expire_flag = 1 AND readmitted_30 = 1;
--
-- 3. New cohort size and patients:
-- SELECT COUNT(*) AS admissions, COUNT(DISTINCT subject_id) AS patients
-- FROM `your-gcp-project-id.capstone_final_dataset.final_table_v2`;
